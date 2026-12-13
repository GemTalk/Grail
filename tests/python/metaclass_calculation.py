"""Fixture: which metaclass builds a class (_PyType_CalculateMetaclass).

CPython's __build_class__ starts at the ``metaclass='' keyword -- or
type(bases[0]) -- and, when that is a class, takes the most derived of it and
every base's type; two that are unrelated are a TypeError.  type.__new__
asks the same question for ``type(name, bases, ns)'' and ``M(name, bases,
ns)''.

Grail never refused a conflict (test_descr test_errors), recorded the bare
keyword even when a base's metaclass was more derived, so ``class D(C,
metaclass=type)'' over a C of BMeta never ran BMeta (test_descr
test_metaclass).  A __prepare__ entry that a base also held was taken for
one the class already had and never stored.

What is NOT here: a ``metaclass='' that is a class but no type.  CPython
calls it, and refuses it beside a base; Grail still ignores it, because its
vendored django and jinja2 rewrote their metaclasses as plain classes and
depend on that.  Nor may a metaclass Grail declares in Smalltalk (EnumType)
or its Python subclasses read as a conflict -- the last check.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import enum

r = {}


def outcome(build):
    try:
        return build()
    except TypeError as e:
        return 'TypeError: %s' % e


class M1(type):
    pass


class M2(type):
    pass


class A1(metaclass=M1):
    pass


class A2(metaclass=M2):
    pass


def statement():
    class B(A1, A2):
        pass
    return B


def statement_with_keyword():
    class B(A1, metaclass=M2):
        pass
    return B


r['a_conflict_is_refused'] = [
    outcome(statement), outcome(statement_with_keyword),
    outcome(lambda: type('B', (A1, A2), {})), outcome(lambda: M1('B', (A1, A2), {}))]


class M3(M1):
    pass


class A3(metaclass=M3):
    pass


def related():
    class B(A1, A3):
        pass
    return type(B).__name__


r['a_more_derived_metaclass_is_no_conflict'] = [
    related(), type(type('B', (A3, A1), {})).__name__]

log = []


class AMeta(type):
    def __new__(mcls, name, bases, ns):
        log.append('AMeta.__new__')
        return super().__new__(mcls, name, bases, ns)

    @classmethod
    def __prepare__(mcls, name, bases):
        log.append('AMeta.__prepare__')
        return {}


class BMeta(AMeta):
    def __new__(mcls, name, bases, ns):
        log.append('BMeta.__new__')
        return super().__new__(mcls, name, bases, ns)

    @classmethod
    def __prepare__(mcls, name, bases):
        ns = super().__prepare__(name, bases)
        ns['BMeta_was_here'] = True
        log.append('BMeta.__prepare__')
        return ns


class A(metaclass=AMeta):
    pass


class B(metaclass=BMeta):
    pass


def built(make):
    log.clear()
    cls = make()
    return [type(cls).__name__, list(log), 'BMeta_was_here' in cls.__dict__]


def two_bases():
    class C(A, B):
        pass
    return C


def inherited():
    class C(B):
        pass
    return C


def keyword_type():
    class D(B, metaclass=type):
        pass
    return D


def keyword_less_derived():
    class E(B, metaclass=AMeta):
        pass
    return E


calls = ['AMeta.__prepare__', 'BMeta.__prepare__', 'BMeta.__new__', 'AMeta.__new__']
r['the_most_derived_metaclass_builds_it'] = [
    built(two_bases), built(inherited), built(keyword_type), built(keyword_less_derived)]


class IDEnumMeta(enum.EnumType):
    pass


def enum_metaclass_keyword():
    class IDEnum(enum.StrEnum, metaclass=IDEnumMeta):
        A = 'a'
    return [issubclass(type(IDEnum), enum.EnumType), IDEnum.A.value]


r['an_enum_metaclass_subclass_is_no_conflict'] = enum_metaclass_keyword()

CONFLICT = ('TypeError: metaclass conflict: the metaclass of a derived class must be '
            'a (non-strict) subclass of the metaclasses of all its bases')
EXPECTED = {
    'a_conflict_is_refused': [CONFLICT] * 4,
    'a_more_derived_metaclass_is_no_conflict': ['M3', 'M3'],
    'the_most_derived_metaclass_builds_it': [['BMeta', calls, True]] * 4,
    'an_enum_metaclass_subclass_is_no_conflict': [True, 'a'],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-40s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
