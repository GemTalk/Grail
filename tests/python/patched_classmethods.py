"""A patched classmethod or staticmethod is the one that runs.

``cls.make(x)`` inside another classmethod ran the method the class was
compiled with, whatever ``C.make`` had been assigned, and so did a call through
any variable that held the class.  The usual way to meet it was a test that
silently ran the real thing:

    with mock.patch.object(Client, 'connect') as connect:
        Client.from_url('db://x')       # calls cls.connect(...)
        connect.assert_called_once()    # it had not been called

Reading the attribute first (``f = cls.make; f(x)``) was right, as was naming
the class (``C.make(x)``), and ``self.make(x)`` in an ordinary method.

A method saved before a patch had a related fault: for ``f = o.m``, where o's
class overrides m, patching the BASE's m made ``f()`` run the base's original.

Every expectation was measured against CPython 3.14.
"""

import dataclasses
import enum
import functools
import itertools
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
        @classmethod
        def make(cls, x):
            return ('Base.make', cls.__name__, x)

        @staticmethod
        def st(x):
            return ('Base.st', x)

        @classmethod
        def via(cls, x):
            return cls.make(x)

        @classmethod
        def via_st(cls, x):
            return cls.st(x)

        def inst(self, x):
            return self.make(x)

        def inst_type(self, x):
            return type(self).make(x)

        @staticmethod
        def static_via(c, x):
            return c.make(x)

    class Sub(Base):
        pass

    class Own(Base):
        @classmethod
        def make(cls, x):
            return ('Own.make', cls.__name__, x)

        @staticmethod
        def st(x):
            return ('Own.st', x)

    return Base, Sub, Own


def outside(c, x):
    return c.make(x)


def ways(c):
    """The answers of every way to call make and st on c, without duplicates."""
    def unique(answers):
        out = []
        for a in answers:
            if a not in out:
                out.append(a)
        return out
    return (unique([c.via(1), c().via(1), c().inst(1), c().inst_type(1),
                    c.static_via(c, 1), outside(c, 1), outside(c(), 1)]),
            unique([c.via_st(1), c().via_st(1), c.st(1), c().st(1)]))


# --- each kind of replacement, on a base and on a subclass ------------------

def new_class(cls, x):
    return ('new', cls.__name__, x)


def new_static(x):
    return ('new', x)


KINDS = {
    'classmethod': (lambda: classmethod(new_class), lambda n: ('new', n, 1)),
    'staticmethod': (lambda: staticmethod(new_static), lambda n: ('new', 1)),
    'mock': (lambda: mock.Mock(return_value='mock'), lambda n: 'mock'),
    'partial': (lambda: staticmethod(functools.partial(new_static)), lambda n: ('new', 1)),
}


def before(name):
    return ([('Base.make', name, 1)], [('Base.st', 1)])


OWN = ([('Own.make', 'Own', 1)], [('Own.st', 1)])


def replaced(kind, target, warm):
    """Store kind's object as make and as st on one class, then undo it."""
    classes = dict(zip(('Base', 'Sub', 'Own'), family()))
    if warm:
        for c in classes.values():
            ways(c)
    c = classes[target]
    saved = {n: vars(c).get(n) for n in ('make', 'st')}
    for n in saved:
        setattr(c, n, KINDS[kind][0]())
    during = [ways(k) for k in classes.values()]
    for n, v in saved.items():
        if v is None:
            delattr(c, n)
        else:
            setattr(c, n, v)
    return during, [ways(k) for k in classes.values()]


for kind, (_, answer) in KINDS.items():
    def new(name, answer=answer):
        return ([answer(name)], [answer(name)])
    for target, during in (('Base', [new('Base'), new('Sub'), OWN]),
                           ('Sub', [before('Base'), new('Sub'), OWN]),
                           ('Own', [before('Base'), before('Sub'), new('Own')])):
        for warm in (False, True):
            check('%s_on_%s_%s' % (kind, target, 'warm' if warm else 'cold'),
                  lambda: replaced(kind, target, warm),
                  (during, [before('Base'), before('Sub'), OWN]))


# --- a plain function stored over a classmethod ------------------------------

