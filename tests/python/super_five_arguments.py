"""``super().m(a, b, c, d, e)`` runs the parent's method, however many arguments.

GemStone runs a given method on a given receiver with up to four arguments.
With five or more ``super()`` sent the name to the object instead, which found
the override making the call:

    class Sub(Base):
        def five(self, a, b, c, d, e):
            return super().five(a, b, c, d, e)      # RecursionError

Every expectation was measured against CPython 3.14.
"""

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def family(root):
    class Plain(root):
        pass

    class Base(root):
        def five(self, a, b, c, d, e):
            return ('Base.five', type(self).__name__, a, b, c, d, e)

        def six(self, a, b, c, d, e, f):
            return ('Base.six', a, f)

        def built(self, a, b, c, d, e):
            class Local:
                x = (a, b, c, d, e)
            return Local.x

        @classmethod
        def cl(cls, a, b, c, d, e):
            return ('Base.cl', cls.__name__, a, e)

        @staticmethod
        def st(a, b, c, d, e):
            return ('Base.st', a, e)

        def dflt(self, a, b, c, d, e=5):
            return ('Base.dflt', a, e)

    class Middle(Base):
        def five(self, a, b, c, d, e):
            return ('Middle',) + super().five(a, b, c, d, e)

    def subclass(*bases):
        class Sub(*bases):
            def five(self, a, b, c, d, e):
                return super().five(a, b, c, d, e)

            def six(self, *args):
                return super().six(*args)

            def built(self, *args):
                return super().built(*args)

            @classmethod
            def cl(cls, a, b, c, d, e):
                return super().cl(a, b, c, d, e)

            def st(self, a, b, c, d, e):
                return super().st(a, b, c, d, e)

            def dflt(self, a, b, c, d, e=6):
                return (super().dflt(a, b, c, d, e), super().dflt(a, b, c, d))

            def read(self):
                f = super().five
                return f(1, 2, 3, 4, 5), f(1, 2, 3, 4, e=5)
        return Sub

    return (Base, subclass(Base), subclass(Plain, Base), subclass(Middle))


for root in (object, list, dict, Exception, int, str):
    name = root.__name__
    Base, One, Second, Deep = family(root)
    for label, K in (('one base', One), ('second base', Second)):
        o = K()
        check(name + ' ' + label, lambda: o.five(1, 2, 3, 4, 5),
              ('Base.five', 'Sub', 1, 2, 3, 4, 5))
        check(name + ' ' + label + ' six', lambda: o.six(1, 2, 3, 4, 5, 6),
              ('Base.six', 1, 6))
        check(name + ' ' + label + ' built', lambda: o.built(1, 2, 3, 4, 5),
              (1, 2, 3, 4, 5))
        check(name + ' ' + label + ' classmethod',
              lambda: (K.cl(1, 2, 3, 4, 5), o.cl(1, 2, 3, 4, 5)),
              (('Base.cl', 'Sub', 1, 5),) * 2)
        check(name + ' ' + label + ' staticmethod', lambda: o.st(1, 2, 3, 4, 5),
              ('Base.st', 1, 5))
        check(name + ' ' + label + ' default', lambda: o.dflt(1, 2, 3, 4),
              (('Base.dflt', 1, 6), ('Base.dflt', 1, 5)))
        check(name + ' ' + label + ' read first', o.read,
              (('Base.five', 'Sub', 1, 2, 3, 4, 5),) * 2)
    check(name + ' two levels', lambda: Deep().five(1, 2, 3, 4, 5),
          ('Middle', 'Base.five', 'Sub', 1, 2, 3, 4, 5))
    check(name + ' the base itself', lambda: Base().five(1, 2, 3, 4, 5),
          ('Base.five', 'Base', 1, 2, 3, 4, 5))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
