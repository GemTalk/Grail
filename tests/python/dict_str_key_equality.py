"""A dict finds a str key by code-point equality, however the str was made.

Grail's dict compares two keys that share a bucket by Python equality.  For
two exact strs it now asks the kernel's code-point comparison directly rather
than going through the rich-comparison dispatch, which was most of the cost
of a str-keyed lookup and of an import of a module already in sys.modules
(#3378).  These checks pin what that must keep: str keys made in different
ways meet; strs that differ in one code point, in case, or only in Unicode
normalization stay distinct keys; and a str subclass's own __eq__ is still
consulted, from either side.

A dict also hashes an exact str directly, without the __hash__ dispatch and
its TypeError handler, so a str subclass's own __hash__ must still decide
where its instances go.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import os.path
import sys


def _made_ways(text):
    return [text, ''.join(list(text)), str(text), text.encode('utf-8').decode('utf-8'),
            '%s' % text, '{}'.format(text)]


def check_keys_made_different_ways_meet():
    out = []
    for text in ['os', 'os.path', 'caf\u00e9', '\u4e2d\u6587', '\U0001f600x', '']:
        d = {text: 1}
        out.append([d.get(k) for k in _made_ways(text)])
    return out


def check_a_stored_key_made_differently():
    out = []
    for text in ['spam', 'caf\u00e9', '\u4e2d']:
        d = {}
        for i, k in enumerate(_made_ways(text)):
            d[k] = i
        out.append([len(d), d[text]])
    return out


def check_distinct_strs_stay_distinct():
    pairs = [('\x00', '\x01'), ('ab\x00', 'ab\x01'), ('A', 'a'), ('a', 'a '),
             ('e\u0301', '\u00e9'), ('\u00e9', 'e'), ('ss', '\u00df'),
             ('\ufb01', 'fi'), ('a', 'ab')]
    out = []
    for x, y in pairs:
        d = {x: 1, y: 2}
        out.append([len(d), d[x], d[y], d.get(x + 'z')])
    return out


def check_many_str_keys():
    d = {}
    for i in range(500):
        d['k%d' % i] = i
    keys = [''.join(['k', str(i)]) for i in range(500)]
    return [len(d), all(d[k] == i for i, k in enumerate(keys)),
            sum(1 for k in keys if k in d), ('k500' in d)]


class _AlwaysEqual(str):
    def __eq__(self, other):
        return True

    __hash__ = str.__hash__


class _NeverEqual(str):
    def __eq__(self, other):
        return False

    __hash__ = str.__hash__


class _Plain(str):
    pass


def check_a_str_subclass_eq_is_consulted():
    d = {'a': 1}
    e = {_AlwaysEqual('a'): 1}
    f = {_NeverEqual('a'): 1}
    return [d.get(_AlwaysEqual('a')), e.get('a'), d.get(_NeverEqual('a')),
            f.get('a'), d.get(_Plain('a')), {_Plain('a'): 2}.get('a')]


class _HashesTo42(str):
    def __hash__(self):
        return 42

    __eq__ = str.__eq__


def check_a_str_subclass_hash_is_consulted():
    d = {_HashesTo42('a'): 1}
    plain = {'a': 1}
    return [hash(_HashesTo42('a')), d.get(_HashesTo42('a')), d.get('a'),
            plain.get(_HashesTo42('a')), _HashesTo42('b') in d,
            sorted({_HashesTo42('a'): 1, _HashesTo42('b'): 2}.values())]


def check_sys_modules_by_a_made_name():
    name = ''.join(['o', 's'])
    path = '.'.join(['os', 'path'])
    return [sys.modules[name] is os, sys.modules[path] is os.path,
            name in sys.modules, ''.join(['n', 'o', '_such']) in sys.modules]


def check_keyword_arguments():
    def f(**kw):
        return sorted(kw.items())
    names = {''.join(['al', 'pha']): 1, 'caf\u00e9': 2}
    return [f(**names), f(alpha=3)]


def check_dict_methods_with_made_keys():
    d = {'x': 1, 'y': 2}
    k = ''.join(['x'])
    out = [d.pop(k), k in d, d.setdefault(''.join(['y']), 9), d.get('y')]
    d[''.join(['z'])] = 3
    out.append(sorted(d))
    del d[''.join(['z'])]
    out.append(sorted(d))
    return out


def _results():
    checks = {
        'keys_made_different_ways_meet': check_keys_made_different_ways_meet,
        'a_stored_key_made_differently': check_a_stored_key_made_differently,
        'distinct_strs_stay_distinct': check_distinct_strs_stay_distinct,
        'many_str_keys': check_many_str_keys,
        'a_str_subclass_eq_is_consulted': check_a_str_subclass_eq_is_consulted,
        'a_str_subclass_hash_is_consulted': check_a_str_subclass_hash_is_consulted,
        'sys_modules_by_a_made_name': check_sys_modules_by_a_made_name,
        'keyword_arguments': check_keyword_arguments,
        'dict_methods_with_made_keys': check_dict_methods_with_made_keys,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'keys_made_different_ways_meet': [[1, 1, 1, 1, 1, 1], [1, 1, 1, 1, 1, 1], [1, 1, 1, 1, 1, 1], [1, 1, 1, 1, 1, 1], [1, 1, 1, 1, 1, 1], [1, 1, 1, 1, 1, 1]],
    'a_stored_key_made_differently': [[1, 5], [1, 5], [1, 5]],
    'distinct_strs_stay_distinct': [[2, 1, 2, None], [2, 1, 2, None], [2, 1, 2, None], [2, 1, 2, None], [2, 1, 2, None], [2, 1, 2, None], [2, 1, 2, None], [2, 1, 2, None], [2, 1, 2, None]],
    'many_str_keys': [500, True, 500, False],
    'a_str_subclass_eq_is_consulted': [1, 1, None, None, 1, 2],
    'a_str_subclass_hash_is_consulted': [42, 1, None, None, False, [1, 2]],
    'sys_modules_by_a_made_name': [True, True, True, False],
    'keyword_arguments': [[('alpha', 1), ('café', 2)], [('alpha', 3)]],
    'dict_methods_with_made_keys': [1, False, 2, 2, ['y', 'z'], ['y']],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
