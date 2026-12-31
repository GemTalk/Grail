"""What calling a class runs when it has a metaclass, and when that is looked up.

A metaclass that defines no __call__ constructs the class as type does.  One
assigned later, on the metaclass or a base of it, takes over from the next
call, and deleting it gives the ordinary construction back.
"""

def outcome(f):
    try: return f()
    except Exception as e: return type(e).__name__ + ': ' + str(e)
RESULTS = []
def check(name, got, want): RESULTS.append((name, got, want))

class M(type): pass
class Early(metaclass=M): pass
class M2(type): pass
class Late(metaclass=M2):
    def __init__(self, *a): self.a = a
M.__call__ = lambda cls, *a: ('early', cls.__name__, a)
check('assigned before the first call', outcome(lambda: Early(1)), ('early', 'Early', (1,)))
check('ordinary first', Late(1, 2).a, (1, 2))
M2.__call__ = lambda cls, *a: ('late', cls.__name__, a)
check('assigned after the first call', outcome(lambda: Late(1)), ('late', 'Late', (1,)))
class SubLate(Late): pass
check('a subclass made later', outcome(lambda: SubLate(3)), ('late', 'SubLate', (3,)))
del M2.__call__
check('deleted again', outcome(lambda: Late(4).a), (4,))

class Base(type):
    def __call__(cls, *a, **k):
        r = super().__call__(*a, **k); r.tag = 'base'; return r
class Derived(Base): pass
class D(metaclass=Derived):
    def __init__(self, x, *, y=0): self.x, self.y = x, y
d = D(1, y=2)
check('inherited __call__ wraps', (d.x, d.y, d.tag), (1, 2, 'base'))
class OneArg(type):
    def __call__(cls, x): return ('one', x)
class O(metaclass=OneArg): pass
class NoArg(type):
    def __call__(cls): return 'none'
class N(metaclass=NoArg): pass
check('no arguments', (N(), outcome(lambda: N(1)).startswith('TypeError')), ('none', True))
check('fixed arity', O(7), ('one', 7))
check('fixed arity, wrong count', outcome(lambda: O()).startswith('TypeError'), True)
check('type.__call__ by name', type.__call__(D, 5).x, 5)
class P(metaclass=M2):
    made = []
    def __new__(cls, *a): cls.made.append(a); return super().__new__(cls)
    def __init__(self, *a):
        if a: self.child = P()
p = P(1)
check('nested construction', (P.made, type(p.child) is P), ([(1,), ()], True))
check('too many arguments', outcome(lambda: type('E', (), {}, )(1)), 'TypeError: E() takes no arguments')
class E2(metaclass=M2): pass
check('too many, with a metaclass', outcome(lambda: E2(1)), 'TypeError: E2() takes no arguments')
class F(metaclass=M2):
    def __init__(self, a): pass
check('wrong arity', outcome(lambda: F()), "TypeError: F.__init__() missing 1 required positional argument: 'a'")
class G(metaclass=M2):
    def __new__(cls): return 5
check('__new__ answers another type', G(), 5)
from abc import ABC, abstractmethod
class Abs(ABC):
    @abstractmethod
    def f(self): ...
check('abstract', outcome(Abs), "TypeError: Can't instantiate abstract class Abs without an implementation for abstract method 'f'")
class Con(Abs):
    def f(self): return 'f'
    def __init__(self, v): self.v = v
check('concrete', (Con(3).v, Con(v=4).v, Con(5).f()), (3, 4, 'f'))
class M3(type): pass
class Kid(M3): pass
class Below(metaclass=Kid): pass
Below()
M3.__call__ = lambda cls: 'from the base metaclass'
check('assigned on a base of the metaclass', outcome(Below), 'from the base metaclass')
del M3.__call__
class M4(type): pass
class Via(metaclass=M4): pass
Via()
setattr(M4, '__call__', lambda cls: 'setattr')
check('through setattr', outcome(Via), 'setattr')
delattr(M4, '__call__')
check('through delattr', type(Via()) is Via, True)
class M5(type): pass
class Super(metaclass=M5): pass
Super()
def wrapped(cls, *a):
    return ('wrapped', type(type.__call__(cls, *a)) is cls)
M5.__call__ = wrapped
check('an assigned one can delegate', outcome(Super), ('wrapped', True))
names = [(t.__name__, t.__module__) for t in (
    int, bool, float, str, bytes, list, dict, range, object, property, tuple, set,
    frozenset, complex, bytearray, type, slice, memoryview, super, type(None),
    type(iter([])), type({}.keys()), ValueError, OSError, map, zip, type(sum),
    type(outcome), type(x for x in ''))]
check('names of built-in types', names, [(n, 'builtins') for n in (
    'int bool float str bytes list dict range object property tuple set '
    'frozenset complex bytearray type slice memoryview super NoneType '
    'list_iterator dict_keys ValueError OSError map zip builtin_function_or_method '
    'function generator').split()])
class Object: pass
class String: pass
check('classes that share a kernel name', [(c.__name__, c.__module__ == __name__) for c in (Object, String)],
      [('Object', True), ('String', True)])
import enum
class Color(enum.Enum): RED = 1
check('enum lookup', Color(1), Color.RED)

def mismatches():
    return ['%s: got %r, want %r' % r for r in RESULTS if r[1] != r[2]]


if __name__ == '__main__':
    for name, got, want in RESULTS:
        ok = got == want
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, want))
