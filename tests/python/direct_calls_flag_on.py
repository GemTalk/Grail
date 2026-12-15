"""Fixture: the call shapes GRAIL_DIRECT_CALLS broke, found re-measuring #1408.

With the flag on, ``recv.m(args)`` compiles to a direct send, and a receiver
with no such method recovers the miss by loading the attribute and calling it
(object>>___directCallRecover___:args:).  Each check below answered wrongly, or
raised an error no ``except`` could catch, with the flag on -- and right with
it off:

* an int or str subclass instance calling a classmethod
  (``MyInt(5).from_bytes(...)``) or a defaulted override
  (``def bit_length(self, flag=False)``): the boxed value's miss hook handed
  the send to the wrapped value without trying the Python lookup;
* a defaulted @classmethod or @staticmethod override called through a class
  with fewer arguments than it takes: the class side had no fixed-arity entry,
  so the base's built-in ran and the override did not;
* ``__eq__ = object.__eq__`` or ``__eq__ = None`` in a class body: comparing
  the CLASS, or an instance from the left, was read as a call of that
  attribute;
* a decorator that captured ``def h()`` and calls it with no arguments, after
  the class-body store of its wrapper put a dispatcher on ``h``.

DirectCallsTestCase loads it with the flag forced on, on both arms.  Every
check holds under CPython 3.14, which is what makes it evidence.
"""

import functools

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = type(e).__name__ + ': ' + str(e)


# -- int and str subclasses: the boxed value's miss hook ----------------------

class MyInt(int):
    pass


class Tagged(int):
    def bit_length(self, flag=False):
        return ('tagged', flag)


class SubStr(str):
    pass


t('int_classmethod_via_instance', lambda: MyInt(5).from_bytes(b'\x02', 'big'))
t('int_defaulted_override_one_arg', lambda: Tagged(5).bit_length(True))
t('int_defaulted_override_no_arg', lambda: Tagged(5).bit_length())
t('int_builtin_method_still_answers', lambda: MyInt(5).bit_length())
t('str_builtin_method_still_answers', lambda: SubStr('ab').upper())


# -- defaulted classmethod / staticmethod overrides, fewer arguments ----------

calls = []


class D(dict):
    @classmethod
    def fromkeys(cls, iterable, value=None):
        calls.append('D.fromkeys')
        return super().fromkeys(iterable, value)


class S(str):
    @staticmethod
    def maketrans(x, y=None, z=None):
        calls.append('S.maketrans')
        return ('S.maketrans', x, y)


def fromkeys_via(cls):
    return cls.fromkeys('ab')


def maketrans_via(cls):
    return cls.maketrans('ab', 'cd')


t('classmethod_override_fewer_args', lambda: sorted(fromkeys_via(D).items()))
t('staticmethod_override_fewer_args', lambda: maketrans_via(S))
t('overrides_ran', lambda: list(calls))


# -- a protocol dunder assigned in a class body --------------------------------

class EqAssigned:
    __eq__ = object.__eq__
    __hash__ = object.__hash__


class SupEq:
    def __eq__(self, other):
        return True


class EqNone:
    __eq__ = None


t('class_compares_as_a_class', lambda: (EqAssigned == int, EqAssigned == EqAssigned))
t('assigned_eq_is_unchanged', lambda: EqAssigned.__eq__ is object.__eq__)
t('left_operand_decides', lambda: SupEq() == EqNone())
t('class_with_none_eq_compares', lambda: (EqNone == EqNone, EqNone == int))


# -- a decorator that captured a receiverless def ------------------------------

def forward(f):
    @functools.wraps(f)
    def w(*a, **k):
        return f(*a, **k)
    return w


class H:
    @forward
    def h():
        return 'H'


t('decorated_receiverless_def', lambda: H.h())


EXPECTED = {
    'int_classmethod_via_instance': '2',
    'int_defaulted_override_one_arg': "('tagged', True)",
    'int_defaulted_override_no_arg': "('tagged', False)",
    'int_builtin_method_still_answers': '3',
    'str_builtin_method_still_answers': "'AB'",
    'classmethod_override_fewer_args': "[('a', None), ('b', None)]",
    'staticmethod_override_fewer_args': "('S.maketrans', 'ab', 'cd')",
    'overrides_ran': "['D.fromkeys', 'S.maketrans']",
    'class_compares_as_a_class': '(False, True)',
    'assigned_eq_is_unchanged': 'True',
    'left_operand_decides': 'True',
    'class_with_none_eq_compares': '(True, False)',
    'decorated_receiverless_def': "'H'",
}


def mismatches():
    return sorted(k for k in EXPECTED if r.get(k) != EXPECTED[k])


SUMMARY = '%d checks, %d disagreeing %r' % (len(EXPECTED), len(mismatches()), mismatches())


if __name__ == '__main__':
    for name in sorted(EXPECTED):
        print('%-4s %s %s' % ('OK' if r.get(name) == EXPECTED[name] else 'FAIL', name, r.get(name)))
