"""Fixture: an instance attribute stored over a method is what self.m() runs,
by whichever route it was stored.

``obj.m(...)'' reads m off the instance first, and so does ``self.m(...)''
inside a method.  In Grail a self-send reaches the method directly, so the STORE
has to arrange for the override to be found.  Only ``obj.m = f'' from outside
did.  ``obj.__dict__['m'] = f'' did not, nor any other store through the
__dict__, nor -- the everyday spelling -- ``self.m = f'' in a method of the
class: ``obj.m()'' ran f while ``self.m()'' went on running the method.

The other half is what must NOT change: a special method is looked up on the
type, and a property comes before a value the __dict__ holds under its name.
Every check here holds under CPython 3.14, which is what makes it evidence.
"""
import configparser
import copy
import dataclasses
import functools
import pickle
import sys
import types
from unittest import mock

r = {}


def f(*args, **kwargs):
    return ('inst', args, kwargs)


def record(check):
    try:
        r[check.__name__] = check()
    except Exception as e:
        r[check.__name__] = '%s: %s' % (type(e).__name__, e)


INST = ('inst', (), {})


class Plain:
    def m(self):
        return 'class'

    def go(self):
        return self.m()


def fresh(*bases):
    """A new class each time: the first store over a name is the one that counts."""
    class C(*bases):
        def m(self):
            return 'class'

        def go(self):
            return self.m()
    return C


def both(obj):
    return obj.m(), obj.go()


# ---- the routes into an instance's __dict__

def by_item(obj):
    obj.__dict__['m'] = f


def by_vars(obj):
    vars(obj)['m'] = f


def by_update(obj):
    obj.__dict__.update({'m': f})


def by_update_keyword(obj):
    obj.__dict__.update(m=f)


def by_setdefault(obj):
    obj.__dict__.setdefault('m', f)


def by_assigning_the_dict(obj):
    obj.__dict__ = {'m': f}


def by_a_held_view(obj):
    view = obj.__dict__
    obj.x = 1
    view['m'] = f


def by_attribute(obj):
    obj.m = f


def by_setattr(obj):
    setattr(obj, 'm', f)


def by_object_setattr(obj):
    object.__setattr__(obj, 'm', f)


for store in (by_item, by_vars, by_update, by_update_keyword, by_setdefault,
              by_assigning_the_dict, by_a_held_view, by_attribute, by_setattr,
              by_object_setattr):
    cls = fresh()
    obj = cls()
    store(obj)
    # The second object is the control: an instance attribute is that
    # instance's alone.
    r[store.__name__] = (both(obj), both(cls()))


# ---- ``self.m = f'' inside the class

def stored_in_init():
    class C:
        def __init__(self, override=None):
            if override is not None:
                self.m = override

        def m(self):
            return 'class'

        def go(self):
            return self.m()
    return both(C(f)), both(C())


def stored_in_another_method():
    class C:
        def m(self):
            return 'class'

        def patch(self):
            self.m = f

        def go(self):
            return self.m()
    one, two = C(), C()
    before = both(one)
    one.patch()
    return before, both(one), both(two)


def stored_from_outside_a_class_that_stores_it_too():
    class C:
        def __init__(self):
            self.m = self.m

        def m(self):
            return 'class'

        def go(self):
            return self.m()
    obj = C()
    before = both(obj)
    obj.m = f
    return before, both(obj), both(C())


def stored_by_a_base_over_a_subclass_def():
    class Base:
        def __init__(self):
            self.m = f

        def go(self):
            return self.m()

    class Sub(Base):
        def m(self):
            return 'class'
    return both(Sub()), both(Base())


def stored_by_a_subclass_over_a_base_def():
    class Sub(Plain):
        def __init__(self):
            self.m = f
    return both(Sub()), both(Plain())


def stored_over_a_second_base_def():
    class First:
        def __init__(self):
            self.m = f

    class Both(First, Plain):
        pass
    return both(Both())


def stored_with_arguments():
    class C:
        def __init__(self, override=None):
            if override is not None:
                self.one = self.default = self.many = override

        def one(self, x):
            return 'class'

        def default(self, x, y=2):
            return 'class'

        def many(self, *args, **kwargs):
            return 'class'

        def go(self):
            return (self.one(1), self.default(1), self.default(1, y=3),
                    self.many(), self.many(1, k=2), self.many(*(1, 2), **{'k': 3}))
    return C(f).go(), C().go()


