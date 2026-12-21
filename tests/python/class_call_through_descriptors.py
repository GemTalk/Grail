"""Calling a class finds its metaclass's ``__call__``, and an instance's
``__init__``, the way CPython's slots do: read off the type, then bound by
whatever ``__get__`` the value has.

Three ways Grail got it wrong:

* a ``@classmethod`` or ``@staticmethod`` ``def __call__`` on a metaclass
  made ``C(1)`` an uncatchable doesNotUnderstand of ``#'__call__:'``.  The def
  compiles onto the metaclass's class side, and the instance-side forwarder
  that reaches it was run against the class being called;

* any other ``__call__`` that is not a plain def was bound by prepending the
  class.  A classmethod got the class where CPython passes the metaclass;
  a bound method, a builtin (``':'.join``) or a callable instance got the
  class as an extra argument; a descriptor's own ``__get__`` was never asked:

      class CM(type):
          __call__ = ':'.join
      class C(metaclass=CM): pass
      C('bc')          # Grail: TypeError, CPython: 'b:c'

* a ``@staticmethod def __init__(b)`` never ran: object's own ``__init__``
  answered instead and refused the argument.

The classes are defined inside functions, so each case builds its own.
Exceptions are recorded by type, since a message names a qualified name.
Every expectation was measured against CPython 3.14.8 with ``--emit``.
"""

import functools
import sys

RESULTS = {}
CASES = []


def case(fn):
    CASES.append(fn)
    return fn


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


def identity_wrapper(func):
    @functools.wraps(func)
    def wrapped(*args, **kwargs):
        return func(*args, **kwargs)
    return wrapped


@case
def metaclass_call_defs():
    out = {}

    def plain():
        class CM(type):
            def __call__(cls, a):
                return ('plain', cls.__name__, a)
        class C(metaclass=CM):
            pass
        return C(1)
    out['plain def'] = outcome(plain)

    def plain_inherited():
        class CM(type):
            def __call__(cls, a):
                return ('plain', cls.__name__, a)
        class C(metaclass=CM):
            pass
        class D(C):
            pass
        return D(1)
    out['plain def, inherited class'] = outcome(plain_inherited)

    def classmethod_def():
        class CM(type):
            @classmethod
            def __call__(cls, a):
                return ('cm', cls.__name__, a)
        class C(metaclass=CM):
            def __init__(self, b):
                pass
        return C(1)
    out['classmethod def'] = outcome(classmethod_def)

    def staticmethod_def():
        class CM(type):
            @staticmethod
            def __call__(a):
                return ('sm', a)
        class C(metaclass=CM):
            def __init__(self, b):
                pass
        return C(1)
    out['staticmethod def'] = outcome(staticmethod_def)

    def staticmethod_keyword():
        class CM(type):
            @staticmethod
            def __call__(a, *, k=0):
                return ('sm', a, k)
        class C(metaclass=CM):
            pass
        return C(1, k=2)
    out['staticmethod def with a keyword'] = outcome(staticmethod_keyword)

    def staticmethod_wrong_count():
        class CM(type):
            @staticmethod
            def __call__(a):
                return a
        class C(metaclass=CM):
            pass
        return C(1, 2)
    out['staticmethod def, too many arguments'] = outcome(staticmethod_wrong_count)

    def classmethod_sub_metaclass():
        class CM(type):
            @classmethod
            def __call__(cls, a):
                return ('cm', cls.__name__, a)
        class CM2(CM):
            pass
        class C(metaclass=CM2):
            pass
        return C(1)
    out['classmethod def, inherited metaclass'] = outcome(classmethod_sub_metaclass)

    def classmethod_wrapped():
        class CM(type):
            @classmethod
            @identity_wrapper
            def __call__(cls, a):
                return ('cm', cls.__name__, a)
        class C(metaclass=CM):
            pass
        return C(1)
    out['wrapped classmethod def'] = outcome(classmethod_wrapped)

    def staticmethod_wrapped():
        class CM(type):
            @staticmethod
            @identity_wrapper
            def __call__(a):
                return ('sm', a)
        class C(metaclass=CM):
            pass
        return C(1)
    out['wrapped staticmethod def'] = outcome(staticmethod_wrapped)

    def plain_over_classmethod():
        class CM(type):
            @classmethod
            def __call__(cls, a):
                return ('cm', cls.__name__, a)
        class CM2(CM):
            def __call__(cls, a):
                return ('plain', cls.__name__, a)
        class C(metaclass=CM2):
            pass
        return C(1)
    out['plain def over a classmethod'] = outcome(plain_over_classmethod)

    def classmethod_over_plain():
        class CM(type):
            def __call__(cls, a):
                return ('plain', cls.__name__, a)
        class CM2(CM):
            @classmethod
            def __call__(cls, a):
                return ('cm', cls.__name__, a)
        class C(metaclass=CM2):
            pass
        return C(1)
    out['classmethod def over a plain def'] = outcome(classmethod_over_plain)

    def super_call():
        class CM(type):
            def __call__(cls, *a):
                inst = super().__call__(*a)
                inst.tag = 'made'
                return inst
        class C(metaclass=CM):
            def __init__(self, x):
                self.x = x
        c = C(4)
        return (type(c).__name__, c.x, c.tag)
    out['plain def delegating to type.__call__'] = outcome(super_call)

    return out


