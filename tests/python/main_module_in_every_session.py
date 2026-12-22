"""Every session has a ``__main__`` module, as CPython's interpreter does.

CPython makes ``__main__`` at startup, before any code runs, and the stdlib
relies on it: ``runpy.run_path`` on a directory or a zip archive looks up
``sys.modules['__main__']`` before it runs the ``__main__.py`` inside, and
puts it back afterwards.  Grail made one only when a script ran, so a
session not started from a script -- topaz, RPC, SUnit, the CPython suite
harness -- had none, and run_path raised ``KeyError: '__main__'`` (#2958).

The checks hold in both roles a fixture runs in: as the script, under
CPython, and imported under its own name, in a session that runs no script.
Paths are shown relative to the directory the files were written to, as
ROOT.  Each case runs in its own function, and an exception is recorded as
its type and message.  Every expectation was measured against CPython
3.14.8 with ``--emit``.
"""

import importlib
import os
import runpy
import sys
import tempfile
import zipfile

RESULTS = {}

ROOT = os.path.realpath(tempfile.mkdtemp())


def write(rel, text=''):
    path = os.path.join(ROOT, *rel.split('/'))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)
    return path


write('mmes_dir/__main__.py', 'x = 1\nname = __name__\n')
os.makedirs(os.path.join(ROOT, 'mmes_empty'))
ZIP = os.path.join(ROOT, 'mmes_app.zip')
with zipfile.ZipFile(ZIP, 'w') as z:
    z.writestr('__main__.py', 'y = 2\nname = __name__\n')


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(ROOT, 'ROOT'))


def run(path, key):
    before = sys.modules['__main__']
    ns = runpy.run_path(path)
    return ns[key], ns['name'], sys.modules['__main__'] is before


def run_without_main():
    before = sys.modules['__main__']
    try:
        runpy.run_path(os.path.join(ROOT, 'mmes_empty'))
    except ImportError as e:
        return type(e).__name__, str(e).replace(ROOT, 'ROOT'), sys.modules['__main__'] is before
    return 'no error'


CASES = {
    '__main__ is in sys.modules': lambda: '__main__' in sys.modules,
    'its __name__': lambda: sys.modules['__main__'].__name__,
    'import __main__ answers it': lambda: importlib.import_module('__main__') is sys.modules['__main__'],
    'run_path on a directory': lambda: run(os.path.join(ROOT, 'mmes_dir'), 'x'),
    'run_path on a zip': lambda: run(ZIP, 'y'),
    'run_path on a directory with no __main__.py': run_without_main,
}

ACTUAL = {name: outcome(fn) for name, fn in CASES.items()}

EXPECTED = {'__main__ is in sys.modules': True,
            'its __name__': '__main__',
            'import __main__ answers it': True,
            'run_path on a directory': (1, '<run_path>', True),
            'run_path on a zip': (2, '<run_path>', True),
            'run_path on a directory with no __main__.py': (
                'ImportError', "can't find '__main__' module in 'ROOT/mmes_empty'", True)}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)