def super_still_starts_at_the_class():
    class Sub(Plain):
        def __init__(self):
            self.m = f

        def up(self):
            return super().m()
    return Sub().up(), Plain.m(Sub())


for check in (stored_in_init, stored_in_another_method,
              stored_from_outside_a_class_that_stores_it_too,
              stored_by_a_base_over_a_subclass_def,
              stored_by_a_subclass_over_a_base_def,
              stored_over_a_second_base_def, stored_with_arguments,
              super_still_starts_at_the_class):
    record(check)


# ---- kinds of class

def subclasses_of_builtins():
    answer = []
    for base in (list, dict, str, int, tuple, set, Exception, types.SimpleNamespace):
        obj = fresh(base)()
        obj.__dict__['m'] = f
        answer.append((base.__name__, both(obj)))
    return answer


def slots_over_a_base_def():
    """The slot hides the base's method even when the slot is empty."""
    class Slotted(Plain):
        __slots__ = ('m',)
    obj = Slotted()
    obj.m = f
    return both(obj)


def slots_of_an_exception_under_a_def():
    """The slot's setter is the storage here; it must not store through itself."""
    class Err(Exception):
        __slots__ = ('m',)

        def put(self, value):
            self.m = value

    class Sub(Err):
        def m(self):
            return 'class'

        def go(self):
            return self.m()
    obj = Sub()
    obj.put(f)
    other = Err()
    other.put(5)
    return both(obj), other.m


def a_dataclass_with_slots():
    @dataclasses.dataclass(slots=True)
    class Data:
        x: int = 1

        def m(self):
            return 'class'

        def go(self):
            return self.m()

    class Sub(Data):
        pass
    obj = Sub()
    obj.m = f
    return both(obj), both(Sub()), both(Data())


def a_class_built_by_type():
    """The function type() is given is an attribute of the class it builds."""
    class Goes:
        def go(self):
            return self.m()

    def built(self):
        return 'built'
    answer = []
    for base in (Goes, Plain):
        for method in (lambda self: 'built', built):
            for store in (by_attribute, by_item):
                cls = type('Made', (base,), {'m': method})
                obj = cls()
                store(obj)
                answer.append((both(obj), both(cls()), both(Plain())))
    return [a for a in answer
            if a != ((INST, INST), ('built', 'built'), ('class', 'class'))], len(answer)


def its_own_setattr():
    class C(Plain):
        def __setattr__(self, name, value):
            self.__dict__[name] = value
    obj = C()
    obj.m = f
    return both(obj), both(C())


for check in (subclasses_of_builtins, slots_over_a_base_def,
              slots_of_an_exception_under_a_def, a_dataclass_with_slots,
              a_class_built_by_type, its_own_setattr):
    record(check)


# ---- kinds of value

class Called:
    def __call__(self):
        return 'called'

    def bound(self):
        return 'bound'


class Made:
    pass


def kinds_of_callable():
    answer = []
    for value in (lambda: 'lambda', Called(), Called().bound,
                  mock.Mock(return_value='mock'), functools.lru_cache(lambda: 'lru'),
                  types.MethodType(lambda owner: owner, 'owner'), dict, str):
        obj = fresh()()
        obj.__dict__['m'] = value
        answer.append(both(obj))
    return answer


def a_class_is_callable_too():
    obj = fresh()()
    obj.m = Made
    return [type(x).__name__ for x in both(obj)]


def wrapping_its_own_method():
    cls = fresh()
    answer = []
    for tag in ('first', 'second'):
        obj = cls()
        original = obj.m
        obj.__dict__['m'] = lambda tag=tag, original=original: (tag, original())
        answer.append(both(obj))
    return answer, both(cls())


def the_documented_configparser_idiom():
    parser = configparser.ConfigParser()
    parser.optionxform = str
    parser.read_string('[section]\nMixedCase = 1\n')
    other = configparser.ConfigParser()
    other.read_string('[section]\nMixedCase = 1\n')
    return parser.options('section'), other.options('section')


