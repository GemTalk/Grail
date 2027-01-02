"""A built-in function or operator on a class looks the special method up on the
class's metaclass, whatever kind of callable it is there and however it got there,
and super() or type's own gets past it to the default (#4174).
"""

import abc
import functools
import operator


def outcome(f, *args):
    try:
        r = f(*args)
    except Exception as e:
        return type(e).__name__
    return r.__name__ if isinstance(r, type) else r


# name: the operation, and what the metaclass's own method answers
SPECIAL = {
    '__add__': (lambda C: C + 1, 8),
    '__bool__': (bool, False),
    '__call__': (lambda C: C(), 7),
    '__contains__': (lambda C: 1 in C, True),
    '__delitem__': (lambda C: operator.delitem(C, 1), None),
    '__dir__': (dir, ['a']),
    '__eq__': (lambda C: C == 1, True),
    '__float__': (float, 2.5),
    '__format__': (lambda C: format(C, 'x'), 'F'),
    '__getattr__': (lambda C: C.zz, 'zz'),
    '__getitem__': (lambda C: C[1], 5),
    '__hash__': (hash, 9),
    '__index__': (operator.index, 3),
    '__instancecheck__': (lambda C: isinstance(1, C), True),
    '__int__': (int, 3),
    '__iter__': (list, (1, 2)),
    '__len__': (len, 6),
    '__lt__': (lambda C: C < 1, True),
    '__neg__': (operator.neg, 1),
    '__next__': (next, 1),
    '__or__': (lambda C: C | 1, 5),
    '__radd__': (lambda C: 1 + C, 8),
    '__repr__': (repr, 'R'),
    '__reversed__': (lambda C: list(reversed(C)), (2, 1)),
    '__round__': (round, 4),
    '__setitem__': (lambda C: operator.setitem(C, 1, 2), None),
    '__str__': (str, 'S'),
    '__subclasscheck__': (lambda C: issubclass(int, C), True),
}


def method(answer):
    return lambda cls, *args: iter(answer) if type(answer) is tuple else answer


def each(build):
    """What every operation answers for the class build makes."""
    return {name: outcome(operation, build(name, method(answer)))
            for name, (operation, answer) in SPECIAL.items()}


def fresh():
    class M(type):
        pass

    return M


def assigned_first():
    def build(name, f):
        M = fresh()
        setattr(M, name, f)

        class C(metaclass=M):
            pass

        return C
    return each(build)


def assigned_after():
    def build(name, f):
        M = fresh()

        class C(metaclass=M):
            pass

        setattr(M, name, f)
        return C
    return each(build)


def assigned_after_the_default_ran():
    def build(name, f):
        M = fresh()

        class C(metaclass=M):
            pass

        outcome(SPECIAL[name][0], C)
        setattr(M, name, f)
        return C
    return each(build)


def built_by_type():
    return each(lambda name, f: type('M', (type,), {name: f})('C', (), {}))


def inherited():
    def build(name, f):
        M = fresh()

        class N(M):
            pass

        class C(metaclass=N):
            pass

        setattr(M, name, f)
        return C
    return each(build)


def assigned_value(wrap):
    def build(name, f):
        M = fresh()

        class C(metaclass=M):
            pass

        setattr(M, name, wrap(f))
        return C
    return each(build)


def static():
    return assigned_value(lambda f: staticmethod(functools.partial(f, None)))


def partials():
    return assigned_value(lambda f: functools.partial(f, None))


def callable_objects():
    class K:
        def __init__(self, f):
            self.f = f

        def __call__(self, *args):
            return self.f(None, *args)

    return assigned_value(K)


def nones():
    return assigned_value(lambda f: None)


def deleted_again():
    def build(name, f):
        M = fresh()

        class C(metaclass=M):
            pass

        setattr(M, name, f)
        outcome(SPECIAL[name][0], C)
        delattr(M, name)
        return C
    r = each(build)
    return [name for name in r if r[name] == SPECIAL[name][1]]


def read_off_the_metaclass():
    """The assigned method called by hand, as M.__len__(C)."""
    args = {'__format__': ('x',), '__round__': (), '__setitem__': (1, 2), '__getattr__': ('zz',)}
    two = ('__add__', '__contains__', '__delitem__', '__eq__', '__getitem__', '__instancecheck__',
           '__lt__', '__or__', '__radd__', '__subclasscheck__')
    wrong = []
    for name, (operation, answer) in SPECIAL.items():
        M = fresh()

        class C(metaclass=M):
            pass

        given = args.get(name, (1,) if name in two else ())
        for f in method('first'), method(answer):
            setattr(M, name, f)
            got = [outcome(getattr(M, name), C, *given), outcome(M.__dict__[name], C, *given)]
            want = f(C, *given)
            if name not in ('__iter__', '__reversed__') and got != [want, want]:
                wrong.append((name, got))
    return wrong


