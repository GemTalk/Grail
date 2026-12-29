"""importlib.util.LazyLoader loads a deployed stdlib module whole (#3464).

LazyLoader makes the module a _LazyModule, a Python subclass of the module
type, and its first attribute read runs the real loader's exec_module and
then sets the class back to the module type.  A Grail module whose class is
a Python subclass keeps a stdlib module's later stores in the session, read
through that class only, so setting the class back to the module type hid
every global the load had bound: textwrap kept 7 names of its 17.

The module type's own round trip is checked too, since it is what
LazyLoader does: a module subclass while the module is filled, then the
module type again.  Every EXPECTED value was produced by running this file
under CPython 3.14 (``--emit``).
"""

import sys
import types
from importlib import util


class Sub(types.ModuleType):
    pass


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def fresh(name, make):
    """make(name) with name out of sys.modules, which gets its own back."""
    saved = sys.modules.pop(name, None)
    try:
        return make(name)
    finally:
        if saved is None:
            sys.modules.pop(name, None)
        else:
            sys.modules[name] = saved


def eager(name):
    spec = util.find_spec(name)
    m = util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def lazy(name):
    spec = util.find_spec(name)
    loader = util.LazyLoader(spec.loader)
    spec.loader = loader
    m = util.module_from_spec(spec)
    sys.modules[name] = m
    loader.exec_module(m)
    return m


def round_trip(name):
    """What LazyLoader does to the class, without it."""
    spec = util.find_spec(name)
    m = util.module_from_spec(spec)
    m.__class__ = Sub
    spec.loader.exec_module(m)
    m.__class__ = types.ModuleType
    return m


def lazy_textwrap_loads_on_first_read():
    def make(name):
        m = lazy(name)
        return (m.dedent('  a\n  b\n'), type(m) is types.ModuleType)
    return fresh('textwrap', make)


def lazy_textwrap_has_the_eager_names():
    whole = fresh('textwrap', lambda name: sorted(eager(name).__dict__))

    def make(name):
        m = lazy(name)
        m.dedent
        return sorted(m.__dict__) == whole
    return fresh('textwrap', make)


def lazy_colorsys_loads_on_first_read():
    whole = fresh('colorsys', lambda name: sorted(eager(name).__dict__))

    def make(name):
        m = lazy(name)
        return (m.rgb_to_hsv(1.0, 0.0, 0.0), sorted(m.__dict__) == whole)
    return fresh('colorsys', make)


def a_store_before_the_load_is_kept():
    def make(name):
        m = lazy(name)
        m.mine = 'set before the load'
        return (m.mine, callable(m.dedent))
    return fresh('textwrap', make)


def a_store_after_the_load_is_read():
    def make(name):
        m = lazy(name)
        m.dedent
        m.dedent = 'rebound'
        m.new_name = 1
        return (m.dedent, m.new_name, m.__dict__['dedent'])
    return fresh('textwrap', make)


def a_round_trip_through_a_subclass_keeps_the_globals():
    whole = fresh('textwrap', lambda name: sorted(eager(name).__dict__))

    def make(name):
        m = round_trip(name)
        return (type(m) is types.ModuleType, callable(m.dedent),
                sorted(m.__dict__) == whole)
    return fresh('textwrap', make)


def a_delete_under_the_subclass_stays_deleted():
    def make(name):
        spec = util.find_spec(name)
        m = util.module_from_spec(spec)
        m.__class__ = Sub
        spec.loader.exec_module(m)
        del m.shorten
        m.__class__ = types.ModuleType
        return (hasattr(m, 'shorten'), 'shorten' in m.__dict__, callable(m.wrap))
    return fresh('textwrap', make)


def from_one_subclass_to_another():
    class Other(types.ModuleType):
        pass

    def make(name):
        spec = util.find_spec(name)
        m = util.module_from_spec(spec)
        m.__class__ = Sub
        spec.loader.exec_module(m)
        m.__class__ = Other
        return (type(m).__name__, callable(m.dedent), 'fill' in m.__dict__)
    return fresh('textwrap', make)


def the_imported_module_is_untouched():
    import textwrap

    def make(name):
        m = lazy(name)
        m.dedent
        return m is not textwrap
    return (fresh('textwrap', make), sys.modules['textwrap'] is textwrap,
            textwrap.dedent('  x\n'))


# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {
    'lazy_textwrap_loads_on_first_read': outcome(lazy_textwrap_loads_on_first_read),
    'lazy_textwrap_has_the_eager_names': outcome(lazy_textwrap_has_the_eager_names),
    'lazy_colorsys_loads_on_first_read': outcome(lazy_colorsys_loads_on_first_read),
    'a_store_before_the_load_is_kept': outcome(a_store_before_the_load_is_kept),
    'a_store_after_the_load_is_read': outcome(a_store_after_the_load_is_read),
    'a_round_trip_through_a_subclass_keeps_the_globals': outcome(a_round_trip_through_a_subclass_keeps_the_globals),
    'a_delete_under_the_subclass_stays_deleted': outcome(a_delete_under_the_subclass_stays_deleted),
    'from_one_subclass_to_another': outcome(from_one_subclass_to_another),
    'the_imported_module_is_untouched': outcome(the_imported_module_is_untouched),
}


EXPECTED = {
    'lazy_textwrap_loads_on_first_read': ('a\nb\n', True),
    'lazy_textwrap_has_the_eager_names': True,
    'lazy_colorsys_loads_on_first_read': ((0.0, 1.0, 1.0), True),
    'a_store_before_the_load_is_kept': ('set before the load', True),
    'a_store_after_the_load_is_read': ('rebound', 1, 'rebound'),
    'a_round_trip_through_a_subclass_keeps_the_globals': (True, True, True),
    'a_delete_under_the_subclass_stays_deleted': (False, False, True),
    'from_one_subclass_to_another': ('Other', True, True),
    'the_imported_module_is_untouched': (True, True, 'x\n'),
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
