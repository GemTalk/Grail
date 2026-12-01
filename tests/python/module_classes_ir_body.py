"""Helper for module_classes_ir.py: a module body of MODULE-LEVEL class
statements, the shapes plan step P4.4 moves from text helpers to the P3
class-build emitter's IR helper.  Each probe records into R what CPython
reports; the importing fixture compares R against CPython 3.14.

Every check here holds on main on BOTH arms before P4.4 (IR and
GRAIL_IR_CODEGEN=0), so it pins behaviour P4.4 must keep.  The shapes P4.4 is
expected to CHANGE are deliberately left out, because both arms disagree with
CPython today:

  * the class body's own frame (#2348): inside a module-level class body
    sys._getframe(0) is the ``<module>'' frame, at the ``class'' line or at a
    line a compound statement of the body last stored, so no check reads a
    frame or a line from inside a class body, or a class body's traceback;
  * the order a class decorator EXPRESSION is evaluated in (#2257): only the
    order decorators are APPLIED is checked, and the frame they are applied
    from (``<module>'' at the decorator's line, which both arms get right
    today and an IR class helper must not change);
  * zero-argument super() and __class__ when the module name no longer holds
    the defining class (decorated, rebound, a second class of the same name):
    they read the class by name today.  Only the shapes where the name still
    holds the class are checked;
  * class identity across a re-import (Grail reuses a module-level class's
    identity, CPython mints a new one) and #2322's metaclass on re-import.
"""
import sys
import traceback
import enum
import dataclasses
import typing

R = {}
LOG = []


# --- before the statement: the name is not bound yet ---
try:
    Later
except NameError as e:
    R['unbound_before'] = 'NameError'
else:
    R['unbound_before'] = 'bound'


class Later:
    pass


# --- a plain class: the namespace CPython gives it ---
class Plain:
    """Plain's docstring."""
    X = 1
    Y = X + 1

    def m(self):
        return 'm'

    @staticmethod
    def s():
        return 's'

    @classmethod
    def c(cls):
        return cls.__name__


R['plain'] = (Plain.__name__, Plain.__qualname__, Plain.__module__ == __name__,
              Plain.__doc__, Plain.X, Plain.Y, Plain().m(), Plain.s(), Plain.c(),
              Plain.m.__qualname__, type(Plain) is type)


# --- the class body runs top to bottom, in its own namespace ---
class Body:
    LOG.append(('body', 'start'))
    a = 1
    if a:
        b = 'if'
    else:
        b = 'else'
    for i in range(3):
        LOG.append(('body', i))
    try:
        raise KeyError('k')
    except KeyError:
        c = 'caught'
    squares = [n * n for n in range(3)]
    del i


R['body'] = (Body.a, Body.b, Body.c, Body.squares, hasattr(Body, 'i'),
             [e for e in LOG if e[0] == 'body'])


# --- a class-body walrus binds in the class namespace ---
class Walrus:
    x = (y := 5) + 1


R['walrus'] = (Walrus.x, Walrus.y, 'y' in dir(sys.modules[__name__]))


# --- the body reads module globals, and its locals() ---
GLOBAL_V = 'g'


class ReadsGlobals:
    v = GLOBAL_V
    names = sorted(k for k in locals() if not k.startswith('__'))


R['reads_globals'] = (ReadsGlobals.v, ReadsGlobals.names)


# --- nesting: qualnames, and a nested class reading its own body ---
class Outer:
    class Inner:
        class Deepest:
            pass

        def im(self):
            return 'im'

    def om(self):
        return self.Inner().im()


R['nested'] = (Outer.Inner.__qualname__, Outer.Inner.Deepest.__qualname__,
               Outer.Inner.im.__qualname__, Outer().om())


# --- a class statement rebinds its name; ``class B(B)'' reads the old one ---
class Twice:
    which = 'first'


FIRST_TWICE = Twice


class Twice:
    which = 'second'


class Base:
    def who(self):
        return 'Base'


class Derived(Base):
    def who(self):
        # Base.who, not super(): super() here reads the class by NAME today,
        # which the second Derived rebinds (a P4.4 shape, left out).
        return 'Derived>' + Base.who(self)


class Derived(Derived):
    tag = 'again'


R['rebinding'] = (FIRST_TWICE.which, Twice.which, Derived.__bases__[0].__name__,
                  Derived.tag, Derived().who())


# --- classes in compound statements: if, try, for, with ---
if len(sys.argv) >= 0:
    class InIf:
        where = 'if'
else:
    class InIf:
        where = 'else'

try:
    class InTry:
        where = 'try'
    raise ValueError('after the class')
except ValueError:
    class InExcept:
        where = 'except'
finally:
    class InFinally:
        where = 'finally'

MADE = []
for k in range(2):
    class InLoop:
        index = k
    MADE.append(InLoop)


class Ctx:
    def __enter__(self):
        return self

    def __exit__(self, *a):
        return False


with Ctx():
    class InWith:
        where = 'with'

R['compound'] = (InIf.where, InTry.where, InExcept.where, InFinally.where,
                 [c.index for c in MADE], MADE[0] is not MADE[1], InLoop.index,
                 InWith.where)


# --- class decorators: applied bottom-up, at their own line, with the class ---
def tagging(tag):
    def deco(cls):
        caller = sys._getframe(1)
        LOG.append(('apply', tag, cls.__name__, caller.f_lineno, caller.f_code.co_name))
        cls.tags = getattr(cls, 'tags', ()) + (tag,)
        return cls
    return deco


