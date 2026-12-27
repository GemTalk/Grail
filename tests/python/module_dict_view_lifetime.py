"""Reading a module's ``__dict__`` does not keep the module alive.

Grail gives a module one ``__dict__`` view, the same object on every read, and
remembered it in a session-wide table keyed by the module.  That table held
every module whose ``__dict__`` had ever been read, and every object bound in
it, for the rest of the session.  An object exec() made in a
``types.ModuleType`` never had its ``__del__`` run, which is what test_module's
test_clear_dict_in_ref_cycle checks.  Modules that runpy and
importlib.util.module_from_spec() make got the same treatment.

The table now holds each module through an ephemeron.  The checks drop modules
whose ``__dict__`` was read and expect their objects' ``__del__`` to run.  They
also check that the view has not become too weak: it must still be one object,
on every read and as a function's __globals__, across a collection while the module
lives, and an imported module must keep its view.

test.support.gc_collect() is the collection: in Grail, gc.collect() alone does
not run the mark-sweep that fires ephemerons.

Every object here is of a class defined at module level.  An object whose
class exec() defined still outlives its namespace under Grail, for another
reason (#3370), and test_clear_dict_in_ref_cycle is that case.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib.abc
import importlib.util
import string
import sys
import types
import weakref

from test.support import gc_collect

EXPECTED = {
    "a function's __globals__ is m.__dict__ across a collection": True,
    'a module module_from_spec() made lets its objects go': [1],
    'a module-level class instantiated by exec() in m.__dict__': [1],
    'a value stored through m.__dict__ goes with the module': [1],
    'a view kept after its module is dropped still reads its names': 5,
    'a weakref to a module whose __dict__ was read clears': True,
    'an imported module keeps one view across a collection': (True, True),
    'm.__dict__ is m.__dict__ across a collection': True,
    'one hundred modules read and dropped all finalize': 100,
    'values in m.__dict__ survive a collection while the module lives': ([1, 2], [1, 2]),
}

class Finalized:
    def __init__(self, log):
        self.log = log

    def __del__(self):
        self.log.append(1)


def _stored_through_dict():
    destroyed = []
    m = types.ModuleType('grail_mdv_foo')
    m.__dict__['a'] = Finalized(destroyed)
    del m
    gc_collect()
    return destroyed


def _module_level_class():
    destroyed = []
    m = types.ModuleType('grail_mdv_foo')
    m.destroyed = destroyed
    m.Finalized = Finalized
    exec('a = Finalized(destroyed)', m.__dict__)
    del m
    gc_collect()
    return destroyed


def _weakref_clears():
    m = types.ModuleType('grail_mdv_foo')
    m.__dict__
    wr = weakref.ref(m)
    del m
    gc_collect()
    return wr() is None


def _one_view():
    m = types.ModuleType('grail_mdv_foo')
    first = m.__dict__
    gc_collect()
    return m.__dict__ is first


def _globals_is_dict():
    # __globals__, not a globals() call inside g: that one is #3369.
    m = types.ModuleType('grail_mdv_foo')
    exec('def g():\n    return 1', m.__dict__)
    gc_collect()
    return m.g.__globals__ is m.__dict__


def _values_survive():
    m = types.ModuleType('grail_mdv_foo')
    m.__dict__['x'] = [1, 2]
    gc_collect()
    return m.x, m.__dict__['x']


def _kept_view():
    m = types.ModuleType('grail_mdv_foo')
    view = m.__dict__
    m.y = 5
    del m
    gc_collect()
    return view['y']


def _hundred():
    destroyed = []
    for i in range(100):
        m = types.ModuleType('grail_mdv_%d' % i)
        m.__dict__['a'] = Finalized(destroyed)
    del m
    gc_collect()
    return len(destroyed)


def _imported_module():
    view = string.__dict__
    gc_collect()
    return string.__dict__ is view, sys.modules['string'].__dict__ is view


class _ExecLoader(importlib.abc.Loader):
    def create_module(self, spec):
        return None

    def exec_module(self, module):
        exec('a = Finalized(destroyed)', module.__dict__)


def _module_from_spec():
    destroyed = []
    spec = importlib.util.spec_from_loader('grail_mdv_spec', _ExecLoader())
    m = importlib.util.module_from_spec(spec)
    m.destroyed = destroyed
    m.Finalized = Finalized
    spec.loader.exec_module(m)
    del m, spec
    gc_collect()
    return destroyed


CHECKS = [
    ('a value stored through m.__dict__ goes with the module', _stored_through_dict),
    ('a module-level class instantiated by exec() in m.__dict__', _module_level_class),
    ('a weakref to a module whose __dict__ was read clears', _weakref_clears),
    ('m.__dict__ is m.__dict__ across a collection', _one_view),
    ("a function's __globals__ is m.__dict__ across a collection", _globals_is_dict),
    ('values in m.__dict__ survive a collection while the module lives', _values_survive),
    ('a view kept after its module is dropped still reads its names', _kept_view),
    ('one hundred modules read and dropped all finalize', _hundred),
    ("a module module_from_spec() made lets its objects go", _module_from_spec),
    ('an imported module keeps one view across a collection', _imported_module),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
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
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
