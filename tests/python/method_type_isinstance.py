"""isinstance(x, types.MethodType) is decided by x's type, then x.__class__.

Grail used to count anything that answered ``__func__`` and ``__self__`` as
a method, which is how its bound methods were told apart before type()
reported the CPython type they stand for.  An object whose __getattr__
answers every name passed too: mock's ``sentinel``, a Mock, a proxy.  mock
then took such an object for a method, skipped looking up its __call__, and
asked inspect.signature about the object itself, which is not callable
(testmock testhelpers test_autospec_getattr_partial_function, testpatch
test_create_and_specs and test_spec_set_true).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import types
from functools import partial
from unittest import mock


class AnswersEverything:
    def __getattr__(self, name):
        return partial(lambda n: n, name)


class CarriesBoth:
    __func__ = len
    __self__ = 'x'


class Hooked:
    def __init_subclass__(cls, **kw):
        super().__init_subclass__(**kw)


class Plain:
    def m(self):
        return 1

    @classmethod
    def k(cls):
        return 2

    @staticmethod
    def s():
        return 3


def check_getattr_proxy_is_not_a_method():
    return isinstance(AnswersEverything(), types.MethodType)


def check_attributes_alone_are_not_a_method():
    return isinstance(CarriesBoth(), types.MethodType)


def check_mock_sentinel_is_not_a_method():
    return isinstance(mock.sentinel, types.MethodType)


def check_mock_is_not_a_method():
    return [isinstance(mock.Mock(), types.MethodType),
            isinstance(mock.MagicMock(), types.MethodType)]


def check_mock_specced_as_a_method_is_one():
    m = mock.Mock(spec=Plain().m)
    return [isinstance(m, types.MethodType), type(m) is types.MethodType]


def check_real_methods():
    p = Plain()
    return [isinstance(p.m, types.MethodType),
            isinstance(Plain.k, types.MethodType),
            isinstance(Plain.m, types.MethodType),
            isinstance(Plain.s, types.MethodType),
            isinstance(types.MethodType(len, p), types.MethodType)]


def check_builtins_are_not_methods():
    return [isinstance([].append, types.MethodType),
            isinstance('x'.__add__, types.MethodType),
            isinstance(len, types.MethodType)]


def check_init_subclass_hooks():
    class Sub(Hooked):
        pass

    class Bare:
        pass
    return [isinstance(Sub.__init_subclass__, types.MethodType),
            isinstance(Bare.__init_subclass__, types.MethodType)]


def check_autospec_of_a_getattr_proxy():
    spec = mock.create_autospec(AnswersEverything())
    return [type(spec).__name__, hasattr(spec, '__name__')]


def check_patch_with_autospec_over_a_module_holding_sentinel():
    # testpatch's shape: patch an attribute that holds a module which has
    # imported mock's sentinel, with spec_set and autospec.
    holder = types.ModuleType('holder')
    holder.sentinel = mock.sentinel
    holder.f = lambda a: a
    holder.me = holder
    sys.modules['holder'] = holder
    try:
        out = []
        for kwarg in ('spec', 'autospec'):
            p = mock.patch('holder.me', spec_set=True, **{kwarg: True})
            m = p.start()
            try:
                out.append(m.f(5) is not None)
                try:
                    m.doesnotexist = 1
                    out.append('stored')
                except AttributeError:
                    out.append('refused')
            finally:
                p.stop()
        return out
    finally:
        del sys.modules['holder']


def check_inspect_ismethod():
    import inspect
    return [inspect.ismethod(AnswersEverything()),
            inspect.ismethod(Plain().m),
            inspect.ismethod(mock.sentinel)]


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
    'attributes_alone_are_not_a_method': False,
    'autospec_of_a_getattr_proxy': ['MagicMock', False],
    'builtins_are_not_methods': [False, False, False],
    'getattr_proxy_is_not_a_method': False,
    'init_subclass_hooks': [True, False],
    'inspect_ismethod': [False, True, False],
    'mock_is_not_a_method': [False, False],
    'mock_sentinel_is_not_a_method': False,
    'mock_specced_as_a_method_is_one': [True, False],
    'patch_with_autospec_over_a_module_holding_sentinel': [True, 'refused', True, 'refused'],
    'real_methods': [True, True, False, False, True],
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
