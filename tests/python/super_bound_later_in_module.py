"""Fixture: a module that binds ``super'' only LATER still gets the builtin before then (#2375).

CPython compiles ``super()'' as a read of the global ``super'' when the call
RUNS (LOAD_GLOBAL, then LOAD_SUPER_ATTR, which uses the zero-argument rule only
when that global is the builtin).  So in a module that binds the name
somewhere, a call made before the binding has run -- or after ``del super'' --
is the builtin's, and a call made while it is bound calls the binding.

Grail decided at compile time: a module binding ``super'' anywhere declined the
zero-argument rewrite for every call in the file, so a call made before the
binding called the builtin with no frame and raised ``RuntimeError: super():
no arguments''.  The static shadow fixture, super_shadowing_static.py, binds the
name at the top, where both readings agree.
"""

r = {}


def attempt(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class A:
    def hi(self):
        return 'A'


class B(A):
    def hi(self):
        return 'B' + super().hi()

    def lam(self, f=lambda self: super().hi()):
        return f(self)

    def explicit(self):
        return 'B' + super(B, self).hi()

    def value(self):
        return super.__name__


def local_class():
    class L(A):
        def hi(self):
            return 'L' + super().hi()
    return L().hi()


r['before'] = repr((attempt(lambda: B().hi()), attempt(lambda: B().lam()),
                    attempt(lambda: B().explicit()), attempt(lambda: B().value()),
                    attempt(local_class)))


def bind():
    global super

    class super:
        def __init__(self, *args):
            self.args = args

        def hi(self):
            return 'shadow%d' % len(self.args)


bind()
r['bound'] = repr((attempt(lambda: B().hi()), attempt(lambda: B().explicit()),
                   attempt(lambda: B().value()), attempt(local_class)))

del super
r['after_del'] = repr((attempt(lambda: B().hi()), attempt(lambda: B().lam()),
                       attempt(local_class)))

import builtins
super = builtins.super
r['bound_to_builtin'] = repr(attempt(lambda: B().hi()))


class super:  # noqa: A001 - binding the name at the END is the fixture
    def hi(self):
        return 'late'


r['class_at_end'] = repr(attempt(lambda: B().hi()))


EXPECTED = {
    'before': "('BA', 'A', 'BA', 'super', 'LA')",
    'bound': "('Bshadow0', 'Bshadow2', 'super', 'Lshadow0')",
    'after_del': "('BA', 'A', 'LA')",
    'bound_to_builtin': "'BA'",
    'class_at_end': "'Blate'",
}

CHECKS = sorted(EXPECTED)


if __name__ == '__main__':
    for k in CHECKS:
        actual = r[k]
        print('%-18s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))
