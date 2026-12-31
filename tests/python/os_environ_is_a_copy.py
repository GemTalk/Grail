"""os.environ is a copy of the environment, and lists all of it (#3890).

CPython fills posix.environ, a dict of bytes to bytes, when it starts, and
os.environ and os.environb are views of that dict which call os.putenv and
os.unsetenv themselves.  So os.putenv alone does not show in them, and
os.reload_environ() reads the environment again.

Grail's os.environ read the environment each time, so it showed what os.putenv
had just stored, and it could list only the variables the session had named and
a few usual ones.  A variable the program inherited and never named was missing
from ``list(os.environ)``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import posix
import subprocess
import sys

r = {}
K = 'GRAIL_ENVIRON_COPY'
B = K.encode()


def row(name, f):
    try:
        r[name] = f()
    except Exception as e:
        r[name] = [type(e).__name__, str(e)]
    os.unsetenv(K)
    os.unsetenv(K + '_2')
    os.reload_environ()


def putenv():
    os.environ[K] = 'python'
    os.putenv(K, 'c')
    seen = [os.environ[K], os.environb[B], os.getenv(K), os.getenvb(B), posix.environ[B]]
    os.reload_environ()
    return seen + [os.environ[K], os.environb[B], os.getenv(K), posix.environ[B]]


def unsetenv():
    os.environ[K] = 'python'
    os.unsetenv(K)
    seen = [K in os.environ, B in os.environb, B in posix.environ]
    os.reload_environ()
    return seen + [K in os.environ, B in os.environb, B in posix.environ]


def child(name):
    return subprocess.run(['/bin/sh', '-c', 'printf %s "${' + name + '-unset}"'],
                          capture_output=True).stdout


def a_child_inherits():
    os.environ[K] = 'python'
    first = child(K)
    os.putenv(K, 'c')
    second = child(K)
    del os.environ[K]
    return [first, second, child(K)]


def the_whole_environment():
    # What a child process prints is what this one holds, but for what the
    # shell adds.  A value with a newline in it makes a line that is no entry.
    lines = subprocess.run(['/usr/bin/env'], capture_output=True).stdout.split(b'\n')
    names = {line.split(b'=')[0] for line in lines if b'=' in line}
    return [len(os.environ) > 3, set(posix.environ) <= names | {b'_'},
            set(os.environb) == set(posix.environ),
            sorted(os.environ) == sorted(os.fsdecode(k) for k in posix.environ)]


def one_dict():
    os.environ[K] = 'caf\u00e9'
    seen = [type(posix.environ) is dict, os.environ._data is posix.environ,
            os.environb._data is posix.environ, posix.environ[B]]
    os.environb[B] = b'\xff'
    seen += [os.environ[K] == '\udcff', posix.environ[B]]
    posix.environ[B] = b'only the dict'
    return seen + [os.environ[K], child(K)]


def types():
    return [{type(k) for k in posix.environ} == {bytes},
            {type(v) for v in posix.environ.values()} == {bytes},
            {type(k) for k in os.environ} == {str},
            type(os.environ) is os._Environ, type(os.environb) is os._Environ,
            os.environ is os.environ, posix.environ is posix.environ]


def fresh_dicts():
    a, b = posix._create_environ(), posix._create_environ()
    return [type(a) is dict, a == b, a is b, a is posix.environ, a == posix.environ]


def order():
    os.environ[K + '_2'] = 'b'
    os.environ[K] = 'a'
    return [k for k in os.environ if k.startswith(K)]


def an_environ_of_ones_own():
    data = {}
    e = os._Environ(data, str.upper, str.lower, str, str)
    e['Grail_Environ_Copy'] = 'x'
    return [data, list(e), e['GRAIL_environ_copy'], K in os.environ, child(K)]


def replaced():
    saved = os.environ
    os.environ = {K: 'mine'}
    try:
        return [os.getenv(K), posix.environ is not os.environ, K in saved]
    finally:
        os.environ = saved


def message(f):
    try:
        return f()
    except Exception as e:
        return [type(e).__name__, str(e)]


row('putenv does not show', putenv)
row('unsetenv does not show', unsetenv)
row('a child process inherits', a_child_inherits)
row('the whole environment is listed', the_whole_environment)
row('one dict of bytes', one_dict)
row('types', types)
row('_create_environ', fresh_dicts)
row('names come in the order they were set', order)
row('an _Environ of ones own', an_environ_of_ones_own)
row('os.environ replaced', replaced)
row('repr', lambda: [repr(os.environ).startswith("environ({'"),
                     repr(os.environb).startswith("environ({b'")])
row('refusals', lambda: [message(lambda: os.environ[b'x']), message(lambda: os.environb['x']),
                         message(lambda: os.environ.__setitem__('x', 1)),
                         message(lambda: os.environ.__setitem__('a=b', 'c')),
                         message(lambda: os.environ.__delitem__(K)),
                         message(lambda: os.environ[K])])
row('copy, pop and setdefault', lambda: [
    type(os.environ.copy()) is dict, os.environ.setdefault(K, 'v'), child(K),
    os.environ.pop(K), child(K), os.environ.pop(K, 'gone')])

EXPECTED = {
    'putenv does not show':
        ['python', b'python', 'python', b'python', b'python', 'c', b'c', 'c', b'c'],
    'unsetenv does not show':
        [True, True, True, False, False, False],
    'a child process inherits':
        [b'python', b'c', b'unset'],
    'the whole environment is listed':
        [True, True, True, True],
    'one dict of bytes':
        [True, True, True, b'caf\xc3\xa9', True, b'\xff', 'only the dict', b'\xff'],
    'types':
        [True, True, True, True, True, True, True],
    '_create_environ':
        [True, True, False, False, True],
    'names come in the order they were set':
        ['GRAIL_ENVIRON_COPY_2', 'GRAIL_ENVIRON_COPY'],
    'an _Environ of ones own':
        [{'GRAIL_ENVIRON_COPY': 'x'}, ['grail_environ_copy'], 'x', False, b'x'],
    'os.environ replaced':
        ['mine', True, False],
    'repr':
        [True, True],
    'refusals':
        [['TypeError', 'str expected, not bytes'], ['TypeError', 'bytes expected, not str'], ['TypeError', 'str expected, not int'], ['ValueError', 'illegal environment variable name'], ['KeyError', "'GRAIL_ENVIRON_COPY'"], ['KeyError', "'GRAIL_ENVIRON_COPY'"]],
    'copy, pop and setdefault':
        [True, 'v', b'v', 'v', b'unset', 'gone'],
}

RESULTS = {name: r.get(name) == EXPECTED[name] for name in EXPECTED}
RESULTS['every row has an expected value'] = set(r) == set(EXPECTED)


def mismatches():
    return ['%s: got %r, not %r' % (name, r.get(name), EXPECTED.get(name))
            for name, passed in RESULTS.items() if not passed]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        print('EXPECTED = {')
        for name in r:
            print('    %r:\n        %r,' % (name, r[name]))
        print('}')
        sys.exit()
    for name, passed in RESULTS.items():
        print(('OK   ' if passed else 'FAIL ') + name
              + ('' if passed else '\n     got      %r\n     expected %r'
                 % (r.get(name), EXPECTED.get(name))))
