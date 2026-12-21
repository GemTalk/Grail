"""inspect.signature of a class, and of a callable object, is what the CALL
takes -- found and bound the way CPython's _signature_from_callable finds and
binds it.

Grail had its own rule, which read the method with getattr and skipped
anything it could not see a parameter spec on.  So a classmethod ``__new__``
kept its second parameter, a staticmethod, partial or partialmethod
``__init__`` reported ``()``, a staticmethod ``__call__`` on an instance lost
its first parameter, and a metaclass with no ``__init__`` reported ``()``
where CPython says it is not supported:

    class C:
        @classmethod
        def __new__(cls, cls2, a): ...
    inspect.signature(C)                # (cls2, a), CPython (a)

    class C:
        __init__ = functools.partial(lambda x, a, b: None, 2)
    inspect.signature(C)                # (), CPython (b)

Now each method is read raw (getattr_static) and bound as the call binds it
(its ``__get__``), so every kind of descriptor reports what the call takes.

Also here, all from test_inspect: a Python function's own
``__text_signature__``; an object that duck-types a function, read from its
code object; and an annotation naming something unbound, which is a NameError
in the default format, as in CPython.

The classes are defined inside functions, as test_inspect defines them inside
its test methods.  Every expectation was measured against CPython 3.14.8 with
``--emit``.
"""

import functools
import inspect
import sys
from annotationlib import Format

RESULTS = {}
CASES = []


def case(fn):
    CASES.append(fn)
    return fn


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        # The type only: a class's repr in a message names its module, which
        # is __main__ when the gate runs the file and not when SUnit imports it.
        return type(e).__name__


def sig(obj, **kw):
    return str(inspect.signature(obj, **kw))


def identity_wrapper(func):
    @functools.wraps(func)
    def wrapped(*args, **kwargs):
        return func(*args, **kwargs)
    return wrapped


def plain(func):
    return func


class custom_descriptor:
    def __init__(self, func):
        self.func = func

    def __get__(self, instance, owner):
        return self.func.__get__(instance, owner)


WRAPS = {'': plain, 'wrapped ': identity_wrapper}


@case
def init_kinds():
    out = {}
    for label, W in WRAPS.items():
        class C:
            @W
            def __init__(self, b): pass
        out[label + 'def'] = outcome(lambda: sig(C))

        class C:
            @classmethod
            @W
            def __init__(cls, b): pass
        out[label + 'classmethod'] = outcome(lambda: sig(C))

        class C:
            @staticmethod
            @W
            def __init__(b): pass
        out[label + 'staticmethod'] = outcome(lambda: sig(C))

        class A:
            @W
            def call(self, a): pass

        class C:
            __init__ = A().call
        out[label + 'bound method'] = outcome(lambda: sig(C))

        class C:
            __init__ = functools.partial(W(lambda x, a, b: None), 2)
        out[label + 'partial'] = outcome(lambda: sig(C))

        class C:
            @W
            def _init(self, x, a): pass
            __init__ = functools.partialmethod(_init, 2)
        out[label + 'partialmethod'] = outcome(lambda: sig(C))

        class C:
            @custom_descriptor
            @W
            def __init__(self, a): pass
        out[label + 'descriptor'] = outcome(lambda: sig(C))
        out[label + 'descriptor, unwrapped'] = outcome(
            lambda: sig(C, follow_wrapped=False))
    return out


@case
def new_kinds():
    out = {}
    for label, W in WRAPS.items():
        class C:
            @W
            def __new__(cls, a): return a
        out[label + 'def'] = outcome(lambda: sig(C))

        class C:
            @classmethod
            @W
            def __new__(cls, cls2, a): return a
        out[label + 'classmethod'] = outcome(lambda: sig(C))

        class C:
            @staticmethod
            @W
            def __new__(cls, a): return a
        out[label + 'staticmethod'] = outcome(lambda: sig(C))

        class A:
            @W
            def call(self, cls, a): return a

        class C:
            __new__ = A().call
        out[label + 'bound method'] = outcome(lambda: sig(C))

        class C:
            __new__ = functools.partial(W(lambda x, cls, a: (x, a)), 2)
        out[label + 'partial'] = outcome(lambda: sig(C))

        class C:
            __new__ = functools.partialmethod(W(lambda cls, x, a: (x, a)), 2)
        out[label + 'partialmethod'] = outcome(lambda: sig(C))

        class C:
            @custom_descriptor
            @W
            def __new__(cls, a): return a
        out[label + 'descriptor'] = outcome(lambda: sig(C))
    return out


