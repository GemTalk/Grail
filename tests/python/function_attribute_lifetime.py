# Regression fixture: an attribute on a nested function or a lambda does not
# keep it alive (#3614).
#
# Grail keeps a function's attributes in a table beside it, and the table held
# the function strongly.  So one with an attribute, which is every wrapper
# functools.wraps makes, lived until the session ended, with all it reached.
#
# CPython frees each object below as the call returns, or at gc.collect() when
# it is in a cycle; the checks collect first, so they ask only whether it can be
# freed.
#
#     python3.14 tests/python/function_attribute_lifetime.py

import functools
import weakref
from test import support


class Obj:
    pass


def _closure():
    o = Obj()

    def w():
        return o
    return weakref.ref(o)


def _attribute():
    o = Obj()

    def w():
        return 1
    w.held = o
    return weakref.ref(o)


def _lambda():
    o = Obj()
    f = lambda: 1
    f.held = o
    return weakref.ref(o)


def _closure_with_attribute():
    o = Obj()

    def w():
        return o
    w.x = 1
    return weakref.ref(o)


def _cycle():
    o = Obj()

    def w():
        return 1
    w.held = o
    o.w = w
    return weakref.ref(o)


def _attribute_is_itself():
    o = Obj()

    def w():
        return o
    w.me = w
    return weakref.ref(o)


def _wraps():
    o = Obj()

    def base():
        "doc"

    @functools.wraps(base)
    def w():
        return o
    return weakref.ref(o)


def _wraps_builtin():
    o = Obj()

    @functools.wraps(len)
    def w():
        return o
    return weakref.ref(o)


def _slot():
    o = Obj()

    def w():
        return o
    w.__name__ = 'renamed'
    w.__doc__ = 'given'
    return weakref.ref(o)


def _dict_update():
    o = Obj()

    def w():
        return 1
    w.__dict__.update(held=o)
    return weakref.ref(o)


def _dict_replaced():
    o = Obj()

    def w():
        return 1
    w.__dict__ = {'held': o}
    return weakref.ref(o)


def _function_itself():
    def w():
        return 1
    w.x = 1
    return weakref.ref(w)


def _freed(make):
    ref = make()
    support.gc_collect()
    support.gc_collect()
    return ref() is None


def _kept(n):
    # Functions still referenced keep their attributes through a collection.
    made = []
    for i in range(n):
        @functools.wraps(len)
        def w(i=i):
            return i
        w.number = i
        w.__qualname__ = 'q%d' % i
        w.me = w
        made.append(w)
    support.gc_collect()
    support.gc_collect()
    return all(w.number == i and w.__qualname__ == 'q%d' % i and w.me is w
               and w.__wrapped__ is len and w() == i
               and sorted(w.__dict__) == ['__wrapped__', 'me', 'number']
               for i, w in enumerate(made))


def _only_the_live_ones():
    # One of two functions of the same def is dropped.
    def make(tag):
        def w():
            return tag
        w.tag = tag
        return w
    a, b = make('a'), make('b')
    ref = weakref.ref(b)
    del b
    support.gc_collect()
    return ref() is None, a.tag, a()


CHECKS = {
    'a closure': lambda: _freed(_closure),
    'an attribute': lambda: _freed(_attribute),
    'an attribute of a lambda': lambda: _freed(_lambda),
    'a closure with an attribute': lambda: _freed(_closure_with_attribute),
    'a cycle through an attribute': lambda: _freed(_cycle),
    'an attribute that is the function': lambda: _freed(_attribute_is_itself),
    'functools.wraps': lambda: _freed(_wraps),
    'functools.wraps of a builtin': lambda: _freed(_wraps_builtin),
    'a new __name__ and __doc__': lambda: _freed(_slot),
    '__dict__.update': lambda: _freed(_dict_update),
    'a new __dict__': lambda: _freed(_dict_replaced),
    'the function': lambda: _freed(_function_itself),
    'live functions keep their attributes': lambda: _kept(300),
    'one of two functions of a def': _only_the_live_ones,
}


def _value(check):
    try:
        return check()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


EXPECTED = {name: True for name in CHECKS}
EXPECTED['one of two functions of a def'] = (True, 'a', 'a')

RESULTS = {}
for _name, _check in CHECKS.items():
    _got, _want = _value(_check), EXPECTED[_name]
    RESULTS[_name] = (_got == _want) or ('got: ' + ascii(_got) + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)
