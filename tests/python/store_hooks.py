"""A __setattr__ or __delattr__ is asked about every store and delete, wherever in
the MRO it is, whatever kind of callable it is, and however it got there: a def, a
value of the class body, or an assignment to a class that is another class's second
base (#4135).
"""

import functools


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


def made():
    class A:
        pass

    class X:
        pass

    class D(X, A):
        def __init__(self):
            self.a = 1

        def put(self, value):
            self.a = value

        def drop(self):
            del self.a
    return A, X, D


def hooks(log, tag, keep=True):
    def setter(self, name, value):
        log.append((tag, name, value))
        if keep:
            object.__setattr__(self, name, value)

    def deleter(self, name):
        log.append((tag, name))
        if keep:
            object.__delattr__(self, name)
    return setter, deleter


def used(d, log):
    """Each way there is to store on d and to delete, and what the hooks saw."""
    del log[:]
    d.v = 1
    setattr(d, 'w', 2)
    out = [outcome(d.put, 3)]
    d.a += 1
    out.append(sorted(d.__dict__.items()))

    def delete(name):
        del d.v
    out += [outcome(delete, 'v'), outcome(delattr, d, 'w'), outcome(d.drop), outcome(d.drop)]
    out.append(sorted(d.__dict__.items()))
    return out, list(log)


def assigned_after():
    A, X, D = made()
    log = []
    d = D()
    out = [used(d, log)]
    A.__setattr__, A.__delattr__ = hooks(log, 'A')
    out += [used(d, log), used(D(), log), D.__setattr__ is A.__dict__['__setattr__'],
            D.__delattr__ is A.__dict__['__delattr__'], '__setattr__' in D.__dict__]
    del A.__setattr__, A.__delattr__
    return out + [used(d, log), D.__setattr__ is object.__setattr__]


def assigned_before():
    log = []

    class A:
        pass
    A.__setattr__, A.__delattr__ = hooks(log, 'A')

    class X:
        pass

    class D(X, A):
        def __init__(self):
            self.a = 1

        def put(self, value):
            self.a = value

        def drop(self):
            del self.a
    out = [used(D(), log)]
    A.__setattr__, A.__delattr__ = hooks(log, 'again')
    out.append(used(D(), log))
    del A.__setattr__, A.__delattr__
    return out + [used(D(), log)]


def refused():
    A, X, D = made()
    d = D()
    log = []
    A.__setattr__, A.__delattr__ = hooks(log, 'A', keep=False)
    return used(d, log)


def nearer_first():
    A, X, D = made()
    log = []
    d = D()
    A.__setattr__, A.__delattr__ = hooks(log, 'A')
    out = [used(d, log)[1]]
    X.__setattr__, X.__delattr__ = hooks(log, 'X')
    out.append(used(d, log)[1])
    D.__setattr__, D.__delattr__ = hooks(log, 'D')
    out.append(used(d, log)[1])
    del D.__setattr__, D.__delattr__
    out.append(used(d, log)[1])
    del X.__setattr__, X.__delattr__
    out.append(used(d, log)[1])
    del A.__setattr__, A.__delattr__
    out.append(used(d, log)[1])
    return out


def nearer_def():
    log = []

    class A:
        pass

    class X:
        def __setattr__(self, name, value):
            log.append(('def X', name))
            super().__setattr__(name, value)

    class D(X, A):
        def put(self, value):
            self.a = value

        def drop(self):
            del self.a

    class E(X, A):
        def __delattr__(self, name):
            log.append(('def E', name))
            super().__delattr__(name)

        def put(self, value):
            self.a = value

        def drop(self):
            del self.a
    out = []
    for cls in D, E:
        d = cls()
        d.a = 0
        out.append(used(d, log)[1])
        A.__setattr__, A.__delattr__ = hooks(log, 'A')
        out.append(used(d, log)[1])
        del A.__setattr__, A.__delattr__
        out.append(used(d, log)[1])
    return out


def further_away():
    class Root:
        pass

    class A(Root):
        pass

    class X:
        pass

    class Y(X):
        pass

    class D(Y, A):
        def put(self, value):
            self.a = value

        def drop(self):
            del self.a

    class E(D):
        def put(self, value):
            self.a = self.b = value

    log = []
    d, e = D(), E()
    d.a = e.a = 0
    Root.__setattr__, Root.__delattr__ = hooks(log, 'Root')
    out = [used(d, log), used(e, log)]
    A.__setattr__, A.__delattr__ = hooks(log, 'A')
    out += [used(d, log)[1], used(e, log)[1]]
    del A.__setattr__, A.__delattr__
    out += [used(d, log)[1], used(e, log)[1]]
    del Root.__setattr__, Root.__delattr__
    return out + [used(d, log)[1], used(e, log)[1]]


