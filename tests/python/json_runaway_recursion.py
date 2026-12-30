"""A runaway json encode that calls Python on its way down (#3324).

``default()`` that answers a list holding its argument, with check_circular
off, never ends.  CPython's encoder checks the stack at each level and raises
RecursionError, with a note for every level being serialized.  Grail left it to
the VM's stack overflow, which carried no notes and, in a CI run under native
code, did not stop the recursion: it ran on through the reserve and the
session died (test_json's test_endless_recursion).

The rows run away through each call an encoder makes to Python, and check
that nesting which is only deep still works.  A row says which notes there
are and that there are many, not how many: that is the stack's size.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import _json
import json
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type and notes: which, and whether many."""
    try:
        return f()
    except Exception as e:
        # A note names a class with its module, except __main__: the file is
        # both run and imported.
        notes = [n.replace(' %s.' % __name__, ' ')
                 for n in getattr(e, '__notes__', [])]
        return [type(e).__name__, sorted(set(notes)), len(notes) > 100]


def check(label, f):
    r[label] = outcome(f)


class Lists(json.JSONEncoder):
    def default(self, o):
        return [o]


class Dicts(json.JSONEncoder):
    def default(self, o):
        return {'k': o}


class Same(json.JSONEncoder):
    def default(self, o):
        return o


class Countdown(json.JSONEncoder):
    """Ends: a complex becomes a list of the one below it, down to 0."""
    def default(self, o):
        return [o - 1] if o != 1 else 'end'


class Sub(dict):
    pass


class Items(dict):
    def items(self):
        return [('a', self)]


def within_itself(x, key='a', **settings):
    x[key] = x
    return json.JSONEncoder(check_circular=False, **settings).encode(x)


def quoted(s):
    return '"' + s + '"'


def with_a_string_encoder():
    x = {}
    x['a'] = x
    return _json.make_encoder(None, None, quoted, None, ': ', ', ',
                              False, False, True)(x, 0)


def nested(n, dicts):
    x = 1
    for _ in range(n):
        x = {'k': x} if dicts else [x]
    return x


check('default() answers a list', lambda:
      Lists(check_circular=False).encode(5j))
check('default() answers a list, indented', lambda:
      Lists(check_circular=False, indent=1).encode(5j))
check('default() answers a dict', lambda:
      Dicts(check_circular=False).encode(5j))
check('default() answers its argument', lambda:
      Same(check_circular=False).encode(5j))
check('a dict whose items() holds itself', lambda: within_itself(Items()))
check('a dict sorted by its int key', lambda:
      within_itself({}, 1, sort_keys=True))
check('a string encoder written in Python', with_a_string_encoder)
check('a circular reference is still refused first', lambda:
      Lists().encode(5j))
check('the same encoder works afterwards', lambda: [
    Lists(check_circular=False).encode([1, {'a': None}]), json.dumps(Sub(a=1))])
check('a default() that ends', lambda:
      Countdown().encode(100 + 0j) == '[' * 99 + '"end"' + ']' * 99)
check('deep lists and dicts, written, read and written again', lambda: [
    json.dumps(json.loads(json.dumps(nested(400, d)))) == s[0] * 400 + '1' + s[1] * 400
    for d, s in ((False, '[]'), (True, ('{"k": ', '}')))])


EXPECTED = {
    'default() answers a list': ['RecursionError', ['when serializing complex object', 'when serializing list item 0'], True],
    'default() answers a list, indented': ['RecursionError', ['when serializing complex object', 'when serializing list item 0'], True],
    'default() answers a dict': ['RecursionError', ['when serializing complex object', "when serializing dict item 'k'"], True],
    'default() answers its argument': ['RecursionError', ['when serializing complex object'], True],
    'a dict whose items() holds itself': ['RecursionError', ["when serializing Items item 'a'"], True],
    'a dict sorted by its int key': ['RecursionError', ['when serializing dict item 1'], True],
    'a string encoder written in Python': ['RecursionError', ["when serializing dict item 'a'"], True],
    'a circular reference is still refused first': ['ValueError', ['when serializing complex object', 'when serializing list item 0'], False],
    'the same encoder works afterwards': ['[1, {"a": null}]', '{"a": 1}'],
    'a default() that ends': True,
    'deep lists and dicts, written, read and written again': [True, True],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)
