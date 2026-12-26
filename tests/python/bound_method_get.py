"""A bound method's own __get__ (#3160).

CPython's method.__get__ answers the method unchanged: it is bound already,
so ``C.m.__get__(c).__get__(e)()'' still runs on c.  Grail answers
``C.m.__get__(c)'' with a binding that had no __get__ of its own and
forwarded the read to its function's, which bound e; dir() left __get__ out.

A binding of a built-in type's method is a method-wrapper or a
builtin_function_or_method, which has no __get__ at all (#3105), and stays
that way.  Storing either kind on a class, or in an enum body, behaves as
CPython's does.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import enum
import functools
import sys

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class C:
    def m(self):
        return self

    @functools.lru_cache
    def cached(self):
        return self


def g(self, *args):
    return self


C.g = g
c, e = C(), C()

# A method made by __get__.
b = C.m.__get__(c)
r['type(C.m.__get__(c))'] = err(lambda: type(b).__name__)
r["'__get__' in dir(b)"] = err(lambda: '__get__' in dir(b))
r["hasattr(b, '__get__')"] = err(lambda: hasattr(b, '__get__'))
r['b.__get__(e) is b'] = err(lambda: b.__get__(e) is b)
r['b.__get__(e)() is c'] = err(lambda: b.__get__(e)() is c)
r['b.__get__(e, C) is b'] = err(lambda: b.__get__(e, C) is b)
r['b.__get__(None, C) is b'] = err(lambda: b.__get__(None, C) is b)
r['b.__get__(None)'] = err(lambda: b.__get__(None))
r['b.__get__(None, None)'] = err(lambda: b.__get__(None, None))


def get_inside_a_def(o, x):
    return o.__get__(x)


r['b.__get__(e) inside a def'] = err(lambda: get_inside_a_def(b, e) is b)

# A function stored on the class after its statement, read through an instance.
cg = c.g
r['c.g.__get__(e) is c.g'] = err(lambda: cg.__get__(e) is cg)
r['c.g.__get__(e)() is c'] = err(lambda: cg.__get__(e)() is c)
r["'__get__' in dir(c.g)"] = err(lambda: '__get__' in dir(cg))

# An lru_cache method read through an instance.
cc = c.cached
r['c.cached.__get__(e) is c.cached'] = err(lambda: cc.__get__(e) is cc)
r['c.cached.__get__(e)() is c'] = err(lambda: cc.__get__(e)() is c)
r['c.cached still answers cache_info'] = err(lambda: callable(cc.cache_info))

# A module function bound by its own __get__.
gb = g.__get__(c)
r['g.__get__(c).__get__(e) is g.__get__(c)'] = err(lambda: gb.__get__(e) is gb)
r['g.__get__(c).__get__(e)() is c'] = err(lambda: gb.__get__(e)() is c)
r["'__get__' in dir(g.__get__(c))"] = err(lambda: '__get__' in dir(gb))

# A def read through an instance, and a classmethod read through its class.
cm = c.m


class W:
    @classmethod
    def k(cls):
        return cls


wk = W.k
r['c.m.__get__(e) is c.m'] = err(lambda: cm.__get__(e) is cm)
r['W.k.__get__(e) is W.k'] = err(lambda: wk.__get__(e) is wk)

# Bindings of a built-in type's method have no __get__.
ib = int.__add__.__get__(1)
lb = list.append.__get__([])
jb = str.join.__get__('-')
r['type(int.__add__.__get__(1))'] = err(lambda: type(ib).__name__)
r["hasattr(int.__add__.__get__(1), '__get__')"] = err(lambda: hasattr(ib, '__get__'))
r["'__get__' in dir(int.__add__.__get__(1))"] = err(lambda: '__get__' in dir(ib))
r['int.__add__.__get__(1).__get__(5)'] = err(lambda: ib.__get__(5))
r['int.__add__.__get__(1).__get__(5) inside a def'] = err(lambda: get_inside_a_def(ib, 5))
r['type(list.append.__get__([]))'] = err(lambda: type(lb).__name__)
r["hasattr(list.append.__get__([]), '__get__')"] = err(lambda: hasattr(lb, '__get__'))
r["'__get__' in dir(list.append.__get__([]))"] = err(lambda: '__get__' in dir(lb))
r["str.join.__get__('-')(['a', 'b'])"] = err(lambda: jb(['a', 'b']))
r["hasattr(str.join.__get__('-'), '__get__')"] = err(lambda: hasattr(jb, '__get__'))


# Stored on another class and read through its instance.
class D:
    pass


D.x = C.m.__get__(c)
D.y = c.g
D.z = int.__add__.__get__(1)
d = D()
r['D.x = C.m.__get__(c): D().x() is c'] = err(lambda: d.x() is c)
r["D.__dict__['x'] is D.x"] = err(lambda: D.__dict__['x'] is D.x)
r['D.y = c.g: D().y(5) is c'] = err(lambda: d.y(5) is c)
r['D.z = int.__add__.__get__(1): D().z(2)'] = err(lambda: d.z(2))
r['D.z(2), read through the class'] = err(lambda: D.z(2))


# Stored over an inherited def, in a class body and after it.
class A:
    def m(self):
        return self

    def n(self):
        return self.m()


a = A()


class B(A):
    m = A.m.__get__(a)


class B2(A):
    pass


B2.m = A.m.__get__(a)
r['class body m = A.m.__get__(a): B().m() is a'] = err(lambda: B().m() is a)
r['B().n() is a, through self.m()'] = err(lambda: B().n() is a)
r['B2.m = A.m.__get__(a): B2().m() is a'] = err(lambda: B2().m() is a)
r['B2().n() is a, through self.m()'] = err(lambda: B2().n() is a)


# In an enum body: a descriptor is an attribute, anything else a member.
def make_enum():
    class E(enum.Enum):
        bound = C.m.__get__(c)
        wrapper = int.__add__.__get__(1)
    return E


r['enum body: members'] = err(lambda: sorted(make_enum().__members__))
r['enum body: the bound method is an attribute'] = err(lambda: make_enum().bound() is c)

EXPECTED = {
    'type(C.m.__get__(c))': 'method',
    "'__get__' in dir(b)": True,
    "hasattr(b, '__get__')": True,
    'b.__get__(e) is b': True,
    'b.__get__(e)() is c': True,
    'b.__get__(e, C) is b': True,
    'b.__get__(None, C) is b': True,
    'b.__get__(None)': 'TypeError: __get__(None, None) is invalid',
    'b.__get__(None, None)': 'TypeError: __get__(None, None) is invalid',
    'b.__get__(e) inside a def': True,
    'c.g.__get__(e) is c.g': True,
    'c.g.__get__(e)() is c': True,
    "'__get__' in dir(c.g)": True,
    'c.cached.__get__(e) is c.cached': True,
    'c.cached.__get__(e)() is c': True,
    'c.cached still answers cache_info': True,
    'g.__get__(c).__get__(e) is g.__get__(c)': True,
    'g.__get__(c).__get__(e)() is c': True,
    "'__get__' in dir(g.__get__(c))": True,
    'c.m.__get__(e) is c.m': True,
    'W.k.__get__(e) is W.k': True,
    'type(int.__add__.__get__(1))': 'method-wrapper',
    "hasattr(int.__add__.__get__(1), '__get__')": False,
    "'__get__' in dir(int.__add__.__get__(1))": False,
    'int.__add__.__get__(1).__get__(5)': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    'int.__add__.__get__(1).__get__(5) inside a def': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    'type(list.append.__get__([]))': 'builtin_function_or_method',
    "hasattr(list.append.__get__([]), '__get__')": False,
    "'__get__' in dir(list.append.__get__([]))": False,
    "str.join.__get__('-')(['a', 'b'])": 'a-b',
    "hasattr(str.join.__get__('-'), '__get__')": False,
    'D.x = C.m.__get__(c): D().x() is c': True,
    "D.__dict__['x'] is D.x": True,
    'D.y = c.g: D().y(5) is c': True,
    'D.z = int.__add__.__get__(1): D().z(2)': 3,
    'D.z(2), read through the class': 3,
    'class body m = A.m.__get__(a): B().m() is a': True,
    'B().n() is a, through self.m()': True,
    'B2.m = A.m.__get__(a): B2().m() is a': True,
    'B2().n() is a, through self.m()': True,
    'enum body: members': ['wrapper'],
    'enum body: the bound method is an attribute': True,
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)