def called_again_inside():
    """super().__call__ runs the class's own code, which may call the class again."""
    log = []

    class M(type):
        def __call__(cls, *args):
            log.append(cls.__name__)
            return super().__call__(*args)

    class MA(abc.ABCMeta):
        def __call__(cls, *args):
            log.append(cls.__name__)
            return super().__call__(*args)

    def init(self, n=0):
        self.inner = type(self)(n - 1) if n else None

    class A(metaclass=M):
        __init__ = init

    class B(A):
        def __init__(self, n=0):
            super().__init__(n)
            A()

    class L(list, metaclass=M):
        __init__ = init

    class T(tuple, metaclass=M):
        def __new__(cls, n=0):
            return super().__new__(cls, (T(n - 1),) if n else ())

    class Q(metaclass=MA):
        __init__ = init

    class X(Exception, metaclass=M):
        __init__ = init

    class Raises(metaclass=M):
        def __init__(self, n):
            raise ValueError

    Built = type('P', (M,), {})('Built', (), {'__init__': init})
    for cls in A, B, L, T, Q, X, Built:
        cls(2)
    outcome(Raises, 1)
    outcome(Raises, 1)
    type.__call__(A, 1)
    return ' '.join(log)


class Defs(type):
    def __str__(cls): return 'S'
    def __repr__(cls): return 'R'
    def __format__(cls, spec): return 'F' + spec
    def __int__(cls): return 3
    def __float__(cls): return 2.5
    def __reversed__(cls): return iter([2, 1])
    def __round__(cls, n=None): return n
    def __iter__(cls): return iter([1, 2])
    def __contains__(cls, x): return x == 1
    def __getitem__(cls, k): return k
    def __len__(cls): return 6
    def __enter__(cls): return 4
    def __exit__(cls, *exc): return True


class WithDefs(metaclass=Defs):
    def __str__(self): return 'instance S'
    def __format__(self, spec): return 'instance F'
    def __int__(self): return 30
    def __round__(self, n=None): return 'instance'
    def __reversed__(self): return iter([])
    def __len__(self): return 60


def defs():
    C = WithDefs
    with C as entered:
        raise ValueError
    return (str(C), repr(C), f'{C:x}', f'{C}', f'{C!s}', '%s %r' % (C, C), int(C), float(C),
            list(reversed(C)), round(C), round(C, 2), list(C), 1 in C, 2 in C, C[1, 2], len(C), entered)


def an_instance_has_its_own():
    c = WithDefs()
    return str(c), f'{c:x}', int(c), round(c), list(reversed(c)), len(c), outcome(list, c), outcome(float, c)


class Recursive(type):
    """Methods that use the operation again, for another argument."""

    def __getitem__(cls, k):
        return [cls[i] for i in k] if isinstance(k, tuple) else k * 2

    def __contains__(cls, x):
        return all(i in cls for i in x) if isinstance(x, tuple) else x == 1

    def __eq__(cls, o):
        return any(cls == i for i in o) if isinstance(o, tuple) else o == 'C'

    def __lt__(cls, o):
        return any(cls < i for i in o) if isinstance(o, tuple) else o == 'C'

    def __format__(cls, spec):
        return '<' + format(cls, spec[1:]) + '>' if spec.startswith('!') else 'f' + spec

    def __round__(cls, n=None):
        return round(cls, 2) if n is None else n

    __hash__ = type.__hash__


class RecursiveBelow(Recursive):
    def __getitem__(cls, k): return super().__getitem__(k)
    def __contains__(cls, x): return super().__contains__(x)
    def __eq__(cls, o): return super().__eq__(o)
    def __lt__(cls, o): return super().__lt__(o)
    def __format__(cls, spec): return super().__format__(spec)
    def __round__(cls, n=None): return super().__round__(n)
    __hash__ = type.__hash__