def diamond():
    class Root:
        pass

    class X(Root):
        pass

    class A(Root):
        pass

    class D(X, A):
        def put(self, value):
            self.a = value

        def drop(self):
            del self.a
    log = []
    d, x = D(), X()
    d.a = 0
    Root.__setattr__, Root.__delattr__ = hooks(log, 'Root')
    out = [used(d, log)[1]]
    A.__setattr__, A.__delattr__ = hooks(log, 'A')
    out.append(used(d, log)[1])
    x.v = 1
    del x.v
    out.append(list(log[-2:]))
    del Root.__setattr__, Root.__delattr__
    out.append(used(d, log)[1])
    del log[:]
    x.v = 1
    del x.v
    return out + [list(log)]


def through_super():
    A, X, D = made()
    log = []

    class E(D):
        def __setattr__(self, name, value):
            log.append(('def E', name))
            super().__setattr__(name, value)

        def __delattr__(self, name):
            log.append(('def E', name))
            super().__delattr__(name)
    e = E()
    out = [used(e, log)[1]]
    A.__setattr__, A.__delattr__ = hooks(log, 'A')
    out.append(used(e, log)[1])
    X.__setattr__ = lambda self, name, value: (log.append('X'), super(X, self).__setattr__(name, value))[1]
    out.append(used(e, log)[1])
    del X.__setattr__, A.__setattr__, A.__delattr__
    return out + [used(e, log)[1]]


def with_slots_and_builtins():
    class A:
        pass

    class S:
        __slots__ = ('a', 'v', 'w')

    class D(S, A):
        pass

    class L(list, A):
        pass

    class I(int, A):
        pass
    log = []
    objects = D(), L((1, 2)), I(3)
    for o in objects:
        o.a = 0
    A.__setattr__, A.__delattr__ = hooks(log, 'A')
    for o in objects:
        o.a = 1
        o.v = o.a + 1
        del o.v
    out = [list(log), [hasattr(o, 'v') for o in objects]]
    del A.__setattr__, A.__delattr__, log[:]
    for o in objects:
        o.v = 5
        del o.v
    return out + [log]


def one_of_two():
    A, X, D = made()
    log = []
    d = D()
    A.__setattr__ = hooks(log, 'A')[0]
    out = [used(d, log)[1]]
    del A.__setattr__
    A.__delattr__ = hooks(log, 'A')[1]
    out.append(used(d, log)[1])
    A.__setattr__ = object.__setattr__
    out.append(used(d, log)[1])
    A.__setattr__ = lambda self, *args: (log.append(args), object.__setattr__(self, *args))[1]
    return out + [used(d, log)[1]]


def joined_by_bases():
    A, X, D = made()
    log = []

    class Other:
        pass
    Other.__setattr__, Other.__delattr__ = hooks(log, 'Other')

    class Base:
        pass

    class F(Base):
        def put(self, value):
            self.a = value

        def drop(self):
            del self.a
    f = F()
    f.a = 0
    out = [used(f, log)[1]]
    F.__bases__ = Base, Other
    out.append(used(f, log)[1])
    F.__bases__ = Base,
    return out + [used(f, log)[1]]


class Call:
    def __init__(self, log):
        self.log = log

    def __call__(self, *args):
        self.log.append(('call',) + args)


class Getter:
    def __init__(self, log):
        self.log = log

    def __get__(self, instance, owner):
        return lambda *args: self.log.append(('got', type(instance) is owner) + args)


class Holder:
    def __init__(self, log):
        self.log = log

    def method(self, *args):
        self.log.append(('bound',) + args)


def appended(log, *args):
    log.append(args[-2:] if len(args) == 3 else args[-1])


KINDS = {
    'star': lambda log: lambda self, *args: log.append(args),
    'all star': lambda log: lambda *args: log.append(args[1:]),
    'defaults': lambda log: lambda self, name, value=None, more=0: log.append((name, value, more)),
    'object': Call,
    'getter': Getter,
    'bound': lambda log: Holder(log).method,
    'static': lambda log: staticmethod(lambda *args: log.append(args)),
    'partial': lambda log: functools.partial(appended, log),
    'partialmethod': lambda log: functools.partialmethod(lambda self, tag, *args: log.append((tag,) + args), 'tag'),
}


def asked(cls, log):
    """Instances of cls, of a subclass, and of a class with cls as second base."""
    class Sub(cls):
        def put_too(self, value):
            self.b = value

    class Plain:
        pass

    class Second(Plain, cls):
        def put_too(self, value):
            self.b = value
    out = []
    for each in cls, Sub, Second:
        del log[:]
        o = each()
        o.v = 1
        o.put(2)
        if each is not cls:
            o.put_too(3)
        setattr(o, 'w', 4)
        o.__setattr__('z', 5)
        o.__setattr__(*('y', 6))
        del o.v
        o.__delattr__('w')
        out.append((list(log), o.__dict__))
    return out


def kinds_in_the_body():
    out = []
    for kind in KINDS.values():
        log = []

        class C:
            __setattr__ = kind(log)
            __delattr__ = kind(log)

            def put(self, value):
                self.a = value
        out.append(asked(C, log))
    return out


def kinds_assigned():
    out = []
    for kind in KINDS.values():
        log = []

        class C:
            def put(self, value):
                self.a = value
        C.__setattr__ = kind(log)
        C.__delattr__ = kind(log)
        out.append(asked(C, log))
    return out


