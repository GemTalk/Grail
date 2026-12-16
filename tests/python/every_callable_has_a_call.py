"""Whatever can be called has a __call__, so an autospec of it can be called.

In CPython ``callable(v)`` and ``hasattr(v, '__call__')`` agree.  In Grail they
did not for a function read off a class, ``super().m``, an ``lru_cache``
wrapper, a ``singledispatch`` function, a ``functools.partial`` and a built-in
type's classmethod: calling one worked, reading its __call__ was an
AttributeError.  mock asks for __call__ to decide whether an autospec may be
called, and asks it of a classmethod's and a bound method's __func__, so

    with mock.patch.object(Service, 'fetch', autospec=True):
        Service().fetch('k')

raised "'NonCallableMagicMock' object is not callable" for every method.

Every expectation was measured against CPython 3.14.
"""

import collections.abc
import functools
from unittest import mock

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


class Service:
    def fetch(self, key, default=None):
        return ('real', key, default)

    def ping(self):
        return 'pong'

    def only_kw(self, *, k=3):
        return k

    def load(self, key):
        return self.fetch(key)

    @classmethod
    def make(cls, x):
        return (cls.__name__, x)

    @staticmethod
    def parse(text):
        return ('parsed', text)

    @functools.lru_cache
    def slow(self, x):
        return ('slow', x)

    @functools.singledispatchmethod
    def show(self, x):
        return ('show', x)


class Cached(Service):
    def fetch(self, key, default=None):
        return ('Cached', super().fetch(key, default))

    def parents(self):
        return super().fetch


@functools.lru_cache
def cached(a, b=2):
    return ('cached', a, b)


@functools.singledispatch
def shown(x, y=1):
    return ('shown', x, y)


def record(*args, **kwargs):
    return args, kwargs


partial = functools.partial(record, 'p')
service = Service()


# ---- callable(v) and hasattr(v, '__call__') agree ------------------------

def has_call(v):
    return (callable(v), hasattr(v, '__call__'), '__call__' in dir(v),
            isinstance(v, collections.abc.Callable))


for name, value in [
        ('method', Service.fetch), ('inherited', Cached.ping), ('no_arguments', Service.ping),
        ('func_of_a_bound_method', service.fetch.__func__),
        ('func_of_a_classmethod', Service.make.__func__),
        ('builtin_method', str.upper), ('slot_wrapper', int.__add__), ('init', Service.__init__),
        ('super_method', Cached().parents()), ('lru_cache', cached), ('lru_method', Service.slow),
        ('singledispatch', shown), ('singledispatchmethod', service.show), ('partial', partial),
        ('builtin_classmethod', vars(dict)['fromkeys'])]:
    check('has_call_' + name, lambda: has_call(value), (True, True, True, True))

# ... and what CPython cannot call still has none.
for name, value in [
        ('classmethod', vars(Service)['make']), ('property', property(Service.ping)),
        ('partialmethod', functools.partialmethod(record, 1)), ('instance', service)]:
    check('no_call_' + name, lambda: hasattr(value, '__call__'), False)


# ---- v.__call__(...) is v(...) -------------------------------------------

check('call_method', lambda: Service.fetch.__call__(service, 1), ('real', 1, None))
check('call_keyword', lambda: Service.fetch.__call__(service, 1, default=5), ('real', 1, 5))
check('call_one_argument', lambda: Service.ping.__call__(service), 'pong')
check('call_list_argument', lambda: str.join.__call__('-', ['a', 'b']), 'a-b')
check('call_keyword_only', lambda: Service.only_kw.__call__(service, k=2), 2)
check('call_of_call', lambda: Service.fetch.__call__.__call__(service, 1), ('real', 1, None))
check('call_missing', lambda: Service.fetch.__call__(service),
      "TypeError: Service.fetch() missing 1 required positional argument: 'key'")
check('call_no_receiver', lambda: str.upper.__call__(),
      'TypeError: unbound method str.upper() needs an argument')
check('call_as_a_function', lambda: list(map(str.upper.__call__, 'ab')), ['A', 'B'])
check('call_super', lambda: Cached().parents().__call__(1), ('real', 1, None))
check('call_lru', lambda: (cached.__call__(1), cached.__call__(1, b=3)),
      (('cached', 1, 2), ('cached', 1, 3)))
check('call_lru_is_cached', lambda: (cached.cache_clear(), cached.__call__(7), cached(7),
                                     cached.cache_info()[:2])[-1], (1, 1))
check('call_singledispatch', lambda: shown.__call__('s', y=2), ('shown', 's', 2))
check('call_singledispatchmethod', lambda: service.show.__call__(4), ('show', 4))
check('call_partial', lambda: partial.__call__(1, k=2), (('p', 1), {'k': 2}))
check('call_partial_unbound', lambda: functools.partial.__call__(partial, 1), (('p', 1), {}))
check('call_builtin_classmethod', lambda: vars(dict)['fromkeys'].__call__(dict, 'a'), {'a': None})


class Louder(functools.partial):
    def __call__(self, x):
        return ('louder', super().__call__(x))


check('call_super_of_partial', lambda: Louder(record, 'q').__call__(1), ('louder', (('q', 1), {})))


# ---- autospec=True -------------------------------------------------------

