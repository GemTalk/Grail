# An enum's members are made in the order its class body BOUND their names --
# the insertion order of the class namespace, which EnumType.__new__ walks.
#
#     class P(Enum):
#         vars()['a'] = 1
#         b = 1
#
# is ``[P.a]`` in CPython: ``a`` comes first, so ``b`` is its alias.  Grail made
# its members from the plain assignments first and only then from every name
# bound some other way -- through vars()/locals(), under a class-body ``if``,
# ``try``, ``with`` or ``for`` -- so it answered ``[P.b]`` (#2325).  The order
# decides which of two equal values is the member, so a name bound that way
# could even be swallowed by a LATER alias of it: ``x = 1; locals()['y'] = 2;
# z = 3; w = 2`` had no y at all, and an auto() written through vars() was
# listed after the plain ones.
#
# Each check reads all three views of the order: iteration, __members__
# (aliases included, where they were written) and _member_names_.

import contextlib
from datetime import timedelta
from enum import (Enum, EnumType, Flag, IntEnum, IntFlag, StrEnum, auto,
                  member, nonmember)

r = {}


def order(E):
    return repr(([m.name for m in E], list(E.__members__),
                 list(E._member_names_)))


# --- the issue's shape, and the alias that used to win ------------------------------


class Issue(Enum):
    vars()['a'] = 1
    b = 1


r['vars_member_before_alias'] = order(Issue)
r['alias_identity'] = repr(Issue.a is Issue.b)


class LaterAlias(Enum):
    x = 1
    locals()['y'] = 2
    z = 3
    w = 2


r['locals_member_not_swallowed'] = order(LaterAlias)

# --- auto() through vars() is numbered, and listed, where it stands ------------------


class Autos(Enum):
    first = auto()
    vars()['second'] = auto()
    third = auto()


r['auto_through_vars'] = order(Autos)
r['auto_through_vars_values'] = repr([m.value for m in Autos])

# --- descriptors and dunders between members change nothing ---------------------------


class Mixed(Enum):
    def meth(self):
        return 1
    __doc__ = 'doc'
    vars()['p'] = 5
    prop = property(lambda s: 1)
    q = 6
    r = 5


r['descriptors_and_dunders_between'] = order(Mixed)

# --- the compound statements: a binding inside one is a binding where it stands -------


class Compound(Enum):
    try:
        a = 1
    except Exception:
        pass
    b = 1
    with contextlib.nullcontext():
        c = 2
    d = 2
    for e in (3,):
        pass
    f = 3


r['try_with_for_bindings'] = order(Compound)


class Branch(Enum):
    vars()['a'] = 1
    if True:
        b = 1
    c = 2


r['if_branch_after_vars'] = order(Branch)

# --- _ignore_ scaffolding: test_enum's Period, whose OneDay is day_1's alias -----------


class Period(timedelta, Enum):
    _ignore_ = 'Period i'
    Period = vars()
    for i in range(3):
        Period['day_%d' % i] = i
    OneDay = day_1
    week = 7


r['ignore_loop_then_alias'] = order(Period)
r['ignore_loop_alias_identity'] = repr(Period.OneDay is Period.day_1)

# --- chained assignment, member() / nonmember(), _order_ ------------------------------


class Chained(Enum):
    x = y = 1
    vars()['z'] = 2
    w = 2


r['chained_then_vars'] = order(Chained)


class Markers(Enum):
    vars()['a'] = member(lambda: 1)
    n = nonmember(5)
    b = 2
    vars()['c'] = 3

    @member
    def d(self):
        return 4


r['member_nonmember_markers'] = order(Markers)


class Ordered(Enum):
    _order_ = 'a b'
    vars()['a'] = 1
    b = 2


r['order_check_sees_body_order'] = order(Ordered)

# --- every enum flavour ---------------------------------------------------------------


class F(Flag):
    vars()['A'] = 1
    B = 2
    C = 1


r['flag'] = order(F)


class FA(Flag):
    vars()['A'] = auto()
    B = auto()
    vars()['C'] = auto()
    AB = 3


r['flag_auto'] = order(FA)
r['flag_auto_values'] = repr([m.value for m in FA])


class IE(IntEnum):
    vars()['a'] = 1
    b = 1
    c = 2


r['int_enum'] = order(IE)


class IF(IntFlag):
    vars()['a'] = 1
    b = 1
    c = 2


r['int_flag'] = order(IF)


class SE(StrEnum):
    vars()['a'] = 'x'
    b = 'x'
    c = 'y'


r['str_enum'] = order(SE)


class IntMixin(int, Enum):
    vars()['a'] = auto()
    b = auto()
    vars()['c'] = 1


r['int_mixin_auto'] = order(IntMixin)
r['int_mixin_auto_values'] = repr([m.value for m in IntMixin])

# --- a metaclass adding to the namespace: its entry comes after the body's ------------


class ExtraMeta(EnumType):
    def __new__(mcls, name, bases, classdict, **kw):
        classdict['extra'] = 99
        return super().__new__(mcls, name, bases, classdict, **kw)


class WithMeta(Enum, metaclass=ExtraMeta):
    vars()['a'] = 1
    b = 1
    c = 2


r['metaclass_extra_after_body'] = order(WithMeta)

# --- the functional API is unchanged: its order is the list's -------------------------

Functional = Enum('Functional', [('b', 1), ('a', 1), ('c', 2)])
r['functional_api'] = order(Functional)

# --- function-local enums --------------------------------------------------------------


def local_enums():
    class P(Enum):
        vars()['a'] = 1
        b = 1

    class Q(Flag):
        x = 1
        vars()['y'] = 2
        z = 4

    class LI(IntEnum):
        if True:
            p = 1
        q = 1
        vars()['r'] = 2
        s = 2

    return order(P), order(Q), order(LI)


