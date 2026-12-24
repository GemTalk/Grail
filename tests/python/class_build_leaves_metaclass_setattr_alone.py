"""Building a class never calls its metaclass's ``__setattr__``.

CPython creates a class without a single ``type(cls).__setattr__`` call: the
namespace goes to ``type.__new__`` whole.  Grail keeps a class statement's
closure cells on the class it builds -- the ``__class__`` cell, a reader for
each enclosing-function variable a method reads, a setter for each one a
method writes -- and stored them through the full Python attribute store,
which dispatches to a metaclass that defines ``__setattr__``.  So such a
metaclass saw internal names (``___cell_B@__main__@170___``), and one that
refuses every store, as a pure-Python port of an immutable C type does, made
its classes impossible to subclass (#2807).

Each case records what the metaclass saw while the classes were built and
checks the classes still work: a method reading ``__class__``, zero-argument
``super()``, a variable of the enclosing function read and written, a class
nested in a method of a function-local class.  A store made AFTER the class
statement still goes to the metaclass, as in CPython.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import enum
import sys


def _results():
    out = {}

    log = []

    class Logging(type):
        def __setattr__(cls, name, value):
            log.append(name)
            type.__setattr__(cls, name, value)

    class Base(metaclass=Logging):
        x = 1

    class Plain(Base):
        pass

    class ReadsClass(Base):
        def m(self):
            return __class__

    class UsesSuper(Base):
        def m(self):
            return super().__class__.__name__

    out['module-scope subclasses'] = (
        list(log), ReadsClass().m() is ReadsClass, UsesSuper().m())

    del log[:]

    def local_classes(v):
        w = 'w0'

        class Reads(Base):
            def m(self):
                return __class__, v

        class Writes(Base):
            def bump(self):
                nonlocal w
                w = w + '+'
                return w

        k = Reads().m()
        return (k[0] is Reads, k[1], Writes().bump(), w)

    got = local_classes('v1')
    out['function-local subclasses'] = (list(log), got)

    del log[:]

    def nested_in_a_method():
        v = 'outer'

        class Outer(Base):
            def make(self):
                class Inner(Base):
                    def m(self):
                        return v, __class__.__name__
                return Inner
        return Outer().make()().m()

    got = nested_in_a_method()
    out['a class in a method of a local class'] = (list(log), got)

    del log[:]
    ReadsClass.y = 5
    out['a store after the class statement still reaches it'] = (
        list(log), ReadsClass.y)

    class Immutable(type):
        def __setattr__(cls, name, value):
            raise TypeError('cannot set %r attribute of immutable type %r'
                            % (name, cls.__name__))

    class Frozen(metaclass=Immutable):
        def m(self):
            return __class__.__name__

    class Sub(Frozen):
        def m(self):
            return super().m() + '/' + __class__.__name__

    def local_sub(v):
        class LocalSub(Frozen):
            def m(self):
                return v + ':' + super().m()
        return LocalSub().m()

    try:
        Sub.z = 1
        refused = 'stored'
    except TypeError as e:
        refused = str(e)
    out['an immutable metaclass can be subclassed'] = (
        Sub().m(), local_sub('v'), refused)

    def an_enum_in_a_function(v):
        class Color(enum.Enum):
            RED = 1

            def label(self):
                return '%s-%s' % (v, __class__.__name__)
        return Color.RED.label()

    out['a function-local enum reads its variable'] = an_enum_in_a_function('c')

    return out


EXPECTED = {
    'module-scope subclasses': ([], True, 'super'),
    'function-local subclasses': ([], (True, 'v1', 'w0+', 'w0+')),
    'a class in a method of a local class': ([], ('outer', 'Inner')),
    'a store after the class statement still reaches it': (['y'], 5),
    'an immutable metaclass can be subclassed': ('Frozen/Sub', 'v:Frozen', "cannot set 'z' attribute of immutable type 'Sub'"),
    'a function-local enum reads its variable': 'c-Color',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