def autospec_method():
    with mock.patch.object(Service, 'fetch', autospec=True) as fetch:
        fetch.return_value = 'fake'
        got = (service.fetch('a'), service.load('b'), Service.fetch(service, 'c'))
        fetch.assert_any_call(service, 'a')
        fetch.assert_called_with(service, key='c')
        return got, fetch.call_args_list == [mock.call(service, k) for k in 'abc']


check('autospec_method', autospec_method, (('fake', 'fake', 'fake'), True))


def refused(*args, **kwargs):
    """What an autospecced method says to a call the real one would refuse."""
    with mock.patch.object(Service, 'fetch', autospec=True) as fetch:
        try:
            service.fetch(*args, **kwargs)
        except TypeError as e:
            return str(e), fetch.call_count


check('autospec_missing', refused, ("missing a required argument: 'key'", 0))
check('autospec_too_many', lambda: refused(1, 2, 3), ('too many positional arguments', 0))
check('autospec_unknown_keyword', lambda: refused(1, zz=2),
      ("got an unexpected keyword argument 'zz'", 0))


def autospec_details():
    with mock.patch.object(Service, 'fetch', autospec=True) as fetch:
        return type(fetch).__name__, fetch.__name__


check('autospec_details', autospec_details, ('function', 'fetch'))


def autospec_side_effect():
    with mock.patch.object(Service, 'fetch', autospec=True,
                           side_effect=lambda self, key: (self is service, key)):
        return service.load('k')


check('autospec_side_effect', autospec_side_effect, (True, 'k'))


def autospec_on(target, name, *calls):
    """The answers of calls while target.name is an autospec, then the calls it
    recorded, without a leading Service."""
    with mock.patch.object(target, name, autospec=True) as m:
        m.return_value = 'fake'
        got = []
        for call in calls:
            try:
                got.append(call())
            except TypeError as e:
                got.append(str(e))
        seen = [c.args[1:] if c.args and isinstance(c.args[0], Service) else c.args
                for c in m.call_args_list]
    return got, seen


TOO_MANY = 'too many positional arguments'
check('autospec_no_arguments',
      lambda: autospec_on(Service, 'ping', lambda: service.ping(), lambda: service.ping(1)),
      (['fake', TOO_MANY], [()]))
check('autospec_classmethod',
      lambda: autospec_on(Service, 'make', lambda: Service.make(1), lambda: service.make(2),
                          lambda: Service.make(1, 2)),
      (['fake', 'fake', TOO_MANY], [(1,), (2,)]))
check('autospec_staticmethod',
      lambda: autospec_on(Service, 'parse', lambda: Service.parse('x'), lambda: service.parse('y'),
                          lambda: Service.parse()),
      (['fake', 'fake', "missing a required argument: 'text'"], [('x',), ('y',)]))
check('autospec_instance',
      lambda: autospec_on(service, 'fetch', lambda: service.fetch(1), lambda: service.load(2),
                          lambda: service.fetch(), lambda: Service().fetch(3)),
      (['fake', 'fake', "missing a required argument: 'key'", ('real', 3, None)], [(1,), (2,)]))
check('autospec_through_super',
      lambda: autospec_on(Service, 'fetch', lambda: Cached().fetch(1)),
      ([('Cached', 'fake')], [(1, None)]))
check('autospec_on_a_subclass',
      lambda: autospec_on(Cached, 'ping', lambda: Cached().ping(), lambda: service.ping()),
      (['fake', 'pong'], [()]))
check('autospec_lru_method',
      lambda: autospec_on(Service, 'slow', lambda: service.slow(1)), (['fake'], [(1,)]))
check('autospec_dunder_call',
      lambda: autospec_on(Louder, '__call__', lambda: Louder(record).__call__(1))[0], ['fake'])


def autospec_module_functions():
    with mock.patch(__name__ + '.cached', autospec=True, return_value='c') as c, \
            mock.patch(__name__ + '.shown', autospec=True, return_value='s'), \
            mock.patch(__name__ + '.partial', autospec=True, return_value='p') as p:
        return (cached(1), shown(2), partial(3), c.call_args_list, p.call_args_list)


check('autospec_module_functions', autospec_module_functions,
      ('c', 's', 'p', [mock.call(1)], [mock.call(3)]))


def autospec_class():
    fake = mock.create_autospec(Service)()
    fake.fetch.return_value = 'fetched'
    fake.slow.return_value = 'fast'
    got = fake.fetch(1), fake.slow(2)
    try:
        fake.fetch()
    except TypeError as e:
        return got, str(e)


check('autospec_class', autospec_class,
      (('fetched', 'fast'), "missing a required argument: 'key'"))
check('autospec_undone',
      lambda: (service.load(1), Service.make(2), service.parse(3), service.slow(4), cached(5)),
      (('real', 1, None), ('Service', 2), ('parsed', 3), ('slow', 4), ('cached', 5, 2)))


# ---- a partial stored on one instance over a method ----------------------
#
# Grail asks for __call__ to tell whether a stored value can replace a method,
# so self.fetch(x) went on running the method.

def partial_on_an_instance():
    one = Service()
    one.fetch = partial
    got = one.load(1), one.fetch(2), Service().load(3)
    del one.fetch
    return got + (one.load(4),)


check('partial_on_an_instance', partial_on_an_instance,
      ((('p', 1), {}), (('p', 2), {}), ('real', 3, None), ('real', 4, None)))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
