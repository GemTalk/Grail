"""A class that inherits its metaclass gets its namespace from __prepare__ (#2745).

Only a class naming ``metaclass=`` did, or one whose metaclass also wrote
__new__ or __init__, so a namespace that records or refuses names saw nothing of
a subclass's body.
"""

RESULTS = []


def check(name, got, expected):
    RESULTS.append((name, got, expected))


def outcome(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


calls = []
written = []


def last():
    return calls[-1] if calls else (None,) * 4


class Recorder(dict):
    def __setitem__(self, key, value):
        if key == 'bad':
            raise TypeError('bad is refused')
        if not key.startswith('__'):
            written.append(key)
        super().__setitem__(key, value)


class Meta(type):
    @classmethod
    def __prepare__(mcls, name, bases, **kwds):
        calls.append((mcls.__name__, name, [b.__name__ for b in bases], kwds))
        return Recorder()


class Named(metaclass=Meta):
    pass


calls.clear()


class Sub(Named):
    """A docstring."""
    b = 1
    a = 2
    b = 3

    def method(self):
        return self.a, self.b


check('called with the header', calls[:], [('Meta', 'Sub', ['Named'], {})])
check('sees each binding', written[:], ['b', 'a', 'b', 'method'])
check('the class works', (Sub.a, Sub.b, Sub().method(), Sub.__doc__),
      (2, 3, (2, 3), 'A docstring.'))
check('its type', type(Sub) is Meta, True)
check('its namespace', [k for k in Sub.__dict__ if not k.startswith('__')],
      ['b', 'a', 'method'])


class SubSub(Sub):
    c = 1


check('two levels down', (last()[1:3], SubSub.c, SubSub.a), (('SubSub', ['Sub']), 1, 2))


def refused():
    class Bad(Named):
        good = 1
        bad = 2
    return Bad


check('a refused name', outcome(refused), 'TypeError: bad is refused')


# Class keywords go to __prepare__ as well as to __init_subclass__.
class Keyed(Named):
    def __init_subclass__(cls, **kwds):
        cls.kwds = kwds


class WithKeyword(Keyed, tag='x'):
    pass


check('class keywords', (last()[3], WithKeyword.kwds), ({'tag': 'x'}, {'tag': 'x'}))


# The metaclass of a later base.
class Plain:
    pass


class Second(Plain, Named):
    pass


check('from a second base', last(), ('Meta', 'Second', ['Plain', 'Named'], {}))


# __prepare__ itself inherited, by the metaclass.
class MetaBelow(Meta):
    pass


class NamedBelow(metaclass=MetaBelow):
    pass


class SubBelow(NamedBelow):
    pass


check('an inherited __prepare__', last(), ('MetaBelow', 'SubBelow', ['NamedBelow'], {}))


# In a function, twice.
def build(value):
    class Local(Named):
        v = value
    return Local


written.clear()
check('in a function', (build(1).v, build(2).v, written), (1, 2, ['v', 'v']))


# A __prepare__ that raises, and one that answers no mapping.
class Fails(type):
    broken = False

    @classmethod
    def __prepare__(mcls, name, bases):
        if mcls.broken:
            raise ValueError('no namespace for ' + name)
        return {}


class FailBase(metaclass=Fails):
    pass


def fail():
    class Failed(FailBase):
        pass
    return Failed


check('fine at first', outcome(lambda: fail().__name__), 'Failed')
Fails.broken = True
check('one that raises', outcome(fail), 'ValueError: no namespace for Failed')


class NoMapping(type):
    answer = {}

    @classmethod
    def __prepare__(mcls, name, bases):
        return mcls.answer


class NoMappingBase(metaclass=NoMapping):
    pass


def no_mapping():
    class C(NoMappingBase):
        pass
    return C


NoMapping.answer = 5
check('no mapping', outcome(no_mapping),
      'TypeError: NoMapping.__prepare__() must return a mapping, not int')


# A metaclass without one is not asked, and its classes are what they were.
class NoPrepare(type):
    def hello(cls):
        return 'hello ' + cls.__name__


class NoPrepareBase(metaclass=NoPrepare):
    pass


class NoPrepareSub(NoPrepareBase):
    x = 1


check('without a __prepare__', (NoPrepareSub.hello(), NoPrepareSub.x), ('hello NoPrepareSub', 1))


def mismatches():
    return [r for r in RESULTS if r[1] != r[2]]


if __name__ == '__main__':
    for name, got, expected in RESULTS:
        ok = got == expected
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, expected))