def used_again_inside():
    def check(C):
        return (C[1, 2], (1, 1) in C, (1, 2) in C, C == ('a', 'C'), C == ('a', 'b'),
                C < ('a', 'C'), C < ('a', 'b'), format(C, '!!x'), round(C))

    class C(metaclass=Recursive):
        pass

    class D(metaclass=RecursiveBelow):
        pass

    return check(C), check(D)


def the_default_through(call):
    """A method that ends in the default, called with arguments of its own."""
    class M(type):
        def __str__(cls): return 's' + call(M, cls, '__str__')
        def __repr__(cls): return 'r' + call(M, cls, '__repr__')
        def __format__(cls, spec): return 'f' + call(M, cls, '__format__', spec[1:])
        def __eq__(cls, o): return call(M, cls, '__eq__', o[0] if type(o) is list else o)
        def __ne__(cls, o): return call(M, cls, '__ne__', o[0])
        def __lt__(cls, o): return call(M, cls, '__lt__', o[0])
        def __hash__(cls): return call(M, cls, '__hash__')
        def __dir__(cls): return [n for n in call(M, cls, '__dir__') if n == 'mine']
        def __or__(cls, o): return call(M, cls, '__or__', o[0])

    C = M('C', (), {'mine': 1, '__module__': 'm'})
    return (repr(C), str(C), f'{C:x}', outcome(format, C, 'xy'), C == [C], C == [1], C != [C], C != [1],
            outcome(operator.lt, C, [1]), type(hash(C)) is int, hash(C) == hash(C), dir(C), (C | [int]).__args__[1] is int)


def through_super():
    return the_default_through(lambda M, cls, name, *args: getattr(super(M, cls), name)(*args))


def through_type():
    return the_default_through(lambda M, cls, name, *args: getattr(type, name)(cls, *args))


def through_object():
    class M(type):
        def __str__(cls): return 's' + object.__str__(cls)
        def __format__(cls, spec): return 'f' + object.__format__(cls, '')
        def __eq__(cls, o): return object.__eq__(cls, o)
        def __hash__(cls): return object.__hash__(cls) + 1

    C = M('C', (), {'__module__': 'm'})
    return str(C), f'{C:x}', C == C, C == 1, hash(C) == object.__hash__(C) + 1, outcome(object.__eq__, C, 1)


def missing_from_type():
    class M(type):
        def __iter__(cls): return super().__iter__()
        def __contains__(cls, x): return super().__contains__(x)
        def __getitem__(cls, k): return super().__getitem__(k)
        def __next__(cls): return super().__next__()
        def __len__(cls): return super().__len__()

    class C(metaclass=M):
        pass

    def refused(f):
        try:
            return f()
        except RecursionError:
            return 'without end'
        except (AttributeError, TypeError):
            return 'refused'

    return [refused(f) for f in (
        lambda: list(C), lambda: 1 in C, lambda: C[1], lambda: next(C), lambda: len(C))]


def instances_of_a_type_built_metaclass():
    P = type('P', (type,), {'__len__': lambda c: 6, 'm': lambda c: 1})
    F = P('F', (), {'a': 2})

    class G(metaclass=P):
        pass

    Q = type('Q', (P,), {'m': lambda c: 2})
    R = Q('R', (F,), {})
    return [(type(c) is P, type(c) is Q, isinstance(c, P), c.m(), len(c)) for c in (F, G, R)], R.a