def plain_function():
    Base, Sub, Own = family()
    Base.make = lambda *a: ('plain', len(a))
    return (Base.via(1), Sub.via(1), Own.via(1), outside(Sub, 1),
            outside(Sub(), 1), Sub().inst(1), Sub().inst_type(1))


check('plain_function', plain_function,
      (('plain', 1), ('plain', 1), ('Own.make', 'Own', 1), ('plain', 1),
       ('plain', 2), ('plain', 2), ('plain', 1)))


# --- a classmethod or staticmethod taken from another class ------------------

class Stranger:
    @classmethod
    def make(cls, x):
        return ('Stranger.make', cls.__name__, x)

    @staticmethod
    def st(x):
        return ('Stranger.st', x)


def moved(source, target):
    """Store one class's own make and st objects on another, same names."""
    classes = dict(zip(('Base', 'Sub', 'Own'), family()), Stranger=Stranger)
    for n in ('make', 'st'):
        setattr(classes[target], n, vars(classes[source])[n])
    return [ways(classes[n]) for n in ('Base', 'Sub', 'Own')]


def strange(name):
    return ([('Stranger.make', name, 1)], [('Stranger.st', 1)])


check('moved_from_the_base', lambda: moved('Base', 'Own'),
      [before('Base'), before('Sub'), before('Own')])
check('moved_to_the_base', lambda: moved('Own', 'Base'),
      [([('Own.make', n, 1)], [('Own.st', 1)]) for n in ('Base', 'Sub', 'Own')])
check('moved_from_a_stranger', lambda: moved('Stranger', 'Own'),
      [before('Base'), before('Sub'), strange('Own')])
check('moved_from_a_stranger_to_the_base', lambda: moved('Stranger', 'Base'),
      [strange('Base'), strange('Sub'), OWN])


# --- mock.patch.object, as tests use it --------------------------------------

class Client:
    made = []

    @classmethod
    def connect(cls, host, port=80, *rest, tls=False, **more):
        return ('real', cls.__name__, host, port, rest, tls, more)

    @classmethod
    def from_url(cls, url):
        return cls.connect(url, 1, tls=True)

    @classmethod
    def plain(cls):
        return cls.connect('h')

    @classmethod
    def starred(cls, *a, **k):
        return cls.connect(*a, **k)

    @classmethod
    def ping(cls):
        return ('ping', cls.__name__)

    @classmethod
    def alive(cls):
        return cls.ping()

    @classmethod
    def count(cls, n):
        return n and cls.count(n - 1)

    @staticmethod
    def parse(text):
        return ('parsed', text)

    @classmethod
    def read(cls, text):
        return cls.parse(text)


class SubClient(Client):
    pass


def patched(name, use, target=Client, **kw):
    with mock.patch.object(target, name, return_value='fake', **kw) as m:
        during = use()
    return during, m.call_args_list


check('patch_keywords', lambda: patched('connect', lambda: Client.from_url('u')),
      ('fake', [mock.call('u', 1, tls=True)]))
check('patch_one_argument', lambda: patched('connect', lambda: Client.plain()),
      ('fake', [mock.call('h')]))
check('patch_starred', lambda: patched('connect', lambda: Client.starred(1, 2, 3, tls=4, z=5)),
      ('fake', [mock.call(1, 2, 3, tls=4, z=5)]))
check('patch_no_argument', lambda: patched('ping', lambda: Client.alive()),
      ('fake', [mock.call()]))
check('patch_static', lambda: patched('parse', lambda: Client.read('t')),
      ('fake', [mock.call('t')]))
check('patch_seen_by_a_subclass', lambda: patched('ping', lambda: SubClient.alive()),
      ('fake', [mock.call()]))
check('patch_on_a_subclass', lambda: patched('ping', lambda: (Client.alive(), SubClient.alive()), SubClient),
      ((('ping', 'Client'), 'fake'), [mock.call()]))
check('patch_side_effect', lambda: patched('ping', lambda: Client.alive(), side_effect=lambda: 'effect'),
      ('effect', [mock.call()]))
check('patch_undone',
      lambda: (Client.from_url('u'), Client.plain(), Client.starred(1, 2, 3, tls=4, z=5),
               Client.alive(), SubClient.alive(), Client.read('t')),
      (('real', 'Client', 'u', 1, (), True, {}), ('real', 'Client', 'h', 80, (), False, {}),
       ('real', 'Client', 1, 2, (3,), 4, {'z': 5}), ('ping', 'Client'),
       ('ping', 'SubClient'), ('parsed', 't')))


