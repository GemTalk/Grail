"""A decorator that raises while it is being applied is blamed at its OWN
line, whatever the decorators around it are -- in particular a bare
``@name`` under a call such as ``@ok()``.

Grail's text arm blamed the outer decorator's line instead (#2970).  A bare
``@name`` reaches the def as a Symbol, so its expression node lives only in a
side table the parser keeps, and that node was never given a parent.  Without
one it cannot answer its columns, so it put nothing in the method's position
map, and the next decorator out -- whose map entry covers the whole inner
chain -- won the lookup for the raising call.  The IR arm stamps each call at
its node directly, so only its columns were missing.

Only the LINE is compared: the text arm reports no columns for a decorator's
frame at all, which is a separate matter.  Each case is a module of its own,
imported from a temporary directory, because the defect is in how a MODULE
body is compiled; the line is counted from the case's first line.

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


HELPERS = '''\
import types
def ok(*a): return lambda f: f
def bare(f): return f
def boom(f): raise ValueError('boom')
def make_boom(*a): return boom
ns = types.SimpleNamespace(boom=boom)
'''

ROOT = tempfile.mkdtemp()
TAG = ''.join(c if c.isalnum() else '_' for c in os.path.basename(ROOT))
COUNT = [0]


def blamed(body):
    """Import HELPERS + body as a fresh module and answer the line, counted
    from body's first line, and the source text of the frame that applied the
    raising decorator: the frame just above boom's."""
    COUNT[0] += 1
    name = '_deco_line_%s_%d' % (TAG, COUNT[0])
    with open(os.path.join(ROOT, name + '.py'), 'w') as f:
        f.write(HELPERS + body)
    sys.path.insert(0, ROOT)
    # A file written after the interpreter started: without this, the
    # finder's cached listing of the directory can miss it.
    importlib.invalidate_caches()
    try:
        __import__(name)
    except ValueError as e:
        frames = [fs for fs in traceback.extract_tb(e.__traceback__)
                  if fs.filename.endswith(name + '.py')]
        caller = frames[-2]
        return (caller.lineno - HELPERS.count('\n'), caller.line)
    finally:
        sys.path.remove(ROOT)
        sys.modules.pop(name, None)
    return 'no ValueError'


CASES = {
    'a call over a bare name': '''\
@ok()
@boom
def z(): pass
''',
    'a bare name over a bare name': '''\
@bare
@boom
def z(): pass
''',
    'a call over a call': '''\
@ok()
@make_boom()
def z(): pass
''',
    'two calls over a bare name': '''\
@ok()
@ok()
@boom
def z(): pass
''',
    'a bare name between two calls': '''\
@ok()
@boom
@ok()
def z(): pass
''',
    'a raising call over a bare name': '''\
@make_boom()
@bare
def z(): pass
''',
    'a raising call between a call and a bare name': '''\
@ok()
@make_boom()
@bare
def z(): pass
''',
    'a call over an attribute': '''\
@ok()
@ns.boom
def z(): pass
''',
    'a lambda over a bare name': '''\
@(lambda f: f)
@boom
def z(): pass
''',
    'a call over a bare name, async def': '''\
@ok()
@boom
async def z(): pass
''',
    'a call over a bare name, on a class': '''\
@ok()
@boom
class Z: pass
''',
    'a call over a bare name, in a function': '''\
def w():
    @ok()
    @boom
    def z(): pass
w()
''',
    'a call over a bare name, in a class body': '''\
class K:
    @ok()
    @boom
    def z(self): pass
''',
}

RESULTS = {}
try:
    for _key, _body in CASES.items():
        RESULTS[_key] = observe(lambda: blamed(_body))
finally:
    shutil.rmtree(ROOT, ignore_errors=True)


EXPECTED = {
    'a call over a bare name': (2, '@boom'),
    'a bare name over a bare name': (2, '@boom'),
    'a call over a call': (2, '@make_boom()'),
    'two calls over a bare name': (3, '@boom'),
    'a bare name between two calls': (2, '@boom'),
    'a raising call over a bare name': (1, '@make_boom()'),
    'a raising call between a call and a bare name': (2, '@make_boom()'),
    'a call over an attribute': (2, '@ns.boom'),
    'a lambda over a bare name': (2, '@boom'),
    'a call over a bare name, async def': (2, '@boom'),
    'a call over a bare name, on a class': (2, '@boom'),
    'a call over a bare name, in a function': (3, '@boom'),
    'a call over a bare name, in a class body': (3, '@boom'),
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
