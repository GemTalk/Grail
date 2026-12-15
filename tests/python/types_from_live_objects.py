"""Fixture: a type is the same object however ``types`` got it -- from the
``_types`` module, or by asking a live object.

CPython 3.14's types.py takes its types from the C module ``_types``, and when
that cannot be imported it asks objects for them: ``FunctionType = type(_f)``,
``SimpleNamespace = type(sys.implementation)``, ``MemberDescriptorType =
type(FunctionType.__globals__)``. Both give the same classes. Grail's types.py
is CPython's, and these are what that took:

  * a lambda, a nested def and a method read off its class answer
    types.FunctionType to type(), where each answered another class, also
    named 'function';
  * sys.implementation is a types.SimpleNamespace, where it was a module under
    that name;
  * FunctionType.__code__ and the rest, read off the type, are descriptors,
    where they were missing.

Every EXPECTED value is what CPython 3.14 prints (``--emit``).
"""

import copy
import functools
import inspect
import pickle
import sys
import types

r = {}


def _try(thunk):
    try:
        return ('ok', thunk())
    except BaseException as e:
        return (type(e).__name__, str(e))


def module_function(a, b=2, *, c=3):
    return a, b, c


async def module_coroutine():
    pass


class Holder:
    def method(self):
        return self

    @staticmethod
    def static():
        pass

    @classmethod
    def made_by_class(cls):
        pass

    from_lambda = lambda self: self


def _functions():
    def nested():
        return Holder

    def generator():
        yield nested

    return {
        'module def': module_function, 'module async def': module_coroutine,
        'nested def': nested, 'closure': generator, 'lambda': lambda: None,
        'method off its class': Holder.method, 'staticmethod': Holder.static,
        'lambda off its class': Holder.from_lambda,
        'FunctionType()': types.FunctionType(nested.__code__, globals(), 'made',
                                             None, nested.__closure__)}


def _without_types(thunk):
    """thunk() while importing _types fails, and sys.modules as it was after."""
    saved = sys.modules.get('_types')
    sys.modules['_types'] = None
    try:
        return thunk()
    finally:
        if saved is None:
            del sys.modules['_types']
        else:
            sys.modules['_types'] = saved


def _pure_types():
    from test.support.import_helper import import_fresh_module
    return import_fresh_module('types', blocked=['_types'])


# types.py defines these itself, so a second copy of it has its own.
DEFINED_IN_TYPES = {'new_class', 'resolve_bases', 'prepare_class',
                    'get_original_bases', 'DynamicClassAttribute', 'coroutine'}


def _differing():
    pure = _pure_types()
    return (pure is types, sorted(set(types.__all__) ^ set(pure.__all__)),
            [name for name in pure.__all__ if name not in DEFINED_IN_TYPES
             and getattr(pure, name) is not getattr(types, name)])


def _public_types():
    import _types
    names = [n for n in dir(_types) if not n.startswith('_')]
    return (names, all(getattr(_types, n) is getattr(types, n) for n in names))


def _pure_types_works():
    pure = _pure_types()

    @pure.coroutine
    def generator():
        yield 1

    made = pure.new_class('Made', (Holder,), {}, lambda ns: ns.update(x=5))
    return (isinstance(generator, types.FunctionType), next(generator()),
            made.x, made.__mro__[1] is Holder, repr(pure.SimpleNamespace(a=1)))


r['a type is the same object without _types'] = _try(_differing)
r['the types module made without _types works'] = _try(_pure_types_works)
r['what _types holds'] = _try(_public_types)

r['type(f) is types.FunctionType'] = _try(lambda: {
    name: type(f) is types.FunctionType for name, f in _functions().items()})
r['f.__class__ is types.FunctionType'] = _try(lambda: {
    name: f.__class__ is types.FunctionType for name, f in _functions().items()})
r['isinstance(f, types.FunctionType)'] = _try(lambda: {
    name: isinstance(f, types.FunctionType) for name, f in _functions().items()})
r['type(f) while _types is blocked'] = _try(lambda: _without_types(lambda: [
    type(f) is types.FunctionType for f in _functions().values()]
    + [type(len) is types.BuiltinFunctionType,
       type(Holder().method) is types.MethodType]))
r['what is not a function'] = _try(lambda: {
    name: (type(x).__name__, isinstance(x, types.FunctionType)) for name, x in {
        'bound method': Holder().method, 'bound classmethod': Holder.made_by_class,
        'builtin': len, 'method descriptor': str.join,
        'slot wrapper': object.__init__, 'class': Holder,
        'partial': functools.partial(module_function)}.items()})
r['a table keyed by type finds a lambda'] = _try(
    lambda: {types.FunctionType: 'function'}.get(type(lambda: None)))


r['the type makes a function'] = _try(
    lambda: type(lambda: None)(module_function.__code__, globals(), 'copied')(1, 5, c=6))
