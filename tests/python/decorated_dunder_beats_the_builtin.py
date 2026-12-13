"""Fixture: a @classmethod or @staticmethod dunder beats the one it shadows.

CPython looks a special method up on type(obj) and takes the nearest class
dict entry, whichever decorator put it there.  Grail compiles both decorators
onto the METACLASS, and an instance's ``obj.__getstate__()'' is a plain send
that found ``object''s own method first -- so a decorated dunder that object
or a builtin already defines was ignored on instances: copy and pickle read
the default state and rebuilt the wrong object (test_descr
test_reduce_copying), and format(), hash() and dir() ran the defaults.

``__new__'' is the other half: a decorated one also compiles onto the
metaclass, where the allocator never looked, so ``@classmethod def
__new__(*args)'' was skipped and object.__new__ ran instead (test_descr
test_funny_new).  CPython's slot_tp_new reads __new__ off the TYPE and calls
it with the class first, so a classmethod receives the class twice.

The instance-side way in to such a classmethod is Grail's own plumbing and
must stay out of a class that INHERITS the classmethod through a secondary
base: copied there as an ordinary method, it made ``S.__subclasshook__'' of
``class S(list, Mapping)'' read unbound, and ABCMeta's call of it raised as
soon as anything was registered with Mapping.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import collections.abc
import copy
import pickle

r = {}


class Decorated:
    @classmethod
    def __getstate__(cls):
        return 'class-state'

    @classmethod
    def __reduce__(cls):
        return 'class-reduce'

    @classmethod
    def __sizeof__(cls):
        return 77

    @classmethod
    def __format__(cls, spec):
        return 'class-format ' + spec

    @classmethod
    def __dir__(cls):
        return ['z', 'a']

    @staticmethod
    def __hash__():
        return 5


d = Decorated()
r['an_instance_calls_the_classmethod'] = [
    d.__getstate__(), d.__reduce__(), d.__sizeof__(), d.__format__('x')]
r['the_protocols_call_it_too'] = [format(d, 'y'), dir(d), hash(d)]


class Pair(list):
    """A list subclass copyable via a classmethod __getstate__."""
    ARGS = (1, 2)

    def __init__(self, a, b):
        self.a = a
        self.b = b
        self.append('cheese')

    @classmethod
    def __getstate__(cls):
        return cls.ARGS

    def __setstate__(self, state):
        self.a, self.b = state


class Number(int):
    """An int subclass copyable via a classmethod __getnewargs__ -- int's own."""
    ARGS = ('hello', 'world', 1)

    def __new__(cls, a, b, value):
        self = super().__new__(cls, value)
        self.a = a
        self.b = b
        return self

    @classmethod
    def __getnewargs__(cls):
        return cls.ARGS


def copied(obj, how):
    if how == 'deepcopy':
        return copy.deepcopy(obj)
    return pickle.loads(pickle.dumps(obj, how))


p = Pair('x', 'y')
n = Number('p', 'q', 7)
r['copy_and_pickle_use_the_classmethod_state'] = [
    [(c.a, c.b, list(c)) for c in (copied(p, how) for how in ('deepcopy', 2, 4))],
    [(c.a, c.b, int(c)) for c in (copied(n, how) for how in ('deepcopy', 2, 4))]]


class PlainBase:
    def __getstate__(self):
        return 'base-state'


class OverPlain(PlainBase):
    @classmethod
    def __getstate__(cls):
        return 'sub-state'


class Inherits(OverPlain):
    pass


r['the_nearest_class_wins'] = [
    PlainBase().__getstate__(), OverPlain().__getstate__(), Inherits().__getstate__()]


class ClassNew:
    @classmethod
    def __new__(*args):
        return args


class ClassNewSub(ClassNew):
    pass


class ClassNewFixed:
    @classmethod
    def __new__(cls, a, b, c):
        return (cls.__name__, a.__name__, b, c)


class StaticNew:
    @staticmethod
    def __new__(*args):
        return args


class StaticNewSub(StaticNew):
    pass


def names(t):
    return tuple(x.__name__ if isinstance(x, type) else x for x in t)


r['a_classmethod_new_gets_the_class_twice'] = [
    names(ClassNew(1, 2)), names(ClassNewSub(1, 2)), ClassNewFixed(1, 2)]
r['a_staticmethod_new_gets_it_once'] = [names(StaticNew(1, 2)), names(StaticNewSub(1, 2))]


class Ordinary:
    def __new__(cls, *args):
        return ('ordinary', cls.__name__) + args


class OverOrdinary(Ordinary):
    @classmethod
    def __new__(cls, *args):
        return ('classmethod',) + names(args)


r['a_decorated_new_over_an_ordinary_one'] = [Ordinary(1), OverOrdinary(1)]



class Lengthless:
    pass


class ListMapping(list, collections.abc.Mapping):
    pass


def registered():
    collections.abc.Mapping.register(Lengthless)
    return issubclass(Lengthless, collections.abc.Mapping)


r['a_secondary_base_classmethod_binds_to_the_class'] = [
    ListMapping.__subclasshook__(Lengthless) is NotImplemented, registered()]

EXPECTED = {
    'an_instance_calls_the_classmethod': ['class-state', 'class-reduce', 77, 'class-format x'],
    'the_protocols_call_it_too': ['class-format y', ['a', 'z'], 5],
    'copy_and_pickle_use_the_classmethod_state': [
        [(1, 2, ['cheese']), (1, 2, ['cheese']), (1, 2, ['cheese'])],
        # __getnewargs__ builds the int from ARGS; the instance dict then
        # restores a and b over what __new__ set.
        [('p', 'q', 1), ('p', 'q', 1), ('p', 'q', 1)]],
    'the_nearest_class_wins': ['base-state', 'sub-state', 'sub-state'],
    'a_classmethod_new_gets_the_class_twice': [
        ('ClassNew', 'ClassNew', 1, 2), ('ClassNewSub', 'ClassNewSub', 1, 2),
        ('ClassNewFixed', 'ClassNewFixed', 1, 2)],
    'a_staticmethod_new_gets_it_once': [('StaticNew', 1, 2), ('StaticNewSub', 1, 2)],
    'a_secondary_base_classmethod_binds_to_the_class': [True, True],
    'a_decorated_new_over_an_ordinary_one': [
        ('ordinary', 'Ordinary', 1), ('classmethod', 'OverOrdinary', 1)],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-44s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
