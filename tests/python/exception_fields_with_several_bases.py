"""The fields of a built-in exception that is one of several bases (#3846).

``class A(Mixin, StopIteration)'' read a method for ``value'', so ``yield from'' over an
iterator that raises one failed, and ``class A(StopIteration, KeyError)'' had no
``value''.  In the same way SystemExit after or before KeyError had no ``code'', and
AttributeError and NameError refused ``name=''.  EXPECTED is CPython 3.14's answers.  Run this file to compare.
"""

r = {}


def show(label, f):
    try: v = f()
    except BaseException as e: v = '%s: %s' % (type(e).__name__, e)
    r[label] = v


class E: pass


class C:
    seen = None
    def value_of(self): return self.value


class Raises:
    def __init__(self, k): self.k = k
    def __iter__(self): return self
    def __next__(self): raise self.k(7)


def both_ways(b, *others):
    for o in others:
        class A(o, b): pass
        class B(b, o): pass
        class S(A): pass
        for K, how in (A, 'after'), (B, 'before'), (S, 'subclass, after'):
            yield K, '%s %s %s' % (b.__name__, how, o.__name__)


def stored(k):
    k.value = 9
    return k.value, k.args


def delegate(k):
    got = yield from Raises(k)
    yield got


def caught_by(k):
    out = []
    for c in type(k).__mro__[:-1]:
        if not issubclass(c, BaseException): continue
        try: raise k
        except c as e: out.append(e is k)
    return out


for b in (StopIteration, SystemExit, AttributeError, NameError, ImportError, OSError, RuntimeError):
    for K, n in both_ways(b, E, KeyError, ValueError, LookupError):
        show(n + ', except', lambda: caught_by(K('m')))
        show(n + ', str and repr', lambda: (str(K('m')), repr(K('m')), K('m').args, K(1, 2).args, str(K())))
class Told(AttributeError):
    def __str__(self): return 'told'


class Late(Told, KeyError): pass
class Early(KeyError, Told): pass
class Own(AttributeError, KeyError):
    def __str__(self): return 'own ' + super().__str__()


show('KeyError and a __str__ in Python', lambda: (str(Late('m')), str(Early('m')), str(Own('m'))))
show('the class dict', lambda: ['__str__' in vars(k) for k in (Late, Early, Own)])
for K, n in both_ways(StopIteration, E, C, KeyError, IndexError, ZeroDivisionError):
    show(n + ', value', lambda: (K(3).value, K().value, K(1, 2).value, K((1, 2)).value))
    show(n + ', stored', lambda: stored(K(3)))
    show(n + ', read off the class', lambda: type(K.value).__name__)
    show(n + ', yield from', lambda: list(delegate(K)))
    show(n + ', text', lambda: (str(K(3)), repr(K(3))))
    show(n + ', caught', lambda: [isinstance(K(3), c) for c in K.__mro__])
for K, n in both_ways(SystemExit, E, KeyError):
    show(n, lambda: (K(3).code, K().code, K(1, 2).code))
for K, n in both_ways(AttributeError, E, KeyError, ValueError):
    show(n, lambda: (K('m', name='n', obj=5).name, K('m', name='n', obj=5).obj, K('m').name))
for K, n in both_ways(NameError, E, KeyError, ValueError):
    show(n, lambda: (K('m', name='n').name, K('m').name))
for K, n in both_ways(ImportError, E, KeyError, ValueError):
    show(n, lambda: (K('m', name='n', path='p').name, K('m', path='p').path, K('m').msg, str(K('m'))))
for K, n in both_ways(OSError, E, KeyError, ValueError):
    show(n, lambda: (K(2, 'x', 'f').errno, K(2, 'x').strerror, K(2, 'x', 'f').filename, str(K(2, 'x', 'f'))))
for K, n in both_ways(UnicodeDecodeError, E):
    show(n, lambda: (K('a', b'xy', 0, 1, 'r').reason, K('a', b'xy', 0, 1, 'r').start, K('a', b'xy', 0, 1, 'r').object))
for K, n in both_ways(SyntaxError, E, KeyError):
    show(n, lambda: (K('m', ('f', 1, 2, 't')).lineno, K('m', ('f', 1, 2, 't')).msg, K('m').text))
