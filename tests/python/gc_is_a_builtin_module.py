"""gc is a built-in module, as CPython's is.

Grail's gc was a Python module, gc.py.  So importlib found it on the search
path, and modulefinder scanned its source: it found the weakref that
gc.collect imported, and with it _weakref, where CPython's modulefinder stops
at gc as a built-in.  test_modulefinder's three tests whose package imports
gc failed on exactly those two extra modules.  gc is now a Smalltalk module,
in sys.builtin_module_names, loaded by BuiltinImporter.

The checks are about what a program can see of that move: how gc is found,
what modulefinder makes of an import of it, that gc.py's whole public
surface is still there, and that calls take the arguments CPython's take.
Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.  What Grail answers differently on
purpose -- the thresholds, the counts, collect()'s number -- is checked by
type only.
"""

import gc
import importlib.machinery
import modulefinder
import sys


EXPECTED = {
    'gc is found as a built-in module': [True, 'built-in', True, False, True],
    'modulefinder stops at gc': [['gc'], None, [], []],
    'the functions gc.py had are there': [True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True],
    'the data attributes': ['list', 'list', 1, 2, 4, 32, 38],
    'enable, disable and the debug flags round-trip': [False, True, 1],
    'calls take the arguments CPython takes': ['int', 'int', 'int', 'list', 'list', 'list', None, 'TypeError', 'TypeError', 'TypeError'],
    'a module importing gc gets the built-in one': [True],
}


FUNCTIONS = ['collect', 'disable', 'enable', 'freeze', 'get_count',
             'get_debug', 'get_objects', 'get_referents', 'get_referrers',
             'get_stats', 'get_threshold', 'is_tracked', 'isenabled',
             'set_debug', 'set_threshold', 'unfreeze']


def check_found_as_builtin():
    spec = gc.__spec__
    return ['gc' in sys.builtin_module_names,
            spec.origin,
            spec.loader is importlib.machinery.BuiltinImporter,
            hasattr(gc, '__file__'),
            importlib.machinery.BuiltinImporter.find_spec('gc') is not None]


def check_modulefinder_stops_at_gc():
    # import_hook asks modulefinder for gc alone.  A built-in module is found
    # and never scanned (load_module has no code object to scan), where a gc.py
    # on the search path was compiled and its imports followed: the weakref
    # that collect() imported, and with it _weakref.
    finder = modulefinder.ModuleFinder()
    m = finder.import_hook('gc')
    missing, maybe = finder.any_missing_maybe()
    return [sorted(finder.modules), m.__file__, missing, maybe]


def check_functions():
    return [callable(getattr(gc, name, None)) for name in FUNCTIONS]


def check_data_attributes():
    return [type(gc.garbage).__name__, type(gc.callbacks).__name__,
            gc.DEBUG_STATS, gc.DEBUG_COLLECTABLE, gc.DEBUG_UNCOLLECTABLE,
            gc.DEBUG_SAVEALL, gc.DEBUG_LEAK]


def check_round_trip():
    was, flags = gc.isenabled(), gc.get_debug()
    try:
        gc.disable()
        off = gc.isenabled()
        gc.enable()
        on = gc.isenabled()
        gc.set_debug(gc.DEBUG_STATS)
        debug = gc.get_debug()
    finally:
        gc.set_debug(flags)
        if was:
            gc.enable()
        else:
            gc.disable()
    return [off, on, debug]


def _raises(call):
    try:
        call()
    except Exception as e:
        return type(e).__name__
    return 'no exception'


def check_arguments():
    return [type(gc.collect()).__name__,
            type(gc.collect(0)).__name__,
            type(gc.collect(generation=1)).__name__,
            type(gc.get_referrers(object(), object())).__name__,
            type(gc.get_referents(1, 2, 3)).__name__,
            type(gc.get_objects(generation=None)).__name__,
            gc.set_threshold(*gc.get_threshold()),
            _raises(lambda: gc.get_referrers(x=1)),
            _raises(lambda: gc.collect(nope=1)),
            _raises(lambda: gc.set_threshold())]


def check_importer_gets_the_builtin():
    # timeit imports gc at module level.  A database that deployed it while
    # gc was a Python module must rebind it to the built-in one.
    import timeit
    return [timeit.gc is gc]


CHECKS = {
    'gc is found as a built-in module': check_found_as_builtin,
    'modulefinder stops at gc': check_modulefinder_stops_at_gc,
    'the functions gc.py had are there': check_functions,
    'the data attributes': check_data_attributes,
    'enable, disable and the debug flags round-trip': check_round_trip,
    'calls take the arguments CPython takes': check_arguments,
    'a module importing gc gets the built-in one': check_importer_gets_the_builtin,
}


def _results():
    out = {}
    for name, check in CHECKS.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


_EMIT = __name__ == '__main__' and sys.argv[1:] == ['--emit']
RESULTS = None if _EMIT else _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if _EMIT:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
