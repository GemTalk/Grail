"""Fixture: __bases__ can be assigned, a metaclass mro() orders lookup, and a
class attribute assigned anywhere in the MRO is found in MRO order.

Grail took ``D.__bases__ = (C2,)'' and silently kept the old bases, ran a
metaclass's mro() before its __new__ and then ignored the answer for method
lookup, and found an attribute assigned to a SECONDARY base after the subclass
existed only if no class on the primary chain also had it -- hash(d) for
``class D(B, C)'' answered A's __hash__ after ``C.__hash__ = f''.  An assigned
__getattribute__ was ignored altogether.  These are test_descr's mutable-bases
and MroTest groups, and test_subclass_propagation.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

r = {}


def outcome(call):
    try:
        result = call()
        return 'ok' if result is None else result
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def names(classes):
    return [each.__name__ for each in classes]


def set_bases(cls, bases):
    cls.__bases__ = bases


# --- assigning __bases__ ---------------------------------------------------

class C:
    pass


class C2:
    def __getattribute__(self, attr):
        if attr == 'a':
            return 2
        return super(C2, self).__getattribute__(attr)

    def meth(self):
        return 1


class D(C):
    pass


class E(D):
    pass


d = D()
e = E()
D.__bases__ = (C2,)
r['assigned_bases_change_the_mro_and_lookup'] = [
    names(D.__mro__), names(E.__mro__), d.meth(), e.meth(), d.a, e.a]
r['assigned_bases_change_subclasses_and_isinstance'] = [
    names(C2.__subclasses__()), names(C.__subclasses__()),
    isinstance(d, C2), isinstance(d, C), issubclass(E, C2), issubclass(E, C)]


def delete_bases():
    del D.__bases__


r['unacceptable_bases_are_refused'] = [
    outcome(delete_bases),
    outcome(lambda: set_bases(D, ())),
    outcome(lambda: set_bases(D, (D,))),
    outcome(lambda: set_bases(D, (C, C))),
    outcome(lambda: set_bases(D, (E,))),
    names(D.__bases__)]


class MA:
    pass


class MB:
    pass


class MC(MA, MB):
    pass


class MD(MA, MB):
    pass


class ME(MC, MD):
    pass


r['an_mro_conflict_in_a_subclass_is_refused'] = [
    outcome(lambda: set_bases(MC, (MB, MA))), names(MC.__bases__), names(ME.__mro__)]


# The classes whose metaclass __new__ stores on the metaclass are made in a
# function, as test_descr's are: a store on a metaclass defined at module scope
# in an imported module is not seen through its classes (a separate gap).

def failing_mro():
    class WorkOnce(type):
        def __new__(self, name, bases, ns):
            self.flag = 0
            return super(WorkOnce, self).__new__(WorkOnce, name, bases, ns)

        def mro(self):
            if self.flag > 0:
                raise RuntimeError('bozo')
            self.flag += 1
            return type.mro(self)

    class FC:
        pass

    class FC2:
        pass

    class FD(FC):
        pass

    class FE(FD):
        pass

    class FF(FD, metaclass=WorkOnce):
        pass

    before = [names(FD.__mro__), names(FE.__mro__)]
    return [outcome(lambda: set_bases(FD, (FC2,))),
            [names(FD.__mro__), names(FE.__mro__)] == before, names(FD.__bases__)]


r['a_failing_mro_undoes_the_whole_assignment'] = failing_mro()


# --- a metaclass mro() -------------------------------------------------------

class A:
    def f(self):
        return 'A'


class B(A):
    pass


class BC(A):
    def f(self):
        return 'C'


class BD(B, BC):
    pass


class Reversed(type):
    def mro(cls):
        order = type.mro(cls)
        order.reverse()
        return order


class X(BD, B, BC, A, metaclass=Reversed):
    pass


r['a_custom_mro_orders_lookup'] = [names(X.__mro__), X().f(), names(X.mro())]


def answering(order):
    class Meta(type):
        def mro(self):
            return order(self)

    class Y(metaclass=Meta):
        pass

    return names(Y.__mro__)


r['an_unusable_mro_answer_is_refused'] = [
    outcome(lambda: answering(lambda self: [self, dict, object])),
    outcome(lambda: answering(lambda self: [1])),
    outcome(lambda: answering(lambda self: 1)),
    outcome(lambda: answering(lambda self: [A])),
]


def counted():
    class Counted(type):
        def __new__(meta, name, bases, ns):
            meta.flag = 0
            return super().__new__(meta, name, bases, ns)

        def mro(cls):
            cls.flag += 1
            return type.mro(cls)

    class Once(metaclass=Counted):
        pass

    return [Once.flag, Counted.flag]


r['mro_runs_once_after_the_metaclass_new'] = counted()

seen = []


class Incomplete(type):
    def mro(cls):
        seen.append(cls.__mro__)
        return type.mro(cls)


class Building(metaclass=Incomplete):
    pass


def extend_incomplete():
    caught = []

    class M(type):
        def mro(cls):
            if cls.__mro__ is None and cls.__name__ != 'Late':
                try:
                    class Late(cls):
                        pass
                except TypeError as ex:
                    caught.append(str(ex))
            return type.mro(cls)

    class Z(metaclass=M):
        pass

    return caught


r['an_incomplete_class_has_no_mro_yet'] = [seen, extend_incomplete()]


# --- a class attribute assigned anywhere in the MRO -------------------------

class PA:
    pass


class PB(PA):
    pass


class PC(PA):
    pass


class PD(PB, PC):
    pass


pd = PD()
orig = hash(pd)
steps = []


def hashed():
    try:
        steps.append(hash(pd) if hash(pd) != orig else 'orig')
    except TypeError as ex:
        steps.append(str(ex))


for cls, value in ((PA, 42), (PC, 314), (PB, 144), (PD, 100)):
    setattr(cls, '__hash__', lambda self, v=value: v)
    hashed()
for cls in (PD, PB, PC, PA):
    cls.__hash__ = None
    hashed()
    del cls.__hash__
    hashed()
r['hash_follows_every_assignment_in_mro_order'] = steps


class QA:
    pass


class QB(QA):
    pass


class QC(QA):
    pass


QC.__hash__ = lambda self: 7
QA.__hash__ = lambda self: 1


class QD(QB, QC):
    pass


r['a_value_stored_before_the_subclass_existed_counts'] = hash(QD())


class IA:
    pass


class IB(IA):
    pass


class IC(IA):
    pass


class ID(IB, IC):
    pass


def ic_init(self):
    self.tag = 'IC'


IC.__init__ = ic_init
tagged = ID().tag
del IC.__init__
r['an_init_assigned_to_a_secondary_base'] = [tagged, hasattr(ID(), 'tag')]


# --- an assigned __getattribute__ -------------------------------------------

def intercept(self, name):
    if name == 'foo':
        return 24
    return object.__getattribute__(self, name)


def fallback(self, name):
    if name in ('spam', 'foo', 'bar'):
        return 'hello'
    raise AttributeError(name)


reads = []
pd.foo = 42
pd.bar = 42
PA.__getattribute__ = intercept
reads.append([pd.foo, pd.bar])
PB.__getattr__ = fallback
reads.append([pd.spam, pd.foo, pd.bar])
del PA.__getattribute__
reads.append(pd.foo)
del pd.foo
reads.append([pd.foo, pd.bar])
del PB.__getattr__
reads.append(outcome(lambda: pd.foo))
r['an_assigned_getattribute_takes_over_reads'] = reads


class GA:
    pass


class GB(GA):
    pass


class GC(GA):
    pass


class GD(GB, GC):
    pass


gd = GD()
gd.x = 1
order = []
GC.__getattribute__ = lambda self, name: (
    'GC' if name == 'x' else object.__getattribute__(self, name))
order.append(gd.x)
GB.__getattribute__ = lambda self, name: 'GB'
order.append(gd.x)
del GB.__getattribute__
order.append(gd.x)
del GC.__getattribute__
order.append(gd.x)
r['a_getattribute_assigned_to_a_secondary_base'] = order


# --- what a merge copied goes when the bases change -------------------------

class Mixin:
    flavour = 'mixin'


class Mixed(PB, Mixin):
    pass


had = Mixed.flavour
Mixed.__bases__ = (PB,)
r['a_merged_attribute_leaves_with_its_base'] = [
    had, getattr(Mixed, 'flavour', 'gone'), names(Mixed.__mro__)]


class RP:
    pass


class RQ:
    pass


class RR(RP, RQ):
    pass


rr = RR()
RR.__bases__ = (RQ, RP)
RP.__hash__ = lambda self: 55
RQ.__hash__ = lambda self: 66
r['reordered_bases_reorder_the_lookup'] = [hash(rr), names(RR.__mro__)]

EXPECTED = {
    'assigned_bases_change_the_mro_and_lookup':
        [['D', 'C2', 'object'], ['E', 'D', 'C2', 'object'], 1, 1, 2, 2],
    'assigned_bases_change_subclasses_and_isinstance':
        [['D'], [], True, False, True, False],
    'unacceptable_bases_are_refused':
        ["TypeError: cannot delete '__bases__' attribute of immutable type 'D'",
         'TypeError: can only assign non-empty tuple to D.__bases__, not ()',
         'TypeError: a __bases__ item causes an inheritance cycle',
         'TypeError: duplicate base class C',
         'TypeError: a __bases__ item causes an inheritance cycle',
         ['C2']],
    'an_mro_conflict_in_a_subclass_is_refused':
        ['TypeError: Cannot create a consistent method resolution order (MRO) for bases MB, MA',
         ['MA', 'MB'],
         ['ME', 'MC', 'MD', 'MA', 'MB', 'object']],
    'a_failing_mro_undoes_the_whole_assignment':
        ['RuntimeError: bozo', True, ['FC']],
    'a_custom_mro_orders_lookup':
        [['object', 'A', 'BC', 'B', 'BD', 'X'], 'A', ['object', 'A', 'BC', 'B', 'BD', 'X']],
    'an_unusable_mro_answer_is_refused':
        ["TypeError: mro() returned base with unsuitable layout ('dict')",
         "TypeError: mro() returned a non-class ('int')",
         "TypeError: 'int' object is not iterable",
         'TypeError: super(type, obj): obj (type Y) is not an instance or subtype of type (Y).'],
    'mro_runs_once_after_the_metaclass_new':
        [1, 0],
    'an_incomplete_class_has_no_mro_yet':
        [[None], ["Cannot extend an incomplete type 'Z'"]],
    'hash_follows_every_assignment_in_mro_order':
        [42,
         314,
         144,
         100,
         "unhashable type: 'PD'",
         144,
         "unhashable type: 'PD'",
         314,
         "unhashable type: 'PD'",
         42,
         "unhashable type: 'PD'",
         'orig'],
    'a_value_stored_before_the_subclass_existed_counts':
        7,
    'an_init_assigned_to_a_secondary_base':
        ['IC', False],
    'an_assigned_getattribute_takes_over_reads':
        [[24, 42],
         ['hello', 24, 42],
         42,
         ['hello', 42],
         "AttributeError: 'PD' object has no attribute 'foo'"],
    'a_getattribute_assigned_to_a_secondary_base':
        ['GC', 'GB', 'GC', 1],
    'a_merged_attribute_leaves_with_its_base':
        ['mixin', 'gone', ['Mixed', 'PB', 'PA', 'object']],
    'reordered_bases_reorder_the_lookup':
        [66, ['RR', 'RQ', 'RP', 'object']],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-52s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
