"""``exec('del x', globals())`` takes a module global out, as CPython does.

A module's globals() is a mapping of Grail's own, not a dict, and the code
that carries an exec's deletions back into the caller's mapping sent it a
Smalltalk-only selector it does not have.  The MessageNotUnderstood was no
Python exception, so no ``except`` caught it, and the program stopped (#2378).
Behind it, a ``global x; del x`` in the exec'd source raised KeyError: the
module's dict reads the exec's scope while the exec runs, and the scope's
slot was emptied before the dict was asked to delete.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import os
import shutil
import sys
import tempfile
import types


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def name_error(f):
    try:
        f()
    except NameError as e:
        return 'NameError: %s' % e
    return 'no NameError'


RESULTS = {}

_a = 1
exec('del _a', globals())
RESULTS['at module scope'] = observe(lambda: '_a' in globals())


def read_a():
    return _a


RESULTS['the name is unbound after'] = observe(lambda: name_error(read_a))

_b = 1


def del_b():
    exec('del _b', globals())
    return '_b' in globals()


RESULTS['from a function'] = observe(del_b)

RESULTS['a missing name'] = observe(
    lambda: name_error(lambda: exec('del _never_bound', globals())))

RESULTS['bound and deleted in one exec'] = observe(
    lambda: (exec('_c = 5\ndel _c', globals()), '_c' in globals())[1])

_d = 1
exec('global _d\ndel _d', globals())
RESULTS['a global statement in the source'] = observe(lambda: '_d' in globals())

_e = 1
exec('def _del_e():\n    global _e\n    del _e\n_del_e()', globals())
RESULTS['a global statement in a def the exec calls'] = observe(
    lambda: '_e' in globals())

_f = 1
exec('def _del_f():\n    global _f\n    del _f\n', globals())
_del_f()
RESULTS['a def the exec made, called after it'] = observe(lambda: '_f' in globals())

RESULTS['globals() as both mappings'] = observe(
    lambda: (exec('_g = 1', globals()), exec('del _g', globals(), globals()),
             '_g' in globals())[2])


def module_def(): return 1


exec('del module_def', globals())
RESULTS['a module-level def'] = observe(lambda: 'module_def' in globals())


class ModuleClass:
    pass


exec('del ModuleClass', globals())
RESULTS['a module-level class'] = observe(lambda: 'ModuleClass' in globals())

_h = 1
exec('del _h', globals())
RESULTS['deleted twice'] = observe(
    lambda: name_error(lambda: exec('del _h', globals())))

_i = 1
exec('del _i', globals())
exec('_i = 2', globals())
RESULTS['bound again after'] = observe(lambda: _i)


def another_module():
    m = types.ModuleType('exec_del_other')
    m.v = 3
    exec('del v', m.__dict__)
    return hasattr(m, 'v'), 'v' in vars(m)


RESULTS["another module's __dict__"] = observe(another_module)


def vars_of_a_module():
    m = types.ModuleType('exec_del_vars')
    m.v = 3
    exec('del v', vars(m))
    return 'v' in vars(m)


RESULTS['vars() of a module'] = observe(vars_of_a_module)


def an_imported_module():
    root = tempfile.mkdtemp()
    tag = ''.join(c if c.isalnum() else '_' for c in os.path.basename(root))
    name = '_exec_del_mod_%s' % tag
    try:
        with open(os.path.join(root, name + '.py'), 'w') as f:
            f.write('v = 3\ndef h():\n    return v\n')
        sys.path.insert(0, root)
        # A file written after the interpreter started: without this, the
        # finder's cached listing of the directory can miss it.
        importlib.invalidate_caches()
        try:
            m = __import__(name)
            exec('del v', m.__dict__)
            return hasattr(m, 'v'), name_error(m.h)
        finally:
            sys.path.remove(root)
            sys.modules.pop(name, None)
    finally:
        shutil.rmtree(root, ignore_errors=True)


RESULTS["an imported module's global, read by its own function"] = observe(
    an_imported_module)


EXPECTED = {
    'at module scope': False,
    'the name is unbound after': "NameError: name '_a' is not defined",
    'from a function': False,
    'a missing name': "NameError: name '_never_bound' is not defined",
    'bound and deleted in one exec': False,
    'a global statement in the source': False,
    'a global statement in a def the exec calls': False,
    'a def the exec made, called after it': False,
    'globals() as both mappings': False,
    'a module-level def': False,
    'a module-level class': False,
    'deleted twice': "NameError: name '_h' is not defined",
    'bound again after': 2,
    "another module's __dict__": (False, False),
    'vars() of a module': False,
    "an imported module's global, read by its own function": (False, "NameError: name 'v' is not defined"),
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
