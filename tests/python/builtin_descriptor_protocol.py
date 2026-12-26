"""A built-in method descriptor binds, and its type's __get__ and __call__ work.

* A classmethod_descriptor stored on a class -- ``vars(dict)['fromkeys']'' --
  binds to the CLASS, whether it is read off the class, read through an
  instance, or found by a call: ``C()(keys, v)'' with it as ``__call__'' is
  ``C.fromkeys(keys, v)''.  Grail called it unbound on a call and answered it
  unbound off the class, so both took their first argument for the class.
* ``types.MethodDescriptorType.__get__(str.join, ':', str)'' and the other
  built-in callable types' ``__get__'' and ``__call__'', read off the TYPE and
  handed the instance, bind or call it.  Grail's stand-ins for those types
  raised, so inspect.signature() of an instance whose ``__call__'' is
  ``str.join'' or ``int.__pow__'' raised too.
* Each refuses an argument that is not one of its instances, as CPython's do.

test_inspect's test_signature_on_callable_objects: its ClassMethodDescriptorType,
WrapperDescriptorType and MethodDescriptorType subtests, including the
signature of ``str.join'' bound to an instance of a str subclass, which was
``()'' until the text-signature lookup followed the mro (#3104).

Not covered, because Grail still differs: a ``__slots__`` entry named for a
dunder (``__slots__ = '__call__'``) is not used by the implicit protocol
(#3167).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys
import types

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def message(f):
    """The message f raises, or its answer."""
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def answer_and_type(f):
    """f's answer and the name of its type, or its exception's type name."""
    def both():
        v = f()
        return [v, type(v).__name__]
    return outcome(both)


fromkeys = vars(dict)['fromkeys']
from_bytes = vars(int)['from_bytes']


# --- a classmethod_descriptor as __call__ ----------------------------------

class DictCall(dict):
    __call__ = fromkeys


class IntCall(int):
    __call__ = from_bytes


r['call: __call__ = vars(dict)["fromkeys"]'] = answer_and_type(
    lambda: DictCall()([1, 2], 3))
r['call: __call__ = vars(int)["from_bytes"]'] = answer_and_type(
    lambda: IntCall()(b'\x01', 'big'))
r['call: through __call__ read off the instance'] = answer_and_type(
    lambda: DictCall().__call__([1], 2))


# --- a classmethod_descriptor as an ordinary class attribute ---------------

class DictAttr(dict):
    fk = fromkeys


class NotADict:
    fk = fromkeys


r['class read: binds to the class'] = answer_and_type(lambda: DictAttr.fk([1], 2))
r['class read: __self__ is the class'] = outcome(lambda: DictAttr.fk.__self__ is DictAttr)
r['instance read: binds to the class'] = answer_and_type(lambda: DictAttr().fk([1], 2))
r['class read: a class that is no dict'] = outcome(lambda: NotADict.fk)
r['instance read: a class that is no dict'] = outcome(lambda: NotADict().fk)


# --- __get__ and __call__ read off the type --------------------------------

def plain(x):
    return ('plain', x)


r['classmethod_descriptor: __get__ off the type'] = answer_and_type(
    lambda: type(fromkeys).__get__(fromkeys, DictAttr(), DictAttr)([1]))
r['classmethod_descriptor: __call__ off the type'] = answer_and_type(
    lambda: types.ClassMethodDescriptorType.__call__(fromkeys, DictAttr, [1]))
r['method_descriptor: __get__ off the type'] = outcome(
    lambda: types.MethodDescriptorType.__get__(str.join, ':', str)(['a', 'b']))
r['method_descriptor: __call__ off the type'] = outcome(
    lambda: types.MethodDescriptorType.__call__(str.join, ':', ['a', 'b']))
r['wrapper_descriptor: __get__ off the type'] = outcome(
    lambda: types.WrapperDescriptorType.__get__(int.__pow__, 2, int)(3))
r['wrapper_descriptor: __call__ off the type'] = outcome(
    lambda: types.WrapperDescriptorType.__call__(int.__pow__, 2, 3))
r['method-wrapper: __call__ off the type'] = outcome(
    lambda: types.MethodWrapperType.__call__((2).__pow__, 3))
r['builtin_function_or_method: __call__ off the type'] = outcome(
    lambda: types.BuiltinFunctionType.__call__(len, [1, 2]))
r['function: __call__ off the type'] = outcome(
    lambda: types.FunctionType.__call__(plain, 1))
r['__get__(None, None) off the type'] = [
    outcome(lambda: types.ClassMethodDescriptorType.__get__(fromkeys, None, None)),
    outcome(lambda: types.MethodDescriptorType.__get__(str.join, None, None))]


# --- what each refuses -----------------------------------------------------

r['refused: classmethod_descriptor.__get__ of an int'] = message(
    lambda: types.ClassMethodDescriptorType.__get__(42, None, int))
r['refused: method_descriptor.__call__ of an int'] = message(
    lambda: types.MethodDescriptorType.__call__(42))
r['refused: the others, handed an int'] = [
    outcome(lambda: types.WrapperDescriptorType.__get__(42, 1, int)),
    outcome(lambda: types.WrapperDescriptorType.__call__(42)),
    outcome(lambda: types.MethodWrapperType.__call__(42)),
    outcome(lambda: types.ClassMethodDescriptorType.__call__(42)),
    outcome(lambda: types.BuiltinFunctionType.__call__(42)),
    outcome(lambda: types.FunctionType.__call__(42))]


# --- inspect.signature of a callable instance ------------------------------

class StrCall(str):
    __call__ = str.join


class PowCall(int):
    __call__ = int.__pow__


def same_signature(obj, reference):
    return outcome(lambda: str(inspect.signature(obj)) == str(inspect.signature(reference)))


r['callable instance: __call__ = str.join'] = outcome(lambda: StrCall(':')(['a', 'bc']))
r['callable instance: signature, __call__ = str.join'] = outcome(
    lambda: str(inspect.signature(StrCall(':'))))
r['callable instance: __call__ = int.__pow__'] = [
    outcome(lambda: PowCall(2)(3)),
    same_signature(PowCall(), (0).__pow__)]
r['callable instance: __call__ = vars(dict)["fromkeys"]'] = same_signature(
    DictCall(), dict.fromkeys)


EXPECTED = {
    '__get__(None, None) off the type': ['TypeError', 'TypeError'],
    'builtin_function_or_method: __call__ off the type': 2,
    'call: __call__ = vars(dict)["fromkeys"]': [{1: 3, 2: 3}, 'DictCall'],
    'call: __call__ = vars(int)["from_bytes"]': [1, 'IntCall'],
    'call: through __call__ read off the instance': [{1: 2}, 'DictCall'],
    'callable instance: __call__ = int.__pow__': [8, True],
    'callable instance: __call__ = str.join': 'a:bc',
    'callable instance: __call__ = vars(dict)["fromkeys"]': True,
    'callable instance: signature, __call__ = str.join': '(iterable, /)',
    'class read: __self__ is the class': True,
    'class read: a class that is no dict': 'TypeError',
    'class read: binds to the class': [{1: 2}, 'DictAttr'],
    'classmethod_descriptor: __call__ off the type': [{1: None}, 'DictAttr'],
    'classmethod_descriptor: __get__ off the type': [{1: None}, 'DictAttr'],
    'function: __call__ off the type': ('plain', 1),
    'instance read: a class that is no dict': 'TypeError',
    'instance read: binds to the class': [{1: 2}, 'DictAttr'],
    'method-wrapper: __call__ off the type': 8,
    'method_descriptor: __call__ off the type': 'a:b',
    'method_descriptor: __get__ off the type': 'a:b',
    'refused: classmethod_descriptor.__get__ of an int': "TypeError: descriptor '__get__' requires a 'classmethod_descriptor' object but received a 'int'",
    'refused: method_descriptor.__call__ of an int': "TypeError: descriptor '__call__' requires a 'method_descriptor' object but received a 'int'",
    'refused: the others, handed an int': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'TypeError', 'TypeError'],
    'wrapper_descriptor: __call__ off the type': 8,
    'wrapper_descriptor: __get__ off the type': 8,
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
