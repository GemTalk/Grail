"""__class_getitem__ and __init_subclass__ are class methods without a decorator, also
when an instance is asked (#4030), a class left with no base has object (#2663), and a class
made by calling type() lists an attribute named ``new``.
"""


def implicit_class_methods():
    log = []

    class A:
        def __class_getitem__(cls, item):
            return cls, item

        def __init_subclass__(cls, **kwargs):
            log.append((cls, kwargs))

    class B(A):
        pass

    class C(int, A):
        pass

    class K:
        pass

    class D(K, A):
        def again(self):
            self.__init_subclass__(k=3)
            return self.__class_getitem__(4)
    made = [(cls.__name__, kwargs) for cls, kwargs in log]
    out = []
    for cls in A, B, C, D:
        o = cls()
        for asked in cls, o:
            log.clear()
            asked.__init_subclass__()
            asked.__init_subclass__(k=2)
            read = asked.__class_getitem__
            out.append((asked.__class_getitem__(1) == (cls, 1), read(2) == (cls, 2), read.__self__ is cls,
                        log == [(cls, {}), (cls, {'k': 2})]))
    log.clear()
    return made, out, D().again() == (D, 4), log == [(D, {'k': 3})]


def no_base_left():
    class Nothing:
        def __mro_entries__(self, bases):
            return ()

    class Meta(type):
        pass
    nothing = Nothing()
    empty = []

    class A(*()):
        pass

    class B(*empty):
        x = 1

    class C(nothing):
        pass

    class D(nothing, *empty, nothing):
        pass

    class E(*(), metaclass=Meta):
        __slots__ = 'a',

    class F(A, C):
        pass
    return [(cls.__mro__ == (cls, object), cls.__bases__ == (object,), cls.__base__ is object, type(cls).__name__,
             isinstance(cls(), object), hasattr(cls, '__orig_bases__'), cls in object.__subclasses__())
            for cls in (A, B, C, D, E)] + [F.__mro__ == (F, A, C, object)]


def attribute_named_new():
    class A:
        def new(self):
            pass

    class B:
        new = 1

    class C(int):
        pass
    made = [A, B, C, type('D', (), {'new': 1}), type('E', (), {}), type('F', (A,), {}), type('G', (int,), {}),
            type('H', (list,), {'new': len})]
    made.append(type('I', (dict,), {}))
    made[-1].new = 3
    return [(cls.__name__, 'new' in vars(cls), 'new' in dir(cls), 'new' in dir(cls()), hasattr(cls, 'new'))
            for cls in made]


RESULTS = {
    'implicit_class_methods': ([('B', {}), ('C', {}), ('D', {})],
                              [(True, True, True, True), (True, True, True, True), (True, True, True, True),
                               (True, True, True, True), (True, True, True, True), (True, True, True, True),
                               (True, True, True, True), (True, True, True, True)],
                              True, True),
    'no_base_left': [(True, True, True, 'type', True, False, True),
                    (True, True, True, 'type', True, False, True),
                    (True, True, True, 'type', True, True, True),
                    (True, True, True, 'type', True, True, True),
                    (True, True, True, 'Meta', True, False, True), True],
    'attribute_named_new': [('A', True, True, True, True), ('B', True, True, True, True),
                           ('C', False, False, False, False), ('D', True, True, True, True),
                           ('E', False, False, False, False), ('F', False, True, True, True),
                           ('G', False, False, False, False), ('H', True, True, True, True),
                           ('I', True, True, True, True)],
}


def actual():
    return {f.__name__: f() for f in (implicit_class_methods, no_base_left, attribute_named_new)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
