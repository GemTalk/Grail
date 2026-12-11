"""Fixture: zero-argument super() and ``__class__'' in methods of MODULE-LEVEL
classes read the class the class statement built -- CPython's ``__class__''
cell -- whatever the module's name for it holds afterwards (#2388), and
super() checks its receiver (#2176).  Plan step P4.4d.

Every check is CPython 3.14's answer:

  * ``class B(B)'': each B's methods name their own class;
  * a class decorator that returns a wrapper, or a subclass, of the class;
  * the name rebound after the class (``E = 42''), and a second class
    statement of the same name;
  * ``__class__'' in a method, a nested def, a lambda and a comprehension in
    it, a classmethod, a staticmethod and a property, read through a subclass
    instance too;
  * super() in a classmethod, a property, and a nested def given the
    receiver (explicitly, and as its own first argument);
  * a mixin's super() and ``__class__'', as the primary base and as a
    secondary one (reached through the MRO, not the Smalltalk chain);
  * a metaclass's __init__ and a base's __init_subclass__ that call methods of
    the class while it is being built;
  * an Enum and a dataclass;
  * @dataclass(slots=True), which builds a NEW class: CPython 3.14's
    dataclasses re-points the methods' ``__class__'' cell at it
    (_update_func_cell_for__class__, through ``f.__code__.co_freevars'' and
    ``f.__closure__''), so super() and ``__class__'' in the new class's
    methods read the new class -- with a mixin, in a module-level ``if'',
    method-local, and the same re-point written by hand (#2428);
  * a class in a module-level ``if'' and in a loop (plan step P4.4c builds
    those through IR too);
  * a bare super() in a class body raises RuntimeError (#2375); a lambda in
    a class body reads the class;
  * a zero-argument super() whose receiver is not an instance of the class
    raises TypeError, as the two-argument form does (#2176); a subclass
    instance passes.

KNOWN holds CPython's answer where the IR arm does not give it yet, kept out
of DISAGREEMENTS:

  * ``repoint_old_class'': in CPython the OLD class's methods are the same
    function objects, so after the re-point they read the new class too (and
    their super() fails its receiver check).  Grail's old class keeps its own
    cell, so its methods still read it.  Only code that keeps the old class
    can see the difference.
  * ``dataclass_slots_static'': a staticmethod's ``__class__'' in a
    slots=True dataclass still reads the class the statement built.  Its
    method runs with the OLD class as receiver, and the old class keeps its
    own cell, so storing the new class on the new class does not reach it.
  * ``in_loop'': a class statement run a second time in one module body (a
    loop).  Until P4.6a its second run compiled its methods from text, which
    read the class by name; now it builds them through IR from the session's
    id cache, and the IR arm agrees.  The text arm still disagrees.

Checked on the IR arm (ModuleClassesIRTestCase).  The text arm still reads the
class by name (decision D3 of the P4.4 design): the test lists what it answers
there.
"""
from dataclasses import dataclass
from enum import Enum

R = {}


def attempt(fn):
    try:
        return fn()
    except Exception as e:
        return (type(e).__name__, str(e))


# --- class B(B) ---------------------------------------------------------------
class A:
    def f(self):
        return 'A'


class B(A):
    def f(self):
        return 'B' + super().f()

    def cls(self):
        return __class__


B_first = B


class B(B):
    def f(self):
        return 'B2' + super().f()

    def cls(self):
        return __class__


R['same_name'] = (attempt(lambda: B().f()), B().cls() is B, B_first().cls() is B_first,
                  B().__class__.__mro__[1].cls(B()) is B_first)


# --- a second class of the same name, not a subclass ------------------------
class K:
    def who(self):
        return __class__


K_first = K


class K:
    def who(self):
        return __class__


R['second_same_name'] = (K_first().who() is K_first, K().who() is K)


# --- a decorator that returns a wrapper ------------------------------------
def wrap(cls):
    class W:
        def __init__(self):
            self.inner = cls()

        def f(self):
            return 'W' + self.inner.f()
    W.wrapped = cls
    return W


@wrap
class D(A):
    def f(self):
        return 'D' + super().f()

    def cls(self):
        return __class__


R['decorated_wrapper'] = (attempt(lambda: D().f()), D.wrapped().cls() is D.wrapped,
                          D.wrapped().cls() is D)


# --- a decorator that returns a subclass -----------------------------------
def subclassing(cls):
    class Sub(cls):
        pass
    return Sub