@case
def metaclass_call_values():
    out = {}

    def function():
        def f(cls, a):
            return ('f', cls.__name__, a)
        class CM(type):
            __call__ = f
        class C(metaclass=CM):
            pass
        return C(1)
    out['function'] = outcome(function)

    def lambda_():
        class CM(type):
            __call__ = lambda cls, a: ('lambda', cls.__name__, a)
        class C(metaclass=CM):
            pass
        return C(1)
    out['lambda'] = outcome(lambda_)

    def staticmethod_value():
        def f(a):
            return ('f', a)
        class CM(type):
            __call__ = staticmethod(f)
        class C(metaclass=CM):
            pass
        return C(1)
    out['staticmethod object'] = outcome(staticmethod_value)

    def classmethod_value():
        def f(cls, a):
            return ('f', cls.__name__, a)
        class CM(type):
            __call__ = classmethod(f)
        class C(metaclass=CM):
            pass
        return C(1)
    out['classmethod object'] = outcome(classmethod_value)

    def bound_method():
        class K:
            def m(self, a):
                return ('m', type(self).__name__, a)
        class CM(type):
            __call__ = K().m
        class C(metaclass=CM):
            pass
        return C(1)
    out['bound method'] = outcome(bound_method)

    def builtin():
        class CM(type):
            __call__ = ':'.join
        class C(metaclass=CM):
            pass
        return C('bc')
    out['builtin method'] = outcome(builtin)

    def method_wrapper():
        class CM(type):
            __call__ = (2).__pow__
        class C(metaclass=CM):
            pass
        return C(5)
    out['method-wrapper'] = outcome(method_wrapper)

    def a_class():
        class CM(type):
            __call__ = list
        class C(metaclass=CM):
            pass
        return C('ab')
    out['a class'] = outcome(a_class)

    def callable_instance():
        class F:
            def __call__(self, *a):
                return ('F', a)
        class CM(type):
            __call__ = F()
        class C(metaclass=CM):
            pass
        return C(1)
    out['callable instance'] = outcome(callable_instance)

    def descriptor():
        class D:
            def __get__(self, inst, owner):
                return lambda *a: ('got', inst.__name__, owner.__name__, a)
        class CM(type):
            __call__ = D()
        class C(metaclass=CM):
            pass
        return C(1)
    out['descriptor'] = outcome(descriptor)

    def typed_dict():
        from typing import TypedDict
        class Movie(TypedDict):
            name: str
        m = Movie(name='x')
        return (type(m).__name__, m)
    out['TypedDict, whose metaclass says __call__ = dict'] = outcome(typed_dict)

    return out


