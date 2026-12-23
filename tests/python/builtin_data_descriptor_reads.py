"""A built-in type's struct members and getsets read off the class as
CPython's member and getset descriptors.

``range.start``, ``slice.start``, ``property.fget``, ``StopIteration.value``,
``OSError.errno`` and the other exceptions' fields are PyMemberDefs in
CPython, and ``BaseException.args`` a PyGetSetDef: a class read answers a
``member_descriptor`` or ``getset_descriptor``, which is data.  Grail answered
a ``method_descriptor``, which pydoc and inspect call a method:
``help(range.start)`` printed ``start() unbound builtins.range method`` where
CPython prints ``start`` (test_pydoc's TestDescriptions test_member_descriptor
and test_getset_descriptor).

The descriptor reaches the instance through its own store, so one CPython
lets a caller set (``OSError.errno``, ``BaseException.args``) sets, and one it
does not (``range.start``) refuses with the instance's own message.  A
subclass reads its base's (``FileNotFoundError.errno is OSError.errno``), and
each type's ``__dict__`` holds its own, as UnicodeDecodeError's does though
Grail implements them on UnicodeError.

Checked as CONTROLS, already right and kept that way: int's, float's and
complex's, a Python subclass whose property shadows a member, ``super()``
reads, and copy and pickle of the exceptions.

Not checked, because Grail's classes do not have them yet: memoryview's
getsets, SyntaxError's members, ``ImportError.msg``,
``OSError.characters_written`` and the structseq types' members.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import copy
import inspect
import pickle
import pydoc
import sys

SPECS = [
    (range, ['start', 'stop', 'step']),
    (slice, ['start', 'stop', 'step']),
    (property, ['fget', 'fset', 'fdel']),
    (BaseException, ['args']),
    (BaseExceptionGroup, ['message', 'exceptions']),
    (StopIteration, ['value']),
    (SystemExit, ['code']),
    (ImportError, ['name', 'path', 'name_from']),
    (OSError, ['errno', 'strerror', 'filename', 'filename2']),
    (NameError, ['name']),
    (AttributeError, ['name', 'obj']),
    (UnicodeEncodeError, ['encoding', 'object', 'start', 'end', 'reason']),
    (UnicodeDecodeError, ['encoding', 'object', 'start', 'end', 'reason']),
    (UnicodeTranslateError, ['encoding', 'object', 'start', 'end', 'reason']),
    # Controls: already CPython's kinds before this change.
    (int, ['real', 'imag', 'numerator', 'denominator']),
    (float, ['real', 'imag']),
    (complex, ['real', 'imag']),
]


def outcome(call):
    try:
        result = call()
        return 'ok' if result is None else repr(result)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def entry(cls, name):
    try:
        d = cls.__dict__[name]
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return [type(d).__name__, d is getattr(cls, name), d.__objclass__ is cls,
            d.__name__, d.__qualname__, d.__doc__, repr(d),
            inspect.isdatadescriptor(d), inspect.isroutine(d),
            inspect.ismemberdescriptor(d), inspect.isgetsetdescriptor(d)]


def summary_line(o):
    # test_pydoc's TestDescriptions._get_summary_line.
    return pydoc.plain(pydoc.render_doc(o)).split('\n')[2]


def home(cls, names):
    return sorted((a.name, a.kind, a.defining_class.__name__)
                  for a in inspect.classify_class_attrs(cls) if a.name in names)


def _results():
    r = {}
    for cls, names in SPECS:
        r['entries of ' + cls.__name__] = [entry(cls, n) for n in names]

    r['a subclass reads its base member'] = [
        FileNotFoundError.errno is OSError.errno,
        FileNotFoundError.errno.__objclass__.__name__,
        ModuleNotFoundError.name.__objclass__.__name__,
        ExceptionGroup.message.__objclass__.__name__,
        Exception.args is BaseException.args,
        'errno' in vars(FileNotFoundError),
        'args' in vars(Exception),
    ]

    class OwnErrno(OSError):
        @property
        def errno(self):
            return 'own'

    class Plain(OSError):
        pass

    class WithArgs(Exception):
        def __init__(self, *a):
            super().__init__(*a)
            self.seen = super().args

    class Prop(property):
        pass

    r['subclasses'] = [
        type(OwnErrno.errno).__name__, OwnErrno(1, 'x').errno,
        type(Plain.errno).__name__, Plain.errno is OSError.errno,
        Plain(3, 'y').errno, WithArgs(1, 2).seen,
        type(Prop.fget).__name__, Prop.fget is property.fget,
        Prop(len).fget is len,
    ]

    e = Exception(1)
    o = OSError(2, 'x')
    s = StopIteration(1)
    u = UnicodeDecodeError('utf-8', b'ab', 0, 1, 'bad')
    r['set and delete through the descriptor'] = [
        outcome(lambda: BaseException.args.__get__(e)),
        outcome(lambda: BaseException.args.__set__(e, [2, 3])), e.args,
        outcome(lambda: BaseException.args.__set__(e, 5)),
        outcome(lambda: BaseException.args.__delete__(e)), e.args,
        outcome(lambda: OSError.errno.__get__(o)),
        outcome(lambda: OSError.errno.__set__(o, 7)), o.errno,
        outcome(lambda: OSError.errno.__delete__(o)), o.errno,
        outcome(lambda: StopIteration.value.__set__(s, 9)), s.value,
        outcome(lambda: UnicodeDecodeError.start.__set__(u, 1)), u.start,
        outcome(lambda: range.start.__get__(range(4, 9))),
        outcome(lambda: range.start.__set__(range(3), 1)),
        outcome(lambda: slice.stop.__set__(slice(3), 1)),
        outcome(lambda: property.fget.__set__(property(len), abs)),
        outcome(lambda: OSError.errno.__get__(5)),
        outcome(lambda: range.start.__get__(slice(1))),
        outcome(lambda: BaseException.args.__get__(5)),
    ]

    r['pydoc summary lines'] = [
        summary_line(o) for o in (
            Exception.args, int.numerator, complex.real, range.start,
            slice.start, property.fget, StopIteration.value, OSError.errno)]

    r['classify_class_attrs'] = [
        home(UnicodeDecodeError, ('start', 'encoding', 'args')),
        home(OSError, ('errno', 'filename', 'args')),
        home(StopIteration, ('value', 'args')),
        home(range, ('start', 'count')),
    ]

    r['copy and pickle unchanged'] = [
        repr(copy.copy(OSError(2, 'nf', 'f.txt'))),
        repr(pickle.loads(pickle.dumps(OSError(2, 'nf', 'f.txt')))),
        repr(pickle.loads(pickle.dumps(StopIteration(5)))),
        repr(pickle.loads(pickle.dumps(range(1, 9, 2)))),
        repr(pickle.loads(pickle.dumps(slice(1, 2)))),
    ]
    return r


EXPECTED = {
    'entries of range': [['member_descriptor', True, True, 'start', 'range.start', None, "<member 'start' of 'range' objects>", True, False, True, False], ['member_descriptor', True, True, 'stop', 'range.stop', None, "<member 'stop' of 'range' objects>", True, False, True, False], ['member_descriptor', True, True, 'step', 'range.step', None, "<member 'step' of 'range' objects>", True, False, True, False]],
    'entries of slice': [['member_descriptor', True, True, 'start', 'slice.start', None, "<member 'start' of 'slice' objects>", True, False, True, False], ['member_descriptor', True, True, 'stop', 'slice.stop', None, "<member 'stop' of 'slice' objects>", True, False, True, False], ['member_descriptor', True, True, 'step', 'slice.step', None, "<member 'step' of 'slice' objects>", True, False, True, False]],
    'entries of property': [['member_descriptor', True, True, 'fget', 'property.fget', None, "<member 'fget' of 'property' objects>", True, False, True, False], ['member_descriptor', True, True, 'fset', 'property.fset', None, "<member 'fset' of 'property' objects>", True, False, True, False], ['member_descriptor', True, True, 'fdel', 'property.fdel', None, "<member 'fdel' of 'property' objects>", True, False, True, False]],
    'entries of BaseException': [['getset_descriptor', True, True, 'args', 'BaseException.args', None, "<attribute 'args' of 'BaseException' objects>", True, False, False, True]],
    'entries of BaseExceptionGroup': [['member_descriptor', True, True, 'message', 'BaseExceptionGroup.message', 'exception message', "<member 'message' of 'BaseExceptionGroup' objects>", True, False, True, False], ['member_descriptor', True, True, 'exceptions', 'BaseExceptionGroup.exceptions', 'nested exceptions', "<member 'exceptions' of 'BaseExceptionGroup' objects>", True, False, True, False]],
    'entries of StopIteration': [['member_descriptor', True, True, 'value', 'StopIteration.value', 'generator return value', "<member 'value' of 'StopIteration' objects>", True, False, True, False]],
    'entries of SystemExit': [['member_descriptor', True, True, 'code', 'SystemExit.code', 'exception code', "<member 'code' of 'SystemExit' objects>", True, False, True, False]],
    'entries of ImportError': [['member_descriptor', True, True, 'name', 'ImportError.name', 'module name', "<member 'name' of 'ImportError' objects>", True, False, True, False], ['member_descriptor', True, True, 'path', 'ImportError.path', 'module path', "<member 'path' of 'ImportError' objects>", True, False, True, False], ['member_descriptor', True, True, 'name_from', 'ImportError.name_from', 'name imported from module', "<member 'name_from' of 'ImportError' objects>", True, False, True, False]],
    'entries of OSError': [['member_descriptor', True, True, 'errno', 'OSError.errno', 'POSIX exception code', "<member 'errno' of 'OSError' objects>", True, False, True, False], ['member_descriptor', True, True, 'strerror', 'OSError.strerror', 'exception strerror', "<member 'strerror' of 'OSError' objects>", True, False, True, False], ['member_descriptor', True, True, 'filename', 'OSError.filename', 'exception filename', "<member 'filename' of 'OSError' objects>", True, False, True, False], ['member_descriptor', True, True, 'filename2', 'OSError.filename2', 'second exception filename', "<member 'filename2' of 'OSError' objects>", True, False, True, False]],
    'entries of NameError': [['member_descriptor', True, True, 'name', 'NameError.name', 'name', "<member 'name' of 'NameError' objects>", True, False, True, False]],
    'entries of AttributeError': [['member_descriptor', True, True, 'name', 'AttributeError.name', 'attribute name', "<member 'name' of 'AttributeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'obj', 'AttributeError.obj', 'object', "<member 'obj' of 'AttributeError' objects>", True, False, True, False]],
    'entries of UnicodeEncodeError': [['member_descriptor', True, True, 'encoding', 'UnicodeEncodeError.encoding', 'exception encoding', "<member 'encoding' of 'UnicodeEncodeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'object', 'UnicodeEncodeError.object', 'exception object', "<member 'object' of 'UnicodeEncodeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'start', 'UnicodeEncodeError.start', 'exception start', "<member 'start' of 'UnicodeEncodeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'end', 'UnicodeEncodeError.end', 'exception end', "<member 'end' of 'UnicodeEncodeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'reason', 'UnicodeEncodeError.reason', 'exception reason', "<member 'reason' of 'UnicodeEncodeError' objects>", True, False, True, False]],
    'entries of UnicodeDecodeError': [['member_descriptor', True, True, 'encoding', 'UnicodeDecodeError.encoding', 'exception encoding', "<member 'encoding' of 'UnicodeDecodeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'object', 'UnicodeDecodeError.object', 'exception object', "<member 'object' of 'UnicodeDecodeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'start', 'UnicodeDecodeError.start', 'exception start', "<member 'start' of 'UnicodeDecodeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'end', 'UnicodeDecodeError.end', 'exception end', "<member 'end' of 'UnicodeDecodeError' objects>", True, False, True, False], ['member_descriptor', True, True, 'reason', 'UnicodeDecodeError.reason', 'exception reason', "<member 'reason' of 'UnicodeDecodeError' objects>", True, False, True, False]],
    'entries of UnicodeTranslateError': [['member_descriptor', True, True, 'encoding', 'UnicodeTranslateError.encoding', 'exception encoding', "<member 'encoding' of 'UnicodeTranslateError' objects>", True, False, True, False], ['member_descriptor', True, True, 'object', 'UnicodeTranslateError.object', 'exception object', "<member 'object' of 'UnicodeTranslateError' objects>", True, False, True, False], ['member_descriptor', True, True, 'start', 'UnicodeTranslateError.start', 'exception start', "<member 'start' of 'UnicodeTranslateError' objects>", True, False, True, False], ['member_descriptor', True, True, 'end', 'UnicodeTranslateError.end', 'exception end', "<member 'end' of 'UnicodeTranslateError' objects>", True, False, True, False], ['member_descriptor', True, True, 'reason', 'UnicodeTranslateError.reason', 'exception reason', "<member 'reason' of 'UnicodeTranslateError' objects>", True, False, True, False]],
    'entries of int': [['getset_descriptor', True, True, 'real', 'int.real', 'the real part of a complex number', "<attribute 'real' of 'int' objects>", True, False, False, True], ['getset_descriptor', True, True, 'imag', 'int.imag', 'the imaginary part of a complex number', "<attribute 'imag' of 'int' objects>", True, False, False, True], ['getset_descriptor', True, True, 'numerator', 'int.numerator', 'the numerator of a rational number in lowest terms', "<attribute 'numerator' of 'int' objects>", True, False, False, True], ['getset_descriptor', True, True, 'denominator', 'int.denominator', 'the denominator of a rational number in lowest terms', "<attribute 'denominator' of 'int' objects>", True, False, False, True]],
    'entries of float': [['getset_descriptor', True, True, 'real', 'float.real', 'the real part of a complex number', "<attribute 'real' of 'float' objects>", True, False, False, True], ['getset_descriptor', True, True, 'imag', 'float.imag', 'the imaginary part of a complex number', "<attribute 'imag' of 'float' objects>", True, False, False, True]],
    'entries of complex': [['member_descriptor', True, True, 'real', 'complex.real', 'the real part of a complex number', "<member 'real' of 'complex' objects>", True, False, True, False], ['member_descriptor', True, True, 'imag', 'complex.imag', 'the imaginary part of a complex number', "<member 'imag' of 'complex' objects>", True, False, True, False]],
    'a subclass reads its base member': [True, 'OSError', 'ImportError', 'BaseExceptionGroup', True, False, False],
    'subclasses': ['property', 'own', 'member_descriptor', True, 3, (1, 2), 'member_descriptor', True, True],
    'set and delete through the descriptor': ['(1,)', 'ok', (2, 3), "TypeError: 'int' object is not iterable", 'TypeError: args may not be deleted', (2, 3), '2', 'ok', 7, 'ok', None, 'ok', 9, 'ok', 1, '4', 'AttributeError: readonly attribute', 'AttributeError: readonly attribute', 'AttributeError: readonly attribute', "TypeError: descriptor 'errno' for 'OSError' objects doesn't apply to a 'int' object", "TypeError: descriptor 'start' for 'range' objects doesn't apply to a 'slice' object", "TypeError: descriptor 'args' for 'BaseException' objects doesn't apply to a 'int' object"],
    'pydoc summary lines': ['args', 'numerator', 'real', 'start', 'start', 'fget', 'value', 'errno'],
    'classify_class_attrs': [[('args', 'data', 'BaseException'), ('encoding', 'data', 'UnicodeDecodeError'), ('start', 'data', 'UnicodeDecodeError')], [('args', 'data', 'BaseException'), ('errno', 'data', 'OSError'), ('filename', 'data', 'OSError')], [('args', 'data', 'BaseException'), ('value', 'data', 'StopIteration')], [('count', 'method', 'range'), ('start', 'data', 'range')]],
    'copy and pickle unchanged': ["FileNotFoundError(2, 'nf')", "FileNotFoundError(2, 'nf')", 'StopIteration(5)', 'range(1, 9, 2)', 'slice(1, 2, None)'],
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
