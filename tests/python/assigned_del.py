"""A __del__ that is ASSIGNED to a class runs, as one written as a def does.

The collector calls __del__ with a Smalltalk send, which finds methods and not
class attributes, so ``C.__del__ = f'' and ``__del__ = f'' in a class body were
never called.

Each check makes its instances in a function of its own and collects after it
returns.  CPython has run each __del__ by then, when the last reference went.
"""

import gc
import string
import sys

LOG = []
RESULTS = {}


def log_name(self):
    LOG.append(type(self).__name__)


def log_other(self):
    LOG.append('other ' + type(self).__name__)


def dropped(*classes):
    """What the log holds once one instance of each class has died."""
    def use():
        for K in classes:
            K()
    use()
    return collected()


def collected():
    for _ in range(3):
        gc.collect()
    got = sorted(LOG)
    del LOG[:]
    return got


def check(name, op, expected):
    unraisable = []
    hook, sys.unraisablehook = sys.unraisablehook, lambda u: unraisable.append(str(u.exc_value))
    del LOG[:]
    try:
        got = op()
    except Exception as e:
        got = type(e).__name__, str(e)
    finally:
        sys.unraisablehook = hook
    got = got, unraisable
    RESULTS[name] = True if got == (expected, []) else got


def in_the_body():
    class A:
        __del__ = lambda self: LOG.append('lambda ' + type(self).__name__)

    class B:
        __del__ = log_name

    class C(B):
        pass
    return dropped(A, B, C)


check('in_the_body', in_the_body, ['B', 'C', 'lambda A'])


def after_the_class():
    class A:
        pass

    class B(A):
        pass
    before = dropped(A, B)
    A.__del__ = log_name
    return before, dropped(A, B)


check('after_the_class', after_the_class, ([], ['A', 'B']))


def over_a_def():
    class A:
        def __del__(self):
            LOG.append('def')
    before = dropped(A)
    A.__del__ = log_other
    return before, dropped(A)


check('over_a_def', over_a_def, (['def'], ['other A']))


def assigned_twice():
    class A:
        __del__ = log_name
    setattr(A, '__del__', log_other)
    return dropped(A)


check('assigned_twice', assigned_twice, ['other A'])


def deleted():
    class A:
        pass
    A.__del__ = log_name
    first = dropped(A)
    del A.__del__
    return first, dropped(A)


check('deleted', deleted, (['A'], []))


def deleted_while_one_lives():
    class A:
        __del__ = log_name
    alive = [A()]
    del A.__del__
    alive.clear()
    return collected()


check('deleted_while_one_lives', deleted_while_one_lives, [])


def back_to_the_base():
    class A:
        def __del__(self):
            LOG.append('base')

    class B(A):
        __del__ = log_name
    first = dropped(B)
    del B.__del__
    return first, dropped(B)


check('back_to_the_base', back_to_the_base, (['B'], ['base']))


def of_an_imported_class():
    class Mine(string.Formatter):
        pass
    before = dropped(string.Formatter, Mine)
    string.Formatter.__del__ = log_name
    try:
        during = dropped(string.Formatter, Mine)
    finally:
        del string.Formatter.__del__
    return before, during, dropped(string.Formatter, Mine)


check('of_an_imported_class', of_an_imported_class, ([], ['Formatter', 'Mine'], []))


def deleted_hooks_of_an_imported_class():
    F = string.Formatter
    r = []
    for n in '__del__', '__set__', '__delete__', '__setattr__', '__delattr__':
        setattr(F, n, lambda self, *a: LOG.append(a))
        r.append((n in vars(F), getattr(F, n) is vars(F)[n]))
        delattr(F, n)
        r.append((n in vars(F), hasattr(F, n), getattr(F, n, None) is getattr(object, n, None)))
    f = F()
    f.x = 1
    del f.x
    return r, LOG


check('deleted_hooks_of_an_imported_class', deleted_hooks_of_an_imported_class, (
    [(True, True), (False, False, True)] * 3 + [(True, True), (False, True, True)] * 2, []))


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print('OK ' + k if v is True else 'FAIL %s %r' % (k, v))
