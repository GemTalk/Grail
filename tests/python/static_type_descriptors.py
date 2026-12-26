"""Descriptors of CPython's built-in types, as pydoc documents them.

* memoryview's attributes are getset descriptors on the type
  (``memoryview.obj``), each with its docstring.  Grail had none: a read off
  the type raised AttributeError.
* A struct sequence type -- ``type(sys.hash_info)``, ``os.stat_result`` --
  has a member descriptor per named field, in its ``__dict__`` and read off
  the type, whose ``__get__`` reads the field.  Grail had none.
* A static type takes ``__module__`` from its name and keeps none in its
  dict, so an instance has none: ``int.numerator.__module__`` raises, and
  inspect.getmodule(int.numerator) is None.  Grail's Python stand-ins for
  getset_descriptor, member_descriptor, SimpleNamespace and PyCapsule
  answered their type's module through every instance, so pydoc titled
  int.numerator ``... in module _types``.

test_pydoc's TestDescriptions.test_getset_descriptor,
test_structseq_member_descriptor and PydocDocTest.test_help_output_pager.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import contextlib
import inspect
import io
import os
import pydoc
import sys
import time
import types
import unittest.mock

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def summary(o):
    """The line pydoc documents o under, as test_pydoc's _get_summary_line."""
    return pydoc.plain(pydoc.render_doc(o)).split('\n')[2]


# memoryview's getsets.
MEMORYVIEW = ('obj', 'nbytes', 'readonly', 'itemsize', 'format', 'ndim', 'shape',
              'strides', 'suboffsets', 'c_contiguous', 'f_contiguous', 'contiguous')
r['memoryview: every attribute is a getset_descriptor'] = outcome(
    lambda: sorted({type(getattr(memoryview, n)).__name__ for n in MEMORYVIEW}))
r['memoryview: every attribute is in the type __dict__'] = outcome(
    lambda: all(type(vars(memoryview)[n]).__name__ == 'getset_descriptor'
                for n in MEMORYVIEW))
r['memoryview.obj: pydoc summary line'] = outcome(lambda: summary(memoryview.obj))
r['memoryview.obj: docstring'] = outcome(lambda: memoryview.obj.__doc__)
r['memoryview.nbytes: docstring'] = outcome(lambda: memoryview.nbytes.__doc__)
r['memoryview.obj: same descriptor each read'] = outcome(
    lambda: memoryview.obj is memoryview.obj)
r['memoryview.obj: __objclass__'] = outcome(lambda: memoryview.obj.__objclass__.__name__)
view = memoryview(b'abcd')
r['memoryview: getset __get__ of a view'] = outcome(
    lambda: (memoryview.nbytes.__get__(view, memoryview),
             memoryview.format.__get__(view, memoryview),
             memoryview.shape.__get__(view, memoryview)))
r['memoryview: instance reads'] = outcome(
    lambda: (view.obj, view.nbytes, view.readonly, view.itemsize, view.format,
             view.ndim, view.shape, view.strides, view.suboffsets,
             view.c_contiguous, view.f_contiguous, view.contiguous))
r['memoryview: an attribute refuses a store'] = outcome(
    lambda: setattr(view, 'nbytes', 1))


# Struct sequences' members.
FIELDS = ((type(sys.hash_info), 'width', sys.hash_info),
          (type(sys.flags), 'debug', sys.flags),
          (type(sys.version_info), 'major', sys.version_info),
          (type(sys.float_info), 'max', sys.float_info),
          (os.stat_result, 'st_mode', os.stat('.')),
          (time.struct_time, 'tm_year', time.gmtime(0)))
for T, field, value in FIELDS:
    label = '%s.%s' % (T.__name__, field)
    r[label + ': read off the type'] = outcome(lambda: type(getattr(T, field)).__name__)
    r[label + ': in the type __dict__'] = outcome(
        lambda: type(vars(T)[field]).__name__)
    r[label + ': pydoc summary line'] = outcome(lambda: summary(getattr(T, field)))
    r[label + ': __get__ reads the field'] = outcome(
        lambda: getattr(T, field).__get__(value, T) == getattr(value, field))
    r[label + ': __name__ and __objclass__'] = outcome(
        lambda: (getattr(T, field).__name__, getattr(T, field).__objclass__ is T))
r['hash_info: every named field is a member'] = outcome(
    lambda: sorted(k for k, v in vars(type(sys.hash_info)).items()
                   if type(v).__name__ == 'member_descriptor'))
r['hash_info: n_fields still reads the count'] = outcome(
    lambda: type(sys.hash_info).n_fields)
r['hash_info: an instance still reads the field'] = outcome(
    lambda: sys.hash_info.width == type(sys.hash_info).width.__get__(sys.hash_info))


# A static type's __module__.
class Namespace(types.SimpleNamespace):
    pass


r['int.numerator: __module__'] = outcome(lambda: int.numerator.__module__)
r['complex.real: __module__'] = outcome(lambda: complex.real.__module__)
r['getset_descriptor type: __module__'] = outcome(lambda: type(int.numerator).__module__)
r['member_descriptor type: __module__'] = outcome(lambda: type(complex.real).__module__)
r['getset_descriptor type: repr'] = outcome(lambda: repr(type(int.numerator)))
r['inspect.getmodule(int.numerator)'] = outcome(lambda: inspect.getmodule(int.numerator))
r['inspect.getmodule(complex.real)'] = outcome(lambda: inspect.getmodule(complex.real))
r['pydoc title of int.numerator'] = outcome(
    lambda: pydoc.render_doc(int.numerator).splitlines()[0])