def wraps_recursion():
    with mock.patch.object(Client, 'count', wraps=Client.count) as m:
        return Client.count(3), m.call_args_list


check('patch_wraps_a_recursive_one', wraps_recursion,
      (0, [mock.call(3), mock.call(2), mock.call(1), mock.call(0)]))


def wrapped_by_hand():
    saved = Client.ping
    raw = vars(Client)['ping']
    Client.ping = classmethod(lambda cls: ('around', cls.__name__, saved()))
    try:
        during = Client.alive(), SubClient.alive()
    finally:
        Client.ping = raw
    return during, Client.alive(), SubClient.alive()


check('wrapped_by_hand', wrapped_by_hand,
      ((('around', 'Client', ('ping', 'Client')), ('around', 'SubClient', ('ping', 'Client'))),
       ('ping', 'Client'), ('ping', 'SubClient')))


# --- super() -----------------------------------------------------------------

def through_super():
    Base, _, _ = family()

    class Child(Base):
        @classmethod
        def make(cls, x):
            return ('Child', super().make(x))

    class Grand(Child):
        pass

    out = [Child.via(1), Grand.via(1)]
    with mock.patch.object(Base, 'make', return_value='fake') as m:
        out += [Child.via(1), Grand.via(1), Base.via(1), m.call_args_list]
    Base.make = classmethod(new_class)
    out += [Child.via(1), Grand.via(1)]
    with mock.patch.object(Child, 'make', return_value='fake'):
        out += [Child.via(1), Grand.via(1), Base.via(1)]
    return out


check('through_super', through_super,
      [('Child', ('Base.make', 'Child', 1)), ('Child', ('Base.make', 'Grand', 1)),
       ('Child', 'fake'), ('Child', 'fake'), 'fake', [mock.call(1)] * 3,
       ('Child', ('new', 'Child', 1)), ('Child', ('new', 'Grand', 1)),
       'fake', 'fake', ('new', 'Base', 1)])


# --- other ways to make the class or the method ------------------------------

def deco(f):
    @functools.wraps(f)
    def w(*a, **k):
        return ('deco', f(*a, **k))
    return w


class Decorated:
    @classmethod
    @deco
    def one(cls, n):
        return (cls.__name__, n)

    @classmethod
    @functools.lru_cache
    def two(cls, n):
        return (cls.__name__, n)

    @staticmethod
    @deco
    def three(n):
        return n

    four = staticmethod(lambda n: n)

    @classmethod
    def all(cls):
        return [cls.one(1), cls.two(2), cls.three(3), cls.four(4)]


DECORATED = [('deco', ('Decorated', 1)), ('Decorated', 2), ('deco', 3), 4]
for i, name in enumerate(('one', 'two', 'three', 'four')):
    check('decorated_' + name,
          lambda: (patched(name, lambda: Decorated.all(), Decorated), Decorated.all()),
          ((DECORATED[:i] + ['fake'] + DECORATED[i + 1:], [mock.call(i + 1)]), DECORATED))


class Plain:
    pass


class Mixin:
    @classmethod
    def make(cls, v):
        return ('mixin', cls.__name__, v)

    @classmethod
    def via(cls, v):
        return cls.make(v)

    @staticmethod
    def st(v):
        return ('st', v)

    @classmethod
    def via_st(cls, v):
        return cls.st(v)


class Mixed(Plain, Mixin):
    pass


class MixedSub(Mixed):
    @classmethod
    def make(cls, v):
        return ('sub', super().make(v))


def mixed():
    return Mixin.via(1), Mixed.via(1), MixedSub.via(1), Mixin.via_st(1), Mixed.via_st(1)


MIXED = (('mixin', 'Mixin', 1), ('mixin', 'Mixed', 1), ('sub', ('mixin', 'MixedSub', 1)),
         ('st', 1), ('st', 1))
check('second_base_make', lambda: patched('make', mixed, Mixin)[0],
      ('fake', 'fake', ('sub', 'fake')) + MIXED[3:])
