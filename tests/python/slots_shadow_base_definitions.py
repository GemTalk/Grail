"""A ``__slots__`` name shadows every kind of definition a base has under
that name, and an unset slot raises AttributeError (#2926).

CPython puts a member descriptor in the dict of the class that declares
``__slots__``.  The MRO finds it before anything a base defines, so read off
the class the name is the descriptor, whether the base has a def, a
classmethod, a staticmethod, a decorated def or a plain value.  The
descriptor is a data descriptor, so read off an instance whose slot is unset
it raises AttributeError (and ``__getattr__`` runs, if the class has one),
instead of answering the base's method.  ABCMeta relies on the class read:
it decides what is still abstract with ``getattr(cls, name)``, so a slot
over an @abstractmethod makes the class instantiable.

Grail answered the base's definition for all of these except a plain def
read off the class (#2627, slots_over_base_attribute.py).  The other rows
are the same lookup from other sides: a definition nearer than the slot
still wins, including a secondary base listed before the slotted one, and
an inferred instance attribute still reads a class default until it is set.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is
what the Smalltalk test case asserts is empty.
"""

import abc
import sys

r = {}


def err(thunk):
    try:
        v = thunk()
        return (type(v).__name__, ascii(v))
    except Exception as e:
        return '%s: %s' % (type(e).__name__, ascii(str(e)))


def kind(thunk):
    try:
        return type(thunk()).__name__
    except Exception as e:
        return '%s: %s' % (type(e).__name__, ascii(str(e)))


def deco(f):
    def wrapped(self):
        return 'wrapped'
    return wrapped


class Plain:
    def m(self):
        return 'method'

    @classmethod
    def c(cls):
        return 'classmethod'

    @staticmethod
    def s():
        return 'static'

    @deco
    def d(self):
        return 'undecorated'

    @property
    def p(self):
        return 'property'

    v = 5


class S(Plain):
    __slots__ = ('m', 'c', 's', 'd', 'p', 'v', 'late')


Plain.late = 'assigned after S'

# --- read off the class: the member descriptor
for name in ('m', 'c', 's', 'd', 'p', 'v', 'late'):
    r['S.%s' % name] = kind(lambda: getattr(S, name))
r['S.__dict__ holds it'] = S.__dict__['c'] is S.c
r['the base keeps its own'] = (Plain.c(), Plain.s(), Plain.v, Plain().d())

# --- read off an instance: unset raises, set reads the value
for name in ('m', 'c', 's', 'd', 'p', 'v', 'late'):
    r['S().%s unset' % name] = err(lambda: getattr(S(), name))
o = S()
o.m = 1
o.c = 2
o.s = 3
o.v = 4
r['set slots read their values'] = (o.m, o.c, o.s, o.v)
del o.m
r['a deleted slot raises'] = err(lambda: o.m)
r['getattr with a default'] = getattr(S(), 'c', 'default')
r['hasattr'] = hasattr(S(), 'v')


class Reads(Plain):
    __slots__ = ('m',)

    def read(self):
        return self.m


r['self.m in a method, unset'] = err(lambda: Reads().read())


class Fallback(Plain):
    __slots__ = ('m', 'v')

    def __getattr__(self, name):
        return 'getattr ' + name


r['__getattr__ runs for an unset slot'] = (Fallback().m, Fallback().v)


# --- an abstract method implemented by a slot
class Runner(abc.ABC):
    @abc.abstractmethod
    def run(self):
        ...


class SlotRunner(Runner):
    __slots__ = ('run',)


r['abstract method by slot'] = err(lambda: type(SlotRunner()).__name__)
r['SlotRunner.run'] = kind(lambda: SlotRunner.run)
r['__abstractmethods__'] = sorted(SlotRunner.__abstractmethods__)


# --- below and beside the slotted class
class Below(S):
    pass


r['subclass without slots'] = (kind(lambda: Below.c), err(lambda: Below().c))


