"""A module may be named what no identifier can spell.

``__import__('@test_<pid>_tmp')`` imports a file named ``@test_<pid>_tmp.py``
in CPython: a module name is any string the finder can map to a file, and
test_source_encoding's test_file_parse relies on that.  Grail backs each
module with a GemStone class named after it, and GemStone refuses a class name
that is not an identifier, so the import failed with ArgumentError 2149.  Such
a name now gets an escaped class name, and Python sees only its own.

The last two modules check the escape cannot make two modules share a class:
``__grail_a_x2d_b`` is the escaped spelling of ``a-b``, and is itself a legal
name.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import importlib
import os
import shutil
import sys
import tempfile

NAMES = [
    '@test_tmp',
    'a-b',
    '1abc',
    'a b',
    '__grail_a_x2d_b',
]

BODY = '''NAME = %r
def f():
    return __name__
class C:
    pass
'''


def _check(name):
    out = {}
    m = __import__(name)
    out['name'] = m.__name__
    out['own body'] = m.NAME
    out['def sees __name__'] = m.f()
    out['class __module__'] = m.C.__module__
    out['class __qualname__'] = m.C.__qualname__
    out['in sys.modules'] = sys.modules.get(name) is m
    out['repr'] = repr(m).startswith('<module %r from ' % name)
    out['import_module'] = importlib.import_module(name) is m
    r = importlib.reload(m)
    out['reload keeps the module'] = r is m
    out['reload reruns body'] = (r.NAME, r.f())
    del sys.modules[name]
    again = __import__(name)
    out['reimport is new'] = again is not m
    out['reimport'] = (again.__name__, again.NAME, again.f())
    return out


def _results():
    results = {}
    d = tempfile.mkdtemp()
    saved = sys.dont_write_bytecode
    sys.dont_write_bytecode = True
    sys.path.insert(0, d)
    try:
        for name in NAMES:
            with open(os.path.join(d, name + '.py'), 'w') as f:
                f.write(BODY % name)
        importlib.invalidate_caches()
        for name in NAMES:
            for k, v in _check(name).items():
                results['%s: %s' % (name, k)] = v
        # Both are imported now: each must still be its own module.
        a, b = sys.modules['a-b'], sys.modules['__grail_a_x2d_b']
        results['two modules, one escape: distinct'] = a is not b
        results['two modules, one escape: bodies'] = (a.NAME, b.NAME)
        results['two modules, one escape: classes'] = (
            a.C is not b.C, a.C.__module__, b.C.__module__)
    finally:
        sys.path.remove(d)
        sys.dont_write_bytecode = saved
        for name in NAMES:
            sys.modules.pop(name, None)
        shutil.rmtree(d, ignore_errors=True)
    return results


EXPECTED = {
    '@test_tmp: name': '@test_tmp',
    '@test_tmp: own body': '@test_tmp',
    '@test_tmp: def sees __name__': '@test_tmp',
    '@test_tmp: class __module__': '@test_tmp',
    '@test_tmp: class __qualname__': 'C',
    '@test_tmp: in sys.modules': True,
    '@test_tmp: repr': True,
    '@test_tmp: import_module': True,
    '@test_tmp: reload keeps the module': True,
    '@test_tmp: reload reruns body': ('@test_tmp', '@test_tmp'),
    '@test_tmp: reimport is new': True,
    '@test_tmp: reimport': ('@test_tmp', '@test_tmp', '@test_tmp'),
    'a-b: name': 'a-b',
    'a-b: own body': 'a-b',
    'a-b: def sees __name__': 'a-b',
    'a-b: class __module__': 'a-b',
    'a-b: class __qualname__': 'C',
    'a-b: in sys.modules': True,
    'a-b: repr': True,
    'a-b: import_module': True,
    'a-b: reload keeps the module': True,
    'a-b: reload reruns body': ('a-b', 'a-b'),
    'a-b: reimport is new': True,
    'a-b: reimport': ('a-b', 'a-b', 'a-b'),
    '1abc: name': '1abc',
    '1abc: own body': '1abc',
    '1abc: def sees __name__': '1abc',
    '1abc: class __module__': '1abc',
    '1abc: class __qualname__': 'C',
    '1abc: in sys.modules': True,
    '1abc: repr': True,
    '1abc: import_module': True,
    '1abc: reload keeps the module': True,
    '1abc: reload reruns body': ('1abc', '1abc'),
    '1abc: reimport is new': True,
    '1abc: reimport': ('1abc', '1abc', '1abc'),
    'a b: name': 'a b',
    'a b: own body': 'a b',
    'a b: def sees __name__': 'a b',
    'a b: class __module__': 'a b',
    'a b: class __qualname__': 'C',
    'a b: in sys.modules': True,
    'a b: repr': True,
    'a b: import_module': True,
    'a b: reload keeps the module': True,
    'a b: reload reruns body': ('a b', 'a b'),
    'a b: reimport is new': True,
    'a b: reimport': ('a b', 'a b', 'a b'),
    '__grail_a_x2d_b: name': '__grail_a_x2d_b',
    '__grail_a_x2d_b: own body': '__grail_a_x2d_b',
    '__grail_a_x2d_b: def sees __name__': '__grail_a_x2d_b',
    '__grail_a_x2d_b: class __module__': '__grail_a_x2d_b',
    '__grail_a_x2d_b: class __qualname__': 'C',
    '__grail_a_x2d_b: in sys.modules': True,
    '__grail_a_x2d_b: repr': True,
    '__grail_a_x2d_b: import_module': True,
    '__grail_a_x2d_b: reload keeps the module': True,
    '__grail_a_x2d_b: reload reruns body': ('__grail_a_x2d_b', '__grail_a_x2d_b'),
    '__grail_a_x2d_b: reimport is new': True,
    '__grail_a_x2d_b: reimport': ('__grail_a_x2d_b', '__grail_a_x2d_b', '__grail_a_x2d_b'),
    'two modules, one escape: distinct': True,
    'two modules, one escape: bodies': ('a-b', '__grail_a_x2d_b'),
    'two modules, one escape: classes': (True, 'a-b', '__grail_a_x2d_b'),
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
