"""Fixture: each property accessor reports its OWN class cell (#2445).

A def that uses ``__class__`` or zero-argument ``super()`` closes over the
class cell: its ``__closure__`` is a one-tuple and its ``co_freevars`` is
``('__class__',)``.  Grail records the defs that do by name, at compile time,
and a property's getter, setter and deleter are three defs with ONE name.  The
record held the def's name as well as its own selector, so whichever accessor
used the cell, the getter reported it too -- and in the issue's shape, where
only the setter uses ``super()``, the getter claimed the cell its setter had.

Every expectation is CPython 3.14's, verified by running this file directly.

KNOWN holds CPython's answer where Grail does not give it yet, kept out of
DISAGREEMENTS: a property with a private name (``def __p`` under
``@property``) reads from its class as its getter FUNCTION, not as a
property, so its accessors cannot be reached through ``fget``/``fset``.
The class records its property names as written (``__p``) while the
attribute is looked up by the mangled name (``_Prop__p``), the same mismatch
as #2406 in a different table.

* ``setter_only``: the issue's repro -- only the setter uses super().
* ``getter_only``: only the getter uses ``__class__``.
* ``deleter_only``: only the deleter uses super().
* ``all_three`` / ``none``: every accessor, and none.
* ``nested``: a function nested in the setter uses ``__class__``; the
  setter closes over the cell for it.
* ``private``: a private-named property whose setter uses super().
* ``cell_is_the_class``: the cell holds the class it was defined in.
* ``plain_method_beside``: a plain method of the same name in another class
  is unaffected.
"""

r = {}


def rec(k, fn):
    try:
        r[k] = fn()
    except BaseException as e:
        r[k] = '%s: %s' % (type(e).__name__, e)


def shape(f):
    return (f.__closure__ is not None, f.__code__.co_freevars)


def shapes(p):
    return tuple(shape(f) for f in (p.fget, p.fset, p.fdel))


class Base:
    @property
    def q(self):
        return 'Base.q'

    @q.setter
    def q(self, v):
        self.seen = v

    @q.deleter
    def q(self):
        self.seen = 'deleted'


class SetterOnly(Base):
    @property
    def q(self):
        return 'q'

    @q.setter
    def q(self, v):
        Base.q.fset(self, v)
        return super().q

    @q.deleter
    def q(self):
        pass


class GetterOnly(Base):
    @property
    def q(self):
        return __class__

    @q.setter
    def q(self, v):
        pass

    @q.deleter
    def q(self):
        pass


class DeleterOnly(Base):
    @property
    def q(self):
        return 'q'

    @q.setter
    def q(self, v):
        pass

    @q.deleter
    def q(self):
        return super().q


class AllThree(Base):
    @property
    def q(self):
        return super().q

    @q.setter
    def q(self, v):
        return __class__

    @q.deleter
    def q(self):
        return super().q


class NoneUse(Base):
    @property
    def q(self):
        return 'q'

    @q.setter
    def q(self, v):
        pass

    @q.deleter
    def q(self):
        pass


class Nested(Base):
    @property
    def q(self):
        return 'q'

    @q.setter
    def q(self, v):
        def inner():
            return __class__
        return inner()


class Private(Base):
    @property
    def __p(self):
        return 'p'

    @__p.setter
    def __p(self, v):
        return super().q


class Plain(Base):
    def q(self):
        return 'plain'


def _cell_is_the_class():
    return (SetterOnly.q.fset.__closure__[0].cell_contents is SetterOnly,
            DeleterOnly.q.fdel.__closure__[0].cell_contents is DeleterOnly,
            GetterOnly().q is GetterOnly)


def _behaviour():
    s = SetterOnly()
    s.q = 5
    return (s.q, s.seen)


rec('setter_only', lambda: shapes(SetterOnly.q))
rec('getter_only', lambda: shapes(GetterOnly.q))
rec('deleter_only', lambda: shapes(DeleterOnly.q))
rec('all_three', lambda: shapes(AllThree.q))
rec('none', lambda: shapes(NoneUse.q))
rec('nested', lambda: (shape(Nested.q.fget), shape(Nested.q.fset)))
rec('private', lambda: (shape(Private._Private__p.fget),
                        shape(Private._Private__p.fset)))
rec('cell_is_the_class', _cell_is_the_class)
rec('plain_method_beside', lambda: shape(Plain.q))
rec('behaviour', _behaviour)


NO = (False, ())
YES = (True, ('__class__',))

EXPECTED = {
    'setter_only': (NO, YES, NO),
    'getter_only': (YES, NO, NO),
    'deleter_only': (NO, NO, YES),
    'all_three': (YES, YES, YES),
    'none': (NO, NO, NO),
    'nested': (NO, YES),
    'cell_is_the_class': (True, True, True),
    'plain_method_beside': NO,
    'behaviour': ('q', 5),
}

KNOWN = {'private': (NO, YES)}
KNOWN_DISAGREEING = sorted(k for k in KNOWN if r.get(k, '<missing>') != KNOWN[k])

KEYS = sorted(EXPECTED)
DISAGREEMENTS = sorted(k for k in KEYS if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(r) == sorted(list(EXPECTED) + list(KNOWN)))


if __name__ == '__main__':
    for key in KEYS:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    for key in KNOWN:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == KNOWN[key] else 'KNOWN', key, actual))
    print(SUMMARY)
