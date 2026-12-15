"""Fixture: a method that contains a ``class`` statement runs on any receiver.

A Python function takes whatever first argument it is given.  Grail compiles
the class statement in a def to a helper method of the def's own class, and the
method used to SEND that helper to its receiver.  When the receiver was not an
instance of that class -- ``setattr(C, 'm', A.m)``, ``A.m(other)``, a class
built from A's namespace by ``type()`` or ``dataclass(slots=True)`` -- the send
found nothing and ended in a Smalltalk MessageNotUnderstood that no ``except``
could catch.  The method now runs the helper itself, whatever its receiver is.

The helper's name is the class statement's source offset and the class's name,
so two modules can share one.  ``same_offset_*`` gives a method a receiver whose
own class has a helper of the same name: the method has to build ITS class, not
the receiver's.

``ClassStatementAnyReceiverTestCase`` runs these checks on both codegen arms;
run as a script, this file checks them against CPython.
"""

import dataclasses
import importlib
import os
import shutil
import sys
import tempfile
import traceback
import types


class A:
    def none(self):
        class Local:
            def who(s):
                return 'local'
        return Local().who()

    def one(self, a):
        class Local:
            x = a
        return Local.x

    def two(self, a, b):
        class Local:
            x = (a, b)
        return Local.x

    def four(self, a, b, c, d):
        class Local:
            x = (a, b, c, d)
        return Local.x

    def five(self, a, b, c, d, e):
        class Local:
            x = (a, b, c, d, e)
        return Local.x

    def packed(self, *a, **k):
        class Local:
            x = (a, sorted(k.items()))
        return Local.x

    def in_a_def(self):
        def inner():
            class Local:
                x = 'inner'
            return Local.x
        return inner()

    def generator(self):
        class Local:
            x = 'yielded'
        yield Local.x

    def nested(self):
        class Outer:
            class Inner:
                x = 'inner'

            def f(s):
                class Deep:
                    x = 'deep'
                return Deep.x
        return Outer.Inner.x, Outer().f()

    def captures(self, seq):
        total = 0

        class Local:
            nonlocal total
            total = len(seq)
            items = [s for s in seq]

            def meth(s):
                return type(self).__name__, seq
        return total, Local.items, Local().meth()

    def decorated(self):
        def mark(c):
            c.extra = 5
            return c

        @mark
        class Local(dict, metaclass=type):
            pass
        return Local.extra, Local.__qualname__, Local.__mro__[1].__name__

    def in_finally(self):
        out = []
        for i in range(3):
            try:
                if i == 1:
                    continue
                if i == 2:
                    break
            finally:
                class Local:
                    n = i
                out.append(Local.n)
        return out

    def raises(self):
        class Local:
            z = 1 / 0

    def __len__(self):
        class Local:
            n = 7
        return Local.n

    def __call__(self, *a):
        class Local:
            args = a
        return Local.args

    def __getitem__(self, i):
        class Local:
            x = i * 2
        return Local.x

    def __enter__(self):
        class Local:
            x = 'entered'
        return Local.x

    def __exit__(self, *exc):
        class Local:
            swallow = True
        return Local.swallow

    def __iter__(self):
        class Local:
            x = (1, 2)
        return iter(Local.x)

    @property
    def prop(self):
        class Local:
            x = 'got'
        return Local.x

    @prop.setter
    def prop(self, value):
        class Local:
            x = value
        LOG.append(('set', Local.x))

    @prop.deleter
    def prop(self):
        class Local:
            x = 'deleted'
        LOG.append(Local.x)


LOG = []
METHODS = ('none', 'one', 'two', 'four', 'five', 'packed', 'in_a_def',
           'generator', 'nested', 'captures', 'decorated', 'in_finally')
DUNDERS = ('__len__', '__call__', '__getitem__', '__enter__', '__exit__',
           '__iter__')
ARGS = {'one': (1,), 'two': (1, 2), 'four': (1, 2, 3, 4),
        'five': (1, 2, 3, 4, 5), 'packed': (1, 2), 'captures': ([1, 2],)}


class Moved:
    """A's methods, assigned one at a time."""


