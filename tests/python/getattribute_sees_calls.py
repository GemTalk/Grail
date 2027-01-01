"""A method call goes through a class's __getattribute__, with arguments too.

o.m(x) reads the attribute m and calls what comes back, so a class that
defines __getattribute__ in Python decides what is called: for a method of its
own, one it inherits from a Python class, and one it inherits from a built-in
type.  Grail compiles the call to a send, which read no attribute (#3290).

Each check is compared with CPython 3.14's answer.
"""

r = {}


def attempt(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def ga(self, name):
    if name in ('m', 'n', 'opt', 'later', '_private'):
        return lambda *a, **k: ('hook', name, a, k)
    return object.__getattribute__(self, name)


class Own:
    def m(self, x):
        return ('real m', x)

    def n(self):
        return 'real n'

    def opt(self, x, y=2):
        return ('real opt', x, y)

    def _private(self, x):
        return ('real _private', x)

    def through(self, x):
        return ('real through', x)

    def inside(self):
        return self.m(1), self.n(), self.opt(1), self.through(5)

    __getattribute__ = ga


o = Own()
r['own, one argument'] = o.m(1)
r['own, no argument'] = o.n()
r['own, a default'] = o.opt(1), o.opt(1, 3), o.opt(1, y=4)
r['own, a private name'] = o._private(1)
r['own, a name let through'] = o.through(1)
r['self.m() inside the class'] = o.inside()
r['off the class'] = Own.m(o, 1), Own.opt(o, 1), Own.n(o)
r['a star call'] = o.m(*(1, 2))


class Base:
    def m(self, x):
        return ('base m', x)

    def through(self, x):
        return ('base through', x)

    @classmethod
    def cm(cls, x):
        return ('base cm', cls.__name__, x)

    @staticmethod
    def sm(x):
        return ('base sm', x)


class Sub(Base):
    __getattribute__ = ga


class SubSub(Sub):
    def m(self, x):
        return ('subsub m', x)

    def later(self, x):
        return ('subsub later', x)

    def through(self, x):
        return 'subsub', super().through(x)


r['inherited'] = Sub().m(1), Sub().through(1)
r['a class method, a static method'] = Sub().cm(1), Sub().sm(2)
r['a subclass of its class'] = SubSub().m(1), SubSub().later(2), SubSub().through(3)
r['the base is untouched'] = Base().m(1)


class Defs:
    def m(self, x):
        return ('defs m', x)

    def __getattribute__(self, name):
        if name == 'm':
            return lambda *a: ('def hook', a)
        return super().__getattribute__(name)


r['a def of __getattribute__'] = Defs().m(1)


# --- what the hook answers --------------------------------------------------

log = []


class Log:
    def m(self, x):
        return ('log m', x)

    def twice(self, x):
        return self.m(x), self.m(x)

    def fact(self, n):
        return 1 if n < 2 else n * self.fact(n - 1)

    def __getattribute__(self, name):
        log.append(name)
        return object.__getattribute__(self, name)


def logged(f):
    del log[:]
    return f(), list(log)


l = Log()
r['the hook sees each call once'] = logged(lambda: l.m(1))
r['and those in a method'] = logged(lambda: l.twice(1))
r['and a recursive one'] = logged(lambda: l.fact(4))


def held():
    f = l.m
    return f(1), f(2)


r['a held method is called without it'] = logged(held)


class Wrap:
    def m(self, x):
        return ('wrap m', x)

    def __getattribute__(self, name):
        value = object.__getattribute__(self, name)
        if name == 'm':
            return lambda *a: ('wrapped', value(*a))
        return value


r['a hook that wraps the method'] = Wrap().m(1)


class NotCallable:
    def m(self, x):
        return x

    def __getattribute__(self, name):
        return 3


r['a value that is not callable'] = attempt(lambda: NotCallable().m(1))


class Refuses:
    def m(self, x):
        return x

    def __getattribute__(self, name):
        raise AttributeError('no ' + name)


class Falls(Refuses):
    def __getattr__(self, name):
        return lambda *a: ('getattr', name, a)


r['a hook that raises'] = attempt(lambda: Refuses().m(1))
r['and __getattr__ after it'] = Falls().m(1)


# --- a store ----------------------------------------------------------------

class Stored:
    def m(self, x):
        return ('stored m', x)

    def __getattribute__(self, name):
        return object.__getattribute__(self, name)


def stored_on_the_instance():
    s = Stored()
    s.m = lambda x: ('instance', x)
    return s.m(1), Stored().m(1)


def stored_on_the_class():
    old = Stored.m
    Stored.m = lambda self, x: ('class', x)
    try:
        return Stored().m(1)
    finally:
        Stored.m = old


r['stored on the instance'] = stored_on_the_instance()
r['stored on the class'] = stored_on_the_class(), Stored().m(1)


def hook_assigned_later():
    class Later:
        def m(self, x):
            return ('later m', x)

        def through(self, x):
            return ('later through', x)

    class Below(Later):
        def m(self, x):
            return ('below m', x)

    a, b = Later(), Below()
    before = a.m(1), b.m(1)
    Later.__getattribute__ = ga
    during = a.m(1), b.m(1), a.through(1), b.through(1)
    del Later.__getattribute__
    return before, during, (a.m(1), b.m(1))


r['assigned after the class'] = hook_assigned_later()


class Props:
    def pair(self):
        return 1, 2

    @property
    def first(self):
        return self.pair()[0]

    @property
    def adder(self):
        return lambda x: ('adder', x)

    @adder.setter
    def adder(self, value):
        self.set_to = value

    def _get(self):
        return lambda x: ('made', x)

    made = property(_get)

    def __getattribute__(self, name):
        return object.__getattribute__(self, name)


class MoreProps(Props):
    @property
    def second(self):
        return self.pair()[1]


def props():
    p = MoreProps()
    p.adder = 5
    return p.first, p.second, p.adder(1), p.made(2), p.set_to


r['properties'] = props()


# --- built-in methods -------------------------------------------------------

def builtin_hook(base, names):
    class C(base):
        def __getattribute__(self, name):
            if name in names:
                return lambda *a, **k: ('hook', name, a)
            return base.__getattribute__(self, name)
    return C


T = builtin_hook(tuple, ('index', 'count'))
L = builtin_hook(list, ('append', 'pop'))
D = builtin_hook(dict, ('get', 'setdefault'))
S = builtin_hook(str, ('split', 'join'))
I = builtin_hook(int, ('to_bytes',))
F = builtin_hook(float, ('hex',))
t, li, d, s, i, fl = T((1, 2)), L([1, 2]), D(a=1), S('a b'), I(5), F(2.5)
r['tuple'] = t.index(1), t.index(1, 2), t.count(1), t.count()
r['list'] = li.append(3), li.pop(0), li.pop(), li.index(2), li.insert(0, 9), list(li)
r['dict'] = d.get('a'), d.get('a', 1), d.setdefault('b', 1), d.pop('a'), dict(d)
r['str'] = s.split(' '), s.join(['x']), s.replace('a', 'c'), s.startswith('a')
r['int'] = i.to_bytes(2, 'big'), i.bit_length(), i + 1, i * i, -i, i < 6, divmod(i, 2), hash(i)
r['float'] = fl.hex(), fl.is_integer(), fl.as_integer_ratio(), fl + 1, int(fl)


class PlainInt(int):
    pass


class PlainFloat(float):
    pass


r['int.__getattribute__ of a subclass'] = (
    int.__getattribute__(PlainInt(5), 'bit_length')(),
    int.__getattribute__(PlainInt(5), 'real'),
    object.__getattribute__(PlainInt(5), 'to_bytes')(2, 'big'),
    float.__getattribute__(PlainFloat(0.5), 'as_integer_ratio')(),
    attempt(int.__getattribute__, PlainInt(5), 'nope'))


class Seen(list):
    seen = []

    def __getattribute__(self, name):
        Seen.seen.append(name)
        return list.__getattribute__(self, name)


def native_once():
    x = Seen([3, 1, 2])
    del Seen.seen[:]
    x.append(0)
    x.sort(reverse=True)
    x.extend([7, 8])
    x.remove(7)
    return sorted(x), x.index(8), x.count(8), list(Seen.seen)


r['a native method is asked for once'] = native_once()


# --- mock's _Call, which found this -----------------------------------------

class Call(tuple):
    def __getattribute__(self, name):
        if name in tuple.__dict__ and not name.startswith('__'):
            raise AttributeError(name)
        return tuple.__getattribute__(self, name)

    def __getattr__(self, name):
        return lambda *a: (name, a)


c = Call(('', (), {}))
r["mock's _Call"] = c.index(132, 'hello'), c.count(), c.count(1), len(c), c[0]


# --- the two hooks are found on the type, not asked for (#3932) -------------

def hook_over_a_base_s_def():
    class Base:
        def __getattribute__(self, name):
            return object.__getattribute__(self, name)

        def m(self, x):
            return ('base m', x)

    class A(Base):
        pass

    a = A()
    a.x = 1
    A.__getattribute__ = lambda self, name: 'one ' + name
    A.__getattribute__ = lambda self, name: 'two ' + name
    during = a.x
    del A.__getattribute__
    return during, a.x, a.m(2), a.__getattribute__('x')


def hook_over_the_class_s_own_def():
    class A:
        def __getattribute__(self, name):
            return 'def ' + name

    a = A()
    before = a.x
    A.__getattribute__ = lambda self, name: 'assigned ' + name
    during = a.x
    del A.__getattribute__
    return before, during, attempt(lambda: a.x)


def getattr_over_a_base_s_def():
    class Base:
        def __getattribute__(self, name):
            raise AttributeError(name)

        def __getattr__(self, name):
            return 'base ' + name

    class A(Base):
        pass

    a = A()
    before = a.x
    A.__getattr__ = lambda self, name: 'assigned ' + name
    during = a.x
    del A.__getattr__
    return before, during, a.x


def getattr_is_not_asked_for():
    seen = []

    class Base:
        def __getattribute__(self, name):
            seen.append(name)
            return object.__getattribute__(self, name)

        def __getattr__(self, name):
            return 'base ' + name

    class A(Base):
        pass

    A.__getattr__ = lambda self, name: 'assigned ' + name
    return A().x, seen


r["a hook deleted from over a base's def"] = attempt(hook_over_a_base_s_def)
r["a hook assigned over the class's own def"] = attempt(hook_over_the_class_s_own_def)
r["__getattr__ assigned over a base's def"] = attempt(getattr_over_a_base_s_def)
r['__getattr__ is not asked for'] = attempt(getattr_is_not_asked_for)

EXPECTED = {
    'own, one argument':
        ('hook', 'm', (1,), {}),
    'own, no argument':
        ('hook', 'n', (), {}),
    'own, a default':
        (('hook', 'opt', (1,), {}), ('hook', 'opt', (1, 3), {}), ('hook', 'opt', (1,), {'y': 4})),
    'own, a private name':
        ('hook', '_private', (1,), {}),
    'own, a name let through':
        ('real through', 1),
    'self.m() inside the class':
        (('hook', 'm', (1,), {}), ('hook', 'n', (), {}), ('hook', 'opt', (1,), {}), ('real through', 5)),
    'off the class':
        (('real m', 1), ('real opt', 1, 2), 'real n'),
    'a star call':
        ('hook', 'm', (1, 2), {}),
    'inherited':
        (('hook', 'm', (1,), {}), ('base through', 1)),
    'a class method, a static method':
        (('base cm', 'Sub', 1), ('base sm', 2)),
    'a subclass of its class':
        (('hook', 'm', (1,), {}), ('hook', 'later', (2,), {}), ('subsub', ('base through', 3))),
    'the base is untouched':
        ('base m', 1),
    'a def of __getattribute__':
        ('def hook', (1,)),
    'the hook sees each call once':
        (('log m', 1), ['m']),
    'and those in a method':
        ((('log m', 1), ('log m', 1)), ['twice', 'm', 'm']),
    'and a recursive one':
        (24, ['fact', 'fact', 'fact', 'fact']),
    'a held method is called without it':
        ((('log m', 1), ('log m', 2)), ['m']),
    'a hook that wraps the method':
        ('wrapped', ('wrap m', 1)),
    'a value that is not callable':
        "TypeError: 'int' object is not callable",
    'a hook that raises':
        'AttributeError: no m',
    'and __getattr__ after it':
        ('getattr', 'm', (1,)),
    'stored on the instance':
        (('instance', 1), ('stored m', 1)),
    'stored on the class':
        (('class', 1), ('stored m', 1)),
    'assigned after the class':
        ((('later m', 1), ('below m', 1)), (('hook', 'm', (1,), {}), ('hook', 'm', (1,), {}), ('later through', 1), ('later through', 1)), (('later m', 1), ('below m', 1))),
    'properties':
        (1, 2, ('adder', 1), ('made', 2), 5),
    'tuple':
        (('hook', 'index', (1,)), ('hook', 'index', (1, 2)), ('hook', 'count', (1,)), ('hook', 'count', ())),
    'list':
        (('hook', 'append', (3,)), ('hook', 'pop', (0,)), ('hook', 'pop', ()), 1, None, [9, 1, 2]),
    'dict':
        (('hook', 'get', ('a',)), ('hook', 'get', ('a', 1)), ('hook', 'setdefault', ('b', 1)), 1, {}),
    'str':
        (('hook', 'split', (' ',)), ('hook', 'join', (['x'],)), 'c b', True),
    'int':
        (('hook', 'to_bytes', (2, 'big')), 3, 6, 25, -5, True, (2, 1), 5),
    'float':
        (('hook', 'hex', ()), False, (5, 2), 3.5, 2),
    'int.__getattribute__ of a subclass':
        (3, 5, b'\x00\x05', (1, 2), "AttributeError: 'PlainInt' object has no attribute 'nope'"),
    'a native method is asked for once':
        ([0, 1, 2, 3, 8], 4, 1, ['append', 'sort', 'extend', 'remove', 'index', 'count']),
    "mock's _Call":
        (('index', (132, 'hello')), ('count', ()), ('count', (1,)), 3, ''),
    "a hook deleted from over a base's def":
        ('two x', 1, ('base m', 2), 1),
    "a hook assigned over the class's own def":
        ('def x', 'assigned x', "AttributeError: 'A' object has no attribute 'x'"),
    "__getattr__ assigned over a base's def":
        ('base x', 'assigned x', 'base x'),
    '__getattr__ is not asked for':
        ('assigned x', ['x']),
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')