def kinds_one_after_another():
    log = []

    class A:
        pass

    class X:
        pass

    class C(X, A):
        def put(self, value):
            self.a = value
    c = C()
    out = []
    for cls in A, X, C:
        for kind in KINDS.values():
            cls.__setattr__ = kind(log)
            cls.__delattr__ = kind(log)
            del log[:]
            c.v = 1
            c.put(2)
            del c.v
            out.append(list(log))
    return out


def defs():
    log = []

    class A:
        def __setattr__(self, name, value):
            log.append(('def A', name))
            super().__setattr__(name, value)

        def __delattr__(self, *args):
            log.append(('def A',) + args)
            super().__delattr__(*args)

    class X:
        pass

    class D(X, A):
        def put(self, value):
            self.a = value

        def drop(self):
            del self.a
    d = D()
    out = [used(d, log)]
    X.__setattr__, X.__delattr__ = hooks(log, 'X')
    out.append(used(d, log)[1])
    A.__setattr__, A.__delattr__ = hooks(log, 'A')
    out.append(used(d, log)[1])
    del X.__setattr__, X.__delattr__
    out.append(used(d, log)[1])
    del A.__setattr__, A.__delattr__
    return out + [used(d, log)[1]]


def none_is_no_hook():
    A, X, D = made()
    d = D()
    A.__setattr__ = A.__delattr__ = None

    def store():
        d.v = 1

    def delete():
        del d.a
    out = [outcome(store), outcome(delete), outcome(d.put, 2), outcome(d.drop), d.a]
    X.__setattr__ = object.__setattr__
    X.__delattr__ = object.__delattr__
    return out + [outcome(store), outcome(d.put, 2), d.a, outcome(d.drop), outcome(d.drop)]


def missing_names():
    class S:
        __slots__ = 'a',

        def drop(self):
            del self.a

    class T(S):
        def put(self):
            self.b = 1

        def drop_it(self):
            del self.b
    A, X, D = made()
    d, t = D(), T()
    d.drop()
    return [outcome(d.drop), outcome(delattr, d, 'a'), outcome(S().drop), outcome(t.drop),
            outcome(t.drop_it), t.put(), t.drop_it(), outcome(t.drop_it)]


def bases_with_defs():
    log = []

    class Base:
        pass

    class Hooked:
        def __setattr__(self, name, value):
            log.append(('def', name, value))
            super().__setattr__(name, value)

        def __delattr__(self, name):
            log.append(('def', name))
            super().__delattr__(name)

    class Later:
        pass

    class F(Base):
        def put(self, value):
            self.a = value

        def drop(self):
            del self.a

    class G(F):
        def put(self, value):
            self.a = self.b = value
    f, g = F(), G()
    out = []
    for bases in ((Base,), (Hooked,), (Base,), (Base, Later), (Hooked, Later), (Later, Hooked), (Base, Hooked),
                  (Base, Later), (Base,)):
        F.__bases__ = bases
        for hooked in False, True:
            if hooked:
                Later.__setattr__, Later.__delattr__ = hooks(log, 'Later')
            out.append((used(f, log)[1], used(g, log)[1], F.__setattr__ is object.__setattr__,
                        G.__delattr__ is object.__delattr__))
        del Later.__setattr__, Later.__delattr__
    Later.__setattr__, Later.__delattr__ = hooks(log, 'Later')
    for bases in (Base, Later), (Hooked, Later), (Base,), (Later,), (Base, Hooked):
        F.__bases__ = bases
        out.append((used(f, log)[1], used(g, log)[1], F.__setattr__ is object.__setattr__,
                    G.__delattr__ is object.__delattr__))
    return out


def built_by_type():
    """The base with the hooks is made by type(), so they are values there, and it is
    a first or second base of a class statement's class or of another type()'s."""
    log = []

    def set_hook(self, name, value):
        log.append('set ' + name)

    def delete_hook(self, name):
        log.append('delete ' + name)

    def get_hook(self, name):
        log.append('get ' + name)
        return object.__getattribute__(self, name)

    class Plain:
        pass

    def put(self):
        self.y = 2

    def drop(self):
        del self.y

    def get(self):
        return self.z
    out = []
    for name, hook in (('__setattr__', set_hook), ('__delattr__', delete_hook),
                       ('__getattribute__', get_hook)):
        H = type('H', (), {name: hook})
        L = type('L', (), {})

        class First(H):
            z = 1

            def put(self):
                self.y = 2

            def drop(self):
                del self.y

            def get(self):
                return self.z

        class Second(Plain, H):
            z = 1

            def put(self):
                self.y = 2

            def drop(self):
                del self.y

            def get(self):
                return self.z

        class Later(Plain, L):
            z = 1

            def put(self):
                self.y = 2

            def drop(self):
                del self.y

            def get(self):
                return self.z
        setattr(L, name, hook)
        body = {'z': 1, 'put': put, 'drop': drop, 'get': get}
        for cls in (First, Second, Later, type('T', (Plain, H), dict(body)),
                    type('U', (Second,), {}), type('V', (Plain, type('W', (H,), {})), dict(body))):
            del log[:]
            o = cls()
            o.x = 1
            o.put()
            o.get()
            if name != '__setattr__':
                del o.x
                o.drop()
            out.append((cls.__name__, log[:]))
    return out


