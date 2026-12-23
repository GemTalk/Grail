"""A class body that binds ``_`` gives its class an attribute ``_``.

Grail renames every ``_`` (it is no Smalltalk identifier) to ``___unused___``,
or for a second ``def _`` or ``class _`` to a numbered ``___unusedN___``, and
the class kept that spelling: ``class C: _ = 1`` left no ``C._``, and neither
did ``def _``, ``import m as _``, ``for _ in``, ``_: int = 1`` or any other
binding of it (#2613).

The names of a ``def _`` or ``class _`` (``__name__``, ``__qualname__``) are
#2854's other half and are not checked here, and neither is an Enum member
named ``_`` (#2986).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import functools
import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


RESULTS = {}

_: int = 3
def module_annotations():
    ann = sys.modules[__name__].__annotations__
    return list(ann), ann.get('_') is int


RESULTS['a module annotation of _'] = observe(module_annotations)


class Assign:
    _ = 1
RESULTS['assignment'] = observe(lambda: (Assign._, '_' in vars(Assign), vars(Assign).get('_')))
RESULTS['dir'] = observe(lambda: '_' in dir(Assign))


class Def:
    def _(self):
        return 'method'
RESULTS['def'] = observe(lambda: (Def()._(), type(vars(Def)['_']).__name__))


class TwoDefs:
    def _(self):
        return 1

    def _(self):
        return 2
RESULTS['the second of two defs'] = observe(lambda: TwoDefs()._())


class Static:
    @staticmethod
    def _():
        return 'static'
RESULTS['staticmethod'] = observe(lambda: (Static._(), Static()._(), type(vars(Static)['_']).__name__))


class ClassM:
    @classmethod
    def _(cls):
        return cls.__name__
RESULTS['classmethod'] = observe(lambda: (ClassM._(), type(vars(ClassM)['_']).__name__))


class Prop:
    @property
    def _(self):
        return 'property'
RESULTS['property'] = observe(lambda: (Prop()._, type(vars(Prop)['_']).__name__))


class Nested:
    class _:
        x = 'inner'
RESULTS['nested class'] = observe(lambda: (isinstance(Nested._, type), Nested._.x))


class BodyRead:
    _ = 1
    x = _ + 1
RESULTS['the body reads the value'] = observe(lambda: BodyRead.x)


class BodyReadDef:
    def _(self):
        return 'def'
    alias = _
RESULTS['the body reads the def'] = observe(lambda: (BodyReadDef.alias(None), BodyReadDef().alias()))


class Loop:
    for _ in range(3):
        pass
RESULTS['for target'] = observe(lambda: Loop._)


class Imported:
    import functools as _
RESULTS['import as'] = observe(lambda: Imported._.__name__)


class Annotated:
    _: int = 3
RESULTS['annotated'] = observe(lambda: (Annotated._, Annotated.__annotations__ == {'_': int}))


class Dispatch:
    @functools.singledispatchmethod
    def f(self, a):
        return 'default'

    @f.register(int)
    def _(self, a):
        return 'int'
RESULTS['singledispatchmethod'] = observe(
    lambda: (Dispatch().f(1), Dispatch().f('x'), type(vars(Dispatch).get('_')).__name__))


class DelValue:
    _ = 1
    del _
RESULTS['del of a value'] = observe(lambda: hasattr(DelValue, '_'))


class DelDef:
    def _(self):
        pass
    del _
RESULTS['del of a def'] = observe(lambda: hasattr(DelDef, '_'))


class InstanceRead:
    _ = 5

    def m(self):
        return self._
RESULTS['an instance reads it'] = observe(lambda: InstanceRead().m())


class Aug:
    _ = 1
    _ += 1
RESULTS['augmented assignment'] = observe(lambda: Aug._)


class Unpack:
    (_, a) = (7, 8)
RESULTS['unpack'] = observe(lambda: (Unpack._, Unpack.a))


class InIf:
    if True:
        _ = 'if'
RESULTS['in an if'] = observe(lambda: InIf._)


class Base:
    def _(self):
        return 'base'


class Derived(Base):
    pass
RESULTS['inherited'] = observe(lambda: Derived()._())


class Except:
    try:
        raise KeyError
    except KeyError as _:
        caught = True
RESULTS['except as (deleted at the end)'] = observe(lambda: (Except.caught, hasattr(Except, '_')))


class Walrus:
    y = (_ := 5) + 1
RESULTS['walrus'] = observe(lambda: (Walrus._, Walrus.y))


class Recorder(dict):
    def __setitem__(self, k, v):
        prepared.append(k)
        super().__setitem__(k, v)


prepared = []


class Meta(type):
    @classmethod
    def __prepare__(mcls, name, bases):
        return Recorder()


class Prepared(metaclass=Meta):
    _ = 1

    def _(self):
        pass
RESULTS['the __prepare__ namespace sees _'] = observe(lambda: [k for k in prepared if not k.startswith('__')])


class Named:
    def __set_name__(self, owner, name):
        set_names.append(name)


set_names = []


class SetName:
    _ = Named()
RESULTS['__set_name__ is told _'] = observe(lambda: set_names[:])


class Comprehension:
    _ = 'attr'
    vals = [_ for _ in range(3)]
RESULTS['a comprehension variable leaves it'] = observe(lambda: (Comprehension._, Comprehension.vals))


class ValueAfterDef:
    def _(self):
        return 'def'
    _ = 'value'
RESULTS['a value after a def'] = observe(lambda: ValueAfterDef._)


class DefAfterValue:
    _ = 'value'

    def _(self):
        return 'def'
RESULTS['a def after a value'] = observe(lambda: DefAfterValue()._())


class MethodBody:
    _ = 4

    def m(self):
        return _
RESULTS['a method body reads the module _'] = observe(lambda: MethodBody().m())


class Order:
    a = 1
    _ = 2
    b = 3
RESULTS['namespace order'] = observe(lambda: [k for k in vars(Order) if not k.startswith('__')])


class Later:
    _ = 1


def set_later():
    Later._ = 9
    return Later._


RESULTS['setattr afterwards'] = observe(set_later)


EXPECTED = {
    'a module annotation of _': (['_'], True),
    'assignment': (1, True, 1),
    'dir': True,
    'def': ('method', 'function'),
    'the second of two defs': 2,
    'staticmethod': ('static', 'static', 'staticmethod'),
    'classmethod': ('ClassM', 'classmethod'),
    'property': ('property', 'property'),
    'nested class': (True, 'inner'),
    'the body reads the value': 2,
    'the body reads the def': ('def', 'def'),
    'for target': 2,
    'import as': 'functools',
    'annotated': (3, True),
    'singledispatchmethod': ('int', 'default', 'function'),
    'del of a value': False,
    'del of a def': False,
    'an instance reads it': 5,
    'augmented assignment': 2,
    'unpack': (7, 8),
    'in an if': 'if',
    'inherited': 'base',
    'except as (deleted at the end)': (True, False),
    'walrus': (5, 6),
    'the __prepare__ namespace sees _': ['_', '_'],
    '__set_name__ is told _': ['_'],
    'a comprehension variable leaves it': ('attr', [0, 1, 2]),
    'a value after a def': 'value',
    'a def after a value': 'def',
    'a method body reads the module _': 3,
    'namespace order': ['a', '_', 'b'],
    'setattr afterwards': 9,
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