for _name in METHODS + DUNDERS + ('prop', 'raises'):
    setattr(Moved, _name, A.__dict__[_name])

# A's methods in a class built from its namespace, two ways.
Built = type('Built', (), {k: v for k, v in A.__dict__.items()
                           if k not in ('__dict__', '__weakref__')})
Slotted = dataclasses.dataclass(slots=True, eq=False)(A)


def _call(fn, *args, **kw):
    """fn's answer, a generator's as a list, an exception's as its text."""
    try:
        v = fn(*args, **kw)
        return list(v) if isinstance(v, types.GeneratorType) else v
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def _methods_of(cls):
    return lambda: [_call(getattr(cls(), n), *ARGS.get(n, ())) for n in METHODS]


def _methods_on(make):
    return lambda: [_call(A.__dict__[n], make(), *ARGS.get(n, ()))
                    for n in METHODS]


def _protocols_of(cls):
    def run():
        o = cls()
        with o as entered:
            raise ValueError('swallowed')
        del LOG[:]
        got = o.prop
        o.prop = 3
        del o.prop
        return len(o), o(1, 2), o[4], entered, list(o), got, list(LOG)
    return run


def _traceback_of(cls):
    def run():
        try:
            cls().raises()
        except ZeroDivisionError as e:
            return [(f.name, f.line)
                    for f in traceback.extract_tb(e.__traceback__)][1:]
    return run


class Mixin:
    def who(self):
        class Local:
            x = 'mixin'
        return Local.x

    def five(self, a, b, c, d, e):
        class Local:
            x = (a, b, c, d, e)
        return Local.x


class Plain:
    pass


class Both(Plain, Mixin):
    def who(self):
        return super().who() + '!'

    def five(self, *a):
        return super().five(*a)


class Made:
    def __new__(cls, *a):
        name = cls.__name__

        class Tag:
            n = name
        o = object.__new__(cls)
        o.tag = Tag.n
        return o


class MadeSub(Made):
    pass


class MadeMoved:
    pass


MadeMoved.__new__ = Made.__dict__['__new__']


class Meta(type):
    def meth(cls):
        name = cls.__name__

        class Local:
            x = 'meta ' + name
        return Local.x


class OfMeta(metaclass=Meta):
    pass


class Registering:
    def __init_subclass__(cls, **kw):
        name = cls.__name__

        class Local:
            x = name
        cls.made = Local.x


class RegisteringSub(Registering):
    pass


class RegisteringMoved:
    pass


RegisteringMoved.__init_subclass__ = Registering.__dict__['__init_subclass__']


class RegisteringMovedSub(RegisteringMoved):
    pass


# Two module files with the same text but for one letter: two classes A whose m
# has a class statement at one offset, under one name.  Files, because source
# given to exec() is not built the same way.
_TWIN = ('class A:\n'
         '    def m(self):\n'
         '        class Local:\n'
         '            v = %r\n'
         '        return Local.v\n')


def _import_twins():
    root = tempfile.mkdtemp()
    for letter in 'xy':
        with open(os.path.join(root, 'csar_twin_%s.py' % letter), 'w') as f:
            f.write(_TWIN % letter)
    sys.path.insert(0, root)
    try:
        return (importlib.import_module('csar_twin_x').A,
                importlib.import_module('csar_twin_y').A)
    finally:
        sys.path.remove(root)
        shutil.rmtree(root)


TwinX, TwinY = _import_twins()


class TwinSub(TwinX):
    pass


