"""C.x = v and del C.x ask the metaclass's __setattr__ and __delattr__, whatever the
name is: one the class body has, a method, a new one, or one there is not (#2808).
type.__setattr__ and type.__delattr__ do not.
"""


def calls():
    """What each statement gives, which hooks it ran, and what C has afterwards."""
    log = []

    class Base(type):
        pass

    class Logged(type):
        def __setattr__(cls, name, value):
            log.append('set ' + name)
            super().__setattr__(name, value)

        def __delattr__(cls, name):
            log.append('del ' + name)
            super().__delattr__(name)

    class Inherited(Logged):
        pass

    class Refusing(type):
        def __setattr__(cls, name, value):
            raise TypeError('no store of ' + name)

        def __delattr__(cls, name):
            raise TypeError('no delete of ' + name)

    class Direct(type):
        def __setattr__(cls, name, value):
            log.append('set ' + name)
            type.__setattr__(cls, name, value)

        def __delattr__(cls, name):
            log.append('del ' + name)
            type.__delattr__(cls, name)

    class Blocked(type):
        __setattr__ = None
        __delattr__ = None

    class Assigned(type):
        pass
    Assigned.__setattr__ = lambda cls, name, value: log.append('set ' + name)
    Assigned.__delattr__ = lambda cls, name: log.append('del ' + name)

    class Swapping(type):
        """Each hook does the other thing to the same name."""
        def __setattr__(cls, name, value):
            log.append('set ' + name)
            if name in cls.__dict__:
                delattr(cls, name)
            super().__setattr__(name, value)

        def __delattr__(cls, name):
            log.append('del ' + name)
            super().__delattr__(name)

    def by_statement(meta):
        class C(metaclass=meta):
            x = 1

            def m(self):
                return 1
        return C

    def by_call(meta):
        return meta('C', (), {'x': 1, 'm': lambda self: 1})

    def below(meta):
        class C(by_statement(meta)):
            x = 1

            def m(self):
                return 2
        return C

    def store_x(c):
        c.x = 2

    def add_to_x(c):
        c.x += 1

    def store_new(c):
        c.new = 2

    def store_m(c):
        c.m = 3

    def delete_x(c):
        del c.x

    def delete_none(c):
        del c.none
    out = {}
    for meta in Base, Logged, Inherited, Refusing, Direct, Blocked, Assigned, Swapping:
        for make in by_statement, by_call, below:
            c = make(meta)
            rows = []
            for step in (store_x, add_to_x, store_new, store_m, lambda c: setattr(c, 'x', 9),
                         delete_x, lambda c: delattr(c, 'm'), delete_none):
                log.clear()
                try:
                    step(c)
                    result = 'ok'
                except (TypeError, AttributeError) as e:
                    result = str(e)
                rows.append((result, *log))
            names = vars(c)
            out[meta.__name__, make.__name__] = rows, [(n, names[n] if isinstance(names[n], int) else 'def')
                                                       for n in ('x', 'new', 'm') if n in names]
    return out


def not_for_instances():
    """A class's own hooks are for its instances, and the metaclass's for the class."""
    log = []

    class Meta(type):
        def __delattr__(cls, name):
            log.append('meta ' + name)
            super().__delattr__(name)

    class C(metaclass=Meta):
        x = y = 1

        def __delattr__(self, name):
            log.append('own ' + name)

        def __setattr__(self, name, value):
            log.append('own set ' + name)
    c = C()
    del c.x
    c.x = 2
    del C.x
    C.y = 2
    return log, hasattr(C, 'x'), C.y


def delete_message():
    """The message of a delete names the class as Python does."""
    def message(cls):
        try:
            del cls.missing
        except AttributeError as e:
            return str(e)

    class A:
        pass

    class B(type):
        pass

    class C(A, metaclass=B):
        pass
    made = [A, B, C, type('D', (), {}), type('E F', (A,), {}), type('int', (), {})]
    A.__name__ = 'renamed'
    return [message(cls) for cls in made]