for K, n in both_ways(ExceptionGroup, E, ValueError):
    show(n, lambda: (len(K('m', [ValueError(1)]).exceptions), K('m', [ValueError(1)]).message))

EXPECTED = {
    'StopIteration after E, except': [True, True, True, True],
    'StopIteration after E, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'StopIteration before E, except': [True, True, True, True],
    'StopIteration before E, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'StopIteration subclass, after E, except': [True, True, True, True, True],
    'StopIteration subclass, after E, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'StopIteration after KeyError, except': [True, True, True, True, True, True],
    'StopIteration after KeyError, str and repr': ("'m'", "A('m')", ('m',), (1, 2), ''),
    'StopIteration before KeyError, except': [True, True, True, True, True, True],
    'StopIteration before KeyError, str and repr': ("'m'", "B('m')", ('m',), (1, 2), ''),
    'StopIteration subclass, after KeyError, except': [True, True, True, True, True, True, True],
    'StopIteration subclass, after KeyError, str and repr': ("'m'", "S('m')", ('m',), (1, 2), ''),
    'StopIteration after ValueError, except': [True, True, True, True, True],
    'StopIteration after ValueError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'StopIteration before ValueError, except': [True, True, True, True, True],
    'StopIteration before ValueError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'StopIteration subclass, after ValueError, except': [True, True, True, True, True, True],
    'StopIteration subclass, after ValueError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'StopIteration after LookupError, except': [True, True, True, True, True],
    'StopIteration after LookupError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'StopIteration before LookupError, except': [True, True, True, True, True],
    'StopIteration before LookupError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'StopIteration subclass, after LookupError, except': [True, True, True, True, True, True],
    'StopIteration subclass, after LookupError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'SystemExit after E, except': [True, True, True],
    'SystemExit after E, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'SystemExit before E, except': [True, True, True],
    'SystemExit before E, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'SystemExit subclass, after E, except': [True, True, True, True],
    'SystemExit subclass, after E, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'SystemExit after KeyError, except': [True, True, True, True, True, True],
    'SystemExit after KeyError, str and repr': ("'m'", "A('m')", ('m',), (1, 2), ''),
    'SystemExit before KeyError, except': [True, True, True, True, True, True],
    'SystemExit before KeyError, str and repr': ("'m'", "B('m')", ('m',), (1, 2), ''),
    'SystemExit subclass, after KeyError, except': [True, True, True, True, True, True, True],
    'SystemExit subclass, after KeyError, str and repr': ("'m'", "S('m')", ('m',), (1, 2), ''),
    'SystemExit after ValueError, except': [True, True, True, True, True],
    'SystemExit after ValueError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'SystemExit before ValueError, except': [True, True, True, True, True],
    'SystemExit before ValueError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'SystemExit subclass, after ValueError, except': [True, True, True, True, True, True],
    'SystemExit subclass, after ValueError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'SystemExit after LookupError, except': [True, True, True, True, True],
    'SystemExit after LookupError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'SystemExit before LookupError, except': [True, True, True, True, True],
    'SystemExit before LookupError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'SystemExit subclass, after LookupError, except': [True, True, True, True, True, True],
    'SystemExit subclass, after LookupError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'AttributeError after E, except': [True, True, True, True],
    'AttributeError after E, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'AttributeError before E, except': [True, True, True, True],
    'AttributeError before E, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'AttributeError subclass, after E, except': [True, True, True, True, True],
    'AttributeError subclass, after E, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'AttributeError after KeyError, except': [True, True, True, True, True, True],
    'AttributeError after KeyError, str and repr': ("'m'", "A('m')", ('m',), (1, 2), ''),
    'AttributeError before KeyError, except': [True, True, True, True, True, True],
    'AttributeError before KeyError, str and repr': ("'m'", "B('m')", ('m',), (1, 2), ''),
    'AttributeError subclass, after KeyError, except': [True, True, True, True, True, True, True],
    'AttributeError subclass, after KeyError, str and repr': ("'m'", "S('m')", ('m',), (1, 2), ''),
    'AttributeError after ValueError, except': [True, True, True, True, True],
    'AttributeError after ValueError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'AttributeError before ValueError, except': [True, True, True, True, True],
    'AttributeError before ValueError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'AttributeError subclass, after ValueError, except': [True, True, True, True, True, True],
    'AttributeError subclass, after ValueError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'AttributeError after LookupError, except': [True, True, True, True, True],
    'AttributeError after LookupError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'AttributeError before LookupError, except': [True, True, True, True, True],
    'AttributeError before LookupError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'AttributeError subclass, after LookupError, except': [True, True, True, True, True, True],
    'AttributeError subclass, after LookupError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'NameError after E, except': [True, True, True, True],
    'NameError after E, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'NameError before E, except': [True, True, True, True],
    'NameError before E, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'NameError subclass, after E, except': [True, True, True, True, True],
    'NameError subclass, after E, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'NameError after KeyError, except': [True, True, True, True, True, True],
    'NameError after KeyError, str and repr': ("'m'", "A('m')", ('m',), (1, 2), ''),
    'NameError before KeyError, except': [True, True, True, True, True, True],
    'NameError before KeyError, str and repr': ("'m'", "B('m')", ('m',), (1, 2), ''),
    'NameError subclass, after KeyError, except': [True, True, True, True, True, True, True],
    'NameError subclass, after KeyError, str and repr': ("'m'", "S('m')", ('m',), (1, 2), ''),
    'NameError after ValueError, except': [True, True, True, True, True],
    'NameError after ValueError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'NameError before ValueError, except': [True, True, True, True, True],
    'NameError before ValueError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'NameError subclass, after ValueError, except': [True, True, True, True, True, True],
    'NameError subclass, after ValueError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'NameError after LookupError, except': [True, True, True, True, True],
    'NameError after LookupError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'NameError before LookupError, except': [True, True, True, True, True],
    'NameError before LookupError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'NameError subclass, after LookupError, except': [True, True, True, True, True, True],
    'NameError subclass, after LookupError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'ImportError after E, except': [True, True, True, True],
    'ImportError after E, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'ImportError before E, except': [True, True, True, True],
    'ImportError before E, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'ImportError subclass, after E, except': [True, True, True, True, True],
    'ImportError subclass, after E, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'ImportError after KeyError, except': [True, True, True, True, True, True],
    'ImportError after KeyError, str and repr': ("'m'", "A('m')", ('m',), (1, 2), ''),
    'ImportError before KeyError, except': [True, True, True, True, True, True],
    'ImportError before KeyError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'ImportError subclass, after KeyError, except': [True, True, True, True, True, True, True],
    'ImportError subclass, after KeyError, str and repr': ("'m'", "S('m')", ('m',), (1, 2), ''),
    'ImportError after ValueError, except': [True, True, True, True, True],
    'ImportError after ValueError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'ImportError before ValueError, except': [True, True, True, True, True],
    'ImportError before ValueError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'ImportError subclass, after ValueError, except': [True, True, True, True, True, True],
    'ImportError subclass, after ValueError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'ImportError after LookupError, except': [True, True, True, True, True],
    'ImportError after LookupError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'ImportError before LookupError, except': [True, True, True, True, True],
    'ImportError before LookupError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'ImportError subclass, after LookupError, except': [True, True, True, True, True, True],
    'ImportError subclass, after LookupError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'OSError after E, except': [True, True, True, True],
    'OSError after E, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'OSError before E, except': [True, True, True, True],
    'OSError before E, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'OSError subclass, after E, except': [True, True, True, True, True],
    'OSError subclass, after E, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'OSError after KeyError, except': [True, True, True, True, True, True],
    'OSError after KeyError, str and repr': ("'m'", "A('m')", ('m',), (1, 2), ''),
    'OSError before KeyError, except': [True, True, True, True, True, True],
    'OSError before KeyError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'OSError subclass, after KeyError, except': [True, True, True, True, True, True, True],
    'OSError subclass, after KeyError, str and repr': ("'m'", "S('m')", ('m',), (1, 2), ''),
    'OSError after ValueError, except': [True, True, True, True, True],
    'OSError after ValueError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'OSError before ValueError, except': [True, True, True, True, True],
    'OSError before ValueError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'OSError subclass, after ValueError, except': [True, True, True, True, True, True],
    'OSError subclass, after ValueError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'OSError after LookupError, except': [True, True, True, True, True],
    'OSError after LookupError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'OSError before LookupError, except': [True, True, True, True, True],
    'OSError before LookupError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'OSError subclass, after LookupError, except': [True, True, True, True, True, True],
    'OSError subclass, after LookupError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'RuntimeError after E, except': [True, True, True, True],
    'RuntimeError after E, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'RuntimeError before E, except': [True, True, True, True],
    'RuntimeError before E, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'RuntimeError subclass, after E, except': [True, True, True, True, True],
    'RuntimeError subclass, after E, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'RuntimeError after KeyError, except': [True, True, True, True, True, True],
    'RuntimeError after KeyError, str and repr': ("'m'", "A('m')", ('m',), (1, 2), ''),
    'RuntimeError before KeyError, except': [True, True, True, True, True, True],
    'RuntimeError before KeyError, str and repr': ("'m'", "B('m')", ('m',), (1, 2), ''),
    'RuntimeError subclass, after KeyError, except': [True, True, True, True, True, True, True],
    'RuntimeError subclass, after KeyError, str and repr': ("'m'", "S('m')", ('m',), (1, 2), ''),
    'RuntimeError after ValueError, except': [True, True, True, True, True],
    'RuntimeError after ValueError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'RuntimeError before ValueError, except': [True, True, True, True, True],
    'RuntimeError before ValueError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'RuntimeError subclass, after ValueError, except': [True, True, True, True, True, True],
    'RuntimeError subclass, after ValueError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'RuntimeError after LookupError, except': [True, True, True, True, True],
    'RuntimeError after LookupError, str and repr': ('m', "A('m')", ('m',), (1, 2), ''),
    'RuntimeError before LookupError, except': [True, True, True, True, True],
    'RuntimeError before LookupError, str and repr': ('m', "B('m')", ('m',), (1, 2), ''),
    'RuntimeError subclass, after LookupError, except': [True, True, True, True, True, True],
    'RuntimeError subclass, after LookupError, str and repr': ('m', "S('m')", ('m',), (1, 2), ''),
    'KeyError and a __str__ in Python': ('told', "'m'", "own 'm'"),
    'the class dict': [False, False, True],
    'StopIteration after E, value': (3, None, 1, (1, 2)),
    'StopIteration after E, stored': (9, (3,)),
    'StopIteration after E, read off the class': 'member_descriptor',
    'StopIteration after E, yield from': [7],
    'StopIteration after E, text': ('3', 'A(3)'),
    'StopIteration after E, caught': [True, True, True, True, True, True],
    'StopIteration before E, value': (3, None, 1, (1, 2)),
    'StopIteration before E, stored': (9, (3,)),
    'StopIteration before E, read off the class': 'member_descriptor',
    'StopIteration before E, yield from': [7],
    'StopIteration before E, text': ('3', 'B(3)'),
    'StopIteration before E, caught': [True, True, True, True, True, True],
    'StopIteration subclass, after E, value': (3, None, 1, (1, 2)),
    'StopIteration subclass, after E, stored': (9, (3,)),
    'StopIteration subclass, after E, read off the class': 'member_descriptor',
    'StopIteration subclass, after E, yield from': [7],
    'StopIteration subclass, after E, text': ('3', 'S(3)'),
    'StopIteration subclass, after E, caught': [True, True, True, True, True, True, True],
    'StopIteration after C, value': (3, None, 1, (1, 2)),
    'StopIteration after C, stored': (9, (3,)),
    'StopIteration after C, read off the class': 'member_descriptor',
    'StopIteration after C, yield from': [7],
    'StopIteration after C, text': ('3', 'A(3)'),
    'StopIteration after C, caught': [True, True, True, True, True, True],
    'StopIteration before C, value': (3, None, 1, (1, 2)),
    'StopIteration before C, stored': (9, (3,)),
    'StopIteration before C, read off the class': 'member_descriptor',
    'StopIteration before C, yield from': [7],
    'StopIteration before C, text': ('3', 'B(3)'),
    'StopIteration before C, caught': [True, True, True, True, True, True],
    'StopIteration subclass, after C, value': (3, None, 1, (1, 2)),
    'StopIteration subclass, after C, stored': (9, (3,)),
    'StopIteration subclass, after C, read off the class': 'member_descriptor',
    'StopIteration subclass, after C, yield from': [7],
    'StopIteration subclass, after C, text': ('3', 'S(3)'),
    'StopIteration subclass, after C, caught': [True, True, True, True, True, True, True],
    'StopIteration after KeyError, value': (3, None, 1, (1, 2)),
    'StopIteration after KeyError, stored': (9, (3,)),
    'StopIteration after KeyError, read off the class': 'member_descriptor',
    'StopIteration after KeyError, yield from': [7],
    'StopIteration after KeyError, text': ('3', 'A(3)'),
    'StopIteration after KeyError, caught': [True, True, True, True, True, True, True],
    'StopIteration before KeyError, value': (3, None, 1, (1, 2)),
    'StopIteration before KeyError, stored': (9, (3,)),
    'StopIteration before KeyError, read off the class': 'member_descriptor',
    'StopIteration before KeyError, yield from': [7],
    'StopIteration before KeyError, text': ('3', 'B(3)'),
    'StopIteration before KeyError, caught': [True, True, True, True, True, True, True],
    'StopIteration subclass, after KeyError, value': (3, None, 1, (1, 2)),
    'StopIteration subclass, after KeyError, stored': (9, (3,)),
    'StopIteration subclass, after KeyError, read off the class': 'member_descriptor',
    'StopIteration subclass, after KeyError, yield from': [7],
    'StopIteration subclass, after KeyError, text': ('3', 'S(3)'),
    'StopIteration subclass, after KeyError, caught': [True, True, True, True, True, True, True, True],
    'StopIteration after IndexError, value': (3, None, 1, (1, 2)),
    'StopIteration after IndexError, stored': (9, (3,)),
    'StopIteration after IndexError, read off the class': 'member_descriptor',
    'StopIteration after IndexError, yield from': [7],
    'StopIteration after IndexError, text': ('3', 'A(3)'),
    'StopIteration after IndexError, caught': [True, True, True, True, True, True, True],
    'StopIteration before IndexError, value': (3, None, 1, (1, 2)),
    'StopIteration before IndexError, stored': (9, (3,)),
    'StopIteration before IndexError, read off the class': 'member_descriptor',
    'StopIteration before IndexError, yield from': [7],
    'StopIteration before IndexError, text': ('3', 'B(3)'),
    'StopIteration before IndexError, caught': [True, True, True, True, True, True, True],
    'StopIteration subclass, after IndexError, value': (3, None, 1, (1, 2)),
    'StopIteration subclass, after IndexError, stored': (9, (3,)),
    'StopIteration subclass, after IndexError, read off the class': 'member_descriptor',
    'StopIteration subclass, after IndexError, yield from': [7],
    'StopIteration subclass, after IndexError, text': ('3', 'S(3)'),
    'StopIteration subclass, after IndexError, caught': [True, True, True, True, True, True, True, True],
    'StopIteration after ZeroDivisionError, value': (3, None, 1, (1, 2)),
    'StopIteration after ZeroDivisionError, stored': (9, (3,)),
    'StopIteration after ZeroDivisionError, read off the class': 'member_descriptor',
    'StopIteration after ZeroDivisionError, yield from': [7],
    'StopIteration after ZeroDivisionError, text': ('3', 'A(3)'),
    'StopIteration after ZeroDivisionError, caught': [True, True, True, True, True, True, True],
    'StopIteration before ZeroDivisionError, value': (3, None, 1, (1, 2)),
    'StopIteration before ZeroDivisionError, stored': (9, (3,)),
    'StopIteration before ZeroDivisionError, read off the class': 'member_descriptor',
    'StopIteration before ZeroDivisionError, yield from': [7],
    'StopIteration before ZeroDivisionError, text': ('3', 'B(3)'),
    'StopIteration before ZeroDivisionError, caught': [True, True, True, True, True, True, True],
    'StopIteration subclass, after ZeroDivisionError, value': (3, None, 1, (1, 2)),
    'StopIteration subclass, after ZeroDivisionError, stored': (9, (3,)),
    'StopIteration subclass, after ZeroDivisionError, read off the class': 'member_descriptor',
    'StopIteration subclass, after ZeroDivisionError, yield from': [7],
    'StopIteration subclass, after ZeroDivisionError, text': ('3', 'S(3)'),
    'StopIteration subclass, after ZeroDivisionError, caught': [True, True, True, True, True, True, True, True],
    'SystemExit after E': (3, None, (1, 2)),
    'SystemExit before E': (3, None, (1, 2)),
    'SystemExit subclass, after E': (3, None, (1, 2)),
    'SystemExit after KeyError': (3, None, (1, 2)),
    'SystemExit before KeyError': (3, None, (1, 2)),
    'SystemExit subclass, after KeyError': (3, None, (1, 2)),
    'AttributeError after E': ('n', 5, None),
    'AttributeError before E': ('n', 5, None),
    'AttributeError subclass, after E': ('n', 5, None),
    'AttributeError after KeyError': ('n', 5, None),
    'AttributeError before KeyError': ('n', 5, None),
    'AttributeError subclass, after KeyError': ('n', 5, None),
    'AttributeError after ValueError': ('n', 5, None),
    'AttributeError before ValueError': ('n', 5, None),
    'AttributeError subclass, after ValueError': ('n', 5, None),
    'NameError after E': ('n', None),
    'NameError before E': ('n', None),
    'NameError subclass, after E': ('n', None),
    'NameError after KeyError': ('n', None),
    'NameError before KeyError': ('n', None),
    'NameError subclass, after KeyError': ('n', None),
    'NameError after ValueError': ('n', None),
    'NameError before ValueError': ('n', None),
    'NameError subclass, after ValueError': ('n', None),
    'ImportError after E': ('n', 'p', 'm', 'm'),
    'ImportError before E': ('n', 'p', 'm', 'm'),
    'ImportError subclass, after E': ('n', 'p', 'm', 'm'),
    'ImportError after KeyError': ('n', 'p', 'm', "'m'"),
    'ImportError before KeyError': ('n', 'p', 'm', 'm'),
    'ImportError subclass, after KeyError': ('n', 'p', 'm', "'m'"),
    'ImportError after ValueError': ('n', 'p', 'm', 'm'),
    'ImportError before ValueError': ('n', 'p', 'm', 'm'),
    'ImportError subclass, after ValueError': ('n', 'p', 'm', 'm'),
    'OSError after E': (2, 'x', 'f', "[Errno 2] x: 'f'"),
    'OSError before E': (2, 'x', 'f', "[Errno 2] x: 'f'"),
    'OSError subclass, after E': (2, 'x', 'f', "[Errno 2] x: 'f'"),
    'OSError after KeyError': (2, 'x', 'f', "(2, 'x')"),
    'OSError before KeyError': (2, 'x', 'f', "[Errno 2] x: 'f'"),
    'OSError subclass, after KeyError': (2, 'x', 'f', "(2, 'x')"),
    'OSError after ValueError': (2, 'x', 'f', "[Errno 2] x: 'f'"),
    'OSError before ValueError': (2, 'x', 'f', "[Errno 2] x: 'f'"),
    'OSError subclass, after ValueError': (2, 'x', 'f', "[Errno 2] x: 'f'"),
    'UnicodeDecodeError after E': ('r', 0, b'xy'),
    'UnicodeDecodeError before E': ('r', 0, b'xy'),
    'UnicodeDecodeError subclass, after E': ('r', 0, b'xy'),
    'SyntaxError after E': (1, 'm', None),
    'SyntaxError before E': (1, 'm', None),
    'SyntaxError subclass, after E': (1, 'm', None),
    'SyntaxError after KeyError': (1, 'm', None),
    'SyntaxError before KeyError': (1, 'm', None),
    'SyntaxError subclass, after KeyError': (1, 'm', None),
    'ExceptionGroup after E': (1, 'm'),
    'ExceptionGroup before E': (1, 'm'),
    'ExceptionGroup subclass, after E': (1, 'm'),
    'ExceptionGroup after ValueError': (1, 'm'),
    'ExceptionGroup before ValueError': (1, 'm'),
    'ExceptionGroup subclass, after ValueError': (1, 'm'),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