@case
def new_builtin_kinds():
    class C:
        __new__ = str.__subclasscheck__
    out = {'builtin method': outcome(lambda: sig(C))}

    class C:
        __new__ = type.__or__.__get__(int, type)
    out['method-wrapper'] = outcome(lambda: sig(C))

    class C:
        __new__ = type.__or__
    out['wrapper descriptor'] = outcome(lambda: sig(C))
    return out


@case
def metaclass_call_kinds():
    out = {}
    for label, W in WRAPS.items():
        class CM(type):
            @W
            def __call__(cls, a): return a

        class C(metaclass=CM):
            def __init__(self, b): pass
        out[label + 'def'] = outcome(lambda: sig(C))

        class CM(type):
            @classmethod
            @W
            def __call__(cls, a): return a

        class C(metaclass=CM):
            def __init__(self, b): pass
        out[label + 'classmethod'] = outcome(lambda: sig(C))

        class CM(type):
            @staticmethod
            @W
            def __call__(a): return a

        class C(metaclass=CM):
            def __init__(self, b): pass
        out[label + 'staticmethod'] = outcome(lambda: sig(C))

        class A:
            @W
            def call(self, a): return a

        class CM(type):
            __call__ = A().call

        class C(metaclass=CM):
            def __init__(self, b): pass
        out[label + 'bound method'] = outcome(lambda: sig(C))

        class CM(type):
            @custom_descriptor
            @W
            def __call__(self, a): return a

        class C(metaclass=CM):
            def __init__(self, b): pass
        out[label + 'descriptor'] = outcome(lambda: sig(C))

    class CM(type):
        __call__ = functools.partial(lambda x, a, b: (x, a, b), 2)

    class C(metaclass=CM):
        def __init__(self, c): pass
    out['partial'] = outcome(lambda: sig(C))

    class CM(type):
        __call__ = functools.partialmethod(lambda self, x, a: (x, a), 2)

    class C(metaclass=CM):
        def __init__(self, b): pass
    out['partialmethod'] = outcome(lambda: sig(C))

    class CM(type):
        __call__ = ':'.join

    class C(metaclass=CM):
        def __init__(self, b): pass
    out['builtin method, which is no user method'] = outcome(lambda: sig(C))
    return out


@case
def metaclass_new_and_init():
    class CM(type):
        def __new__(mcls, name, bases, dct, *, foo=1):
            return super().__new__(mcls, name, bases, dct)

    class C(metaclass=CM):
        def __init__(self, b): pass
    out = {'class': outcome(lambda: sig(C)),
           'metaclass __new__': outcome(lambda: sig(CM))}

    class CMM(type):
        def __new__(mcls, name, bases, dct, *, foo=1):
            return super().__new__(mcls, name, bases, dct)

        def __call__(cls, nm, bs, dt):
            return type(nm, bs, dt)

    class CM(type, metaclass=CMM):
        def __new__(mcls, name, bases, dct, *, bar=2):
            return super().__new__(mcls, name, bases, dct)

    class C(metaclass=CM):
        def __init__(self, b): pass
    out['metametaclass'] = outcome(lambda: sig(CMM))
    out['metaclass called through its metaclass'] = outcome(lambda: sig(CM))
    out['class of that metaclass'] = outcome(lambda: sig(C))

    class CM(type):
        def __init__(cls, name, bases, dct, *, bar=2):
            return super().__init__(name, bases, dct)
    out['metaclass __init__'] = outcome(lambda: sig(CM))
    return out


@case
def nothing_user_defined():
    class C: pass

    class D(C): pass

    class M(type): pass

    class N(M): pass
    return {'class': outcome(lambda: sig(C)),
            'subclass': outcome(lambda: sig(D)),
            'metaclass': outcome(lambda: sig(M)),
            'submetaclass': outcome(lambda: sig(N))}


@case
def derived_classes():
    class B:
        def __new__(self, *args, **kwargs):
            return super().__new__(self)

        def __init__(self, value):
            self.value = value

    class D1(B):
        def __init__(self, value):
            super().__init__(value)

    class D2(D1):
        pass

    class A:
        def __new__(cls, a=1, *args, **kwargs):
            return object.__new__(cls)

    class E(A):
        def __init__(self, b): pass

    class F(A):
        pass
    return {'base': outcome(lambda: sig(B)), 'own __init__': outcome(lambda: sig(D1)),
            'inherited __init__': outcome(lambda: sig(D2)),
            'own __init__ over a base __new__': outcome(lambda: sig(E)),
            'inherited __new__': outcome(lambda: sig(F))}


