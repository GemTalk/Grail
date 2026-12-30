"""A @property getter with a parameter to fill in (#3593).

CPython reads a property by calling fget(obj), so a default, *args, **kw or a
keyword-only parameter takes its default.  Grail compiles such a def in a
packed form, found no plain getter, and answered a bound method.
"""
import abc
import enum
import functools
import inspect
import sys
import traceback


def attempt(f):
    try:
        return f()
    except Exception as e:
        return (type(e).__name__, str(e))


class Default:
    @property
    def v(self, scale=2):
        """The doc."""
        return ('got', scale)


class Star:
    @property
    def v(self, *args, **kw):
        return ('got', args, kw)


class KeywordOnly:
    @property
    def v(self, *, k=1):
        return ('got', k)


class Full:
    def __init__(self):
        self._v = 0

    @property
    def v(self, scale=2):
        return (self._v, scale)

    @v.setter
    def v(self, value, extra=5):
        self._v = (value, extra)

    @v.deleter
    def v(self):
        self._v = 'deleted'


class SetterOnlyPlain:
    _v = 0

    @property
    def v(self, scale=2):
        return (self._v, scale)

    @v.setter
    def v(self, value):
        self._v = value


class Inherits(Full):
    pass


class Overrides(Full):
    @property
    def v(self, more='m'):
        return ('override', super().v, more)


class OverridesAPlainOne(Full):
    @property
    def v(self):
        return ('plain', super().v)


class OverridesAMethod(Star):
    def v(self, x=3):
        return ('method', x)


class Private:
    @property
    def __v(self, scale=2):
        return ('private', scale)

    def read(self):
        return self.__v


class Callable:
    @property
    def v(self, scale=2):
        return lambda *a: ('called', scale, a)


class Raises:
    @property
    def v(self, scale=2):
        raise KeyError(scale)


class Needs:
    @property
    def v(self, needed, scale=2):
        return needed


class Lazy:
    @property
    def v(self, scale=2):
        yield scale
        yield self.__class__.__name__


class ReadsClass:
    @property
    def v(self, scale=2):
        return __class__.__name__


def make_local(n):
    class Local:
        @property
        def v(self, scale=n):
            return ('local', scale)
    return Local


class Conditional:
    if True:
        @property
        def v(self, scale=2):
            return ('conditional', scale)


class OverridesThroughAPlainOne(OverridesAPlainOne):
    @property
    def v(self, more='m'):
        return ('packed', super().v, more)


class Other:
    @property
    def v(self, other='o'):
        return ('other', other)


class Unrelated:
    def u(self):
        return 'u'


class FromASecondBase(Unrelated, Default):
    pass


class SuperToASecondBase(Unrelated, Default):
    @property
    def v(self, more='m'):
        return ('second', super().v, more)


class FirstOfTwo(Other, Default):
    @property
    def v(self, more='m'):
        return ('two', super().v, super(Other, self).v, more)


class AnInt(int):
    @property
    def v(self, scale=2):
        return self * scale


class Colour(enum.Enum):
    RED = 1

    @property
    def v(self, scale=2):
        return (self.name, scale)


class Abstract(abc.ABC):
    @property
    @abc.abstractmethod
    def v(self, scale=2):
        return ('abstract', scale)


class Concrete(Abstract):
    @property
    def v(self, scale=3):
        return ('concrete', super().v, scale)


def deco(f):
    @functools.wraps(f)
    def wrapper(*args, **kw):
        return ('deco', f(*args, **kw))
    return wrapper


class Decorated:
    @property
    @deco
    def v(self, scale=2):
        return scale


class DecoratedSetter:
    @property
    def v(self, scale=2):
        return (self._v, scale)

    @v.setter
    @deco
    def v(self, value, extra=5):
        self._v = (value, extra)


class OverridesADecoratedOne(Decorated):
    @property
    @deco
    def v(self, more='m'):
        return (super().v, more)


class Aliased:
    @property
    def v(self, scale=2):
        return ('aliased', scale)
    w = v


def store_and_read(cls):
    o = cls()
    o.v = 7
    return o.v


def delete_and_read(cls):
    o = cls()
    del o.v
    return o.v


def names_in_the_traceback():
    try:
        Raises().v
    except KeyError as e:
        return [f.name for f in traceback.extract_tb(e.__traceback__)]


def store(cls):
    cls().v = 1


