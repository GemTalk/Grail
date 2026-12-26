"""A Python class's __del__ runs once the collector finds its instance dead.

CPython calls __del__ when the last reference goes.  Grail's collector counts
no references, so it never called __del__ at all, not even at gc.collect()
(#2755).  Now an instance of a class with a __del__ is watched when it is
made, and its __del__ runs at the next safe point after a collection finds
it unreachable: gc.collect(), or the next watch set.  Every check here drops
its objects and calls gc.collect(), which is where the two VMs agree.

Defining a class with a __new__ also made one throwaway instance of it on
Grail, from the walk that tells class-body values their names, so that
instance's __del__ ran at the next collection; class_with_new_makes_no_instance
checks that it no longer does.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import gc
import sys


LOG = []


def _collect():
    gc.collect()


def _drain():
    out = list(LOG)
    LOG.clear()
    return out


class Logs:
    def __init__(self, tag):
        self.tag = tag

    def __del__(self):
        LOG.append(self.tag)


def check_runs_at_collect():
    _drain()
    x = Logs('ran')
    del x
    _collect()
    return _drain()


def check_not_while_reachable():
    _drain()
    x = Logs('ran')
    _collect()
    before = _drain()
    del x
    _collect()
    return [before, _drain()]


KEEP = []


class Phoenix:
    calls = 0

    def __init__(self, v):
        self.v = v

    def __del__(self):
        Phoenix.calls += 1
        KEEP.append(self)


def check_runs_once_when_resurrected():
    Phoenix.calls = 0
    KEEP.clear()
    p = Phoenix(5)
    del p
    _collect()
    first = [len(KEEP), Phoenix.calls, KEEP[0].v if KEEP else None]
    KEEP.clear()
    _collect()
    return [first, Phoenix.calls]


class Raises:
    def __del__(self):
        raise ValueError('boom')


def check_exception_goes_to_unraisablehook():
    seen = []
    old = sys.unraisablehook
    sys.unraisablehook = seen.append
    try:
        r = Raises()
        del r
        _collect()
    finally:
        sys.unraisablehook = old
    return [(type(u.exc_value).__name__, str(u.exc_value),
             u.err_msg.startswith('Exception ignored while calling deallocator <function '),
             'Raises.__del__' in u.err_msg, u.object) for u in seen]


def check_one_failure_does_not_stop_the_others():
    _drain()
    old = sys.unraisablehook
    sys.unraisablehook = lambda u: None
    try:
        a = Raises()
        b = Logs('b')
        c = Raises()
        del a, b, c
        _collect()
    finally:
        sys.unraisablehook = old
    return _drain()


class WithNew:
    def __new__(cls, *args):
        return super().__new__(cls)

    def __init__(self, tag):
        self.tag = tag

    def __del__(self):
        LOG.append(self.tag)


def check_own_new_calling_super_new():
    _drain()
    w = WithNew('once')
    del w
    _collect()
    return _drain()


def check_class_with_new_makes_no_instance():
    _drain()
    _collect()
    _drain()

    class N:
        def __new__(cls):
            return object.__new__(cls)

        def __del__(self):
            LOG.append('N')

    class M(N):
        pass

    _collect()
    out = _drain()
    del N, M
    return out


class Base:
    def __del__(self):
        LOG.append(type(self).__name__)


class Sub(Base):
    pass


def check_inherited_del():
    _drain()
    s = Sub()
    del s
    _collect()
    return _drain()


def check_object_new_directly():
    _drain()
    o = object.__new__(Logs)
    o.tag = 'object.__new__'
    del o
    _collect()
    return _drain()


def check_class_built_by_type():
    _drain()
    T = type('T', (), {'__del__': lambda self: LOG.append('T')})
    t = T()
    del t
    _collect()
    return _drain()


class L(list):
    def __del__(self):
        LOG.append(('list', len(self)))


class D(dict):
    def __del__(self):
        LOG.append(('dict', len(self)))


class Tup(tuple):
    def __del__(self):
        LOG.append(('tuple', len(self)))


class S(str):
    def __del__(self):
        LOG.append(('str', len(self)))


class B(bytes):
    def __del__(self):
        LOG.append(('bytes', len(self)))


class Exc(Exception):
    def __del__(self):
        LOG.append(('exception', len(self.args)))


def check_built_in_subclasses():
    _drain()
    objs = [L([1, 2, 3]), D(a=1), Tup((1, 2)), S('abcd'), B(b'xy'), Exc('m')]
    del objs
    _collect()
    return sorted(_drain())


class Pair:
    def __init__(self, tag):
        self.tag = tag
        self.other = None

    def __del__(self):
        LOG.append(self.tag)


def check_a_cycle_is_collected():
    _drain()
    a = Pair('a')
    b = Pair('b')
    a.other = b
    b.other = a
    del a, b
    _collect()
    return sorted(_drain())


def check_del_sees_its_attributes():
    _drain()
    x = Logs({'k': [1, 2]})
    del x
    _collect()
    return _drain()


class ViaDictNew(dict):
    def __new__(cls, *args, **kw):
        return dict.__new__(cls)

    def __del__(self):
        LOG.append(('dict.__new__', len(self)))


def check_new_via_a_built_in_new():
    _drain()
    d = ViaDictNew(a=1)
    del d
    _collect()
    return _drain()


class Cached:
    _the = None

    def __new__(cls):
        if cls._the is None:
            cls._the = super().__new__(cls)
        return cls._the

    def __del__(self):
        LOG.append('cached')


def check_cached_instance_from_new():
    _drain()
    a = Cached()
    b = Cached()
    c = Cached()
    # Not ``a is b is c``: a chained comparison's middle operand outlives
    # the del below on Grail (#3310), which is not what this checks.
    same = (a is b) and (b is c)
    del a, b, c
    _collect()
    before = _drain()
    Cached._the = None
    _collect()
    return [same, before, _drain()]


def _results():
    checks = {
        'runs_at_collect': check_runs_at_collect,
        'not_while_reachable': check_not_while_reachable,
        'runs_once_when_resurrected': check_runs_once_when_resurrected,
        'exception_goes_to_unraisablehook': check_exception_goes_to_unraisablehook,
        'one_failure_does_not_stop_the_others': check_one_failure_does_not_stop_the_others,
        'own_new_calling_super_new': check_own_new_calling_super_new,
        'class_with_new_makes_no_instance': check_class_with_new_makes_no_instance,
        'inherited_del': check_inherited_del,
        'object_new_directly': check_object_new_directly,
        'class_built_by_type': check_class_built_by_type,
        'built_in_subclasses': check_built_in_subclasses,
        'a_cycle_is_collected': check_a_cycle_is_collected,
        'del_sees_its_attributes': check_del_sees_its_attributes,
        'new_via_a_built_in_new': check_new_via_a_built_in_new,
        'cached_instance_from_new': check_cached_instance_from_new,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'runs_at_collect': ['ran'],
    'not_while_reachable': [[], ['ran']],
    'runs_once_when_resurrected': [[1, 1, 5], 1],
    'exception_goes_to_unraisablehook': [('ValueError', 'boom', True, True, None)],
    'one_failure_does_not_stop_the_others': ['b'],
    'own_new_calling_super_new': ['once'],
    'class_with_new_makes_no_instance': [],
    'inherited_del': ['Sub'],
    'object_new_directly': ['object.__new__'],
    'class_built_by_type': ['T'],
    'built_in_subclasses': [('bytes', 2), ('dict', 1), ('exception', 1), ('list', 3), ('str', 4), ('tuple', 2)],
    'a_cycle_is_collected': ['a', 'b'],
    'del_sees_its_attributes': [{'k': [1, 2]}],
    'new_via_a_built_in_new': [('dict.__new__', 1)],
    'cached_instance_from_new': [True, [], ['cached']],
}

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
