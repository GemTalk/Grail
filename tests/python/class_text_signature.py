"""A class's ``__text_signature__`` is the signature its docstring opens with.

CPython's ``type`` has a getset, ``__text_signature__``, that reads a class's
docstring (_PyType_GetTextSignatureFromInternalDoc): when it begins with the
class's own name and an open parenthesis, and runs to ``)\\n--\\n\\n`` with no
blank line before it, the part in parentheses is the signature.  That holds
for any class, one written in Python included, and inspect.signature of a
class with neither ``__new__`` nor ``__init__`` of its own reads the first
base that has one, with that base's module's names (test_inspect
test_base_class_have_text_signature).  Grail's classes had no such attribute.

The getset is a data descriptor on type, so the class's own namespace does not
change what the class answers, only what its instances find; it cannot be set
or deleted; and ``type.__dict__`` holds it.

Not checked, because Grail differs in docstrings it does not have: CPython
reads the docstring the class was CREATED with, so reassigning ``__doc__``
later changes nothing, and a built-in type's signature lives in its C
docstring (``list.__text_signature__`` is ``'(iterable=(), /)'``).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys

r = {}

SIZE = 77


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def message(f):
    """The message of the exception f raises, or what it answered instead."""
    try:
        return f()
    except Exception as e:
        return str(e)


def sig(c):
    """str(inspect.signature(c)), or its exception's type name."""
    return outcome(lambda: str(inspect.signature(c)))


class A:
    "A(x, y=2)\n--\n\nDoc."


class Sub(A):
    pass


class Empty:
    "Empty()\n--\n\n"


class Nodoc:
    pass


class OtherName:
    "A(x)\n--\n\n"


class BlankFirst:
    "BlankFirst(a)\nmore\n\nno marker"


class BlankBeforeMarker:
    "BlankBeforeMarker(a)\n\n--\n\n"


class NoParen:
    "NoParen is a class.\n--\n\n"


class Outer:
    class Inner:
        "Inner(k)\n--\n\n"


class Meta(type):
    "Meta(name, bases, ns)\n--\n\n"


class WithMeta(metaclass=Meta):
    "WithMeta(w)\n--\n\n"


class Holds:
    "Holds(z)\n--\n\n"
    __text_signature__ = '(q)'


class Reader:
    "Reader(raw, size=SIZE)\n--\n\nReads."


class MyReader(Reader):
    """my reader."""


class OwnInit:
    "OwnInit(a, b)\n--\n\n"
    def __init__(self, c):
        pass


r['parsed'] = outcome(lambda: [A.__text_signature__, Empty.__text_signature__,
                               Outer.Inner.__text_signature__])
r['none'] = outcome(lambda: [
    Sub.__text_signature__, Nodoc.__text_signature__,
    OtherName.__text_signature__, BlankFirst.__text_signature__,
    BlankBeforeMarker.__text_signature__, NoParen.__text_signature__,
    type.__text_signature__])
r['a metaclass and its class'] = outcome(lambda: [Meta.__text_signature__,
                                                  WithMeta.__text_signature__])
r['the docstring is unchanged'] = A.__doc__
r['a computed name'] = outcome(lambda: getattr(A, ''.join(['__text_', 'signature__'])))
r['not on instances'] = [hasattr(A(), '__text_signature__'),
                         hasattr(Sub(), '__text_signature__')]
r['the namespace does not change it'] = outcome(lambda: [
    Holds.__text_signature__, Holds().__text_signature__,
    Holds.__dict__['__text_signature__']])
r["type's getset"] = outcome(lambda: [
    '__text_signature__' in A.__dict__,
    '__text_signature__' in type.__dict__,
    type(type.__dict__['__text_signature__']).__name__,
    type.__dict__['__text_signature__'].__get__(A),
    type.__dict__['__text_signature__'].__get__(Nodoc)])


def assign():
    A.__text_signature__ = '(nope)'


def delete():
    del A.__text_signature__


r['set and delete are refused'] = [message(assign), message(delete),
                                   outcome(lambda: A.__text_signature__)]
r['inspect.signature'] = [sig(A), sig(Sub), sig(Empty), sig(Outer.Inner),
                          sig(WithMeta)]
r["a base's names come from its module"] = sig(MyReader)
r['an own __init__ wins'] = sig(OwnInit)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    "a base's names come from its module": '(raw, size=77)',
    'a computed name': '(x, y=2)',
    'a metaclass and its class': ['(name, bases, ns)', '(w)'],
    'an own __init__ wins': '(c)',
    'inspect.signature': ['(x, y=2)', '(x, y=2)', '()', '(k)', '(w)'],
    'none': [None, None, None, None, None, None, None],
    'not on instances': [False, False],
    'parsed': ['(x, y=2)', '()', '(k)'],
    'set and delete are refused': ["attribute '__text_signature__' of 'type' objects is not writable", "attribute '__text_signature__' of 'type' objects is not writable", '(x, y=2)'],
    'the docstring is unchanged': 'A(x, y=2)\n--\n\nDoc.',
    'the namespace does not change it': ['(z)', '(q)', '(q)'],
    "type's getset": [False, True, 'getset_descriptor', '(x, y=2)', None],
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