def the_methods_of_type():
    """type's own __setattr__ and __delattr__ ask no hook, called by name or reached by super()."""
    log = []

    class Refuses(type):
        def __setattr__(cls, name, value):
            log.append(('Refuses', name))

        def __delattr__(cls, name):
            log.append(('del Refuses', name))

    class Stores(type):
        def __setattr__(cls, name, value):
            log.append(('Stores', name))
            type.__setattr__(cls, name, value)

        def __delattr__(cls, name):
            log.append(('del Stores', name))
            type.__delattr__(cls, name)

    class Below(Stores):
        def __setattr__(cls, name, value):
            log.append(('Below', name))
            super().__setattr__(name, value)

    def run(f, *args):
        log.clear()
        try:
            result = f(*args)
        except (TypeError, AttributeError) as e:
            result = type(e).__name__, str(e)
        return result, list(log)

    set_, delete = type.__setattr__, type.__delattr__
    out = []
    for meta in Refuses, Stores, Below:
        class C(metaclass=meta):
            x = 1

            def m(self):
                pass
        out += [meta.__name__,
                run(type.__setattr__, C, 'x', 2), C.x, run(lambda: type.__setattr__(C, 'x', 3)), C.x,
                run(set_, C, 'y', 4), C.y, run(set_, C, '__module__', 'q'), C.__module__, run(set_, C, 'm', 5), C.m,
                run(lambda: type.__delattr__(C, 'x')), hasattr(C, 'x'), run(delete, C, 'y'), hasattr(C, 'y'),
                run(delete, C, 'zz'), run(delete, C),
                run(super(Refuses if meta is Refuses else Stores, C).__setattr__, 'w', 6), C.w,
                run(super(Refuses if meta is Refuses else Stores, C).__delattr__, 'w'), hasattr(C, 'w'),
                run(meta.__setattr__, C, 'v', 7), hasattr(C, 'v'), run(Stores.__setattr__, C, 's', 8), C.s,
                run(Stores.__delattr__, C, 's'), hasattr(C, 's')]
    return out


