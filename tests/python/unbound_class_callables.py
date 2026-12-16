"""A callable on a class that is not a function is called without the instance.

``Cls.m = v`` replaces a method.  When v is a function, ``self.m(x)`` passes
self first; when it is anything without ``__get__`` -- a Mock, an object with
``__call__``, a builtin such as ``max``, a method already bound to something
else -- CPython calls it with x alone.  Grail's dispatcher, which stands over
the compiled method once something is stored on it, passed self to all of them,
so

    with mock.patch.object(Service, 'fetch') as fetch:
        Service().load('k')              # calls self.fetch('k')
        fetch.assert_called_once_with('k')

failed: the mock had recorded ``call(<Service object>, 'k')``.  ``super().m``
made the same mistake.

Every expectation was measured against CPython 3.14.
"""

import functools
from unittest import mock

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def family():
    class Base:
        def m(self, x=None):
            return ('Base.m', x)

        def none(self):
            return 'Base.none'

        def opt(self, a, *, b=2):
            return ('Base.opt', a, b)

        def call(self, x):
            return self.m(x)

        def call_none(self):
            return self.none()

        def call_kw(self):
            return self.opt(1, b=5)

        def call_star(self, *a, **k):
            return self.m(*a, **k)

        def call_read(self, x):
            f = self.m
            return f(x)

        def __len__(self):
            return 3

        def __getitem__(self, i):
            return ('item', i)

        def __enter__(self):
            return 'entered'

        def __exit__(self, *a):
            return None

    class Sub(Base):
        def call_super(self, x):
            return super().m(x)

        def read_super(self, x):
            f = super().m
            return f(x)

        def super_len(self):
            return super().__len__()

    return Base, Sub


class CallMe:
    def __call__(self, *a, **k):
        return ('callme', a, k)


class Other:
    def method(self, *a, **k):
        return (type(self).__name__, a, k)


def module_def(*a, **k):
    return (len(a), type(a[0]).__name__, k)


def echo():
    return mock.MagicMock(side_effect=lambda *a, **k: ('mock', a, k))


# What does not bind: called with the caller's arguments alone, in every
# spelling of the call and wherever on the class chain it is stored.
for kind, make, tag in (('mock', echo, 'mock'),
                        ('plain_mock', lambda: mock.Mock(side_effect=lambda *a, **k: ('mock', a, k)), 'mock'),
                        ('callable_object', CallMe, 'callme'),
                        ('bound_method', lambda: Other().method, 'Other')):
    for where in (0, 1):
        pair = family()
        obj = pair[1]()
        value = make()
        pair[where].m = pair[where].none = pair[where].opt = value
        at = kind + '_on_' + ('base' if where == 0 else 'class')
        check(at + '_self_call', lambda: obj.call(7), (tag, (7,), {}))
        check(at + '_outside_call', lambda: obj.m(7), (tag, (7,), {}))
        check(at + '_no_arguments', lambda: obj.call_none(), (tag, (), {}))
        check(at + '_keyword', lambda: obj.call_kw(), (tag, (1,), {'b': 5}))
        check(at + '_star', lambda: obj.call_star(1, 2, z=3), (tag, (1, 2), {'z': 3}))
        check(at + '_read_then_call', lambda: obj.call_read(7), (tag, (7,), {}))
        want = (tag, (7,), {}) if where == 0 else ('Base.m', 7)
        check(at + '_super_call', lambda: obj.call_super(7), want)
        check(at + '_super_read', lambda: obj.read_super(7), want)

Base, Sub = family()
Base.m = max
check('builtin_self_call', lambda: Sub().call([1, 9, 4]), 9)
check('builtin_super_call', lambda: Sub().call_super([1, 9, 4]), 9)
items = []
Base.m = items.append
check('bound_builtin_self_call', lambda: (Sub().call('a'), items), (None, ['a']))

# What does bind still gets the instance.
for kind, value in (('lambda', lambda *a, **k: (len(a), type(a[0]).__name__, k)),
                    ('module_def', module_def),
                    ('lru_cache', functools.lru_cache(lambda *a, **k: (len(a), type(a[0]).__name__, k)))):
    Base, Sub = family()
    Base.m = value
    obj = Sub()
    check(kind + '_still_binds', lambda: obj.call(7), (2, 'Sub', {}))
    check(kind + '_still_binds_super', lambda: obj.call_super(7), (2, 'Sub', {}))
    check(kind + '_still_binds_super_read', lambda: obj.read_super(7), (2, 'Sub', {}))
