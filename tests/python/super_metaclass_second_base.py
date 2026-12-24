"""A class is an instance of its metaclass's second base, and super() in a
metaclass method reaches it.

With ``class Meta3(Meta1, Meta2)`` and ``class C(metaclass=Meta3)``:

* ``isinstance(C, Meta2)`` is True: a class is judged by its metaclass's MRO,
  and Meta2 is on Meta3's.  Grail asked only the metaclass's Smalltalk
  superclass chain, which a second base is never on.
* ``super()`` in a Meta1 method whose ``self`` is C walks ``type(C).__mro__``
  -- Meta3, Meta1, Meta2, type, object -- so the next class after Meta1 is
  Meta2.  CPython's super_check takes ``type(obj)`` for a class that is not a
  subclass of the method's class.  Grail walked C's own MRO, which has no
  Meta1, and fell back to Meta1's superclass chain, which goes straight to
  ``type``.  Cooperative metaclass ``__getattr__``, ``__init__``, ``__call__``
  and plain methods all stopped at Meta1.

A class that IS a subclass of the method's class (a classmethod, ``__new__``)
keeps walking its own MRO, and a metaclass with one base is unchanged: both are
pinned below.

test_inspect's test_classify_VirtualAttribute_multi_classes is the source
(#3139).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


class Meta1(type):
    def __dir__(cls):
        return ['__class__', '__module__', '__name__', 'one']

    def __getattr__(cls, name):
        if name == 'one':
            return 1
        return super().__getattr__(name)

    def chain(cls):
        return ['Meta1'] + super().chain()


class Meta2(type):
    def __dir__(cls):
        return ['__class__', '__module__', '__name__', 'two']

    def __getattr__(cls, name):
        if name == 'two':
            return 2
        raise AttributeError(name)

    def chain(cls):
        return ['Meta2']


class Meta3(Meta1, Meta2):
    def __dir__(cls):
        return sorted(set(['__class__', '__module__', '__name__', 'three']
                          + Meta1.__dir__(cls) + Meta2.__dir__(cls)))

    def __getattr__(cls, name):
        if name == 'three':
            return 3
        return super().__getattr__(name)


class Class1(metaclass=Meta1):
    pass


class Class2(Class1, metaclass=Meta3):
    pass


# isinstance judges a class by its metaclass's MRO.
r['isinstance: the second base'] = isinstance(Class2, Meta2)
r['isinstance: the first base'] = isinstance(Class2, Meta1)
r['isinstance: in a tuple'] = isinstance(Class2, (int, Meta2))
r['isinstance: a class whose metaclass has one base'] = [
    isinstance(Class1, Meta1), isinstance(Class1, Meta2)]
r['issubclass: the metaclass'] = issubclass(type(Class2), Meta2)

# super() from a metaclass method continues along type(C).__mro__.
r['super: an explicit super(Meta1, C)'] = outcome(
    lambda: super(Meta1, Class2).__getattr__('two'))
r['super: a plain method chain'] = outcome(lambda: Class2.chain())
r['super: __getattr__ through three metaclasses'] = outcome(
    lambda: [Class2.one, Class2.two, Class2.three])
r['super: a missing name still raises'] = outcome(lambda: Class2.four)
r['super: the bound method is bound to the class'] = outcome(
    lambda: super(Meta1, Class2).chain.__self__ is Class2)

# inspect.classify_class_attrs finds each metaclass's virtual attribute.
cca = inspect.classify_class_attrs(Class2)
r['classify_class_attrs: the virtual attributes'] = sorted(
    (a.name, a.kind, a.defining_class.__name__, a.object)
    for a in cca if a.name in ('one', 'two', 'three'))

# Cooperative __init__ and __call__ across two metaclass bases.
log = []


class InitA(type):
    def __init__(cls, name, bases, ns, **kw):
        log.append('InitA')
        super().__init__(name, bases, ns, **kw)


class InitB(type):
    def __init__(cls, name, bases, ns, **kw):
        log.append('InitB')
        super().__init__(name, bases, ns, **kw)


class InitAB(InitA, InitB):
    pass


class Built(metaclass=InitAB):
    pass


r['cooperative __init__'] = list(log)


class CallA(type):
    def __call__(cls, *args):
        return ('CallA',) + super().__call__(*args)


class CallB(type):
    def __call__(cls, *args):
        return ('CallB', super().__call__(*args).value)


class CallAB(CallA, CallB):
    pass


class Called(metaclass=CallAB):
    def __init__(self, value):
        self.value = value


r['cooperative __call__'] = outcome(lambda: Called(5))


# super() whose object IS a subclass of the method's class: its own MRO.
class Base:
    @classmethod
    def name(cls):
        return ['Base', cls.__name__]


class Mixin:
    @classmethod
    def name(cls):
        return ['Mixin'] + super().name()


class Derived(Mixin, Base):
    @classmethod
    def name(cls):
        return ['Derived'] + super().name()


r['classmethod: its own MRO'] = Derived.name()


class New:
    def __new__(cls, *args):
        self = super().__new__(cls)
        self.args = args
        return self


r['__new__: its own MRO'] = outcome(lambda: New(1, 2).args)


# A metaclass with ONE base: super() reaches type, as before.
class Single(type):
    def __new__(mcls, name, bases, ns):
        ns['made_by'] = 'Single'
        return super().__new__(mcls, name, bases, ns)

    def __call__(cls, *args):
        inst = super().__call__(*args)
        inst.called = True
        return inst


class Plain(metaclass=Single):
    pass


# A metaclass of its own for __setattr__: Grail runs a metaclass's __setattr__
# for the names its __new__ hands type.__new__, which CPython does not.
class Upper(type):
    def __setattr__(cls, name, value):
        super().__setattr__(name, value.upper() if isinstance(value, str) else value)


class Tagged(metaclass=Upper):
    pass


Tagged.tag = 'low'
r['single-base metaclass'] = [
    Plain.made_by, Plain().called, isinstance(Plain, Single), Tagged.tag]

EXPECTED = {
    '__new__: its own MRO': (1, 2),
    'classify_class_attrs: the virtual attributes': [('one', 'data', 'Meta1', 1), ('three', 'data', 'Meta3', 3), ('two', 'data', 'Meta2', 2)],
    'classmethod: its own MRO': ['Derived', 'Mixin', 'Base', 'Derived'],
    'cooperative __call__': ('CallA', 'CallB', 5),
    'cooperative __init__': ['InitA', 'InitB'],
    'isinstance: a class whose metaclass has one base': [True, False],
    'isinstance: in a tuple': True,
    'isinstance: the first base': True,
    'isinstance: the second base': True,
    'issubclass: the metaclass': True,
    'single-base metaclass': ['Single', True, True, 'LOW'],
    'super: __getattr__ through three metaclasses': [1, 2, 3],
    'super: a missing name still raises': 'AttributeError',
    'super: a plain method chain': ['Meta1', 'Meta2'],
    'super: an explicit super(Meta1, C)': 2,
    'super: the bound method is bound to the class': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