CASES = {
    'a default': lambda: Default().v,
    '*args and **kw': lambda: Star().v,
    'keyword-only': lambda: KeywordOnly().v,
    'getattr': lambda: getattr(Default(), 'v'),
    'the class holds a property': lambda: type(Default.__dict__['v']).__name__,
    'read off the class': lambda: type(Default.v).__name__,
    'isdatadescriptor': lambda: inspect.isdatadescriptor(Default.v),
    '__doc__': lambda: Default.v.__doc__,
    'fget.__name__': lambda: Default.v.fget.__name__,
    'fget(obj)': lambda: Default.v.fget(Default()),
    'fget(obj, 9)': lambda: Default.v.fget(Default(), 9),
    'fget(obj, scale=9)': lambda: Default.v.fget(Default(), scale=9),
    'no fset': lambda: Default.v.fset,
    'a store without a setter': lambda: store(Default),
    'with a setter and a deleter': lambda: Full().v,
    'store': lambda: store_and_read(Full),
    'delete': lambda: delete_and_read(Full),
    'store through a plain setter': lambda: store_and_read(SetterOnlyPlain),
    'inherited': lambda: (Inherits().v, store_and_read(Inherits)),
    'overridden': lambda: Overrides().v,
    'overridden by a plain one': lambda: OverridesAPlainOne().v,
    'overridden by a method': lambda: (OverridesAMethod().v(), OverridesAMethod().v(4)),
    'a private name': lambda: Private().read(),
    'calling what it answers': lambda: Callable().v(1),
    'names in a traceback': names_in_the_traceback,
    'a required parameter': lambda: Needs().v,
    'a generator': lambda: list(Lazy().v),
    '__class__': lambda: ReadsClass().v,
    'a class in a function': lambda: (make_local(4)().v, make_local(5)().v),
    'under a class-body if': lambda: Conditional().v,
    'overridden twice, once plainly': lambda: OverridesThroughAPlainOne().v,
    'from a second base': lambda: FromASecondBase().v,
    'super() to a second base': lambda: SuperToASecondBase().v,
    'super() past the first base': lambda: FirstOfTwo().v,
    'on an int': lambda: AnInt(4).v,
    'on an enum': lambda: Colour.RED.v,
    'abstract': lambda: (sorted(Abstract.__abstractmethods__), Concrete().v),
    'abstract with a default is refused': lambda: attempt(Abstract)[0],
    'isabstractmethod': lambda: (Abstract.v.__isabstractmethod__,
                                 Abstract.v.fget.__isabstractmethod__,
                                 Default.v.__isabstractmethod__),
    'decorated': lambda: (Decorated().v, Decorated.v.fget(Decorated(), 9)),
    'a decorated setter': lambda: store_and_read(DecoratedSetter),
    'a decorated one overridden': lambda: OverridesADecoratedOne().v,
    'aliased': lambda: Aliased().w,
    'fget.__qualname__': lambda: Default.v.fget.__qualname__,
    'fget.__defaults__': lambda: Default.v.fget.__defaults__,
    'signature of fget': lambda: str(inspect.signature(Default.v.fget)),
    'the property is one object': lambda: Default.v is Default.__dict__['v'],
    'dir': lambda: [n for n in dir(Default) if 'v' in n and not n.startswith('__')],
    'vars': lambda: [n for n in vars(Full) if not n.startswith('__')],
}

ACTUAL = {name: attempt(f) for name, f in CASES.items()}

EXPECTED = {'a default': ('got', 2),
            '*args and **kw': ('got', (), {}),
            'keyword-only': ('got', 1),
            'getattr': ('got', 2),
            'the class holds a property': 'property',
            'read off the class': 'property',
            'isdatadescriptor': True,
            '__doc__': 'The doc.',
            'fget.__name__': 'v',
            'fget(obj)': ('got', 2),
            'fget(obj, 9)': ('got', 9),
            'fget(obj, scale=9)': ('got', 9),
            'no fset': None,
            'a store without a setter': ('AttributeError', "property 'v' of 'Default' object has no setter"),
            'with a setter and a deleter': (0, 2),
            'store': ((7, 5), 2),
            'delete': ('deleted', 2),
            'store through a plain setter': (7, 2),
            'inherited': ((0, 2), ((7, 5), 2)),
            'overridden': ('override', (0, 2), 'm'),
            'overridden by a plain one': ('plain', (0, 2)),
            'overridden by a method': (('method', 3), ('method', 4)),
            'a private name': ('private', 2),
            'calling what it answers': ('called', 2, (1,)),
            'names in a traceback': ['names_in_the_traceback', 'v'],
            'a required parameter': ('TypeError',
                                     "Needs.v() missing 1 required positional argument: 'needed'"),
            'a generator': [2, 'Lazy'],
            '__class__': 'ReadsClass',
            'a class in a function': (('local', 4), ('local', 5)),
            'under a class-body if': ('conditional', 2),
            'overridden twice, once plainly': ('packed', ('plain', (0, 2)), 'm'),
            'from a second base': ('got', 2),
            'super() to a second base': ('second', ('got', 2), 'm'),
            'super() past the first base': ('two', ('other', 'o'), ('got', 2), 'm'),
            'on an int': 8,
            'on an enum': ('RED', 2),
            'abstract': (['v'], ('concrete', ('abstract', 2), 3)),
            'abstract with a default is refused': 'TypeError',
            'isabstractmethod': (True, True, False),
            'decorated': (('deco', 2), ('deco', 9)),
            'a decorated setter': ((7, 5), 2),
            'a decorated one overridden': ('deco', (('deco', 2), 'm')),
            'aliased': ('aliased', 2),
            'fget.__qualname__': 'Default.v',
            'fget.__defaults__': (2,),
            'signature of fget': '(self, scale=2)',
            'the property is one object': True,
            'dir': ['v'],
            'vars': ['v']}

RESULTS = {}
for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + ascii(_got) + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            print('OK' if got is True else 'FAIL', name, '' if got is True else got)
