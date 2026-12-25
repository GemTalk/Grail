"""In-place operators, os.fspath and async iteration find a special method
that the type holds as a CLASS ATTRIBUTE rather than as a def.

CPython looks a special method up on the type, and a def is only one kind
of thing the type can hold: a descriptor, a plain callable or a value bound
in the class body is just as much the method.  Grail's binary operators
already asked the class-attribute store when no compiled method answered,
but ``x += y`` and its siblings asked it only whether the dunder was None,
and os.fspath, ``async for``, aiter() and anext() asked only for a
compiled method.

mock's MagicMock is that shape: it puts a MagicProxy descriptor on its type
under every magic name.  So ``m @= 24`` ran __matmul__ instead of
__imatmul__ (testmagicmethods test_matmul), and ``os.fspath(m)`` refused a
mock whose ``m.__fspath__()`` worked (test_magic_methods_fspath), and
``async for`` over a MagicMock refused it (testasync).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import sys
from unittest.mock import MagicMock


class Proxy:
    """A non-data descriptor answering a function bound to the instance."""

    def __init__(self, tag):
        self.tag = tag

    def __get__(self, obj, owner=None):
        if obj is None:
            return self
        tag = self.tag
        return lambda *args: (tag,) + args


class PathProxy:
    """A non-data descriptor answering an __fspath__ bound to the instance."""

    def __init__(self, path):
        self.path = path

    def __get__(self, obj, owner=None):
        if obj is None:
            return self
        path = self.path
        return lambda: path


class Plain:
    """A callable with no __get__: called with the operand only."""

    def __call__(self, *args):
        return ('plain',) + args


class Raising:
    def __get__(self, obj, owner=None):
        raise AttributeError('nope')


def _error(f):
    try:
        f()
    except Exception as e:
        return [type(e).__name__, str(e)]
    return 'no error'


def check_inplace_descriptor_set_at_runtime():
    class C:
        def __add__(self, other):
            return 'add'
    C.__iadd__ = Proxy('iadd')
    c = C()
    c += 1
    return c


def check_inplace_matmul_in_class_body():
    class C:
        __imatmul__ = Proxy('imatmul')

        def __matmul__(self, other):
            return 'matmul'
    c = C()
    c @= 2
    return c


def check_inplace_plain_callable():
    class C:
        pass
    C.__isub__ = Plain()
    c = C()
    c -= 5
    return c


def check_inplace_not_implemented_falls_back():
    class C:
        __ior__ = Proxy('ior')

        def __or__(self, other):
            return 'or'
    C.__ior__ = lambda self, other: NotImplemented
    c = C()
    c |= 1
    return c


def check_inplace_get_raising_propagates():
    class C:
        __iadd__ = Raising()

        def __add__(self, other):
            return 'add'

    def go():
        c = C()
        c += 1
    return _error(go)


def check_inplace_compiled_declining_runs_once():
    calls = []

    class C:
        def __iadd__(self, other):
            calls.append(other)
            return NotImplemented

        def __add__(self, other):
            return 'add'
    c = C()
    c += 3
    return [c, calls]


def check_inplace_on_an_attribute_target():
    class C:
        __imul__ = Proxy('imul')

        def __mul__(self, other):
            return 'mul'

    class Box:
        pass
    b = Box()
    b.v = C()
    b.v *= 4
    return b.v


def check_magicmock_imatmul():
    m = MagicMock()
    m.__matmul__.return_value = 42
    m.__imatmul__.return_value = 24
    r = m @ 1
    m @= 24
    return [r, m]


def check_magicmock_iadd_default():
    m = MagicMock()
    original = m
    m += 1
    return [m is original.__iadd__.return_value,
            original.__iadd__.call_count]


def check_fspath_descriptor():
    class P:
        __fspath__ = PathProxy('/fs')
    return os.fspath(P())


def check_fspath_set_at_runtime():
    class P:
        pass
    P.__fspath__ = PathProxy('/later')
    return os.fspath(P())


def check_fspath_none_refuses():
    class P:
        __fspath__ = None
    return _error(lambda: os.fspath(P()))


def check_fspath_get_raising_refuses():
    class P:
        __fspath__ = Raising()
    return _error(lambda: os.fspath(P()))


def check_fspath_bad_return():
    class P:
        __fspath__ = Plain()
    return _error(lambda: os.fspath(P()))


def check_fspath_instance_attribute_ignored():
    class P:
        pass
    p = P()
    p.__fspath__ = lambda: '/instance'
    return _error(lambda: os.fspath(p))


def check_fspath_magicmock():
    m = MagicMock()
    expected = m.__fspath__()
    m.reset_mock()
    got = os.fspath(m)
    return [got == expected, m.__fspath__.call_count]


def check_path_functions_accept_it():
    class P:
        def __init__(self, s):
            self.s = s
        __fspath__ = property(lambda self: lambda: self.s)
    return [os.path.join(P('/a'), 'b'), os.path.basename(P('/a/c.txt'))]


class _Steps:
    """An async iterator with a compiled __anext__: 1, 2, then done."""

    def __init__(self):
        self.n = 0

    async def __anext__(self):
        self.n += 1
        if self.n > 2:
            raise StopAsyncIteration
        return self.n


class _AiterProxy:
    def __get__(self, obj, owner=None):
        if obj is None:
            return self
        return lambda: _Steps()


class _AnextByProperty:
    """__aiter__ a def, __anext__ a class attribute (a property)."""

    def __init__(self):
        self.k = 0

    def __aiter__(self):
        return self

    async def _step(self):
        self.k += 1
        if self.k > 2:
            raise StopAsyncIteration
        return self.k * 10

    __anext__ = property(lambda self: self._step)


def _collect(obj):
    import asyncio

    async def run():
        out = []
        try:
            async for v in obj:
                out.append(v)
        except Exception as e:
            return [type(e).__name__, str(e)]
        return out
    return asyncio.run(run())


def check_async_for_aiter_class_attr():
    class A:
        __aiter__ = _AiterProxy()
    return _collect(A())


def check_async_for_aiter_none():
    class A:
        __aiter__ = None
    return _collect(A())


def check_async_for_anext_class_attr():
    return _collect(_AnextByProperty())


def check_async_for_magicmock():
    m = MagicMock()
    m.__aiter__.return_value = [1, 2, 3]
    return _collect(m)


def check_async_comprehension_magicmock():
    import asyncio
    m = MagicMock()
    m.__aiter__.return_value = ['a', 'b']

    async def run():
        return [v async for v in m]
    return asyncio.run(run())


def check_aiter_and_anext_builtins():
    import asyncio
    m = MagicMock()
    m.__aiter__.return_value = [7, 8]
    it = aiter(m)

    async def run():
        return [await anext(it), await anext(it), await anext(it, 'end')]

    class A:
        __aiter__ = _AiterProxy()

    async def run2():
        return await anext(_AnextByProperty())
    return [asyncio.run(run()), type(aiter(A())).__name__, asyncio.run(run2())]


def _results():
    out = {}
    for name, check in sorted(globals().items()):
        if not name.startswith('check_'):
            continue
        name = name[len('check_'):]
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'aiter_and_anext_builtins': [[7, 8, 'end'], '_Steps', 10],
    'async_comprehension_magicmock': ['a', 'b'],
    'async_for_aiter_class_attr': [1, 2],
    'async_for_aiter_none': ['TypeError', "'NoneType' object is not callable"],
    'async_for_anext_class_attr': [10, 20],
    'async_for_magicmock': [1, 2, 3],
    'fspath_bad_return': ['TypeError', 'expected P.__fspath__() to return str or bytes, not tuple'],
    'fspath_descriptor': '/fs',
    'fspath_get_raising_refuses': ['TypeError', 'expected str, bytes or os.PathLike object, not P'],
    'fspath_instance_attribute_ignored': ['TypeError', 'expected str, bytes or os.PathLike object, not P'],
    'fspath_magicmock': [True, 1],
    'fspath_none_refuses': ['TypeError', 'expected str, bytes or os.PathLike object, not P'],
    'fspath_set_at_runtime': '/later',
    'inplace_compiled_declining_runs_once': ['add', [3]],
    'inplace_descriptor_set_at_runtime': ('iadd', 1),
    'inplace_get_raising_propagates': ['AttributeError', 'nope'],
    'inplace_matmul_in_class_body': ('imatmul', 2),
    'inplace_not_implemented_falls_back': 'or',
    'inplace_on_an_attribute_target': ('imul', 4),
    'inplace_plain_callable': ('plain', 5),
    'magicmock_iadd_default': [True, 1],
    'magicmock_imatmul': [42, 24],
    'path_functions_accept_it': ['/a/b', 'c.txt'],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