for check in (kinds_of_callable, a_class_is_callable_too, wrapping_its_own_method,
              the_documented_configparser_idiom):
    record(check)


# ---- removal, copies and patches

def removed_again():
    answer = []
    for remove in (lambda o: o.__dict__.pop('m'), lambda o: o.__dict__.clear(),
                   lambda o: delattr(o, 'm'), lambda o: setattr(o, '__dict__', {})):
        obj = fresh()()
        obj.__dict__['m'] = f
        seen = [both(obj)]
        remove(obj)
        seen.append(both(obj))
        obj.__dict__['m'] = f
        seen.append(both(obj))
        answer.append(seen == [(INST, INST), ('class', 'class'), (INST, INST)])
    return answer


def a_slot_removed_again():
    class C(Plain):
        def patch(self):
            self.m = f

        def unpatch(self):
            del self.m
    obj = C()
    obj.patch()
    during = both(obj)
    obj.unpatch()
    return during, both(obj)


class Pickled(Plain):
    pass


def copied_and_pickled():
    obj = Pickled()
    obj.__dict__['m'] = f
    return [both(copy.copy(obj)), both(copy.deepcopy(obj)),
            both(pickle.loads(pickle.dumps(obj))), both(Pickled())]


def patched_for_a_while():
    obj = fresh()()
    with mock.patch.dict(obj.__dict__, {'m': f}):
        during = both(obj)
    return during, both(obj)


for check in (removed_again, a_slot_removed_again, copied_and_pickled,
              patched_for_a_while):
    record(check)


# ---- what the type answers for, whatever the instance holds

class Special:
    def __eq__(self, other):
        return 'class'

    def __hash__(self):
        return 11

    def __lt__(self, other):
        return 'class'

    def __add__(self, other):
        return 'class'

    def __radd__(self, other):
        return 'class'

    def __mul__(self, other):
        return 'class'

    def __len__(self):
        return 3

    def __getitem__(self, key):
        return 'class'

    def __iter__(self):
        return iter(['class'])

    def __getattr__(self, name):
        return 'class'

    def __dir__(self):
        return ['class']

    def __sizeof__(self):
        return 5

    def _repr(self):
        return 'class'


def special_methods():
    """Each store is made on an object of its own class."""
    uses = {
        '__eq__': lambda o: o == 1, '__hash__': lambda o: hash(o),
        '__lt__': lambda o: o < 1, '__add__': lambda o: o + 1,
        '__radd__': lambda o: 1 + o, '__mul__': lambda o: o * 2,
        '__len__': len, '__getitem__': lambda o: o[1], '__iter__': list,
        '__getattr__': lambda o: o.missing, '__dir__': dir,
        '__sizeof__': lambda o: sys.getsizeof(o) < 100,
    }
    answer = []
    for how in ('attribute', 'dict'):
        for name, use in uses.items():
            class Sub(Special):
                pass
            obj = Sub()
            if how == 'dict':
                obj.__dict__[name] = f
            else:
                setattr(obj, name, f)
            try:
                answer.append((how, name, use(obj)))
            except Exception as e:
                answer.append((how, name, str(e)))
    return [a for a in answer if a[2] not in ('class', 11, 3, ['class'], True)
            ], len(answer)


def a_custom_double_underscore_name_is_ordinary():
    class C:
        def __custom__(self):
            return 'class'

        def go(self):
            return self.__custom__()
    obj = C()
    obj.__dict__['__custom__'] = f
    return obj.go(), C().go()


def a_property_holding_its_value_in_the_dict():
    class C:
        @property
        def p(self):
            return ('getter', self.__dict__.get('p'))

        @p.setter
        def p(self, value):
            self.__dict__['p'] = value

        def go(self):
            return self.p
    obj = C()
    obj.p = f
    other = C()
    other.p = 7
    return obj.p == ('getter', f), obj.go() == ('getter', f), other.go(), C().go()


def a_cached_property_that_answers_a_function():
    class C:
        runs = 0

        @functools.cached_property
        def p(self):
            self.runs += 1
            return f

        def go(self):
            return self.p(1), self.p is f
    obj = C()
    return obj.go(), obj.go(), obj.runs