check('second_base_static', lambda: patched('st', mixed, Mixin)[0], MIXED[:3] + ('fake', 'fake'))
check('second_base_make_on_the_class', lambda: patched('make', mixed, Mixed)[0],
      (MIXED[0], 'fake', ('sub', 'fake')) + MIXED[3:])
check('second_base_static_on_the_class', lambda: patched('st', mixed, Mixed)[0],
      MIXED[:4] + ('fake',))
check('second_base_undone', mixed, MIXED)


@dataclasses.dataclass
class Point:
    x: int

    @classmethod
    def load(cls, v):
        return cls.parse(v)

    @classmethod
    def parse(cls, v):
        return cls(v)


check('dataclass', lambda: (patched('parse', lambda: Point.load(1), Point)[0], Point.load(1)),
      ('fake', Point(1)))


class Color(enum.Enum):
    RED = 1

    @classmethod
    def pick(cls):
        return cls.default()

    @classmethod
    def default(cls):
        return cls.RED


check('enum', lambda: (patched('default', lambda: Color.pick(), Color)[0], Color.pick()),
      ('fake', Color.RED))

Built = type('Built', (Mixin,), {'make': classmethod(lambda cls, v: ('built', cls.__name__, v))})
check('built_by_type', lambda: (patched('make', lambda: Built.via(1), Built)[0], Built.via(1)),
      ('fake', ('built', 'Built', 1)))


# --- patches in every order --------------------------------------------------

def every_order():
    """Patch and unpatch three classes in every order; the wrong steps."""
    wrong = []
    steps = [(c, a) for c in range(3) for a in ('set', 'undo')]
    for order in itertools.permutations(steps):
        if any(order.index((c, 'set')) > order.index((c, 'undo')) for c in range(3)):
            continue
        classes = family()
        raw = [vars(c).get('make') for c in classes]
        on = [False] * 3
        for c, action in order:
            on[c] = action == 'set'
            if on[c]:
                classes[c].make = classmethod(lambda cls, x, c=c: ('patch', c))
            elif raw[c] is None:
                del classes[c].make
            else:
                classes[c].make = raw[c]
            base = ('patch', 0) if on[0] else 'Base.make'
            want = [base, ('patch', 1) if on[1] else base, ('patch', 2) if on[2] else 'Own.make']
            got = [k.via(1) for k in classes]
            got = [g if g[0] == 'patch' else g[0] for g in got]
            if got != want:
                wrong.append((order, c, action, got, want))
    return wrong


check('every_order', every_order, [])


# --- a method saved before the patch -----------------------------------------

class Animal:
    def noise(self):
        return 'Animal.noise'

    def eat(self, x):
        return ('Animal.eat', x)

    @classmethod
    def kind(cls):
        return ('Animal.kind', cls.__name__)

    @staticmethod
    def legs():
        return 'Animal.legs'


class Dog(Animal):
    def noise(self):
        return 'Dog.noise'

    def eat(self, x):
        return ('Dog.eat', x)

    @classmethod
    def kind(cls):
        return ('Dog.kind', cls.__name__)

    @staticmethod
    def legs():
        return 'Dog.legs'


class Puppy(Dog):
    pass


def saved_then_base_patched():
    puppy, animal = Puppy(), Animal()
    saved = [puppy.noise, puppy.kind, puppy.legs, Puppy.kind, Puppy.legs, Dog.kind,
             animal.noise, Animal.kind, Animal.legs]
    eats = [puppy.eat, functools.partial(Dog.eat, puppy), animal.eat]
    with (mock.patch.object(Animal, 'noise'), mock.patch.object(Animal, 'eat'),
          mock.patch.object(Animal, 'kind'), mock.patch.object(Animal, 'legs')):
        return [f() for f in saved], [f(1) for f in eats]


check('saved_then_base_patched', saved_then_base_patched,
      (['Dog.noise', ('Dog.kind', 'Puppy'), 'Dog.legs', ('Dog.kind', 'Puppy'), 'Dog.legs',
        ('Dog.kind', 'Dog'), 'Animal.noise', ('Animal.kind', 'Animal'), 'Animal.legs'],
       [('Dog.eat', 1), ('Dog.eat', 1), ('Animal.eat', 1)]))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