r['local_enum'], r['local_flag'], r['local_int_enum'] = local_enums()


# --- _generate_next_value_ must come before every member that needs it ----------------
# CPython refuses a class-body generator defined after an auto() it would have had
# to number.  The check asked the codegen's list of statement targets for the
# position, which has no entry for a member bound through vars() or under an
# ``if``, so those went unchecked and were numbered by the later generator.


def gnv_outcome(make):
    try:
        E = make()
    except TypeError as e:
        return 'TypeError: %s' % e
    return repr([(m.name, m.value) for m in E])


def _gnv_plain():
    class C(Enum):
        red = auto()

        def _generate_next_value_(name, start, count, last):
            return name
    return C


def _gnv_after_vars_member():
    class C(Enum):
        vars()['red'] = auto()

        def _generate_next_value_(name, start, count, last):
            return name
        blue = auto()
    return C


def _gnv_after_if_member():
    class C(Enum):
        if True:
            red = auto()

        def _generate_next_value_(name, start, count, last):
            return name
    return C


def _gnv_after_mixin_vars_member():
    class C(int, Enum):
        vars()['a'] = auto()

        def _generate_next_value_(name, start, count, last):
            return 7
    return C


def _gnv_before_members():
    class C(Enum):
        def _generate_next_value_(name, start, count, last):
            return name
        vars()['red'] = auto()
        if True:
            blue = auto()
    return C


def _gnv_preset_auto():
    # test_enum's test_auto_order_wierd: red's value was supplied outside the
    # body, so the generator was never needed for it.
    weird = auto()
    weird.value = 'path'

    class C(Enum):
        red = weird

        def _generate_next_value_(name, start, count, last):
            return name
        blue = auto()
    return C


r['gnv_plain'] = gnv_outcome(_gnv_plain)
r['gnv_after_vars_member'] = gnv_outcome(_gnv_after_vars_member)
r['gnv_after_if_member'] = gnv_outcome(_gnv_after_if_member)
r['gnv_after_mixin_vars_member'] = gnv_outcome(_gnv_after_mixin_vars_member)
r['gnv_before_members'] = gnv_outcome(_gnv_before_members)
r['gnv_preset_auto'] = gnv_outcome(_gnv_preset_auto)


EXPECTED = {
    'alias_identity': 'True',
    'auto_through_vars': "(['first', 'second', 'third'], ['first', 'second', 'third'], ['first', 'second', 'third'])",
    'auto_through_vars_values': '[1, 2, 3]',
    'chained_then_vars': "(['x', 'z'], ['x', 'y', 'z', 'w'], ['x', 'z'])",
    'descriptors_and_dunders_between': "(['p', 'q'], ['p', 'q', 'r'], ['p', 'q'])",
    'flag': "(['A', 'B'], ['A', 'B', 'C'], ['A', 'B'])",
    'flag_auto': "(['A', 'B', 'C'], ['A', 'B', 'C', 'AB'], ['A', 'B', 'C'])",
    'flag_auto_values': '[1, 2, 4]',
    'functional_api': "(['b', 'c'], ['b', 'a', 'c'], ['b', 'c'])",
    'gnv_after_if_member': 'TypeError: _generate_next_value_ must be defined before members',
    'gnv_after_mixin_vars_member': 'TypeError: _generate_next_value_ must be defined before members',
    'gnv_after_vars_member': 'TypeError: _generate_next_value_ must be defined before members',
    'gnv_before_members': "[('red', 'red'), ('blue', 'blue')]",
    'gnv_plain': 'TypeError: _generate_next_value_ must be defined before members',
    'gnv_preset_auto': "[('red', 'path'), ('blue', 'blue')]",
    'if_branch_after_vars': "(['a', 'c'], ['a', 'b', 'c'], ['a', 'c'])",
    'ignore_loop_alias_identity': 'True',
    'ignore_loop_then_alias': "(['day_0', 'day_1', 'day_2', 'week'], ['day_0', 'day_1', 'day_2', 'OneDay', 'week'], ['day_0', 'day_1', 'day_2', 'week'])",
    'int_enum': "(['a', 'c'], ['a', 'b', 'c'], ['a', 'c'])",
    'int_flag': "(['a', 'c'], ['a', 'b', 'c'], ['a', 'c'])",
    'int_mixin_auto': "(['a', 'b'], ['a', 'b', 'c'], ['a', 'b'])",
    'int_mixin_auto_values': '[1, 2]',
    'local_enum': "(['a'], ['a', 'b'], ['a'])",
    'local_flag': "(['x', 'y', 'z'], ['x', 'y', 'z'], ['x', 'y', 'z'])",
    'local_int_enum': "(['p', 'r'], ['p', 'q', 'r', 's'], ['p', 'r'])",
    'locals_member_not_swallowed': "(['x', 'y', 'z'], ['x', 'y', 'z', 'w'], ['x', 'y', 'z'])",
    'member_nonmember_markers': "(['a', 'b', 'c', 'd'], ['a', 'b', 'c', 'd'], ['a', 'b', 'c', 'd'])",
    'metaclass_extra_after_body': "(['a', 'c', 'extra'], ['a', 'b', 'c', 'extra'], ['a', 'c', 'extra'])",
    'order_check_sees_body_order': "(['a', 'b'], ['a', 'b'], ['a', 'b'])",
    'str_enum': "(['a', 'c'], ['a', 'b', 'c'], ['a', 'c'])",
    'try_with_for_bindings': "(['a', 'c', 'e'], ['a', 'b', 'c', 'd', 'e', 'f'], ['a', 'c', 'e'])",
    'vars_member_before_alias': "(['a'], ['a', 'b'], ['a'])",
}


if __name__ == '__main__':
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-34s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))