@subclassing
class DS(A):
    def f(self):
        return 'DS' + super().f()

    def cls(self):
        return __class__


R['decorated_subclass'] = (attempt(lambda: DS().f()), DS().cls() is DS.__mro__[1],
                           DS().cls().__name__)


# --- the name rebound later ------------------------------------------------
class E(A):
    def f(self):
        return 'E' + super().f()

    def cls(self):
        return __class__


E_orig = E
E = 42
R['rebound_later'] = (attempt(lambda: E_orig().f()), E_orig().cls() is E_orig)


# --- __class__ in methods, nested functions, lambdas, comprehensions ------
class Holder:
    def plain(self):
        return __class__

    def nested(self):
        def inner():
            return __class__
        return inner()

    def in_lambda(self):
        return (lambda: __class__)()

    def in_comprehension(self):
        return [__class__ for _ in range(2)]

    @classmethod
    def cm(cls):
        return __class__

    @staticmethod
    def sm():
        return __class__

    @property
    def prop(self):
        return __class__


class HolderSub(Holder):
    pass


h = HolderSub()
R['dunder_class'] = (h.plain() is Holder, h.nested() is Holder, h.in_lambda() is Holder,
                     h.in_comprehension() == [Holder, Holder], HolderSub.cm() is Holder,
                     Holder.sm() is Holder, h.sm() is Holder, h.prop is Holder)


# --- super() in a classmethod, a property, a nested def --------------------
class Root:
    @classmethod
    def make(cls):
        return ('Root', cls.__name__)

    @property
    def p(self):
        return 'Root.p'

    def g(self):
        return 'Root.g'


class Leaf(Root):
    @classmethod
    def make(cls):
        return ('Leaf',) + super().make()

    @property
    def p(self):
        return 'Leaf.p>' + super().p

    def g(self):
        def inner(me):
            return super(Leaf, me).g()

        def zero(me):
            return super().g()
        return ('Leaf.g', inner(self), attempt(lambda: zero(self)))


class LeafSub(Leaf):
    pass


R['super_kinds'] = (LeafSub.make(), LeafSub().p, LeafSub().g())


# --- a mixin, as the primary base and as a secondary one ----------------
class MixA:
    def hello(self):
        return 'MixA>' + super().hello()

    def cls(self):
        return __class__


class MixBase:
    def hello(self):
        return 'MixBase'


class MixMain(MixBase):
    def hello(self):
        return 'MixMain>' + super().hello()


class Plain:
    pass


class MixFirst(MixA, MixMain):
    pass


class MixSecond(Plain, MixA, MixBase):
    pass


R['mixin'] = (MixFirst().hello(), MixFirst().cls() is MixA, MixSecond().hello(),
              MixSecond().cls() is MixA, attempt(lambda: MixA.hello(Plain())))


# --- methods called while the class is being built -------------------------
BUILD = []


class Meta(type):
    def __init__(cls, name, bases, ns):
        super().__init__(name, bases, ns)
        if 'hello' in ns:
            BUILD.append(('meta', attempt(lambda: cls().hello()), attempt(lambda: cls.whoami() is cls)))


class Greeter:
    def hello(self):
        return 'Greeter'


class Built(Greeter, metaclass=Meta):
    def hello(self):
        return 'Built>' + super().hello()

    @classmethod
    def whoami(cls):
        return __class__


class Registry:
    def __init_subclass__(cls, **kw):
        super().__init_subclass__(**kw)
        BUILD.append(('init_subclass', attempt(cls.tag), attempt(lambda: cls.own() is cls)))

    @classmethod
    def tag(cls):
        return 'Registry'


class Registered(Registry):
    @classmethod
    def tag(cls):
        return 'Registered>' + super().tag()

    @classmethod
    def own(cls):
        return __class__


R['during_build'] = list(BUILD)


# --- Enum and dataclass ----------------------------------------------------
class Colour(Enum):
    RED = 1
    GREEN = 2

    def __str__(self):
        return 'Colour:' + super().__str__()

    def cls(self):
        return __class__


R['enum'] = (str(Colour.RED), Colour.GREEN.cls() is Colour)


class PointBase:
    def describe(self):
        return 'PointBase'


@dataclass
class Point(PointBase):
    x: int = 0

    def __post_init__(self):
        self.seen = __class__.__name__

    def describe(self):
        return 'Point>' + super().describe()


