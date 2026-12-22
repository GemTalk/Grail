"""globals() inside exec() or eval() into a module's __dict__ is that very dict.

CPython runs ``exec(src, m.__dict__)`` in the dict itself, so ``globals()``
there IS ``m.__dict__``, and it is live: it shows what the source has bound so
far, and a write through it is a binding the source can read.  runpy runs every
module and script this way, and test_runpy's example code computes
``globals() is sys.modules[__name__].__dict__``.

Grail runs the source in a doit scope seeded from the module and reflected back
into it when the run is over.  globals() answered a live view of that scope: the
right contents, but another object, so the identity was False (#2767).  The
module's own ``__dict__`` now views the scope while the source runs, and
globals() answers it.

A PLAIN DICT is not covered here.  ``globals() is g`` inside ``exec(src, g)``
is still False in Grail; that half of #2767 is open.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import runpy
import sys
import types

EXPECTED = {
    'exec_globals_is_the_module_dict': (True, 'dict'),
    'eval_globals_is_the_module_dict': True,
    'top_level_locals_and_vars_are_it': (True, True),
    'the_dict_is_live_while_the_source_runs': (3, 4, 2, ['d', 'r1', 'r2', 'r3', 'x', 'y', 'z']),
    'the_module_has_the_bindings_after': (2, 3, 4),
    'the_module_dict_shows_the_run_so_far': 5,
    'after_the_run_the_dict_is_the_modules_again': (9, 5, True),
    'a_function_called_during_the_run': (True, True),
    'an_exception_still_delivers_the_bindings': (1, 1, 2),
    'a_write_in_the_callers_except_clause': (True, True, 1),
    'a_nested_exec_into_the_same_dict': ((True, True), True),
    'eval_binds_through_the_dict': ((7, 7), 7),
    'runpy_module_in_sys_modules': True,
}


def _module(name):
    m = types.ModuleType(name)
    sys.modules[name] = m
    return m


def _results():
    out = {}

    m = _module('_exec_mg_a')
    exec("import sys\n"
         "r = globals() is sys.modules['_exec_mg_a'].__dict__\n"
         "t = type(globals()).__name__", m.__dict__)
    out['exec_globals_is_the_module_dict'] = (m.r, m.t)

    out['eval_globals_is_the_module_dict'] = eval('globals()', m.__dict__) is m.__dict__

    exec("r = (locals() is globals(), vars() is globals())", m.__dict__)
    out['top_level_locals_and_vars_are_it'] = m.r

    m = _module('_exec_mg_b')
    exec("d = globals()\n"
         "y = 3\n"
         "r1 = d['y']\n"
         "d['z'] = 4\n"
         "r2 = z\n"
         "x = 1\n"
         "d['x'] = 2\n"
         "r3 = x\n"
         "r4 = sorted(k for k in d if not k.startswith('__'))", m.__dict__)
    out['the_dict_is_live_while_the_source_runs'] = (m.r1, m.r2, m.r3, m.r4)
    out['the_module_has_the_bindings_after'] = (m.x, m.y, m.z)

    m = _module('_exec_mg_c')
    exec("import sys\n"
         "q = 5\n"
         "try:\n"
         "    r = sys.modules['_exec_mg_c'].__dict__['q']\n"
         "except KeyError as e:\n"
         "    r = 'KeyError %s' % e", m.__dict__)
    out['the_module_dict_shows_the_run_so_far'] = m.r

    m.w = 9
    out['after_the_run_the_dict_is_the_modules_again'] = (
        m.__dict__.get('w'), m.__dict__['q'], m.__dict__ is m.__dict__)

    m = _module('_exec_mg_d')
    exec("def f():\n"
         "    return globals()\n"
         "r = f() is globals()", m.__dict__)
    out['a_function_called_during_the_run'] = (m.r, m.f.__globals__ is m.__dict__)

    m = _module('_exec_mg_e')
    try:
        exec("a1 = 1\n"
             "raise ValueError('v')", m.__dict__)
    except ValueError:
        pass
    m.b1 = 2
    out['an_exception_still_delivers_the_bindings'] = (
        m.a1, m.__dict__['a1'], m.__dict__.get('b1'))

    m = _module('_exec_mg_f')
    try:
        exec("a2 = 1\n"
             "raise KeyError('k')", m.__dict__)
    except KeyError:
        m.__dict__['seen'] = True
    out['a_write_in_the_callers_except_clause'] = (
        m.seen, m.__dict__['seen'], m.a2)

    m = _module('_exec_mg_g')
    exec("G = globals()\n"
         "exec('inner = globals() is G', globals())\n"
         "r = (inner, globals() is G)", m.__dict__)
    out['a_nested_exec_into_the_same_dict'] = (m.r, m.inner)

    m = _module('_exec_mg_h')
    out['eval_binds_through_the_dict'] = (
        eval("(w := 7, globals()['w'])", m.__dict__), m.w)

    ns = runpy._run_module_code(
        "import sys\n"
        "r = __name__ in sys.modules and globals() is sys.modules[__name__].__dict__\n",
        mod_name='_exec_mg_run')
    out['runpy_module_in_sys_modules'] = ns['r']

    for name in [k for k in sys.modules if k.startswith('_exec_mg_')]:
        del sys.modules[name]
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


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