RESULTS = {
    'calls': {('Assigned', 'below'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                      ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                      ('ok', 'del m'), ('ok', 'del none')],
                                     [('x', 1), ('m', 'def')]),
             ('Assigned', 'by_call'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                        ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                        ('ok', 'del m'), ('ok', 'del none')],
                                       [('x', 1), ('m', 'def')]),
             ('Assigned', 'by_statement'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                             ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                             ('ok', 'del m'), ('ok', 'del none')],
                                            [('x', 1), ('m', 'def')]),
             ('Base', 'below'): ([('ok',), ('ok',), ('ok',), ('ok',), ('ok',), ('ok',), ('ok',),
                                  ("type object 'C' has no attribute 'none'",)],
                                 [('new', 2)]),
             ('Base', 'by_call'): ([('ok',), ('ok',), ('ok',), ('ok',), ('ok',), ('ok',), ('ok',),
                                    ("type object 'C' has no attribute 'none'",)],
                                   [('new', 2)]),
             ('Base', 'by_statement'): ([('ok',), ('ok',), ('ok',), ('ok',), ('ok',), ('ok',),
                                         ('ok',), ("type object 'C' has no attribute 'none'",)],
                                        [('new', 2)]),
             ('Blocked', 'below'): ([("'NoneType' object is not callable",),
                                     ("'NoneType' object is not callable",),
                                     ("'NoneType' object is not callable",),
                                     ("'NoneType' object is not callable",),
                                     ("'NoneType' object is not callable",),
                                     ("'NoneType' object is not callable",),
                                     ("'NoneType' object is not callable",),
                                     ("'NoneType' object is not callable",)],
                                    [('x', 1), ('m', 'def')]),
             ('Blocked', 'by_call'): ([("'NoneType' object is not callable",),
                                       ("'NoneType' object is not callable",),
                                       ("'NoneType' object is not callable",),
                                       ("'NoneType' object is not callable",),
                                       ("'NoneType' object is not callable",),
                                       ("'NoneType' object is not callable",),
                                       ("'NoneType' object is not callable",),
                                       ("'NoneType' object is not callable",)],
                                      [('x', 1), ('m', 'def')]),
             ('Blocked', 'by_statement'): ([("'NoneType' object is not callable",),
                                            ("'NoneType' object is not callable",),
                                            ("'NoneType' object is not callable",),
                                            ("'NoneType' object is not callable",),
                                            ("'NoneType' object is not callable",),
                                            ("'NoneType' object is not callable",),
                                            ("'NoneType' object is not callable",),
                                            ("'NoneType' object is not callable",)],
                                           [('x', 1), ('m', 'def')]),
             ('Direct', 'below'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                    ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                    ('ok', 'del m'),
                                    ("type object 'C' has no attribute 'none'", 'del none')],
                                   [('new', 2)]),
             ('Direct', 'by_call'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                      ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                      ('ok', 'del m'),
                                      ("type object 'C' has no attribute 'none'", 'del none')],
                                     [('new', 2)]),
             ('Direct', 'by_statement'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                           ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                           ('ok', 'del m'),
                                           ("type object 'C' has no attribute 'none'", 'del none')],
                                          [('new', 2)]),
             ('Inherited', 'below'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                       ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                       ('ok', 'del m'),
                                       ("type object 'C' has no attribute 'none'", 'del none')],
                                      [('new', 2)]),
             ('Inherited', 'by_call'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                         ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                         ('ok', 'del m'),
                                         ("type object 'C' has no attribute 'none'", 'del none')],
                                        [('new', 2)]),
             ('Inherited', 'by_statement'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                              ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                              ('ok', 'del m'),
                                              ("type object 'C' has no attribute 'none'",
                                               'del none')],
                                             [('new', 2)]),
             ('Logged', 'below'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                    ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                    ('ok', 'del m'),
                                    ("type object 'C' has no attribute 'none'", 'del none')],
                                   [('new', 2)]),
             ('Logged', 'by_call'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                      ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                      ('ok', 'del m'),
                                      ("type object 'C' has no attribute 'none'", 'del none')],
                                     [('new', 2)]),
             ('Logged', 'by_statement'): ([('ok', 'set x'), ('ok', 'set x'), ('ok', 'set new'),
                                           ('ok', 'set m'), ('ok', 'set x'), ('ok', 'del x'),
                                           ('ok', 'del m'),
                                           ("type object 'C' has no attribute 'none'", 'del none')],
                                          [('new', 2)]),
             ('Refusing', 'below'): ([('no store of x',), ('no store of x',), ('no store of new',),
                                      ('no store of m',), ('no store of x',), ('no delete of x',),
                                      ('no delete of m',), ('no delete of none',)],
                                     [('x', 1), ('m', 'def')]),
             ('Refusing', 'by_call'): ([('no store of x',), ('no store of x',),
                                        ('no store of new',), ('no store of m',),
                                        ('no store of x',), ('no delete of x',),
                                        ('no delete of m',), ('no delete of none',)],
                                       [('x', 1), ('m', 'def')]),
             ('Refusing', 'by_statement'): ([('no store of x',), ('no store of x',),
                                             ('no store of new',), ('no store of m',),
                                             ('no store of x',), ('no delete of x',),
                                             ('no delete of m',), ('no delete of none',)],
                                            [('x', 1), ('m', 'def')]),
             ('Swapping', 'below'): ([('ok', 'set x', 'del x'), ('ok', 'set x', 'del x'),
                                      ('ok', 'set new'), ('ok', 'set m', 'del m'),
                                      ('ok', 'set x', 'del x'), ('ok', 'del x'), ('ok', 'del m'),
                                      ("type object 'C' has no attribute 'none'", 'del none')],
                                     [('new', 2)]),
             ('Swapping', 'by_call'): ([('ok', 'set x', 'del x'), ('ok', 'set x', 'del x'),
                                        ('ok', 'set new'), ('ok', 'set m', 'del m'),
                                        ('ok', 'set x', 'del x'), ('ok', 'del x'), ('ok', 'del m'),
                                        ("type object 'C' has no attribute 'none'", 'del none')],
                                       [('new', 2)]),
             ('Swapping', 'by_statement'): ([('ok', 'set x', 'del x'), ('ok', 'set x', 'del x'),
                                             ('ok', 'set new'), ('ok', 'set m', 'del m'),
                                             ('ok', 'set x', 'del x'), ('ok', 'del x'),
                                             ('ok', 'del m'),
                                             ("type object 'C' has no attribute 'none'",
                                              'del none')],
                                            [('new', 2)])},
    'not_for_instances': (['own x', 'own set x', 'meta x'], False, 2),
    'delete_message': ["type object 'renamed' has no attribute 'missing'",
                      "type object 'B' has no attribute 'missing'",
                      "type object 'C' has no attribute 'missing'",
                      "type object 'D' has no attribute 'missing'",
                      "type object 'E F' has no attribute 'missing'",
                      "type object 'int' has no attribute 'missing'"],
    'the_methods_of_type': ['Refuses', (None, []), 2, (None, []), 3, (None, []), 4, (None, []), 'q', (None, []), 5,
                           (None, []), False, (None, []), False,
                           (('AttributeError', "type object 'C' has no attribute 'zz'"), []),
                           (('TypeError', 'expected 1 argument, got 0'), []), (None, []), 6, (None, []), False,
                           (None, [('Refuses', 'v')]), False, (None, [('Stores', 's')]), 8,
                           (None, [('del Stores', 's')]), False, 'Stores', (None, []), 2, (None, []), 3,
                           (None, []), 4, (None, []), 'q', (None, []), 5, (None, []), False, (None, []), False,
                           (('AttributeError', "type object 'C' has no attribute 'zz'"), []),
                           (('TypeError', 'expected 1 argument, got 0'), []), (None, []), 6, (None, []), False,
                           (None, [('Stores', 'v')]), True, (None, [('Stores', 's')]), 8,
                           (None, [('del Stores', 's')]), False, 'Below', (None, []), 2, (None, []), 3,
                           (None, []), 4, (None, []), 'q', (None, []), 5, (None, []), False, (None, []), False,
                           (('AttributeError', "type object 'C' has no attribute 'zz'"), []),
                           (('TypeError', 'expected 1 argument, got 0'), []), (None, []), 6, (None, []), False,
                           (None, [('Below', 'v'), ('Stores', 'v')]), True, (None, [('Stores', 's')]), 8,
                           (None, [('del Stores', 's')]), False],
}


def actual():
    return {f.__name__: f() for f in (calls, not_for_instances, delete_message, the_methods_of_type)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