r['subclassing the type of a lambda'] = _try(
    lambda: type('F', (type(lambda: None),), {}).__name__)
r['subclassing it while _types is blocked'] = _try(lambda: _without_types(
    lambda: type('F', (type(lambda: None),), {}).__name__))
r['copying a lambda'] = _try(
    lambda: [copy.copy(f) is f and copy.deepcopy(f) is f for f in [lambda: None]])

implementation = sys.implementation
r['type(sys.implementation)'] = _try(lambda: (
    type(implementation) is types.SimpleNamespace,
    isinstance(implementation, types.SimpleNamespace),
    implementation is sys.implementation))
r['its repr'] = _try(lambda: repr(implementation).startswith(
    "namespace(name=%r, cache_tag=%r, version=sys.version_info(major=3, " % (
        implementation.name, implementation.cache_tag)))
r['its attributes'] = _try(lambda: [
    n for n in vars(implementation) if n in (
        'name', 'cache_tag', 'version', 'hexversion', '_multiarch',
        'supports_isolated_interpreters')])
r['hashing it'] = _try(lambda: hash(implementation))[0]
r['it has no __name__'] = _try(lambda: implementation.__name__)
r['it equals a copy'] = _try(lambda: (
    copy.copy(implementation) == implementation,
    copy.copy(implementation) is implementation,
    types.SimpleNamespace(**vars(implementation)) == implementation))
r['pickling it'] = _try(
    lambda: pickle.loads(pickle.dumps(implementation)) == implementation)
r['from sys import implementation'] = _try(
    lambda: __import__('sys', fromlist=['implementation']).implementation
    is implementation)

ATTRIBUTES = ('__code__', '__defaults__', '__kwdefaults__', '__closure__',
              '__globals__', '__builtins__')


def _descriptors(read):
    return [read(getattr(types.FunctionType, name)) for name in ATTRIBUTES]


r['FunctionType.__code__ and the rest'] = _try(lambda: _descriptors(repr))
r['their types'] = _try(lambda: _descriptors(lambda d: (
    type(d) is types.GetSetDescriptorType, type(d) is types.MemberDescriptorType)))
r['their names'] = _try(lambda: _descriptors(lambda d: (
    d.__name__, d.__qualname__, d.__objclass__ is types.FunctionType)))
r['inspect on them'] = _try(lambda: _descriptors(lambda d: (
    inspect.isgetsetdescriptor(d), inspect.ismemberdescriptor(d),
    inspect.isdatadescriptor(d))))
r['they are in the __dict__'] = _try(lambda: [
    types.FunctionType.__dict__[n] is getattr(types.FunctionType, n)
    for n in ATTRIBUTES])
r['reading a function through them'] = _try(lambda: [
    [d.__get__(f) is getattr(f, name) or d.__get__(f) == getattr(f, name)
     for f in _functions().values()]
    for name, d in zip(ATTRIBUTES, _descriptors(lambda d: d))])
r['reading something else through them'] = _try(lambda: [
    _try(lambda: d.__get__(3)) for d in _descriptors(lambda d: d)])


def _write_through():
    def f(a=1, *, b=2):
        return a, b
    F = types.FunctionType
    F.__defaults__.__set__(f, (10,))
    F.__kwdefaults__.__set__(f, {'b': 20})
    first = f()
    F.__defaults__.__delete__(f)
    return first, f.__defaults__, _try(lambda: F.__defaults__.__set__(f, 3)), \
        _try(lambda: F.__globals__.__set__(f, {})), \
        _try(lambda: F.__closure__.__set__(f, None))


r['writing a function through them'] = _try(_write_through)
r['the function attributes still read'] = _try(lambda: (
    module_function.__code__.co_name, module_function.__defaults__,
    module_function.__kwdefaults__, module_function.__closure__,
    module_function.__globals__ is globals()))

