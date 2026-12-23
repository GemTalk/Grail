"""A decorated module-level def runs each decorator at the decorator's own
line when the def is the first statement of a module, or comes straight
after a class statement.

On the IR arm a module body is built as several helper methods, and a class
statement gets one of its own, so the def after it starts the next one.  A
helper's Python began at its first statement, which for a def is the ``def''
keyword, below its decorators.  So each decorator's call was placed at the
helper's first line: a traceback through it, and the caller's f_lineno inside
it, read the wrong line (#3020).

Each case is a module of its own, imported from a temporary directory,
because the defect is in how a module body is compiled.  The decorators live
in a helper module, so a case can start with its decorated def.  Lines are
counted from the case's first line.  Only the line is compared, not columns.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import os
import shutil
import sys
import tempfile
import traceback


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


ROOT = tempfile.mkdtemp()
TAG = ''.join(c if c.isalnum() else '_' for c in os.path.basename(ROOT))
HELP = '_seam_help_%s' % TAG
COUNT = [0]

with open(os.path.join(ROOT, HELP + '.py'), 'w') as _f:
    _f.write('''\
import sys
seen = []
def ok(*a): return lambda f: f
def bare(f): return f
def boom(f): raise ValueError('boom')
def make_boom(*a): return boom
def where(f):
    seen.append(sys._getframe(1).f_lineno)
    return f
''')


def run(body):
    """Import body as a fresh module.  Answer the lines the helper's ``where''
    saw its caller at, or, when a decorator raised, the line and source text of
    the case module's innermost frame: the one applying the decorator."""
    COUNT[0] += 1
    name = '_seam_case_%s_%d' % (TAG, COUNT[0])
    with open(os.path.join(ROOT, name + '.py'), 'w') as f:
        f.write(body.replace('H', HELP))
    sys.path.insert(0, ROOT)
    # A file written after the interpreter started: without this, the
    # finder's cached listing of the directory can miss it.
    importlib.invalidate_caches()
    try:
        helper = __import__(HELP)
        del helper.seen[:]
        __import__(name)
        return ('saw', list(helper.seen))
    except ValueError as e:
        frames = [fs for fs in traceback.extract_tb(e.__traceback__)
                  if fs.filename.endswith(name + '.py')]
        return (frames[-1].lineno, frames[-1].line.replace(HELP, 'H'))
    finally:
        sys.path.remove(ROOT)
        sys.modules.pop(name, None)


CASES = {
    'after a class, a bare raiser under a bare name': '''\
from H import *
class C: pass
@bare
@boom
def z(): pass
''',
    'after a class, a raising call under a call': '''\
from H import *
class C: pass
@ok()
@make_boom()
def z(): pass
''',
    'after a class, a bare raiser alone': '''\
from H import *
class C: pass
@boom
def z(): pass
''',
    'after a class, the lines a decorator sees': '''\
from H import *
class C: pass
@where
@where
def z(): pass
''',
    'after a class, an async def': '''\
from H import *
class C: pass
@bare
@boom
async def z(): pass
''',
    'after a decorated class': '''\
from H import *
class C: pass
@where
class D: pass
@where
@where
def z(): pass
''',
    'after a class and a statement': '''\
from H import *
class C: pass
x = 1
@bare
@boom
def z(): pass
''',
    'the first statement, a raising decorator': '''\
@__import__('H').bare
@__import__('H').boom
def z(): pass
''',
    'the first statement, the lines a decorator sees': '''\
@__import__('H').where
@__import__('H').where
def z(): pass
''',
    'the first statement, after a blank line and a comment': '''\

# a comment
@__import__('H').where
@__import__('H').where
def z(): pass
''',
}

RESULTS = {}
try:
    for _key, _body in CASES.items():
        RESULTS[_key] = observe(lambda: run(_body))
finally:
    sys.modules.pop(HELP, None)
    shutil.rmtree(ROOT, ignore_errors=True)


EXPECTED = {
    'after a class, a bare raiser under a bare name': (4, '@boom'),
    'after a class, a raising call under a call': (4, '@make_boom()'),
    'after a class, a bare raiser alone': (3, '@boom'),
    'after a class, the lines a decorator sees': ('saw', [4, 3]),
    'after a class, an async def': (4, '@boom'),
    'after a decorated class': ('saw', [3, 6, 5]),
    'after a class and a statement': (5, '@boom'),
    'the first statement, a raising decorator': (2, "@__import__('H').boom"),
    'the first statement, the lines a decorator sees': ('saw', [2, 1]),
    'the first statement, after a blank line and a comment': ('saw', [4, 3]),
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
