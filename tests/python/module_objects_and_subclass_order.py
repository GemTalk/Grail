"""Fixture: module objects as test_descr's module group uses them, and the
order __subclasses__() answers.

Grail named ``ModuleType.__new__(ModuleType)`` after the class it was handed
(``<module <class 'module'>>``) and gave it a namespace, where CPython's
__new__ only allocates: no __name__, an empty __dict__, repr ``<module '?'>``.
A property a ModuleType subclass declares lost to the module's namespace --
``__dict__ = property(getdict)`` read the namespace, and a ``@property def``
read as a function.  ``dir(Ellipsis)`` listed a __bool__ that CPython's
ellipsis type does not have, and __subclasses__() answered by name rather than
in definition order.  These are test_descr's test_uninitialized_modules,
test_dir and test_module_subclasses, and test_module's test_uninitialized and
test_uninitialized_missing_getattr.

Every check here holds under CPython 3.14, which is what makes it evidence.
Nothing depends on the module's own name, so it reads the same run as
__main__ and imported.
"""

import types

ModuleType = types.ModuleType

r = {}


def outcome(call):
    try:
        result = call()
        return 'ok' if result is None else result
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


# --- an uninitialized module ------------------------------------------------

def _uninitialized():
    m = ModuleType.__new__(ModuleType)
    out = [str(m), repr(m)]
    out.append([hasattr(m, name) for name in ('__name__', '__file__', 'foo')])
    out.append([dict(m.__dict__), bool(m.__dict__)])
    out.append(dir(m))
    out.append(m.__doc__ == ModuleType.__doc__)
    out.append(outcome(lambda: m.not_here))
    m.foo = 1
    out.append(dict(m.__dict__))
    return out


r['uninitialized module'] = _uninitialized()


def _initialized_later():
    m = ModuleType.__new__(ModuleType)
    ModuleType.__init__(m, 'later')
    return [repr(m), m.__name__, sorted(m.__dict__)]


r['initialized after __new__'] = _initialized_later()

r['__new__ refusals'] = [
    outcome(lambda: ModuleType.__new__()),
    outcome(lambda: ModuleType.__new__(int)),
    outcome(lambda: ModuleType.__new__(5)),
]

r['__new__ ignores the name'] = [
    repr(ModuleType.__new__(ModuleType, 'a', 'b')),
    repr(ModuleType.__new__(ModuleType, name='x')),
]


class PlainSub(ModuleType):
    pass


class NewViaSuper(ModuleType):
    def __new__(cls, *args):
        return super().__new__(cls)


def _subclass_new():
    a = PlainSub.__new__(PlainSub)
    b = NewViaSuper.__new__(NewViaSuper)
    c = NewViaSuper('called')
    return [repr(a), type(a).__name__, hasattr(a, '__name__'),
            repr(b), type(b).__name__, hasattr(b, '__name__'),
            repr(c), c.__name__,
            ModuleType.__new__ is ModuleType.__new__,
            PlainSub.__new__ is ModuleType.__new__]


r['subclass __new__'] = _subclass_new()


# --- properties a ModuleType subclass declares ------------------------------

class NotADict(ModuleType):
    def getdict(self):
        return "Not a dict!"
    __dict__ = property(getdict)


def _dict_property():
    m = NotADict('m2')
    m.b = 2
    m.a = 1
    return [m.__dict__, outcome(lambda: dir(m))]


r['__dict__ property'] = _dict_property()


class WithProps(ModuleType):
    @property
    def deco(self):
        return 'deco value'

    @property
    def __name__(self):
        return 'property name'

    assigned = property(lambda self: 'assigned value')


class InheritsProps(WithProps):
    pass


class WithSetter(ModuleType):
    def __init__(self, name):
        super().__init__(name)
        self._v = 0

    @property
    def v(self):
        return self._v

    @v.setter
    def v(self, x):
        self._v = x * 10


def _property_reads():
    m = WithProps('w')
    return [m.deco, m.__name__, m.assigned, repr(m), InheritsProps('i').deco]


r['property reads'] = _property_reads()


def _store(name):
    m = WithProps('w')
    setattr(m, name, 1)
    return getattr(m, name)


def _delete(name):
    m = WithProps('w')
    delattr(m, name)


def _setter():
    m = WithSetter('s')
    m.v = 3
    return [m.v, m._v]