def on_a_metaclass():
    """A __setattr__ that a metaclass has as a value, not a def.  The class statement
    after it ended the session."""
    class Body(type):
        __setattr__ = None

    class Assigned(type):
        pass

    class Before(metaclass=Assigned):
        x = 1
    Assigned.__setattr__ = lambda cls, name, value: None
    out = []
    for meta in Body, Assigned:
        class C(metaclass=meta):
            x = 1

            def m(self):
                return self.x

        class D(C):
            pass
        D().y = 2
        out.append((C.x, D().m(), type(D) is meta))
    return out + [Before.x]


RESULTS = {
    'assigned_after': [([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
                        ('AttributeError', "'D' object has no attribute 'a'"), []],
                       []),
                      ([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
                        ('AttributeError', "'D' object has no attribute 'a'"), []],
                       [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
                        ('A', 'a'), ('A', 'a')]),
                      ([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
                        ('AttributeError', "'D' object has no attribute 'a'"), []],
                       [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
                        ('A', 'a'), ('A', 'a')]),
                      True, True, False,
                      ([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
                        ('AttributeError', "'D' object has no attribute 'a'"), []],
                       []),
                      True],
    'assigned_before': [([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
                         ('AttributeError', "'D' object has no attribute 'a'"), []],
                        [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
                         ('A', 'a'), ('A', 'a')]),
                       ([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
                         ('AttributeError', "'D' object has no attribute 'a'"), []],
                        [('again', 'v', 1), ('again', 'w', 2), ('again', 'a', 3), ('again', 'a', 4),
                         ('again', 'v'), ('again', 'w'), ('again', 'a'), ('again', 'a')]),
                       ([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
                         ('AttributeError', "'D' object has no attribute 'a'"), []],
                        [])],
    'refused': ([None, [('a', 1)], None, None, None, None, [('a', 1)]],
               [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 2), ('A', 'v'), ('A', 'w'),
                ('A', 'a'), ('A', 'a')]),
    'nearer_first': [[('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
                     ('A', 'a'), ('A', 'a')],
                    [('X', 'v', 1), ('X', 'w', 2), ('X', 'a', 3), ('X', 'a', 4), ('X', 'v'), ('X', 'w'),
                     ('X', 'a'), ('X', 'a')],
                    [('D', 'v', 1), ('D', 'w', 2), ('D', 'a', 3), ('D', 'a', 4), ('D', 'v'), ('D', 'w'),
                     ('D', 'a'), ('D', 'a')],
                    [('X', 'v', 1), ('X', 'w', 2), ('X', 'a', 3), ('X', 'a', 4), ('X', 'v'), ('X', 'w'),
                     ('X', 'a'), ('X', 'a')],
                    [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
                     ('A', 'a'), ('A', 'a')],
                    []],
    'nearer_def': [[('def X', 'v'), ('def X', 'w'), ('def X', 'a'), ('def X', 'a')],
                  [('def X', 'v'), ('A', 'v', 1), ('def X', 'w'), ('A', 'w', 2), ('def X', 'a'),
                   ('A', 'a', 3), ('def X', 'a'), ('A', 'a', 4), ('A', 'v'), ('A', 'w'), ('A', 'a'),
                   ('A', 'a')],
                  [('def X', 'v'), ('def X', 'w'), ('def X', 'a'), ('def X', 'a')],
                  [('def X', 'v'), ('def X', 'w'), ('def X', 'a'), ('def X', 'a'), ('def E', 'v'),
                   ('def E', 'w'), ('def E', 'a'), ('def E', 'a')],
                  [('def X', 'v'), ('A', 'v', 1), ('def X', 'w'), ('A', 'w', 2), ('def X', 'a'),
                   ('A', 'a', 3), ('def X', 'a'), ('A', 'a', 4), ('def E', 'v'), ('A', 'v'),
                   ('def E', 'w'), ('A', 'w'), ('def E', 'a'), ('A', 'a'), ('def E', 'a'), ('A', 'a')],
                  [('def X', 'v'), ('def X', 'w'), ('def X', 'a'), ('def X', 'a'), ('def E', 'v'),
                   ('def E', 'w'), ('def E', 'a'), ('def E', 'a')]],
    'further_away': [([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
                      ('AttributeError', "'D' object has no attribute 'a'"), []],
                     [('Root', 'v', 1), ('Root', 'w', 2), ('Root', 'a', 3), ('Root', 'a', 4),
                      ('Root', 'v'), ('Root', 'w'), ('Root', 'a'), ('Root', 'a')]),
                    ([None, [('a', 4), ('b', 3), ('v', 1), ('w', 2)], None, None, None,
                      ('AttributeError', "'E' object has no attribute 'a'"), [('b', 3)]],
                     [('Root', 'v', 1), ('Root', 'w', 2), ('Root', 'a', 3), ('Root', 'b', 3),
                      ('Root', 'a', 4), ('Root', 'v'), ('Root', 'w'), ('Root', 'a'), ('Root', 'a')]),
                    [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
                     ('A', 'a'), ('A', 'a')],
                    [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'b', 3), ('A', 'a', 4), ('A', 'v'),
                     ('A', 'w'), ('A', 'a'), ('A', 'a')],
                    [('Root', 'v', 1), ('Root', 'w', 2), ('Root', 'a', 3), ('Root', 'a', 4), ('Root', 'v'),
                     ('Root', 'w'), ('Root', 'a'), ('Root', 'a')],
                    [('Root', 'v', 1), ('Root', 'w', 2), ('Root', 'a', 3), ('Root', 'b', 3),
                     ('Root', 'a', 4), ('Root', 'v'), ('Root', 'w'), ('Root', 'a'), ('Root', 'a')],
                    [], []],
    'diamond': [[('Root', 'v', 1), ('Root', 'w', 2), ('Root', 'a', 3), ('Root', 'a', 4), ('Root', 'v'),
                ('Root', 'w'), ('Root', 'a'), ('Root', 'a')],
               [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
                ('A', 'a'), ('A', 'a')],
               [('Root', 'v', 1), ('Root', 'v')],
               [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
                ('A', 'a'), ('A', 'a')],
               []],
    'through_super': [[('def E', 'v'), ('def E', 'w'), ('def E', 'a'), ('def E', 'a'), ('def E', 'v'),
                      ('def E', 'w'), ('def E', 'a'), ('def E', 'a')],
                     [('def E', 'v'), ('A', 'v', 1), ('def E', 'w'), ('A', 'w', 2), ('def E', 'a'),
                      ('A', 'a', 3), ('def E', 'a'), ('A', 'a', 4), ('def E', 'v'), ('A', 'v'),
                      ('def E', 'w'), ('A', 'w'), ('def E', 'a'), ('A', 'a'), ('def E', 'a'), ('A', 'a')],
                     [('def E', 'v'), 'X', ('A', 'v', 1), ('def E', 'w'), 'X', ('A', 'w', 2),
                      ('def E', 'a'), 'X', ('A', 'a', 3), ('def E', 'a'), 'X', ('A', 'a', 4),
                      ('def E', 'v'), ('A', 'v'), ('def E', 'w'), ('A', 'w'), ('def E', 'a'), ('A', 'a'),
                      ('def E', 'a'), ('A', 'a')],
                     [('def E', 'v'), ('def E', 'w'), ('def E', 'a'), ('def E', 'a'), ('def E', 'v'),
                      ('def E', 'w'), ('def E', 'a'), ('def E', 'a')]],
    'with_slots_and_builtins': [[('A', 'a', 1), ('A', 'v', 2), ('A', 'v'), ('A', 'a', 1), ('A', 'v', 2), ('A', 'v'),
                                ('A', 'a', 1), ('A', 'v', 2), ('A', 'v')],
                               [False, False, False], []],
    'one_of_two': [[('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4)],
                  [('A', 'v'), ('A', 'w'), ('A', 'a'), ('A', 'a')],
                  [('A', 'v'), ('A', 'w'), ('A', 'a'), ('A', 'a')],
                  [('v', 1), ('w', 2), ('a', 3), ('a', 4), ('A', 'v'), ('A', 'w'), ('A', 'a'),
                   ('A', 'a')]],
    'joined_by_bases': [[],
                       [('Other', 'v', 1), ('Other', 'w', 2), ('Other', 'a', 3), ('Other', 'a', 4),
                        ('Other', 'v'), ('Other', 'w'), ('Other', 'a'), ('Other', 'a')],
                       []],
    'bases_with_defs': [([], [], True, True), ([], [], True, True),
                       ([('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'a', 4), ('def', 'v'),
                         ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        [('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'b', 3), ('def', 'a', 4),
                         ('def', 'v'), ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        False, False),
                       ([('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'a', 4), ('def', 'v'),
                         ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        [('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'b', 3), ('def', 'a', 4),
                         ('def', 'v'), ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        False, False),
                       ([], [], True, True), ([], [], True, True), ([], [], True, True),
                       ([('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'a', 4),
                         ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        [('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'b', 3),
                         ('Later', 'a', 4), ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        False, False),
                       ([('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'a', 4), ('def', 'v'),
                         ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        [('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'b', 3), ('def', 'a', 4),
                         ('def', 'v'), ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        False, False),
                       ([('def', 'v', 1), ('Later', 'v', 1), ('def', 'w', 2), ('Later', 'w', 2),
                         ('def', 'a', 3), ('Later', 'a', 3), ('def', 'a', 4), ('Later', 'a', 4), ('def', 'v'),
                         ('Later', 'v'), ('def', 'w'), ('Later', 'w'), ('def', 'a'), ('Later', 'a'),
                         ('def', 'a'), ('Later', 'a')],
                        [('def', 'v', 1), ('Later', 'v', 1), ('def', 'w', 2), ('Later', 'w', 2),
                         ('def', 'a', 3), ('Later', 'a', 3), ('def', 'b', 3), ('Later', 'b', 3),
                         ('def', 'a', 4), ('Later', 'a', 4), ('def', 'v'), ('Later', 'v'), ('def', 'w'),
                         ('Later', 'w'), ('def', 'a'), ('Later', 'a'), ('def', 'a'), ('Later', 'a')],
                        False, False),
                       ([('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'a', 4), ('def', 'v'),
                         ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        [('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'b', 3), ('def', 'a', 4),
                         ('def', 'v'), ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        False, False),
                       ([('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'a', 4),
                         ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        [('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'b', 3),
                         ('Later', 'a', 4), ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        False, False),
                       ([('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'a', 4), ('def', 'v'),
                         ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        [('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'b', 3), ('def', 'a', 4),
                         ('def', 'v'), ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        False, False),
                       ([('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'a', 4), ('def', 'v'),
                         ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        [('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'b', 3), ('def', 'a', 4),
                         ('def', 'v'), ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        False, False),
                       ([], [], True, True),
                       ([('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'a', 4),
                         ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        [('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'b', 3),
                         ('Later', 'a', 4), ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        False, False),
                       ([], [], True, True), ([], [], True, True),
                       ([('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'a', 4),
                         ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        [('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'b', 3),
                         ('Later', 'a', 4), ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        False, False),
                       ([('def', 'v', 1), ('Later', 'v', 1), ('def', 'w', 2), ('Later', 'w', 2),
                         ('def', 'a', 3), ('Later', 'a', 3), ('def', 'a', 4), ('Later', 'a', 4), ('def', 'v'),
                         ('Later', 'v'), ('def', 'w'), ('Later', 'w'), ('def', 'a'), ('Later', 'a'),
                         ('def', 'a'), ('Later', 'a')],
                        [('def', 'v', 1), ('Later', 'v', 1), ('def', 'w', 2), ('Later', 'w', 2),
                         ('def', 'a', 3), ('Later', 'a', 3), ('def', 'b', 3), ('Later', 'b', 3),
                         ('def', 'a', 4), ('Later', 'a', 4), ('def', 'v'), ('Later', 'v'), ('def', 'w'),
                         ('Later', 'w'), ('def', 'a'), ('Later', 'a'), ('def', 'a'), ('Later', 'a')],
                        False, False),
                       ([], [], True, True),
                       ([('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'a', 4),
                         ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        [('Later', 'v', 1), ('Later', 'w', 2), ('Later', 'a', 3), ('Later', 'b', 3),
                         ('Later', 'a', 4), ('Later', 'v'), ('Later', 'w'), ('Later', 'a'), ('Later', 'a')],
                        False, False),
                       ([('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'a', 4), ('def', 'v'),
                         ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        [('def', 'v', 1), ('def', 'w', 2), ('def', 'a', 3), ('def', 'b', 3), ('def', 'a', 4),
                         ('def', 'v'), ('def', 'w'), ('def', 'a'), ('def', 'a')],
                        False, False)],
    'built_by_type': [('First', ['set x', 'set y']), ('Second', ['set x', 'set y']),
                     ('Later', ['set x', 'set y']), ('T', ['set x', 'set y']), ('U', ['set x', 'set y']),
                     ('V', ['set x', 'set y']), ('First', ['delete x', 'delete y']),
                     ('Second', ['delete x', 'delete y']), ('Later', ['delete x', 'delete y']),
                     ('T', ['delete x', 'delete y']), ('U', ['delete x', 'delete y']),
                     ('V', ['delete x', 'delete y']),
                     ('First', ['get put', 'get get', 'get z', 'get drop']),
                     ('Second', ['get put', 'get get', 'get z', 'get drop']),
                     ('Later', ['get put', 'get get', 'get z', 'get drop']),
                     ('T', ['get put', 'get get', 'get z', 'get drop']),
                     ('U', ['get put', 'get get', 'get z', 'get drop']),
                     ('V', ['get put', 'get get', 'get z', 'get drop'])],
    'kinds_in_the_body': [[([('v', 1), ('a', 2), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                          ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                          ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {})],
                         [([('v', 1), ('a', 2), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                          ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                          ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {})],
                         [([('v', 1, 0), ('a', 2, 0), ('w', 4, 0), ('z', 5, 0), ('y', 6, 0), ('v', None, 0),
                            ('w', None, 0)],
                           {}),
                          ([('v', 1, 0), ('a', 2, 0), ('b', 3, 0), ('w', 4, 0), ('z', 5, 0), ('y', 6, 0),
                            ('v', None, 0), ('w', None, 0)],
                           {}),
                          ([('v', 1, 0), ('a', 2, 0), ('b', 3, 0), ('w', 4, 0), ('z', 5, 0), ('y', 6, 0),
                            ('v', None, 0), ('w', None, 0)],
                           {})],
                         [([('call', 'v', 1), ('call', 'a', 2), ('call', 'w', 4), ('call', 'z', 5),
                            ('call', 'y', 6), ('call', 'v'), ('call', 'w')],
                           {}),
                          ([('call', 'v', 1), ('call', 'a', 2), ('call', 'b', 3), ('call', 'w', 4),
                            ('call', 'z', 5), ('call', 'y', 6), ('call', 'v'), ('call', 'w')],
                           {}),
                          ([('call', 'v', 1), ('call', 'a', 2), ('call', 'b', 3), ('call', 'w', 4),
                            ('call', 'z', 5), ('call', 'y', 6), ('call', 'v'), ('call', 'w')],
                           {})],
                         [([('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'w', 4),
                            ('got', True, 'z', 5), ('got', True, 'y', 6), ('got', True, 'v'),
                            ('got', True, 'w')],
                           {}),
                          ([('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'b', 3),
                            ('got', True, 'w', 4), ('got', True, 'z', 5), ('got', True, 'y', 6),
                            ('got', True, 'v'), ('got', True, 'w')],
                           {}),
                          ([('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'b', 3),
                            ('got', True, 'w', 4), ('got', True, 'z', 5), ('got', True, 'y', 6),
                            ('got', True, 'v'), ('got', True, 'w')],
                           {})],
                         [([('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'w', 4), ('bound', 'z', 5),
                            ('bound', 'y', 6), ('bound', 'v'), ('bound', 'w')],
                           {}),
                          ([('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'b', 3), ('bound', 'w', 4),
                            ('bound', 'z', 5), ('bound', 'y', 6), ('bound', 'v'), ('bound', 'w')],
                           {}),
                          ([('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'b', 3), ('bound', 'w', 4),
                            ('bound', 'z', 5), ('bound', 'y', 6), ('bound', 'v'), ('bound', 'w')],
                           {})],
                         [([('v', 1), ('a', 2), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                          ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                          ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {})],
                         [([('v', 1), ('a', 2), ('w', 4), ('z', 5), ('y', 6), 'v', 'w'], {}),
                          ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), 'v', 'w'], {}),
                          ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), 'v', 'w'], {})],
                         [([('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'w', 4), ('tag', 'z', 5), ('tag', 'y', 6),
                            ('tag', 'v'), ('tag', 'w')],
                           {}),
                          ([('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'b', 3), ('tag', 'w', 4), ('tag', 'z', 5),
                            ('tag', 'y', 6), ('tag', 'v'), ('tag', 'w')],
                           {}),
                          ([('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'b', 3), ('tag', 'w', 4), ('tag', 'z', 5),
                            ('tag', 'y', 6), ('tag', 'v'), ('tag', 'w')],
                           {})]],
    'kinds_assigned': [[([('v', 1), ('a', 2), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                       ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                       ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {})],
                      [([('v', 1), ('a', 2), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                       ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                       ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {})],
                      [([('v', 1, 0), ('a', 2, 0), ('w', 4, 0), ('z', 5, 0), ('y', 6, 0), ('v', None, 0),
                         ('w', None, 0)],
                        {}),
                       ([('v', 1, 0), ('a', 2, 0), ('b', 3, 0), ('w', 4, 0), ('z', 5, 0), ('y', 6, 0),
                         ('v', None, 0), ('w', None, 0)],
                        {}),
                       ([('v', 1, 0), ('a', 2, 0), ('b', 3, 0), ('w', 4, 0), ('z', 5, 0), ('y', 6, 0),
                         ('v', None, 0), ('w', None, 0)],
                        {})],
                      [([('call', 'v', 1), ('call', 'a', 2), ('call', 'w', 4), ('call', 'z', 5),
                         ('call', 'y', 6), ('call', 'v'), ('call', 'w')],
                        {}),
                       ([('call', 'v', 1), ('call', 'a', 2), ('call', 'b', 3), ('call', 'w', 4),
                         ('call', 'z', 5), ('call', 'y', 6), ('call', 'v'), ('call', 'w')],
                        {}),
                       ([('call', 'v', 1), ('call', 'a', 2), ('call', 'b', 3), ('call', 'w', 4),
                         ('call', 'z', 5), ('call', 'y', 6), ('call', 'v'), ('call', 'w')],
                        {})],
                      [([('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'w', 4),
                         ('got', True, 'z', 5), ('got', True, 'y', 6), ('got', True, 'v'),
                         ('got', True, 'w')],
                        {}),
                       ([('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'b', 3),
                         ('got', True, 'w', 4), ('got', True, 'z', 5), ('got', True, 'y', 6),
                         ('got', True, 'v'), ('got', True, 'w')],
                        {}),
                       ([('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'b', 3),
                         ('got', True, 'w', 4), ('got', True, 'z', 5), ('got', True, 'y', 6),
                         ('got', True, 'v'), ('got', True, 'w')],
                        {})],
                      [([('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'w', 4), ('bound', 'z', 5),
                         ('bound', 'y', 6), ('bound', 'v'), ('bound', 'w')],
                        {}),
                       ([('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'b', 3), ('bound', 'w', 4),
                         ('bound', 'z', 5), ('bound', 'y', 6), ('bound', 'v'), ('bound', 'w')],
                        {}),
                       ([('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'b', 3), ('bound', 'w', 4),
                         ('bound', 'z', 5), ('bound', 'y', 6), ('bound', 'v'), ('bound', 'w')],
                        {})],
                      [([('v', 1), ('a', 2), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                       ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {}),
                       ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), ('v',), ('w',)], {})],
                      [([('v', 1), ('a', 2), ('w', 4), ('z', 5), ('y', 6), 'v', 'w'], {}),
                       ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), 'v', 'w'], {}),
                       ([('v', 1), ('a', 2), ('b', 3), ('w', 4), ('z', 5), ('y', 6), 'v', 'w'], {})],
                      [([('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'w', 4), ('tag', 'z', 5), ('tag', 'y', 6),
                         ('tag', 'v'), ('tag', 'w')],
                        {}),
                       ([('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'b', 3), ('tag', 'w', 4), ('tag', 'z', 5),
                         ('tag', 'y', 6), ('tag', 'v'), ('tag', 'w')],
                        {}),
                       ([('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'b', 3), ('tag', 'w', 4), ('tag', 'z', 5),
                         ('tag', 'y', 6), ('tag', 'v'), ('tag', 'w')],
                        {})]],
    'kinds_one_after_another': [[('v', 1), ('a', 2), ('v',)], [('v', 1), ('a', 2), ('v',)],
                               [('v', 1, 0), ('a', 2, 0), ('v', None, 0)],
                               [('call', 'v', 1), ('call', 'a', 2), ('call', 'v')],
                               [('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'v')],
                               [('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'v')], [('v', 1), ('a', 2), ('v',)],
                               [('v', 1), ('a', 2), 'v'], [('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'v')],
                               [('v', 1), ('a', 2), ('v',)], [('v', 1), ('a', 2), ('v',)],
                               [('v', 1, 0), ('a', 2, 0), ('v', None, 0)],
                               [('call', 'v', 1), ('call', 'a', 2), ('call', 'v')],
                               [('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'v')],
                               [('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'v')], [('v', 1), ('a', 2), ('v',)],
                               [('v', 1), ('a', 2), 'v'], [('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'v')],
                               [('v', 1), ('a', 2), ('v',)], [('v', 1), ('a', 2), ('v',)],
                               [('v', 1, 0), ('a', 2, 0), ('v', None, 0)],
                               [('call', 'v', 1), ('call', 'a', 2), ('call', 'v')],
                               [('got', True, 'v', 1), ('got', True, 'a', 2), ('got', True, 'v')],
                               [('bound', 'v', 1), ('bound', 'a', 2), ('bound', 'v')], [('v', 1), ('a', 2), ('v',)],
                               [('v', 1), ('a', 2), 'v'], [('tag', 'v', 1), ('tag', 'a', 2), ('tag', 'v')]],
    'defs': [([None, [('a', 4), ('v', 1), ('w', 2)], None, None, None,
              ('AttributeError', "'D' object has no attribute 'a'"), []],
             [('def A', 'v'), ('def A', 'w'), ('def A', 'a'), ('def A', 'a'), ('def A', 'v'),
              ('def A', 'w'), ('def A', 'a'), ('def A', 'a')]),
            [('X', 'v', 1), ('X', 'w', 2), ('X', 'a', 3), ('X', 'a', 4), ('X', 'v'), ('X', 'w'),
             ('X', 'a'), ('X', 'a')],
            [('X', 'v', 1), ('X', 'w', 2), ('X', 'a', 3), ('X', 'a', 4), ('X', 'v'), ('X', 'w'),
             ('X', 'a'), ('X', 'a')],
            [('A', 'v', 1), ('A', 'w', 2), ('A', 'a', 3), ('A', 'a', 4), ('A', 'v'), ('A', 'w'),
             ('A', 'a'), ('A', 'a')],
            []],
    'none_is_no_hook': [('TypeError', "'NoneType' object is not callable"),
                       ('TypeError', "'NoneType' object is not callable"),
                       ('TypeError', "'NoneType' object is not callable"),
                       ('TypeError', "'NoneType' object is not callable"), 1, None, None, 2, None,
                       ('AttributeError', "'D' object has no attribute 'a'")],
    'missing_names': [('AttributeError', "'D' object has no attribute 'a'"),
                     ('AttributeError', "'D' object has no attribute 'a'"), ('AttributeError', 'a'),
                     ('AttributeError', 'a'), ('AttributeError', "'T' object has no attribute 'b'"), None,
                     None, ('AttributeError', "'T' object has no attribute 'b'")],
    'on_a_metaclass': [(1, 1, True), (1, 1, True), 1],
}


def actual():
    return {f.__name__: f() for f in (
        assigned_after, assigned_before, refused, nearer_first, nearer_def, further_away,
        diamond, through_super, with_slots_and_builtins, one_of_two, joined_by_bases,
        bases_with_defs, built_by_type,
        kinds_in_the_body, kinds_assigned, kinds_one_after_another, defs, none_is_no_hook,
        missing_names, on_a_metaclass)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
