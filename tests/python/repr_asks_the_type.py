"""repr(x) is type(x).__repr__(x): not what x has under the name, nor what its
__getattribute__ answers, and for a class not what its body binds (#4150).
"""


def outcome(f, *args):
    try:
        return f(*args).split(' at ')[0].replace(__name__ + '.', '')
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def spellings(x):
    return [outcome(repr, x), outcome(lambda: '%r' % (x,)), outcome(lambda: f'{x!r}'),
            outcome('{0!r}'.format, x)]


def not_asked():
    log = []

    class Logs:
        def __getattribute__(self, name):
            log.append(name)
            return object.__getattribute__(self, name)

    class Own(Logs):
        def __repr__(self):
            return 'Own'

    class Refuses:
        def __getattribute__(self, name):
            raise RuntimeError(name)

        def __repr__(self):
            return 'Refuses'

    class Answers:
        def __getattr__(self, name):
            return None
    return [spellings(cls()) for cls in (Logs, Own, Refuses, Answers)], log


def on_the_instance():
    class C:
        pass

    class D:
        def __repr__(self):
            return 'D'
    out = []
    for cls in C, D:
        for value in None, lambda: 'instance':
            x = cls()
            x.__repr__ = value
            out.append(spellings(x))
    return out


def blocked():
    class Body:
        __repr__ = None

    class Later:
        pass
    Later.__repr__ = None

    class Inherits(Body):
        pass

    class Plain:
        pass

    class Second(Plain, Body):
        pass

    class Nearer(Body):
        def __repr__(self):
            return 'Nearer'

    class AList(list):
        __repr__ = None
    return [spellings(cls()) for cls in (Body, Later, Inherits, Second, Nearer, AList)]


def of_the_class():
    class Body:
        __repr__ = None

    class Inherits(Body):
        pass

    class Nearer(Body):
        def __repr__(self):
            return 'Nearer'

    class Static:
        @staticmethod
        def __repr__():
            return 'static'

    class Meta(type):
        def __repr__(cls):
            return 'a ' + cls.__name__

    class Made(metaclass=Meta):
        __repr__ = None

    class Blocks(type):
        __repr__ = None

    class Blocked(metaclass=Blocks):
        pass
    return [spellings(cls) for cls in (Body, Inherits, Nearer, Static, Made, Blocked)], spellings(Static())


RESULTS = {
    'not_asked': ([['<not_asked.<locals>.Logs object', '<not_asked.<locals>.Logs object',
                   '<not_asked.<locals>.Logs object', '<not_asked.<locals>.Logs object'],
                  ['Own', 'Own', 'Own', 'Own'], ['Refuses', 'Refuses', 'Refuses', 'Refuses'],
                  ['<not_asked.<locals>.Answers object', '<not_asked.<locals>.Answers object',
                   '<not_asked.<locals>.Answers object', '<not_asked.<locals>.Answers object']],
                 []),
    'on_the_instance': [['<on_the_instance.<locals>.C object', '<on_the_instance.<locals>.C object',
                        '<on_the_instance.<locals>.C object', '<on_the_instance.<locals>.C object'],
                       ['<on_the_instance.<locals>.C object', '<on_the_instance.<locals>.C object',
                        '<on_the_instance.<locals>.C object', '<on_the_instance.<locals>.C object'],
                       ['D', 'D', 'D', 'D'], ['D', 'D', 'D', 'D']],
    'blocked': [["TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable"],
               ["TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable"],
               ["TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable"],
               ["TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable"],
               ['Nearer', 'Nearer', 'Nearer', 'Nearer'],
               ["TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable",
                "TypeError: 'NoneType' object is not callable"]],
    'of_the_class': ([["<class 'of_the_class.<locals>.Body'>", "<class 'of_the_class.<locals>.Body'>",
                      "<class 'of_the_class.<locals>.Body'>", "<class 'of_the_class.<locals>.Body'>"],
                     ["<class 'of_the_class.<locals>.Inherits'>",
                      "<class 'of_the_class.<locals>.Inherits'>",
                      "<class 'of_the_class.<locals>.Inherits'>",
                      "<class 'of_the_class.<locals>.Inherits'>"],
                     ["<class 'of_the_class.<locals>.Nearer'>", "<class 'of_the_class.<locals>.Nearer'>",
                      "<class 'of_the_class.<locals>.Nearer'>", "<class 'of_the_class.<locals>.Nearer'>"],
                     ["<class 'of_the_class.<locals>.Static'>", "<class 'of_the_class.<locals>.Static'>",
                      "<class 'of_the_class.<locals>.Static'>", "<class 'of_the_class.<locals>.Static'>"],
                     ['a Made', 'a Made', 'a Made', 'a Made'],
                     ["TypeError: 'NoneType' object is not callable",
                      "TypeError: 'NoneType' object is not callable",
                      "TypeError: 'NoneType' object is not callable",
                      "TypeError: 'NoneType' object is not callable"]],
                    ['static', 'static', 'static', 'static']),
}


def actual():
    return {f.__name__: f() for f in (not_asked, on_the_instance, blocked, of_the_class)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