RESULTS = {
    'assigned_first': {'__add__': 8,
                      '__bool__': False,
                      '__call__': 7,
                      '__contains__': True,
                      '__delitem__': None,
                      '__dir__': ['a'],
                      '__eq__': True,
                      '__float__': 2.5,
                      '__format__': 'F',
                      '__getattr__': 'zz',
                      '__getitem__': 5,
                      '__hash__': 9,
                      '__index__': 3,
                      '__instancecheck__': True,
                      '__int__': 3,
                      '__iter__': [1, 2],
                      '__len__': 6,
                      '__lt__': True,
                      '__neg__': 1,
                      '__next__': 1,
                      '__or__': 5,
                      '__radd__': 8,
                      '__repr__': 'R',
                      '__reversed__': [2, 1],
                      '__round__': 4,
                      '__setitem__': None,
                      '__str__': 'S',
                      '__subclasscheck__': True},
    'assigned_after': {'__add__': 8,
                      '__bool__': False,
                      '__call__': 7,
                      '__contains__': True,
                      '__delitem__': None,
                      '__dir__': ['a'],
                      '__eq__': True,
                      '__float__': 2.5,
                      '__format__': 'F',
                      '__getattr__': 'zz',
                      '__getitem__': 5,
                      '__hash__': 9,
                      '__index__': 3,
                      '__instancecheck__': True,
                      '__int__': 3,
                      '__iter__': [1, 2],
                      '__len__': 6,
                      '__lt__': True,
                      '__neg__': 1,
                      '__next__': 1,
                      '__or__': 5,
                      '__radd__': 8,
                      '__repr__': 'R',
                      '__reversed__': [2, 1],
                      '__round__': 4,
                      '__setitem__': None,
                      '__str__': 'S',
                      '__subclasscheck__': True},
    'assigned_after_the_default_ran': {'__add__': 8,
                                      '__bool__': False,
                                      '__call__': 7,
                                      '__contains__': True,
                                      '__delitem__': None,
                                      '__dir__': ['a'],
                                      '__eq__': True,
                                      '__float__': 2.5,
                                      '__format__': 'F',
                                      '__getattr__': 'zz',
                                      '__getitem__': 5,
                                      '__hash__': 9,
                                      '__index__': 3,
                                      '__instancecheck__': True,
                                      '__int__': 3,
                                      '__iter__': [1, 2],
                                      '__len__': 6,
                                      '__lt__': True,
                                      '__neg__': 1,
                                      '__next__': 1,
                                      '__or__': 5,
                                      '__radd__': 8,
                                      '__repr__': 'R',
                                      '__reversed__': [2, 1],
                                      '__round__': 4,
                                      '__setitem__': None,
                                      '__str__': 'S',
                                      '__subclasscheck__': True},
    'built_by_type': {'__add__': 8,
                     '__bool__': False,
                     '__call__': 7,
                     '__contains__': True,
                     '__delitem__': None,
                     '__dir__': ['a'],
                     '__eq__': True,
                     '__float__': 2.5,
                     '__format__': 'F',
                     '__getattr__': 'zz',
                     '__getitem__': 5,
                     '__hash__': 9,
                     '__index__': 3,
                     '__instancecheck__': True,
                     '__int__': 3,
                     '__iter__': [1, 2],
                     '__len__': 6,
                     '__lt__': True,
                     '__neg__': 1,
                     '__next__': 1,
                     '__or__': 5,
                     '__radd__': 8,
                     '__repr__': 'R',
                     '__reversed__': [2, 1],
                     '__round__': 4,
                     '__setitem__': None,
                     '__str__': 'S',
                     '__subclasscheck__': True},
    'inherited': {'__add__': 8,
                 '__bool__': False,
                 '__call__': 7,
                 '__contains__': True,
                 '__delitem__': None,
                 '__dir__': ['a'],
                 '__eq__': True,
                 '__float__': 2.5,
                 '__format__': 'F',
                 '__getattr__': 'zz',
                 '__getitem__': 5,
                 '__hash__': 9,
                 '__index__': 3,
                 '__instancecheck__': True,
                 '__int__': 3,
                 '__iter__': [1, 2],
                 '__len__': 6,
                 '__lt__': True,
                 '__neg__': 1,
                 '__next__': 1,
                 '__or__': 5,
                 '__radd__': 8,
                 '__repr__': 'R',
                 '__reversed__': [2, 1],
                 '__round__': 4,
                 '__setitem__': None,
                 '__str__': 'S',
                 '__subclasscheck__': True},
    'static': {'__add__': 8,
              '__bool__': False,
              '__call__': 7,
              '__contains__': True,
              '__delitem__': None,
              '__dir__': ['a'],
              '__eq__': True,
              '__float__': 2.5,
              '__format__': 'F',
              '__getattr__': 'zz',
              '__getitem__': 5,
              '__hash__': 9,
              '__index__': 3,
              '__instancecheck__': True,
              '__int__': 3,
              '__iter__': [1, 2],
              '__len__': 6,
              '__lt__': True,
              '__neg__': 1,
              '__next__': 1,
              '__or__': 5,
              '__radd__': 8,
              '__repr__': 'R',
              '__reversed__': [2, 1],
              '__round__': 4,
              '__setitem__': None,
              '__str__': 'S',
              '__subclasscheck__': True},
    'partials': {'__add__': 8,
                '__bool__': False,
                '__call__': 7,
                '__contains__': True,
                '__delitem__': None,
                '__dir__': ['a'],
                '__eq__': True,
                '__float__': 2.5,
                '__format__': 'F',
                '__getattr__': 'zz',
                '__getitem__': 5,
                '__hash__': 9,
                '__index__': 3,
                '__instancecheck__': True,
                '__int__': 3,
                '__iter__': [1, 2],
                '__len__': 6,
                '__lt__': True,
                '__neg__': 1,
                '__next__': 1,
                '__or__': 5,
                '__radd__': 8,
                '__repr__': 'R',
                '__reversed__': [2, 1],
                '__round__': 4,
                '__setitem__': None,
                '__str__': 'S',
                '__subclasscheck__': True},
    'callable_objects': {'__add__': 8,
                        '__bool__': False,
                        '__call__': 7,
                        '__contains__': True,
                        '__delitem__': None,
                        '__dir__': ['a'],
                        '__eq__': True,
                        '__float__': 2.5,
                        '__format__': 'F',
                        '__getattr__': 'zz',
                        '__getitem__': 5,
                        '__hash__': 9,
                        '__index__': 3,
                        '__instancecheck__': True,
                        '__int__': 3,
                        '__iter__': [1, 2],
                        '__len__': 6,
                        '__lt__': True,
                        '__neg__': 1,
                        '__next__': 1,
                        '__or__': 5,
                        '__radd__': 8,
                        '__repr__': 'R',
                        '__reversed__': [2, 1],
                        '__round__': 4,
                        '__setitem__': None,
                        '__str__': 'S',
                        '__subclasscheck__': True},
    'nones': {'__add__': 'TypeError',
             '__bool__': 'TypeError',
             '__call__': 'TypeError',
             '__contains__': 'TypeError',
             '__delitem__': 'TypeError',
             '__dir__': 'TypeError',
             '__eq__': 'TypeError',
             '__float__': 'TypeError',
             '__format__': 'TypeError',
             '__getattr__': 'TypeError',
             '__getitem__': 'TypeError',
             '__hash__': 'TypeError',
             '__index__': 'TypeError',
             '__instancecheck__': 'TypeError',
             '__int__': 'TypeError',
             '__iter__': 'TypeError',
             '__len__': 'TypeError',
             '__lt__': 'TypeError',
             '__neg__': 'TypeError',
             '__next__': 'TypeError',
             '__or__': 'TypeError',
             '__radd__': 'TypeError',
             '__repr__': 'TypeError',
             '__reversed__': 'TypeError',
             '__round__': 'TypeError',
             '__setitem__': 'TypeError',
             '__str__': 'TypeError',
             '__subclasscheck__': 'TypeError'},
    'deleted_again': [],
    'read_off_the_metaclass': [],
    'called_again_inside': 'A A A B B B A A A L L L T T T Q Q Q X X X Built Built Built Raises Raises A',
    'defs': ('S', 'R', 'Fx', 'F', 'S', 'S R', 3, 2.5, [2, 1], None, 2, [1, 2], True, False, (1, 2),
            6, 4),
    'an_instance_has_its_own': ('instance S', 'instance F', 30, 'instance', [], 60, 'TypeError', 'TypeError'),
    'used_again_inside': (([2, 4], True, False, True, False, True, False, '<<fx>>', 2),
                         ([2, 4], True, False, True, False, True, False, '<<fx>>', 2)),
    'through_super': ("r<class 'm.C'>", "sr<class 'm.C'>", "fsr<class 'm.C'>", 'TypeError', True, False,
                     False, True, 'TypeError', True, True, ['mine'], True),
    'through_type': ("r<class 'm.C'>", "sr<class 'm.C'>", "fsr<class 'm.C'>", 'TypeError', True, False,
                    False, True, 'TypeError', True, True, ['mine'], True),
    'through_object': ("s<class 'm.C'>", "fs<class 'm.C'>", True, False, True, NotImplemented),
    'missing_from_type': ['refused', 'refused', 'refused', 'refused', 'refused'],
    'instances_of_a_type_built_metaclass': ([(True, False, True, 1, 6), (True, False, True, 1, 6), (False, True, True, 2, 6)], 2),
}


def actual():
    return {f.__name__: f() for f in (
        assigned_first, assigned_after, assigned_after_the_default_ran, built_by_type,
        inherited, static, partials, callable_objects, nones, deleted_again,
        read_off_the_metaclass, called_again_inside,
        defs, an_instance_has_its_own, used_again_inside,
        through_super, through_type, through_object, missing_from_type,
        instances_of_a_type_built_metaclass)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