CHECKS = [
    ('own_class', _methods_of(A)),
    ('assigned', _methods_of(Moved)),
    ('built_by_type', _methods_of(Built)),
    ('built_by_dataclass_slots', _methods_of(Slotted)),
    ('unbound_on_an_instance', _methods_on(Moved)),
    ('unbound_on_a_plain_instance', _methods_on(Plain)),
    ('unbound_on_a_str', _methods_on(lambda: 'text')),
    ('unbound_on_a_list', _methods_on(lambda: [1])),
    ('unbound_on_an_int', _methods_on(lambda: 3)),
    ('unbound_on_a_float', _methods_on(lambda: 2.5)),
    ('unbound_on_none', _methods_on(lambda: None)),
    ('unbound_on_a_class', _methods_on(lambda: Plain)),
    ('protocols_assigned', _protocols_of(Moved)),
    ('protocols_built_by_type', _protocols_of(Built)),
    ('protocols_built_by_dataclass_slots', _protocols_of(Slotted)),
    ('traceback_own_class', _traceback_of(A)),
    ('traceback_assigned', _traceback_of(Moved)),
    ('traceback_built_by_dataclass_slots', _traceback_of(Slotted)),
    ('method_type', lambda: types.MethodType(A.__dict__['one'], Plain())(9)),
    ('mapped', lambda: list(map(A.none, [Plain(), 's', 3, None, 2.5, True]))),
    ('super_through_a_second_base',
     lambda: (Both().who(), Both().five(1, 2, 3, 4, 5))),
    ('new', lambda: (Made().tag, MadeSub().tag, Made.__new__(MadeSub).tag,
                     MadeMoved().tag)),
    ('metaclass_method', lambda: (OfMeta.meth(), Meta.meth(Plain))),
    ('init_subclass', lambda: (RegisteringSub.made, RegisteringMovedSub.made)),
    ('same_offset_own', lambda: (TwinX().m(), TwinY().m())),
    ('same_offset_other',
     lambda: (TwinX.m(TwinY()), TwinY.m(TwinX()), TwinY.m(TwinSub()))),
]


def _methods(type_name):
    """What METHODS answer, called on an instance of the class named."""
    return ['local', 1, (1, 2), (1, 2, 3, 4), (1, 2, 3, 4, 5), ((1, 2), []),
            'inner', ['yielded'], ('inner', 'deep'),
            (2, [1, 2], (type_name, [1, 2])),
            (5, 'A.decorated.<locals>.Local', 'dict'), [0, 1, 2]]


_PROTOCOLS = (7, (1, 2), 8, 'entered', [1, 2], 'got', [('set', 3), 'deleted'])
_TRACEBACK = [('raises', 'class Local:'), ('Local', 'z = 1 / 0')]

# CPython 3.14's answers (the gate runs this file under it).
EXPECTED = {
    'own_class': _methods('A'),
    'assigned': _methods('Moved'),
    'built_by_type': _methods('Built'),
    'built_by_dataclass_slots': _methods('A'),
    'unbound_on_an_instance': _methods('Moved'),
    'unbound_on_a_plain_instance': _methods('Plain'),
    'unbound_on_a_str': _methods('str'),
    'unbound_on_a_list': _methods('list'),
    'unbound_on_an_int': _methods('int'),
    'unbound_on_a_float': _methods('float'),
    'unbound_on_none': _methods('NoneType'),
    'unbound_on_a_class': _methods('type'),
    'protocols_assigned': _PROTOCOLS,
    'protocols_built_by_type': _PROTOCOLS,
    'protocols_built_by_dataclass_slots': _PROTOCOLS,
    'traceback_own_class': _TRACEBACK,
    'traceback_assigned': _TRACEBACK,
    'traceback_built_by_dataclass_slots': _TRACEBACK,
    'method_type': 9,
    'mapped': ['local', 'local', 'local', 'local', 'local', 'local'],
    'super_through_a_second_base': ('mixin!', (1, 2, 3, 4, 5)),
    'new': ('Made', 'MadeSub', 'MadeSub', 'MadeMoved'),
    'metaclass_method': ('meta OfMeta', 'meta Plain'),
    'init_subclass': ('RegisteringSub', 'RegisteringMovedSub'),
    'same_offset_own': ('x', 'y'),
    'same_offset_other': ('x', 'y', 'y'),
}


r = {}
for _name, _fn in CHECKS:
    r[_name] = _call(_fn)


def mismatches():
    """Every check that disagrees with CPython, as ``name: got vs wanted``."""
    return ['%s: %r vs %r' % (k, r[k], EXPECTED[k]) for k, _ in CHECKS
            if r[k] != EXPECTED[k]]


if __name__ == '__main__':
    for _k, _ in CHECKS:
        print('%-4s %s' % ('OK' if r[_k] == EXPECTED[_k] else 'FAIL', _k))