def data_stays_data():
    class C(Plain):
        def __init__(self, kind, hook):
            self.kind = kind
            self.hook = hook

        def go(self):
            return self.kind.__name__, self.hook(1), self.m()
    return C(Made, f).go()


for check in (special_methods, a_custom_double_underscore_name_is_ordinary,
              a_property_holding_its_value_in_the_dict,
              a_cached_property_that_answers_a_function, data_stays_data):
    record(check)


# ---- a module's __dict__ is an instance's __dict__ too

def a_module_function_replaced_through_vars():
    import textwrap
    original = textwrap.dedent
    vars(textwrap)['dedent'] = lambda text: 'replaced'
    try:
        during = textwrap.dedent('  a')
    finally:
        vars(textwrap)['dedent'] = original
    return during, textwrap.dedent('  a')


record(a_module_function_replaced_through_vars)


ROUTE = ((INST, INST), ('class', 'class'))
ONE = ('inst', (1,), {})

EXPECTED = {
    'by_item': ROUTE,
    'by_vars': ROUTE,
    'by_update': ROUTE,
    'by_update_keyword': ROUTE,
    'by_setdefault': ROUTE,
    'by_assigning_the_dict': ROUTE,
    'by_a_held_view': ROUTE,
    'by_attribute': ROUTE,
    'by_setattr': ROUTE,
    'by_object_setattr': ROUTE,
    'stored_in_init': ROUTE,
    'stored_in_another_method': (('class', 'class'), (INST, INST), ('class', 'class')),
    'stored_from_outside_a_class_that_stores_it_too': (
        ('class', 'class'), (INST, INST), ('class', 'class')),
    'stored_by_a_base_over_a_subclass_def': ((INST, INST), (INST, INST)),
    'stored_by_a_subclass_over_a_base_def': ROUTE,
    'stored_over_a_second_base_def': (INST, INST),
    'stored_with_arguments': (
        (ONE, ONE, ('inst', (1,), {'y': 3}), INST, ('inst', (1,), {'k': 2}),
         ('inst', (1, 2), {'k': 3})),
        ('class',) * 6),
    'super_still_starts_at_the_class': ('class', 'class'),
    'subclasses_of_builtins': [
        (name, (INST, INST)) for name in (
            'list', 'dict', 'str', 'int', 'tuple', 'set', 'Exception', 'SimpleNamespace')],
    'slots_over_a_base_def': (INST, INST),
    'slots_of_an_exception_under_a_def': ((INST, INST), 5),
    'a_dataclass_with_slots': ((INST, INST), ('class', 'class'), ('class', 'class')),
    'a_class_built_by_type': ([], 8),
    'its_own_setattr': ROUTE,
    'kinds_of_callable': [
        ('lambda', 'lambda'), ('called', 'called'), ('bound', 'bound'),
        ('mock', 'mock'), ('lru', 'lru'), ('owner', 'owner'), ({}, {}), ('', '')],
    'a_class_is_callable_too': ['Made', 'Made'],
    'wrapping_its_own_method': (
        [(('first', 'class'), ('first', 'class')),
         (('second', 'class'), ('second', 'class'))],
        ('class', 'class')),
    'the_documented_configparser_idiom': (['MixedCase'], ['mixedcase']),
    'removed_again': [True] * 4,
    'a_slot_removed_again': ((INST, INST), ('class', 'class')),
    'copied_and_pickled': [(INST, INST)] * 3 + [('class', 'class')],
    'patched_for_a_while': ((INST, INST), ('class', 'class')),
    'special_methods': ([], 24),
    'a_custom_double_underscore_name_is_ordinary': (INST, 'class'),
    'a_property_holding_its_value_in_the_dict': (
        True, True, ('getter', 7), ('getter', None)),
    'a_cached_property_that_answers_a_function': ((ONE, True), (ONE, True), 1),
    'data_stays_data': ('Made', ONE, 'class'),
    'a_module_function_replaced_through_vars': ('replaced', 'a'),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        ok = r[key] == EXPECTED[key]
        print('%-50s %s' % (key, 'OK' if ok else 'FAIL'))
        if not ok:
            print('    got  %r' % (r[key],))
            print('    want %r' % (EXPECTED[key],))
    print(SUMMARY)