@case
def callable_objects():
    class Foo:
        def __call__(self, a): pass

    class Spam: pass

    class Bar(Spam, Foo): pass
    out = {'def': outcome(lambda: sig(Foo())), 'inherited def': outcome(lambda: sig(Bar())),
           'not callable': outcome(lambda: sig(Spam()))}

    class C:
        @classmethod
        def __call__(cls, a): pass
    out['classmethod'] = outcome(lambda: sig(C()))

    class C:
        @staticmethod
        def __call__(a): pass
    out['staticmethod'] = outcome(lambda: sig(C()))

    class A:
        def call(self, a): return a

    class C:
        __call__ = A().call
    out['bound method'] = outcome(lambda: sig(C()))

    class C:
        __call__ = functools.partial(lambda x, a, b: (x, a, b), 2)
    out['partial'] = outcome(lambda: sig(C()))

    class C:
        __call__ = functools.partialmethod(lambda self, x, a: (x, a), 2)
    out['partialmethod'] = outcome(lambda: sig(C()))
    return out


@case
def text_signature_attributes():
    class C:
        __text_signature__ = '(a, /, b, c=True)'

        def __call__(self, *args, **kwargs): pass
    c = C()
    out = {'the class, whose own text CPython does not read': outcome(lambda: sig(C)),
           'an instance reads its class text': outcome(lambda: sig(C()))}
    c.__text_signature__ = '(x, y)'
    out['an instance reads its own text'] = outcome(lambda: sig(c))

    def func(*args, **kwargs): pass
    for text in ('($self, a, b=1, *args, c, d=2, **kwargs)',
                 '($self, a, b=1, /, *args, c, d=2, **kwargs)',
                 '(self, a=1+2, b=4-3, c=1 | 3 | 16)',
                 '(self, a=1,\nb=2,\n\n\n   c=3)',
                 '(self, x=does_not_exist)',
                 '(self, x=sys, y=inspect)',
                 '(self, 123)'):
        func.__text_signature__ = text
        out['function ' + text.replace('\n', ' ')] = outcome(lambda: sig(func))
    return out


@case
def function_like_objects():
    def func(a, b, *args, kwonly=True, kwonlyreq, **kwargs): pass

    class funclike:
        def __init__(self, func):
            self.__name__ = func.__name__
            self.__code__ = func.__code__
            self.__annotations__ = func.__annotations__
            self.__defaults__ = func.__defaults__
            self.__kwdefaults__ = func.__kwdefaults__
            self.func = func

        def __call__(self, *args, **kwargs):
            return self.func(*args, **kwargs)
    out = {'duck function': outcome(lambda: sig(funclike(func))),
           'from_callable': outcome(lambda: str(inspect.Signature.from_callable(funclike(func))))}
    fl = funclike(func)
    del fl.__defaults__
    out['no __defaults__: its __call__'] = outcome(lambda: sig(fl))

    def foo(): pass
    foo = funclike(foo)
    foo.__annotations__ = None
    out['__annotations__ None'] = outcome(lambda: sig(foo))
    return out


@case
def unbound_annotation():
    def f(x: undefined) -> undefined2: pass
    return {'VALUE': outcome(lambda: sig(f)),
            'FORWARDREF names': outcome(
                lambda: list(inspect.signature(f, annotation_format=Format.FORWARDREF).parameters)),
            'STRING': outcome(lambda: sig(f, annotation_format=Format.STRING))}


def run_cases():
    return {fn.__name__: fn() for fn in CASES}


