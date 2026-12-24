"""inspect.signature honours an explicit ``__signature__`` as CPython does.

* A ``__signature__`` that is neither None nor a Signature is a TypeError,
  not a reason to look further.  Grail ignored it and answered the
  function's own signature (test_inspect's test_custom_getattr sets it to
  42).
* A ``__signature__`` of None means "not set": the object's own signature
  is answered.
* The ``__wrapped__`` walk stops at an object that has a ``__signature__``,
  whatever its value.  Grail stopped only at a Signature, so a functools.wraps
  wrapper with ``__signature__ = None`` reported the wrapped function's
  parameters, and one with 42 reported them too, where CPython raises.
* The attribute is read the ordinary way, so a class attribute, an
  instance's property and a metaclass's property each count, and a property
  that raises AttributeError counts as absent.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import enum
import functools
import inspect
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def sig(obj, **kw):
    return outcome(lambda: str(inspect.signature(obj, **kw)))


def given():
    """A signature no Python def in this file has."""
    return inspect.Signature([
        inspect.Parameter('given', inspect.Parameter.POSITIONAL_ONLY)])


# --- on a function -----------------------------------------------------------

def f42(a, b=1):
    pass
f42.__signature__ = 42

def fstr(a, b=1):
    pass
fstr.__signature__ = '(x)'

def fnone(a, b=1):
    pass
fnone.__signature__ = None

def fsig(a, b=1):
    pass
fsig.__signature__ = given()

r['function: __signature__ = 42'] = sig(f42)
r['function: __signature__ is a str'] = sig(fstr)
r['function: __signature__ = None'] = sig(fnone)
r['function: __signature__ is a Signature'] = sig(fsig)
r['Signature.from_callable: __signature__ = 42'] = outcome(
    lambda: str(inspect.Signature.from_callable(f42)))


# --- on a functools.wraps wrapper ------------------------------------------

def wrapped(a, b=1):
    pass


def wrapper_with(value):
    @functools.wraps(wrapped)
    def wrapper(*args, **kwargs):
        return wrapped(*args, **kwargs)
    wrapper.__signature__ = value
    return wrapper


r['wrapper: no __signature__ of its own'] = sig(functools.wraps(wrapped)(
    lambda *args, **kwargs: None))
r['wrapper: __signature__ = 42'] = sig(wrapper_with(42))
r['wrapper: __signature__ = None'] = sig(wrapper_with(None))
r['wrapper: __signature__ is a Signature'] = sig(wrapper_with(given()))
r['wrapper: __signature__ = 42, follow_wrapped=False'] = sig(
    wrapper_with(42), follow_wrapped=False)


# --- on a class and its instances ------------------------------------------

class ClassAttr42:
    __signature__ = 42
    def __init__(self, x):
        pass
    def __call__(self, y):
        pass


class ClassAttrSig:
    __signature__ = given()
    def __init__(self, x):
        pass


class PropertySig:
    @property
    def __signature__(self):
        return given()
    def __call__(self, y):
        pass


class PropertyRaises:
    @property
    def __signature__(self):
        raise AttributeError('__signature__')
    def __call__(self, y):
        pass


r['class: __signature__ = 42'] = sig(ClassAttr42)
r['class: __signature__ is a Signature'] = sig(ClassAttrSig)
r['instance: class attribute __signature__ = 42'] = sig(ClassAttr42(0))
r['instance: property answering a Signature'] = sig(PropertySig())
r['instance: property raising AttributeError'] = sig(PropertyRaises())


class Method42:
    def m(self, a):
        pass
Method42.__dict__['m'].__signature__ = 42

r['bound method: its function has __signature__ = 42'] = sig(Method42().m)


# --- on a metaclass --------------------------------------------------------

class Meta(type):
    @property
    def __signature__(cls):
        return given()


class Made(metaclass=Meta):
    def __init__(self, x):
        pass


r['metaclass property: signature of the metaclass'] = sig(Meta)
r['metaclass property: signature of its class'] = sig(Made)


# --- enum, whose metaclass has a __signature__ property --------------------

class Color(enum.Enum):
    RED = 1


class NoMembers(enum.Enum):
    pass


r['enum: Enum, a member-less subclass, a subclass with members'] = [
    sig(enum.Enum), sig(NoMembers), sig(Color)]


EXPECTED = {
    'Signature.from_callable: __signature__ = 42': 'TypeError',
    'bound method: its function has __signature__ = 42': 'TypeError',
    'class: __signature__ = 42': 'TypeError',
    'class: __signature__ is a Signature': '(given, /)',
    'enum: Enum, a member-less subclass, a subclass with members': ['(new_class_name, /, names, *, module=None, qualname=None, type=None, start=1, boundary=None)', '(new_class_name, /, names, *, module=None, qualname=None, type=None, start=1, boundary=None)', '(*values)'],
    'function: __signature__ = 42': 'TypeError',
    'function: __signature__ = None': '(a, b=1)',
    'function: __signature__ is a Signature': '(given, /)',
    'function: __signature__ is a str': 'TypeError',
    'instance: class attribute __signature__ = 42': 'TypeError',
    'instance: property answering a Signature': '(given, /)',
    'instance: property raising AttributeError': '(y)',
    'metaclass property: signature of its class': '(given, /)',
    'metaclass property: signature of the metaclass': 'TypeError',
    'wrapper: __signature__ = 42': 'TypeError',
    'wrapper: __signature__ = 42, follow_wrapped=False': 'TypeError',
    'wrapper: __signature__ = None': '(*args, **kwargs)',
    'wrapper: __signature__ is a Signature': '(given, /)',
    'wrapper: no __signature__ of its own': '(a, b=1)',
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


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