def replacing(cls):
    return ('replaced', cls.__name__)


@tagging('outer')  # @deco_outer
@tagging('inner')  # @deco_inner
class Decorated:
    pass


@replacing
class Replaced:
    pass


R['decorators'] = (Decorated.tags, [e[:3] for e in LOG if e[0] == 'apply'], Replaced)
R['decorator_lines'] = [e[3] for e in LOG if e[0] == 'apply']
# The decorator is applied from the module's frame, not from a frame of the
# class body (on the IR arm a METHOD-LOCAL class's decorator still runs one
# frame deeper, in its class-body helper: P3.8's issue draft).
R['decorator_callers'] = [e[4] for e in LOG if e[0] == 'apply']


def boom(cls):
    raise ValueError('boom')  # @boom_raise


try:
    @boom  # @deco_boom
    class Boomed:
        pass
except ValueError as e:
    R['decorator_raises'] = [(f.name, f.lineno) for f in traceback.extract_tb(e.__traceback__)]


# --- metaclass: __prepare__, __new__, __init__, and keywords ---
class Meta(type):
    @classmethod
    def __prepare__(mcls, name, bases, **kw):
        LOG.append(('prepare', name, sorted(kw)))
        return {'prepared': True}

    def __new__(mcls, name, bases, ns, **kw):
        LOG.append(('new', name, 'prepared' in ns))
        cls = super().__new__(mcls, name, bases, ns)
        cls.flavour = kw.get('flavour')
        return cls

    def __init__(cls, name, bases, ns, **kw):
        LOG.append(('init', name))
        super().__init__(name, bases, ns)


class WithMeta(metaclass=Meta, flavour='mint'):
    LOG.append(('body', 'WithMeta'))


class InheritsMeta(WithMeta):
    pass


R['metaclass'] = (type(WithMeta) is Meta, WithMeta.prepared, WithMeta.flavour,
                  type(InheritsMeta) is Meta,
                  [e for e in LOG if e[0] in ('prepare', 'new', 'init')
                   or e == ('body', 'WithMeta')])


# --- __init_subclass__ with a class keyword, and __set_name__ ---
class Registry:
    seen = []

    def __init_subclass__(cls, key=None, **kw):
        super().__init_subclass__(**kw)
        Registry.seen.append((cls.__name__, key))


class Field:
    def __set_name__(self, owner, name):
        self.where = (owner.__name__, name)


class Registered(Registry, key='r1'):
    f = Field()


class Unkeyed(Registry):
    pass


R['init_subclass'] = (Registry.seen, Registered.f.where)


# --- zero-argument super() and __class__ where the name holds the class ---
class SuperBase:
    def hello(self):
        return 'base'

    @classmethod
    def make(cls):
        return 'make ' + cls.__name__


class SuperChild(SuperBase):
    def hello(self):
        return 'child>' + super().hello()

    @classmethod
    def make(cls):
        return 'child ' + super().make()

    def klass(self):
        return __class__.__name__


class SuperGrandchild(SuperChild):
    def hello(self):
        return 'grand>' + super().hello()


R['super'] = (SuperGrandchild().hello(), SuperChild.make(), SuperGrandchild.make(),
              SuperGrandchild().klass())


# --- enum ---
class Colour(enum.Enum):
    RED = 1
    GREEN = enum.auto()

    def describe(self):
        return '%s=%s' % (self.name, self.value)


class Perm(enum.IntFlag):
    R = 4
    W = 2


R['enum'] = ([m.name for m in Colour], Colour.GREEN.value, Colour(1).describe(),
             int(Perm.R | Perm.W), Colour.RED.__class__ is Colour)


# --- dataclass, NamedTuple, TypedDict ---
@dataclasses.dataclass(order=True)
class Point:
    x: int
    y: int = 0


class NT(typing.NamedTuple):
    a: int
    b: str = 'b'


class TD(typing.TypedDict):
    k: int


R['dataclass'] = (Point(1, 2), Point(1) < Point(2), [f.name for f in dataclasses.fields(Point)])
R['namedtuple'] = (NT(1), NT(1)._fields, isinstance(NT(1), tuple))
R['typeddict'] = (TD(k=1), sorted(TD.__annotations__))


# --- __slots__ ---
class Slotted:
    __slots__ = ('a', 'b')

    def __init__(self):
        self.a = 1


try:
    Slotted().c = 3
except AttributeError:
    R['slots'] = ('AttributeError', Slotted().a, Slotted.__slots__)


# --- annotations ---
class Annotated:
    a: int
    b: 'Later' = None


R['annotations'] = (sorted(Annotated.__annotations__), Annotated.b)


# --- PEP 695 generic class ---
class Box[T]:
    def __init__(self, item: T):
        self.item = item


@tagging('generic')
class TaggedBox[K, V]:
    pass


R['generic'] = ([p.__name__ for p in Box.__type_params__], Box(3).item,
                [p.__name__ for p in TaggedBox.__type_params__], TaggedBox.tags)


# --- an error in a class body: the name stays as it was ---
FAILS = 'before'
try:
    class FAILS:
        x = 1 / 0
except ZeroDivisionError as e:
    R['body_error'] = (FAILS, type(e).__name__)