@dataclass
class Point3(Point):
    z: int = 0

    def __post_init__(self):
        super().__post_init__()
        self.seen3 = __class__.__name__

    def describe(self):
        return 'Point3>' + super().describe()


p3 = Point3(1, 2)
R['dataclass'] = (p3.seen, p3.seen3, p3.describe())


class SlotBase:
    def f(self):
        return 'SlotBase'


@dataclass(slots=True)
class Slotted(SlotBase):
    x: int = 1

    def f(self):
        return 'Slotted>' + super().f()

    def cls(self):
        return __class__


    def plain(self):
        return 'plain'

    @classmethod
    def ccls(cls):
        return __class__

    @property
    def p(self):
        return 'p>' + super().f()

    @staticmethod
    def st():
        return __class__


R['dataclass_slots'] = (attempt(lambda: Slotted().f()), Slotted().cls() is Slotted,
                        hasattr(Slotted, '__slots__'))
# What dataclasses reads to re-point the cell (#2428): ``__class__'' in
# co_freevars at the index of the cell __closure__ reports, one cell shared by
# the class's methods (so one update reaches the classmethod and the property
# too), and nothing for a method that does not use it.
R['dataclass_slots_cell'] = (
    Slotted.f.__code__.co_freevars, Slotted.cls.__code__.co_freevars,
    Slotted.plain.__code__.co_freevars, Slotted.plain.__closure__,
    Slotted.f.__closure__[0].cell_contents is Slotted,
    Slotted.f.__closure__[0] is Slotted.cls.__closure__[0],
    attempt(lambda: Slotted.ccls() is Slotted), attempt(lambda: Slotted().p))
R['dataclass_slots_static'] = (Slotted.st() is Slotted, Slotted.st.__code__.co_freevars)


class SlotMix:
    def f(self):
        return 'SlotMix>' + super().f()

    def mcls(self):
        return __class__


@dataclass(slots=True, frozen=True)
class SlottedMixed(SlotMix, SlotBase):
    y: int = 2

    def f(self):
        return 'SlottedMixed>' + super().f()


R['dataclass_slots_mixin'] = (attempt(lambda: SlottedMixed().f()),
                              SlottedMixed().mcls() is SlotMix)


# The same re-point by hand, outside dataclasses: a new class from the old
# one's namespace reads the old class until its cell is set.
class Repointed(SlotBase):
    def f(self):
        return 'Repointed>' + super().f()

    def cls(self):
        return __class__


Repointed_old = Repointed
Repointed = type('Repointed', Repointed_old.__bases__,
                 {k: v for k, v in Repointed_old.__dict__.items()
                  if k not in ('__dict__', '__weakref__')})
_before = attempt(lambda: Repointed().f())
_idx = attempt(lambda: Repointed.f.__code__.co_freevars.index('__class__'))
if isinstance(_idx, int):
    Repointed.f.__closure__[_idx].cell_contents = Repointed
R['repoint_by_hand'] = (_before, _idx, attempt(lambda: Repointed().f()),
                        Repointed().cls() is Repointed)
# CPython's old class shares the function objects, so its methods read the new
# class too (and its super() then fails the receiver check).  Grail's old class
# keeps its own cell.
R['repoint_old_class'] = (Repointed_old().cls() is Repointed,
                          attempt(lambda: Repointed_old().f())[0])


# A method-local slots dataclass: its cell is not the module-scope one.
def _make_local_slotted():
    @dataclass(slots=True)
    class LocalSlotted(SlotBase):
        w: int = 4

        def f(self):
            return 'LocalSlotted>' + super().f()

        def cls(self):
            return __class__
    return LocalSlotted


LocalSlotted = _make_local_slotted()
R['dataclass_slots_local'] = (attempt(lambda: LocalSlotted().f()),
                              LocalSlotted().cls() is LocalSlotted,
                              LocalSlotted.f.__code__.co_freevars)


# --- a class in an ``if'' and in a loop ------------------------------------
if True:
    class InIf(A):
        def f(self):
            return 'InIf' + super().f()

        def cls(self):
            return __class__

    InIf_orig = InIf
    InIf = None
    R['in_if'] = (attempt(lambda: InIf_orig().f()), InIf_orig().cls() is InIf_orig)

    @dataclass(slots=True)
    class SlottedInIf(SlotBase):
        z: int = 3

        def f(self):
            return 'SlottedInIf>' + super().f()

        def cls(self):
            return __class__

    R['dataclass_slots_in_if'] = (attempt(lambda: SlottedInIf().f()),
                                  SlottedInIf().cls() is SlottedInIf)

