"""A thread importing a module whose import fails in another thread sees the
failure, never the half-built module.

Grail registers a module before its body runs, so a second thread importing
the same name meanwhile finds it in sys.modules and waits for the first
thread's body (importlib class >> ___awaitModuleInit___:).  It then answered
the module it had found before the wait, which a body that raised had taken
out of sys.modules again: the thread got a module that was nowhere in
sys.modules (#3211).  CPython's _find_and_load looks again once it holds the
module's lock, and imports afresh on a miss.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import os
import shutil
import sys
import tempfile
import threading
import time

_DIR = tempfile.mkdtemp()
sys.path.insert(0, _DIR)

_SOURCES = {
    'grail_tif_failing': (
        "import time\n"
        "PARTIAL = 'initialized'\n"
        "time.sleep(0.2)\n"
        "raise RuntimeError('intentional import failure')\n"),
    'grail_tif_slow': (
        "import time\n"
        "time.sleep(0.2)\n"
        "DONE = True\n"),
}
for _name, _src in _SOURCES.items():
    with open(os.path.join(_DIR, _name + '.py'), 'w') as _f:
        _f.write(_src)
importlib.invalidate_caches()


def _race(modname, threads=5):
    out = []
    lock = threading.Lock()

    def go(delay):
        time.sleep(delay)
        try:
            mod = __import__(modname)
        except RuntimeError as e:
            what = 'RuntimeError: %s' % e
        else:
            if modname not in sys.modules:
                what = 'module not in sys.modules'
            elif sys.modules[modname] is not mod:
                what = 'a different module from sys.modules'
            else:
                what = 'module'
        with lock:
            out.append(what)

    ts = [threading.Thread(target=go, args=(i * 0.02,)) for i in range(threads)]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    return out


def every_thread_sees_the_failure():
    out = _race('grail_tif_failing')
    return [sorted(set(out)), len(out)]


def the_failed_module_is_not_left_behind():
    _race('grail_tif_failing')
    return 'grail_tif_failing' in sys.modules


def a_later_import_runs_the_body_again():
    _race('grail_tif_failing')
    try:
        import grail_tif_failing
    except RuntimeError as e:
        return 'RuntimeError: %s' % e
    return 'imported'


def a_slow_import_gives_every_thread_the_one_module():
    out = _race('grail_tif_slow')
    mod = sys.modules.get('grail_tif_slow')
    return [sorted(set(out)), len(out), getattr(mod, 'DONE', None)]


def _results():
    out = {}
    checks = {
        'every_thread_sees_the_failure': every_thread_sees_the_failure,
        'the_failed_module_is_not_left_behind': the_failed_module_is_not_left_behind,
        'a_later_import_runs_the_body_again': a_later_import_runs_the_body_again,
        'a_slow_import_gives_every_thread_the_one_module':
            a_slow_import_gives_every_thread_the_one_module,
    }
    try:
        for name, check in checks.items():
            try:
                out[name] = check()
            except Exception as e:
                out[name] = 'raised %s: %s' % (type(e).__name__, e)
    finally:
        for name in _SOURCES:
            sys.modules.pop(name, None)
        sys.path.remove(_DIR)
        shutil.rmtree(_DIR, ignore_errors=True)
    return out


EXPECTED = {
    'every_thread_sees_the_failure': [['RuntimeError: intentional import failure'], 5],
    'the_failed_module_is_not_left_behind': False,
    'a_later_import_runs_the_body_again': 'RuntimeError: intentional import failure',
    'a_slow_import_gives_every_thread_the_one_module': [['module'], 5, True],
}

# One run: _results() removes the modules and the directory it made.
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
