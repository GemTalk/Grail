"""A local variable named __class__ in a method is an ordinary local.

Grail wrote an assignment to it into the class's implicit __class__ cell, as
``nonlocal __class__`` does, and read the method's own local, which nothing
had bound: UnboundLocalError on the text arm and a raw Smalltalk nil on the
IR arm (#3282).  ``nonlocal __class__`` still writes the cell.  A lambda
reading such a local made the whole module fail to compile, with a
MessageNotUnderstood from the walk that looks for a ``nonlocal``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def _outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def _name(v):
    return getattr(v, '__name__', v)


class Base:
    def who(self):
        return 'Base'


class Locals(Base):
    def assigned(self):
        __class__ = int
        return _name(__class__)

    def closure(self, value):
        __class__ = value
        def inner():
            return _name(__class__)
        return inner()

    def comprehension(self):
        __class__ = 'local'
        return [__class__ for _ in range(2)]

    def lambda_reads(self):
        __class__ = 'local'
        return (lambda: __class__)()

    def lambda_parameter(self):
        return (lambda __class__: _name(__class__))(complex)

    def deleted(self):
        __class__ = str
        del __class__
        return _name(__class__)

    def augmented(self):
        __class__ = 1
        __class__ += 41
        return __class__

    def loop_target(self):
        for __class__ in (str, bytes):
            pass
        return _name(__class__)

    def walrus(self):
        return [(__class__ := 5), __class__]

    def unpacked(self):
        __class__, other = float, 'x'
        return [_name(__class__), other]

    def read_only(self):
        return _name(__class__)

    def who(self):
        return 'Locals>' + super().who()


class A:
    def f(self):
        return 'A'


class B(A):
    def f(self):
        return 'B'


class C(B):
    def g(self):
        return super().f()

    def damage(self):
        nonlocal __class__
        __class__ = B


class D:
    def lambda_reads_the_cell(self):
        nonlocal __class__
        return (lambda: _name(__class__))()


def check_assigned():
    return _outcome(Locals().assigned)


def check_closure():
    return _outcome(lambda: Locals().closure(bytes))


def check_comprehension():
    return _outcome(Locals().comprehension)


def check_lambda_reads():
    return _outcome(Locals().lambda_reads)


def check_lambda_parameter():
    return _outcome(Locals().lambda_parameter)


def check_lambda_reads_the_cell():
    return _outcome(D().lambda_reads_the_cell)


def check_deleted():
    return _outcome(Locals().deleted)


def check_augmented():
    return _outcome(Locals().augmented)


def check_loop_target():
    return _outcome(Locals().loop_target)


def check_walrus():
    return _outcome(Locals().walrus)


def check_unpacked():
    return _outcome(Locals().unpacked)


def check_class_cell_untouched():
    # The locals above leave the class's own cell alone: a method that only
    # reads __class__, and zero-argument super(), still see Locals.
    obj = Locals()
    obj.assigned()
    obj.closure(bytes)
    obj.unpacked()
    return [obj.read_only(), obj.who()]


def check_assigned_in_a_function():
    def f():
        __class__ = float
        return _name(__class__)
    return _outcome(f)


def check_nonlocal_rebinds_the_cell():
    c = C()
    before = c.g()
    c.damage()
    return [before, c.g()]


def _results():
    checks = {
        'assigned': check_assigned,
        'closure': check_closure,
        'comprehension': check_comprehension,
        'lambda_reads': check_lambda_reads,
        'lambda_parameter': check_lambda_parameter,
        'lambda_reads_the_cell': check_lambda_reads_the_cell,
        'deleted': check_deleted,
        'augmented': check_augmented,
        'loop_target': check_loop_target,
        'walrus': check_walrus,
        'unpacked': check_unpacked,
        'class_cell_untouched': check_class_cell_untouched,
        'assigned_in_a_function': check_assigned_in_a_function,
        'nonlocal_rebinds_the_cell': check_nonlocal_rebinds_the_cell,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'assigned': 'int',
    'closure': 'bytes',
    'comprehension': ['local', 'local'],
    'lambda_reads': 'local',
    'lambda_parameter': 'complex',
    'lambda_reads_the_cell': 'D',
    'deleted': "UnboundLocalError: cannot access local variable '__class__' where it is not associated with a value",
    'augmented': 42,
    'loop_target': 'bytes',
    'walrus': [5, 5],
    'unpacked': ['float', 'x'],
    'class_cell_untouched': ['Locals', 'Locals>Base'],
    'assigned_in_a_function': 'float',
    'nonlocal_rebinds_the_cell': ['B', 'A'],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