r['SimpleNamespace instance: __module__'] = outcome(
    lambda: types.SimpleNamespace().__module__)
r['SimpleNamespace instance holding __module__'] = outcome(
    lambda: types.SimpleNamespace(__module__='mine').__module__)
r['SimpleNamespace type: __module__'] = outcome(lambda: types.SimpleNamespace.__module__)
r['SimpleNamespace subclass instance: __module__'] = outcome(
    lambda: Namespace().__module__ == __name__)
r['CapsuleType: __module__'] = outcome(lambda: types.CapsuleType.__module__)


def pager_first_line(request):
    """What test_help_output_pager reads: the first line pydoc pages."""
    with contextlib.redirect_stdout(io.StringIO()), \
            unittest.mock.patch('pydoc.pager') as pager:
        pydoc.Helper().help(request)
    return (pydoc.plain(pager.call_args.args[0]).splitlines()[0],
            pager.call_args.args[1])


r['help(int.numerator): first line paged'] = outcome(lambda: pager_first_line(int.numerator))


EXPECTED = {
    'CapsuleType: __module__': 'builtins',
    'SimpleNamespace instance holding __module__': 'mine',
    'SimpleNamespace instance: __module__': 'AttributeError',
    'SimpleNamespace subclass instance: __module__': True,
    'SimpleNamespace type: __module__': 'types',
    'complex.real: __module__': 'AttributeError',
    'flags.debug: __get__ reads the field': True,
    'flags.debug: __name__ and __objclass__': ('debug', True),
    'flags.debug: in the type __dict__': 'member_descriptor',
    'flags.debug: pydoc summary line': 'debug',
    'flags.debug: read off the type': 'member_descriptor',
    'float_info.max: __get__ reads the field': True,
    'float_info.max: __name__ and __objclass__': ('max', True),
    'float_info.max: in the type __dict__': 'member_descriptor',
    'float_info.max: pydoc summary line': 'max',
    'float_info.max: read off the type': 'member_descriptor',
    'getset_descriptor type: __module__': 'builtins',
    'getset_descriptor type: repr': "<class 'getset_descriptor'>",
    'hash_info.width: __get__ reads the field': True,
    'hash_info.width: __name__ and __objclass__': ('width', True),
    'hash_info.width: in the type __dict__': 'member_descriptor',
    'hash_info.width: pydoc summary line': 'width',
    'hash_info.width: read off the type': 'member_descriptor',
    'hash_info: an instance still reads the field': True,
    'hash_info: every named field is a member': ['algorithm', 'cutoff', 'hash_bits', 'imag', 'inf', 'modulus', 'nan', 'seed_bits', 'width'],
    'hash_info: n_fields still reads the count': 9,
    'help(int.numerator): first line paged': ('Help on getset descriptor builtins.int.numerator:', 'Help on int.numerator'),
    'inspect.getmodule(complex.real)': None,
    'inspect.getmodule(int.numerator)': None,
    'int.numerator: __module__': 'AttributeError',
    'member_descriptor type: __module__': 'builtins',
    'memoryview.nbytes: docstring': 'The amount of space in bytes that the array would use in\n a contiguous representation.',
    'memoryview.obj: __objclass__': 'memoryview',
    'memoryview.obj: docstring': 'The underlying object of the memoryview.',
    'memoryview.obj: pydoc summary line': 'obj',
    'memoryview.obj: same descriptor each read': True,
    'memoryview: an attribute refuses a store': 'AttributeError',
    'memoryview: every attribute is a getset_descriptor': ['getset_descriptor'],
    'memoryview: every attribute is in the type __dict__': True,
    'memoryview: getset __get__ of a view': (4, 'B', (4,)),
    'memoryview: instance reads': (b'abcd', 4, True, 1, 'B', 1, (4,), (1,), (), True, True, True),
    'pydoc title of int.numerator': 'Python Library Documentation: getset descriptor builtins.int.numerator',
    'stat_result.st_mode: __get__ reads the field': True,
    'stat_result.st_mode: __name__ and __objclass__': ('st_mode', True),
    'stat_result.st_mode: in the type __dict__': 'member_descriptor',
    'stat_result.st_mode: pydoc summary line': 'st_mode',
    'stat_result.st_mode: read off the type': 'member_descriptor',
    'struct_time.tm_year: __get__ reads the field': True,
    'struct_time.tm_year: __name__ and __objclass__': ('tm_year', True),
    'struct_time.tm_year: in the type __dict__': 'member_descriptor',
    'struct_time.tm_year: pydoc summary line': 'tm_year',
    'struct_time.tm_year: read off the type': 'member_descriptor',
    'version_info.major: __get__ reads the field': True,
    'version_info.major: __name__ and __objclass__': ('major', True),
    'version_info.major: in the type __dict__': 'member_descriptor',
    'version_info.major: pydoc summary line': 'major',
    'version_info.major: read off the type': 'member_descriptor',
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