EXPECTED = {
    'a type is the same object without _types': ('ok', (False, ['CapsuleType'], [])),
    'the types module made without _types works': ('ok', (True, 1, 5, True, 'namespace(a=1)')),
    'what _types holds': ('ok', (['AsyncGeneratorType', 'BuiltinFunctionType', 'BuiltinMethodType', 'CapsuleType', 'CellType', 'ClassMethodDescriptorType', 'CodeType', 'CoroutineType', 'EllipsisType', 'FrameType', 'FunctionType', 'GeneratorType', 'GenericAlias', 'GetSetDescriptorType', 'LambdaType', 'MappingProxyType', 'MemberDescriptorType', 'MethodDescriptorType', 'MethodType', 'MethodWrapperType', 'ModuleType', 'NoneType', 'NotImplementedType', 'SimpleNamespace', 'TracebackType', 'UnionType', 'WrapperDescriptorType'], True)),
    'type(f) is types.FunctionType': ('ok', {'module def': True, 'module async def': True, 'nested def': True, 'closure': True, 'lambda': True, 'method off its class': True, 'staticmethod': True, 'lambda off its class': True, 'FunctionType()': True}),
    'f.__class__ is types.FunctionType': ('ok', {'module def': True, 'module async def': True, 'nested def': True, 'closure': True, 'lambda': True, 'method off its class': True, 'staticmethod': True, 'lambda off its class': True, 'FunctionType()': True}),
    'isinstance(f, types.FunctionType)': ('ok', {'module def': True, 'module async def': True, 'nested def': True, 'closure': True, 'lambda': True, 'method off its class': True, 'staticmethod': True, 'lambda off its class': True, 'FunctionType()': True}),
    'type(f) while _types is blocked': ('ok', [True, True, True, True, True, True, True, True, True, True, True]),
    'what is not a function': ('ok', {'bound method': ('method', False), 'bound classmethod': ('method', False), 'builtin': ('builtin_function_or_method', False), 'method descriptor': ('method_descriptor', False), 'slot wrapper': ('wrapper_descriptor', False), 'class': ('type', False), 'partial': ('partial', False)}),
    'a table keyed by type finds a lambda': ('ok', 'function'),
    'the type makes a function': ('ok', (1, 5, 6)),
    'subclassing the type of a lambda': ('TypeError', "type 'function' is not an acceptable base type"),
    'subclassing it while _types is blocked': ('TypeError', "type 'function' is not an acceptable base type"),
    'copying a lambda': ('ok', [True]),
    'type(sys.implementation)': ('ok', (True, True, True)),
    'its repr': ('ok', True),
    'its attributes': ('ok', ['name', 'cache_tag', 'version', 'hexversion', '_multiarch', 'supports_isolated_interpreters']),
    'hashing it': 'TypeError',
    'it has no __name__': ('AttributeError', "'types.SimpleNamespace' object has no attribute '__name__'"),
    'it equals a copy': ('ok', (True, False, True)),
    'pickling it': ('PicklingError', "Can't pickle <class 'sys.version_info'>: it's not the same object as sys.version_info"),
    'from sys import implementation': ('ok', True),
    'FunctionType.__code__ and the rest': ('ok', ["<attribute '__code__' of 'function' objects>", "<attribute '__defaults__' of 'function' objects>", "<attribute '__kwdefaults__' of 'function' objects>", "<member '__closure__' of 'function' objects>", "<member '__globals__' of 'function' objects>", "<member '__builtins__' of 'function' objects>"]),
    'their types': ('ok', [(True, False), (True, False), (True, False), (False, True), (False, True), (False, True)]),
    'their names': ('ok', [('__code__', 'function.__code__', True), ('__defaults__', 'function.__defaults__', True), ('__kwdefaults__', 'function.__kwdefaults__', True), ('__closure__', 'function.__closure__', True), ('__globals__', 'function.__globals__', True), ('__builtins__', 'function.__builtins__', True)]),
    'inspect on them': ('ok', [(True, False, True), (True, False, True), (True, False, True), (False, True, True), (False, True, True), (False, True, True)]),
    'they are in the __dict__': ('ok', [True, True, True, True, True, True]),
    'reading a function through them': ('ok', [[True, True, True, True, True, True, True, True, True], [True, True, True, True, True, True, True, True, True], [True, True, True, True, True, True, True, True, True], [True, True, True, True, True, True, True, True, True], [True, True, True, True, True, True, True, True, True], [True, True, True, True, True, True, True, True, True]]),
    'reading something else through them': ('ok', [('TypeError', "descriptor '__code__' for 'function' objects doesn't apply to a 'int' object"), ('TypeError', "descriptor '__defaults__' for 'function' objects doesn't apply to a 'int' object"), ('TypeError', "descriptor '__kwdefaults__' for 'function' objects doesn't apply to a 'int' object"), ('TypeError', "descriptor '__closure__' for 'function' objects doesn't apply to a 'int' object"), ('TypeError', "descriptor '__globals__' for 'function' objects doesn't apply to a 'int' object"), ('TypeError', "descriptor '__builtins__' for 'function' objects doesn't apply to a 'int' object")]),
    'writing a function through them': ('ok', ((10, 20), None, ('TypeError', '__defaults__ must be set to a tuple object'), ('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute'))),
    'the function attributes still read': ('ok', ('module_function', (2,), {'c': 3}, None, True)),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for key, value in r.items():
            print('    %r: %r,' % (key, value))
        raise SystemExit
    for key in EXPECTED:
        actual = r[key]
        ok = actual == EXPECTED[key]
        print('%-5s %-45s -> %s' % ('OK' if ok else 'FAIL', key,
                                    'as expected' if ok else repr(actual)))
    print(SUMMARY)
