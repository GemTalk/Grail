"""``self.k(...)`` where k is a class or static method of a mixin joined with a built-in.

    class Mixin:
        @classmethod
        def k(cls, *args): return cls.__name__, args
        def call(self): return self.k()

    class Failure(Mixin, Exception): pass

    Failure().call()      # ended the session

Inside Mixin's methods ``self.k()`` is compiled to a send to the instance, and
a class method is not found there.  Each kind of object finished that call in
its own way: a plain one found the method, a subclass of Exception, list or
dict only one written in its own class, and one of int, str or float none at
all.  The rest was a Smalltalk MessageNotUnderstood, which no ``except`` can
catch.  Now they all do what Python does, read the attribute and call it, so
whatever a subclass or the instance puts under the name is honoured too.

Every expectation was measured against CPython 3.14.
"""

import collections

RESULTS = {}


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__


def check(name, thunk, want):
    got = outcome(thunk)
    RESULTS[name] = True if got == want else 'got: ' + repr(got)


class Mixin:
    @classmethod
    def cm(cls, *args, **kw):
        return cls.__name__, args, sorted(kw)

    @classmethod
    def cm_default(cls, a, b=2):
        return cls.__name__, a, b

    @classmethod
    def cm_none(cls):
        return cls.__name__

    @classmethod
    def __cm__(cls, *args):
        return cls.__name__, args

    @classmethod
    def __private(cls, *args):
        return cls.__name__, args

    @staticmethod
    def sm(*args):
        return args

    @staticmethod
    def sm_default(a, b=2):
        return a, b

    def calls(self):
        return [self.cm(), self.cm(1), self.cm(1, 2), self.cm(1, b=3), self.cm(*(1, 2), **{'z': 0}),
                self.cm_default(1), self.cm_default(1, 5), self.cm_default(a=1, b=7), self.cm_none(),
                self.__cm__(), self.__cm__(1), self.__private(1),
                self.sm(), self.sm(1), self.sm(1, 2), self.sm_default(1), self.sm_default(1, b=4)]

    def call_cm(self):
        return self.cm()

    def call_cm_1(self):
        return self.cm(1)

    def call_cm_kw(self):
        return self.cm(1, b=3)

    def call_none_kw(self):
        return self.cm_none(b=3)

    def too_many(self):
        return self.cm_default(1, 2, 3)

    def too_few(self):
        return self.cm_default()

    def missing(self):
        return self.no_such_method(1, b=2)


def expected(name):
    return [(name, (), []), (name, (1,), []), (name, (1, 2), []), (name, (1,), ['b']), (name, (1, 2), ['z']),
            (name, 1, 2), (name, 1, 5), (name, 1, 7), name,
            (name, ()), (name, (1,)), (name, (1,)),
            (), (1,), (1, 2), (1, 2), (1, 4)]


BUILTINS = [Exception, OSError, list, dict, str, int, float, tuple, bytes, bytearray, set, frozenset, complex,
            collections.deque, collections.OrderedDict]

for builtin in BUILTINS:
    where = builtin.__name__
    First = type('First', (Mixin, builtin), {})
    Second = type('Second', (builtin, Mixin), {})
    check(where + ', the mixin first', lambda: First().calls(), expected('First'))
    check(where + ', the mixin second', lambda: Second().calls(), expected('Second'))
    check(where + ', wrong arguments', lambda: (outcome(First().too_many), outcome(First().too_few), outcome(First().call_none_kw)),
          ('TypeError', 'TypeError', 'TypeError'))
    check(where + ', no such method', lambda: First().missing(), 'AttributeError')


# The class statement, rather than type(): the shape a program has.
class Failure(Mixin, Exception):
    pass


class Below(Failure):
    pass


class Items(Mixin, list):
    pass


class Number(Mixin, int):
    pass


check('class Failure(Mixin, Exception)', lambda: Failure('why').calls(), expected('Failure'))
check('a subclass of it', lambda: Below('why').calls(), expected('Below'))
check('class Items(Mixin, list)', lambda: Items([1]).calls(), expected('Items'))
check('class Number(Mixin, int)', lambda: Number(7).calls(), expected('Number'))


# One base, no mixin: an int's own class method was lost as well.
class Own(int):
    @classmethod
    def k(cls, *args):
        return cls.__name__, args

    def call(self):
        return self.k(), self.k(1), self.k(1, 2)


check("an int subclass's own", lambda: Own(3).call(), (('Own', ()), ('Own', (1,)), ('Own', (1, 2))))


# What a subclass puts under the name is what the mixin's method calls.
def plain(*args, **kw):
    return 'plain', len(args), sorted(kw)


class Descriptor:
    def __get__(self, obj, owner=None):
        return lambda *args, **kw: ('descriptor', args, sorted(kw))


def overridden(base):
    class ByMethod(base):
        def cm(self, *args, **kw):
            return 'method', args, sorted(kw)

    class ByStatic(base):
        @staticmethod
        def cm(*args, **kw):
            return 'static', args, sorted(kw)

    class ByFunction(base):
        cm = plain

    class ByDescriptor(base):
        cm = Descriptor()

    class ByProperty(base):
        @property
        def cm(self):
            return plain

    class ByValue(base):
        cm = 5

    return [(outcome(c().call_cm), outcome(c().call_cm_1), outcome(c().call_cm_kw))
            for c in (ByMethod, ByStatic, ByFunction, ByDescriptor, ByProperty, ByValue)]


OVERRIDDEN = [
    (('method', (), []), ('method', (1,), []), ('method', (1,), ['b'])),
    (('static', (), []), ('static', (1,), []), ('static', (1,), ['b'])),
    (('plain', 1, []), ('plain', 2, []), ('plain', 2, ['b'])),
    (('descriptor', (), []), ('descriptor', (1,), []), ('descriptor', (1,), ['b'])),
    (('plain', 0, []), ('plain', 1, []), ('plain', 1, ['b'])),
    ('TypeError', 'TypeError', 'TypeError'),
]


class Plain(Mixin):
    pass


for base in (Plain, Failure, Items, Number):
    check('overridden below ' + base.__name__, lambda: overridden(base), OVERRIDDEN)


# And so is what one instance holds.
def on_the_instance(cls):
    o = cls()
    o.cm = plain
    o.cm_none = plain
    return outcome(o.call_cm), outcome(o.call_cm_1), outcome(o.call_cm_kw), outcome(o.call_none_kw)


for base in (Plain, Failure, Items, Number):
    check('stored on an instance of ' + base.__name__, lambda: on_the_instance(base),
          (('plain', 0, []), ('plain', 1, []), ('plain', 1, ['b']), ('plain', 0, ['b'])))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