Base, Sub = family()
Base.m = functools.partial(lambda *a: (a[0], type(a[1]).__name__, a[2:]), 'first')
check('partial_still_binds', lambda: Sub().call(7), ('first', 'Sub', (7,)))
Base.m = staticmethod(lambda *a: a)
check('staticmethod_does_not_bind', lambda: Sub().call(7), (7,))
Base.m = classmethod(lambda *a: (a[0].__name__, a[1:]))
check('classmethod_binds_the_class', lambda: Sub().call(7), ('Sub', (7,)))

# Implicit dunder calls, and super() to one.
Base, Sub = family()
Base.__len__ = length = mock.MagicMock(return_value=11)
Base.__getitem__ = item = mock.MagicMock(return_value='i')
Base.__enter__ = enter = mock.MagicMock(return_value='E')
Base.__exit__ = leave = mock.MagicMock(return_value=None)
obj = Sub()
check('dunder_len', lambda: (len(obj), length.call_args_list), (11, [mock.call()]))
check('dunder_len_super', lambda: (obj.super_len(), length.call_args_list),
      (11, [mock.call(), mock.call()]))
check('dunder_getitem', lambda: (obj[4], item.call_args_list), ('i', [mock.call(4)]))


def use_with():
    with obj as got:
        pass
    return got, enter.call_args_list, leave.call_args_list


check('dunder_with', use_with, ('E', [mock.call()], [mock.call(None, None, None)]))


class Bare:
    pass


class Meter:
    def size(self):
        return 21

    def pick(self, i):
        return (type(self).__name__, i)


# The class defines none of these itself.
Bare.__len__ = length = mock.MagicMock(return_value=12)
Bare.__getitem__ = item = mock.MagicMock(return_value='j')
check('dunder_bare_mock', lambda: (len(Bare()), length.call_args_list, Bare()[3], item.call_args_list),
      (12, [mock.call()], 'j', [mock.call(3)]))
Bare.__len__ = Meter().size
Bare.__getitem__ = Meter().pick
check('dunder_bare_bound_method', lambda: (len(Bare()), Bare()[3]), (21, ('Meter', 3)))
Bare.__len__ = lambda self: 13
Bare.__getitem__ = lambda self, i: (type(self).__name__, i)
check('dunder_bare_function', lambda: (len(Bare()), Bare()[3]), (13, ('Bare', 3)))
Base, Sub = family()
Base.__len__ = Meter().size
Base.__getitem__ = Meter().pick
check('dunder_bound_method', lambda: (len(Sub()), Sub()[3]), (21, ('Meter', 3)))


# The way this is met in practice.
class Service:
    def __init__(self, n=0):
        self.n = n

    def fetch(self, key, retries=3):
        return ('real', key)

    def load(self, key):
        return self.fetch(key)


class Cached(Service):
    def __init__(self, n=0):
        super().__init__(n)

    def fetch(self, key, retries=3):
        return super().fetch(key)


def patched(cls, use, **kw):
    with mock.patch.object(Service, 'fetch', **kw) as fetch:
        result = use(cls())
    return result, fetch.call_args_list


def asserted():
    with mock.patch.object(Service, 'fetch', return_value='r') as fetch:
        Service().load('k')
        fetch.assert_called_once_with('k')
    return 'asserted'


check('patch_object', lambda: patched(Service, lambda s: s.load('k'), return_value='r'),
      ('r', [mock.call('k')]))
check('patch_object_super', lambda: patched(Cached, lambda s: s.load('k'), return_value='r'),
      ('r', [mock.call('k')]))
check('patch_object_assert', asserted, 'asserted')
check('patch_object_wraps', lambda: patched(Service, lambda s: s.load('k'), wraps=Service().fetch),
      (('real', 'k'), [mock.call('k')]))


def patched_init(cls):
    with mock.patch.object(Service, '__init__', return_value=None) as init:
        obj = cls(5)
    return type(obj).__name__, init.call_args_list


check('patch_init', lambda: patched_init(Service), ('Service', [mock.call(5)]))
check('patch_init_super', lambda: patched_init(Cached), ('Cached', [mock.call(5)]))


def init_of_a_type_call():
    made = type('Made', (), {'__init__': lambda self, n: None})
    with mock.patch.object(made, '__init__', return_value=None) as init:
        obj = made(5)
    return type(obj).__name__, init.call_args_list


class Built:
    """Its own class: CPython's takes no arguments once the patch is undone."""

    def __init__(self, n):
        pass


def patched_new():
    with mock.patch.object(Built, '__new__', return_value='made') as new:
        return Built(5), [(c.args[0].__name__, c.args[1:]) for c in new.call_args_list]


check('patch_init_type_call', init_of_a_type_call, ('Made', [mock.call(5)]))
check('patch_new_gets_the_class', patched_new, ('made', [('Built', (5,))]))
check('patch_undone', lambda: (Service(2).load('k'), Cached(3).n), (('real', 'k'), 3))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