r['property stores and deletes'] = [
    outcome(lambda: _store('deco')),
    outcome(lambda: _store('assigned')),
    outcome(lambda: _delete('deco')),
    outcome(lambda: _delete('assigned')),
    _setter(),
]


# --- dir() and the module subclass hooks test_descr uses --------------------

class HasMethods(ModuleType):
    def helper(self):
        return 1


def _dirs():
    m = HasMethods('h')
    m.b = 2
    return [dir(ModuleType('plain')), dir(m)]


r['dir of modules'] = _dirs()


def _hooks():
    log = []

    class Logged(ModuleType):
        def __init__(self, name):
            ModuleType.__init__(self, name)

        def __getattribute__(self, name):
            log.append(('getattr', name))
            return ModuleType.__getattribute__(self, name)

        def __setattr__(self, name, value):
            log.append(('setattr', name, value))
            ModuleType.__setattr__(self, name, value)

        def __delattr__(self, name):
            log.append(('delattr', name))
            ModuleType.__delattr__(self, name)

    a = Logged('a')
    a.foo = 12
    x = a.foo
    del a.foo
    return [log, x]


r['attribute hooks'] = _hooks()


def _layout_conflict():
    class Module(ModuleType, str):
        pass


r['ModuleType and str'] = outcome(_layout_conflict)


# --- dir(Ellipsis), and __subclasses__() order ------------------------------

r['dir(Ellipsis)'] = [dir(object()) == dir(Ellipsis),
                      '__bool__' in type(Ellipsis).__dict__,
                      bool(Ellipsis)]


def _subclass_order():
    class Base:
        pass
    names = ['zeta', 'Alpha', 'mid', 'Beta', 'omega', 'a1', 'Zulu', 'kappa']
    made = [type(n, (Base,), {}) for n in names]

    class later(Base):
        pass

    class Early(Base):
        pass
    return [[c.__name__ for c in Base.__subclasses__()],
            Base.__subclasses__() == made + [later, Early]]


r['__subclasses__ order'] = _subclass_order()


EXPECTED = {'uninitialized module': ["<module '?'>",
                          "<module '?'>",
                          [False, False, False],
                          [{}, False],
                          [],
                          True,
                          "AttributeError: module has no attribute 'not_here'",
                          {'foo': 1}],
 'initialized after __new__': ["<module 'later'>",
                               'later',
                               ['__doc__',
                                '__loader__',
                                '__name__',
                                '__package__',
                                '__spec__']],
 '__new__ refusals': ['TypeError: module.__new__(): not enough arguments',
                      'TypeError: module.__new__(int): int is not a subtype '
                      'of module',
                      'TypeError: module.__new__(X): X is not a type object '
                      '(int)'],
 '__new__ ignores the name': ["<module '?'>", "<module '?'>"],
 'subclass __new__': ["<module '?'>",
                      'PlainSub',
                      False,
                      "<module '?'>",
                      'NewViaSuper',
                      False,
                      "<module 'called'>",
                      'called',
                      True,
                      True],
 '__dict__ property': ['Not a dict!',
                       'TypeError: <module>.__dict__ is not a dictionary'],
 'property reads': ['deco value',
                    'property name',
                    'assigned value',
                    "<module 'property name'>",
                    'deco value'],
 'property stores and deletes': ["AttributeError: property 'deco' of "
                                 "'WithProps' object has no setter",
                                 "AttributeError: property 'assigned' of "
                                 "'WithProps' object has no setter",
                                 "AttributeError: property 'deco' of "
                                 "'WithProps' object has no deleter",
                                 "AttributeError: property 'assigned' of "
                                 "'WithProps' object has no deleter",
                                 [30, 30]],
 'dir of modules': [['__doc__',
                     '__loader__',
                     '__name__',
                     '__package__',
                     '__spec__'],
                    ['__doc__',
                     '__loader__',
                     '__name__',
                     '__package__',
                     '__spec__',
                     'b']],
 'attribute hooks': [[('setattr', 'foo', 12),
                      ('getattr', 'foo'),
                      ('delattr', 'foo')],
                     12],
 'ModuleType and str': 'TypeError: multiple bases have instance lay-out '
                       'conflict',
 'dir(Ellipsis)': [True, False, True],
 '__subclasses__ order': [['zeta',
                           'Alpha',
                           'mid',
                           'Beta',
                           'omega',
                           'a1',
                           'Zulu',
                           'kappa',
                           'later',
                           'Early'],
                          True]}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-52s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