LOOPED = []
for i in range(2):
    class InLoop(A):
        n = i

        def f(self):
            return 'InLoop%d' % self.n + super().f()

        def cls(self):
            return __class__
    LOOPED.append(InLoop)
InLoop = 'rebound'
R['in_loop'] = ([attempt(lambda c=c: c().f()) for c in LOOPED],
                [c().cls() is c for c in LOOPED], LOOPED[0] is not LOOPED[1])


# --- the class body itself (#2375) -----------------------------------------
class BareSuper:
    try:
        s = super()
    except RuntimeError as e:
        s = ('RuntimeError', str(e))
    except TypeError as e:
        s = ('TypeError', str(e))


class BodyLambda(A):
    f = lambda self: 'BodyLambda' + super().f()
    g = lambda self: __class__


R['class_body'] = (BareSuper.s, attempt(lambda: BodyLambda().f()),
                   attempt(lambda: BodyLambda().g() is BodyLambda))


# --- the receiver check (#2176) --------------------------------------------
class CB:
    def f(self):
        return 'CB'


class CC(CB):
    def f(self):
        return ('CC', super().f())

    def g(self):
        return ('CC', super(CC, self).f())


class Stranger:
    pass


class CCSub(CC):
    pass


R['receiver_check'] = (attempt(lambda: CC.f(Stranger())), attempt(lambda: CC.g(Stranger())),
                       attempt(lambda: CC.f(CCSub())), attempt(lambda: CC.f('text')))


EXPECTED = {
    'same_name': ('B2BA', True, True, True),
    'second_same_name': (True, True),
    'decorated_wrapper': ('WDA', True, False),
    'decorated_subclass': ('DSA', True, 'DS'),
    'rebound_later': ('EA', True),
    'dunder_class': (True, True, True, True, True, True, True, True),
    'super_kinds': (('Leaf', 'Root', 'LeafSub'), 'Leaf.p>Root.p',
                    ('Leaf.g', 'Root.g', 'Root.g')),
    'mixin': ('MixA>MixMain>MixBase', True, 'MixA>MixBase', True,
              ('TypeError', 'super(type, obj): obj (instance of Plain) is not an instance '
                            'or subtype of type (MixA).')),
    'during_build': [('meta', 'Built>Greeter', True),
                     ('init_subclass', 'Registered>Registry', True)],
    'enum': ('Colour:Colour.RED', True),
    'dataclass': ('Point', 'Point3', 'Point3>Point>PointBase'),
    'dataclass_slots': ('Slotted>SlotBase', True, True),
    'dataclass_slots_cell': (('__class__',), ('__class__',), (), None, True, True,
                             True, 'p>SlotBase'),
    'dataclass_slots_mixin': ('SlottedMixed>SlotMix>SlotBase', True),
    'dataclass_slots_in_if': ('SlottedInIf>SlotBase', True),
    'repoint_by_hand': (('TypeError', 'super(type, obj): obj (instance of Repointed) is not '
                                      'an instance or subtype of type (Repointed).'),
                        0, 'Repointed>SlotBase', True),
    'dataclass_slots_local': ('LocalSlotted>SlotBase', True, ('__class__',)),
    'in_if': ('InIfA', True),
    'class_body': (('RuntimeError', 'super(): no arguments'), 'BodyLambdaA', True),
    'receiver_check': (
        ('TypeError', 'super(type, obj): obj (instance of Stranger) is not an instance '
                      'or subtype of type (CC).'),
        ('TypeError', 'super(type, obj): obj (instance of Stranger) is not an instance '
                      'or subtype of type (CC).'),
        ('CC', 'CB'),
        ('TypeError', 'super(type, obj): obj (instance of str) is not an instance '
                      'or subtype of type (CC).')),
}

KNOWN = {
    'repoint_old_class': (True, 'TypeError'),
    'dataclass_slots_static': (True, ('__class__',)),
    'in_loop': (['InLoop0A', 'InLoop1A'], [True, True], True),
}
KNOWN_DISAGREEING = sorted(k for k in KNOWN if R.get(k, '<missing>') != KNOWN[k])

DISAGREEMENTS = sorted(k for k in EXPECTED if R.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(R) == sorted(list(EXPECTED) + list(KNOWN)))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = R.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    for key in KNOWN:
        actual = R.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == KNOWN[key] else 'KNOWN', key, actual))
    print(SUMMARY)