class Nearer(S):
    def c(self):
        return 'nearer def'

    @property
    def v(self):
        return 'nearer property'


r['a nearer def wins'] = (kind(lambda: Nearer.c), err(lambda: Nearer().c()))
r['a nearer property wins'] = (kind(lambda: Nearer.v), err(lambda: Nearer().v))


class Mixin:
    def c(self):
        return 'mixin'


class MixinFirst(Mixin, S):
    pass


class MixinSecond(S, Mixin):
    pass


r['secondary base before the slotted one'] = (
    kind(lambda: MixinFirst.c), err(lambda: MixinFirst().c()))
r['secondary base after the slotted one'] = (
    kind(lambda: MixinSecond.c), err(lambda: MixinSecond().c))


class Replaced(Plain):
    __slots__ = ('v',)


Replaced.v = 'replaced'
r['a value assigned over the descriptor'] = (Replaced.v, Replaced().v)


class KernelBase(Exception):
    def m(self):
        return 'kernel base'


class KernelSlotted(KernelBase):
    __slots__ = ('m',)


r['exception subclass'] = (kind(lambda: KernelSlotted.m), err(lambda: KernelSlotted().m))


class Defaults:
    x = 'class default'

    def set(self):
        self.x = 'instance value'


d = Defaults()
r['inferred attribute reads the class default'] = d.x
d.set()
r['...until it is set'] = d.x


class DefaultsUnderSlots(S):
    y = 'class default'

    def set(self):
        self.y = 'instance value'


r['inferred attribute under a slotted base'] = DefaultsUnderSlots().y


EXPECTED = {
    'S.m': 'member_descriptor',
    'S.c': 'member_descriptor',
    'S.s': 'member_descriptor',
    'S.d': 'member_descriptor',
    'S.p': 'member_descriptor',
    'S.v': 'member_descriptor',
    'S.late': 'member_descriptor',
    'S.__dict__ holds it': True,
    'the base keeps its own': ('classmethod', 'static', 5, 'wrapped'),
    'S().m unset': 'AttributeError: "\'S\' object has no attribute \'m\'"',
    'S().c unset': 'AttributeError: "\'S\' object has no attribute \'c\'"',
    'S().s unset': 'AttributeError: "\'S\' object has no attribute \'s\'"',
    'S().d unset': 'AttributeError: "\'S\' object has no attribute \'d\'"',
    'S().p unset': 'AttributeError: "\'S\' object has no attribute \'p\'"',
    'S().v unset': 'AttributeError: "\'S\' object has no attribute \'v\'"',
    'S().late unset': 'AttributeError: "\'S\' object has no attribute \'late\'"',
    'set slots read their values': (1, 2, 3, 4),
    'a deleted slot raises': 'AttributeError: "\'S\' object has no attribute \'m\'"',
    'getattr with a default': 'default',
    'hasattr': False,
    'self.m in a method, unset': 'AttributeError: "\'Reads\' object has no attribute \'m\'"',
    '__getattr__ runs for an unset slot': ('getattr m', 'getattr v'),
    'abstract method by slot': ('str', "'SlotRunner'"),
    'SlotRunner.run': 'member_descriptor',
    '__abstractmethods__': [],
    'subclass without slots': ('member_descriptor', 'AttributeError: "\'Below\' object has no attribute \'c\'"'),
    'a nearer def wins': ('function', ('str', "'nearer def'")),
    'a nearer property wins': ('property', ('str', "'nearer property'")),
    'secondary base before the slotted one': ('function', ('str', "'mixin'")),
    'secondary base after the slotted one': ('member_descriptor', 'AttributeError: "\'MixinSecond\' object has no attribute \'c\'"'),
    'a value assigned over the descriptor': ('replaced', 'replaced'),
    'exception subclass': ('member_descriptor', 'AttributeError: "\'KernelSlotted\' object has no attribute \'m\'"'),
    'inferred attribute reads the class default': 'class default',
    '...until it is set': 'instance value',
    'inferred attribute under a slotted base': 'class default',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)