@case
def init_defs():
    out = {}

    def run(make):
        seen = []
        make(seen)
        return seen

    def plain(seen):
        class C:
            def __init__(self, b):
                seen.append(('C', b))
        C(1)
    out['plain def'] = outcome(lambda: run(plain))

    def classmethod_def(seen):
        class C:
            @classmethod
            def __init__(cls, b):
                seen.append((cls.__name__, b))
        C(1)
    out['classmethod def'] = outcome(lambda: run(classmethod_def))

    def classmethod_no_args(seen):
        class C:
            @classmethod
            def __init__(cls):
                seen.append(cls.__name__)
        C()
    out['classmethod def taking only cls'] = outcome(lambda: run(classmethod_no_args))

    def staticmethod_def(seen):
        class C:
            @staticmethod
            def __init__(b):
                seen.append(('C', b))
        C(1)
    out['staticmethod def'] = outcome(lambda: run(staticmethod_def))

    def staticmethod_two(seen):
        class C:
            @staticmethod
            def __init__(b, c):
                seen.append(('C', b, c))
        C(1, 2)
    out['staticmethod def of two'] = outcome(lambda: run(staticmethod_two))

    def staticmethod_keyword(seen):
        class C:
            @staticmethod
            def __init__(b=0, *, k=5):
                seen.append(('C', b, k))
        C(k=7)
    out['staticmethod def with a keyword'] = outcome(lambda: run(staticmethod_keyword))

    def staticmethod_inherited(seen):
        class C:
            @staticmethod
            def __init__(b):
                seen.append(('C', b))
        class D(C):
            pass
        D(3)
    out['staticmethod def, inherited'] = outcome(lambda: run(staticmethod_inherited))

    def static_over_plain(seen):
        class B:
            def __init__(self, x):
                seen.append(('B', x))
        class C(B):
            @staticmethod
            def __init__(b):
                seen.append(('C', b))
        C(5)
    out['staticmethod def over a plain def'] = outcome(lambda: run(static_over_plain))

    def plain_over_static(seen):
        class B:
            @staticmethod
            def __init__(b):
                seen.append(('B', b))
        class C(B):
            def __init__(self, x):
                seen.append(('C', x))
        C(5)
    out['plain def over a staticmethod def'] = outcome(lambda: run(plain_over_static))

    def staticmethod_instance_type(seen):
        class C:
            @staticmethod
            def __init__(b):
                seen.append(b)
        seen.append(type(C(1)).__name__)
    out['staticmethod def, what the call answers'] = outcome(lambda: run(staticmethod_instance_type))

    return out


def run_cases():
    return {fn.__name__: fn() for fn in CASES}


EXPECTED = {'metaclass_call_defs': {'plain def': ('plain', 'C', 1),
                                    'plain def, inherited class': ('plain', 'D', 1),
                                    'classmethod def': ('cm', 'CM', 1),
                                    'staticmethod def': ('sm', 1),
                                    'staticmethod def with a keyword': ('sm', 1, 2),
                                    'staticmethod def, too many arguments': 'TypeError',
                                    'classmethod def, inherited metaclass': ('cm', 'CM2', 1),
                                    'wrapped classmethod def': ('cm', 'CM', 1),
                                    'wrapped staticmethod def': ('sm', 1),
                                    'plain def over a classmethod': ('plain', 'C', 1),
                                    'classmethod def over a plain def': ('cm', 'CM2', 1),
                                    'plain def delegating to type.__call__': ('C', 4, 'made')},
            'metaclass_call_values': {'function': ('f', 'C', 1),
                                      'lambda': ('lambda', 'C', 1),
                                      'staticmethod object': ('f', 1),
                                      'classmethod object': ('f', 'CM', 1),
                                      'bound method': ('m', 'K', 1),
                                      'builtin method': 'b:c',
                                      'method-wrapper': 32,
                                      'a class': ['a', 'b'],
                                      'callable instance': ('F', (1,)),
                                      'descriptor': ('got', 'C', 'CM', (1,)),
                                      'TypedDict, whose metaclass says __call__ = dict': ('dict',
                                                                                          {'name': 'x'})},
            'init_defs': {'plain def': [('C', 1)],
                          'classmethod def': [('C', 1)],
                          'classmethod def taking only cls': ['C'],
                          'staticmethod def': [('C', 1)],
                          'staticmethod def of two': [('C', 1, 2)],
                          'staticmethod def with a keyword': [('C', 0, 7)],
                          'staticmethod def, inherited': [('C', 3)],
                          'staticmethod def over a plain def': [('C', 5)],
                          'plain def over a staticmethod def': [('C', 5)],
                          'staticmethod def, what the call answers': [1, 'C']}}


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