EXPECTED = {'init_kinds': {'def': '(b)',
                'classmethod': '(b)',
                'staticmethod': '(b)',
                'bound method': '(a)',
                'partial': '(b)',
                'partialmethod': '(a)',
                'descriptor': '(a)',
                'descriptor, unwrapped': '(a)',
                'wrapped def': '(b)',
                'wrapped classmethod': '(b)',
                'wrapped staticmethod': '(b)',
                'wrapped bound method': '(a)',
                'wrapped partial': '(b)',
                'wrapped partialmethod': '(a)',
                'wrapped descriptor': '(a)',
                'wrapped descriptor, unwrapped': '(*args, **kwargs)'},
 'new_kinds': {'def': '(a)',
               'classmethod': '(a)',
               'staticmethod': '(a)',
               'bound method': '(a)',
               'partial': '(a)',
               'partialmethod': '(a)',
               'descriptor': '(a)',
               'wrapped def': '(a)',
               'wrapped classmethod': '(a)',
               'wrapped staticmethod': '(a)',
               'wrapped bound method': '(a)',
               'wrapped partial': '(a)',
               'wrapped partialmethod': '(a)',
               'wrapped descriptor': '(a)'},
 'new_builtin_kinds': {'builtin method': 'ValueError',
                       'method-wrapper': 'ValueError',
                       'wrapper descriptor': 'ValueError'},
 'metaclass_call_kinds': {'def': '(a)',
                          'classmethod': '(a)',
                          'staticmethod': '(a)',
                          'bound method': '(a)',
                          'descriptor': '(a)',
                          'wrapped def': '(a)',
                          'wrapped classmethod': '(a)',
                          'wrapped staticmethod': '(a)',
                          'wrapped bound method': '(a)',
                          'wrapped descriptor': '(a)',
                          'partial': '(b)',
                          'partialmethod': '(a)',
                          'builtin method, which is no user method': '(b)'},
 'metaclass_new_and_init': {'class': '(b)',
                            'metaclass __new__': '(name, bases, dct, *, foo=1)',
                            'metametaclass': '(name, bases, dct, *, foo=1)',
                            'metaclass called through its metaclass': '(nm, bs, dt)',
                            'class of that metaclass': '(b)',
                            'metaclass __init__': '(name, bases, dct, *, bar=2)'},
 'nothing_user_defined': {'class': '()',
                          'subclass': '()',
                          'metaclass': 'ValueError',
                          'submetaclass': 'ValueError'},
 'derived_classes': {'base': '(*args, **kwargs)',
                     'own __init__': '(value)',
                     'inherited __init__': '(value)',
                     'own __init__ over a base __new__': '(b)',
                     'inherited __new__': '(a=1, *args, **kwargs)'},
 'callable_objects': {'def': '(a)',
                      'inherited def': '(a)',
                      'not callable': 'TypeError',
                      'classmethod': '(a)',
                      'staticmethod': '(a)',
                      'bound method': '(a)',
                      'partial': '(b)',
                      'partialmethod': '(a)'},
 'text_signature_attributes': {'the class, whose own text CPython does not read': '()',
                               'an instance reads its class text': '(a, /, b, c=True)',
                               'an instance reads its own text': '(x, y)',
                               'function ($self, a, b=1, *args, c, d=2, **kwargs)': '(self, /, a, '
                                                                                    'b=1, *args, '
                                                                                    'c, d=2, '
                                                                                    '**kwargs)',
                               'function ($self, a, b=1, /, *args, c, d=2, **kwargs)': '(self, a, '
                                                                                       'b=1, /, '
                                                                                       '*args, c, '
                                                                                       'd=2, '
                                                                                       '**kwargs)',
                               'function (self, a=1+2, b=4-3, c=1 | 3 | 16)': '(self, a=3, b=1, '
                                                                              'c=19)',
                               'function (self, a=1, b=2,      c=3)': '(self, a=1, b=2, c=3)',
                               'function (self, x=does_not_exist)': 'ValueError',
                               'function (self, x=sys, y=inspect)': 'ValueError',
                               'function (self, 123)': 'ValueError'},
 'function_like_objects': {'duck function': '(a, b, *args, kwonly=True, kwonlyreq, **kwargs)',
                           'from_callable': '(a, b, *args, kwonly=True, kwonlyreq, **kwargs)',
                           'no __defaults__: its __call__': '(*args, **kwargs)',
                           '__annotations__ None': '()'},
 'unbound_annotation': {'VALUE': 'NameError',
                        'FORWARDREF names': ['x'],
                        'STRING': "(x: 'undefined') -> 'undefined2'"}}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


ACTUAL = run_cases()
for _group, _answers in ACTUAL.items():
    for _label, _got in _answers.items():
        _want = EXPECTED.get(_group, {}).get(_label, '<no expectation>')
        RESULTS[_group + ': ' + _label] = (_got == _want) or (
            'got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)
