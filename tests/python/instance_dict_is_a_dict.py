"""Fixture: an instance's __dict__ has all of dict's methods.

``del obj.__dict__['a']'' raised TypeError ('dict' object doesn't support item
deletion), so a __delattr__ written as ``del self.__dict__[name]'' -- Flask's
``g'' -- and the documented way to reset a functools.cached_property failed.
popitem, fromkeys, ``|'' and ``|='' were missing as well, and calling one of
dict's methods through the type, ``dict.pop(obj.__dict__, 'a')'', ended the
session with an error that no ``except'' could catch.  Every check here holds
under CPython 3.14, which is what makes it evidence.
"""
import collections
import collections.abc
import functools
import operator
import types

r = {}


class Plain:
    pass


def fresh():
    obj = Plain()
    obj.a = 1
    obj.b = 2
    obj.c = 3
    return obj


def raised(call, *args):
    try:
        return ('answered', call(*args))
    except Exception as e:
        return (type(e).__name__, e.args[0] if e.args else None)


r['every_dict_method'] = [n for n in dir(dict) if not hasattr(fresh().__dict__, n)]
r['every_dict_method_globals'] = [n for n in dir(dict) if not hasattr(globals(), n)]


# --- deleting -------------------------------------------------------------

def deletes():
    obj = fresh()
    del obj.__dict__['a']
    out = [dict(obj.__dict__), hasattr(obj, 'a'), len(obj.__dict__)]
    del vars(obj)['b']
    operator.delitem(obj.__dict__, 'c')
    out += [dict(obj.__dict__), bool(obj.__dict__)]
    obj.a = 9
    return out + [dict(obj.__dict__), obj.a]


r['deletes'] = deletes()
r['answers_none'] = fresh().__dict__.__delitem__('a')
r['missing_key'] = [raised(operator.delitem, fresh().__dict__, k) for k in ('zz', 0, None)]


class Text(str):
    pass


class LikeText:
    """Equal to a string and hashed as one, but no string."""

    def __init__(self, text):
        self.text = text

    def __hash__(self):
        return hash(self.text)

    def __eq__(self, other):
        return self.text == other


def other_keys():
    obj = fresh()
    obj.__dict__[0] = 'zero'
    del obj.__dict__[0]
    del obj.__dict__[Text('a')]
    del obj.__dict__[LikeText('b')]
    return dict(obj.__dict__)


r['other_keys'] = other_keys()


def through_a_held_dict():
    obj = fresh()
    held = obj.__dict__
    del obj.a
    del held['b']
    return [held == {'c': 3}, hasattr(obj, 'b'), raised(operator.delitem, held, 'a')]


r['through_a_held_dict'] = through_a_held_dict()


def while_iterating():
    obj = fresh()
    for name in obj.__dict__:
        del obj.__dict__[name]


r['while_iterating'] = raised(while_iterating)


class Guarded:
    """Flask's _AppCtxGlobals is written this way."""

    def __setattr__(self, name, value):
        self.__dict__[name] = value

    def __delattr__(self, name):
        try:
            del self.__dict__[name]
        except KeyError:
            raise AttributeError(name) from None


def a_delattr():
    obj = Guarded()
    obj.user = 'ann'
    obj.n = 1
    del obj.user
    return [dict(obj.__dict__), raised(delattr, obj, 'user')]


r['a_delattr'] = a_delattr()


class Counted:
    runs = 0
    shadowed = 'class'

    def __init__(self):
        self.p = 'p'
        self.q = 'q'
        self.shadowed = 'instance'

    @functools.cached_property
    def value(self):
        Counted.runs += 1
        return Counted.runs

    def method(self):
        return 'class method'

    def calls_method(self):
        return self.method()

    def reads_p(self):
        return self.p


def a_cached_property():
    obj = Counted()
    before = [obj.value, obj.value]
    del obj.__dict__['value']
    return before + [obj.value]


r['a_cached_property'] = a_cached_property()


def what_the_attribute_reads():
    obj = Counted()
    del obj.__dict__['shadowed']
    del obj.__dict__['p']
    obj.method = lambda: 'instance'
    out = [obj.shadowed, raised(obj.reads_p), obj.method(), obj.calls_method()]
    del obj.__dict__['method']
    return out + [obj.method(), obj.calls_method(), dict(obj.__dict__)]


r['what_the_attribute_reads'] = what_the_attribute_reads()


class Slotted:
    __slots__ = ('a', '__dict__')


def a_slot_is_not_in_it():
    obj = Slotted()
    obj.a = 1
    obj.b = 2
    del obj.__dict__['b']
    return [raised(operator.delitem, obj.__dict__, 'a'), obj.a, hasattr(obj, 'b')]


r['a_slot_is_not_in_it'] = a_slot_is_not_in_it()


def other_owners():
    def function():
        pass

    @functools.lru_cache
    def cached():
        pass

    owners = [function, cached, ValueError(), types.ModuleType('m'), types.SimpleNamespace()]
    for base in (int, float, complex, str, bytes, bytearray, tuple, list, set, frozenset, dict):
        class Sub(base):
            pass

        owners.append(Sub())
    out = []
    for owner in owners:
        owner.x = 1
        owner.y = 2
        del owner.__dict__['x']
        out.append((hasattr(owner, 'x'), owner.y, 'x' in owner.__dict__))
    return set(out)


r['other_owners'] = other_owners()


# --- popitem and fromkeys -------------------------------------------------

def pops_items():
    obj = fresh()
    out = []
    while obj.__dict__:
        out.append(obj.__dict__.popitem())
    return [out, hasattr(obj, 'a'), raised(obj.__dict__.popitem)]


r['popitem'] = pops_items()
r['fromkeys'] = [fresh().__dict__.fromkeys('ab'), fresh().__dict__.fromkeys(['x'], 0),
                 globals().fromkeys('a', 1)]


# --- merging --------------------------------------------------------------

def merges():
    obj = fresh()
    left = obj.__dict__ | {'a': 9, 'z': 1}
    right = {'a': 9, 'z': 1} | obj.__dict__
    both = obj.__dict__ | obj.__dict__
    left['only_the_copy'] = True
    return [left, right, both, dict(obj.__dict__), type(left) is type(right) is dict,
            {'z': 1}.__or__(obj.__dict__), {'z': 1}.__ror__(obj.__dict__),
            obj.__dict__.__or__(3), obj.__dict__.__ror__(3)]


r['merges'] = merges()
r['merges_with_a_subclass'] = [
    fresh().__dict__ | collections.OrderedDict(z=1),
    collections.OrderedDict(z=1) | fresh().__dict__,
    fresh().__dict__ | types.MappingProxyType({'z': 1}),
    types.MappingProxyType({'z': 1}) | fresh().__dict__,
    type(globals() | collections.OrderedDict()).__name__,
    'fresh' in ({'z': 1} | globals())]
r['merge_refused'] = [raised(operator.or_, fresh().__dict__, [('z', 1)]),
                      raised(operator.or_, [('z', 1)], fresh().__dict__)]


def merges_in_place():
    obj = fresh()
    held = obj.__dict__
    held |= {'z': 1}
    held |= [('a', 5)]
    obj.__dict__ |= {'q': 7}
    return [held is not None and dict(held), obj.z, obj.a, obj.q, raised(operator.ior, held, 3)]


r['merges_in_place'] = merges_in_place()
r['compares_with_a_subclass'] = [
    fresh().__dict__ == collections.OrderedDict(c=3, b=2, a=1),
    collections.OrderedDict(a=1) == fresh().__dict__,
    fresh().__dict__ != collections.OrderedDict(a=1)]


class Mapped(collections.abc.Mapping):
    """A mapping that is not a dict, so its keys() is a KeysView."""

    def __init__(self, **items):
        self.items_ = items

    def __getitem__(self, key):
        return self.items_[key]

    def __iter__(self):
        return iter(self.items_)

    def __len__(self):
        return len(self.items_)


# The __dict__ took the Smalltalk size of what keys() answered, which for a
# KeysView is not its length, so it was unequal to every such mapping.
r['compares_with_a_mapping'] = [
    fresh().__dict__ == Mapped(a=1, b=2, c=3),
    fresh().__dict__ != Mapped(a=1),
    fresh().__dict__ == Mapped(a=1, b=2, c=4)]


# --- dict's methods, called through the type ------------------------------

def through_the_type():
    obj = fresh()
    view = obj.__dict__
    out = [dict.get(view, 'a'), dict.get(view, 'zz', 0), dict.__getitem__(view, 'b'),
           dict.__contains__(view, 'a'), dict.__len__(view), dict.__repr__(view),
           list(dict.__iter__(view)), list(dict.__reversed__(view)), list(dict.keys(view)),
           list(dict.values(view)), list(dict.items(view)), dict.copy(view),
           dict.__eq__(view, {'a': 1}), dict.__ne__(view, {'a': 1}), dict.__or__(view, {'z': 1})]
    dict.__setitem__(view, 'd', 4)
    dict.update(view, e=5)
    out += [dict.pop(view, 'a'), dict.pop(view, 'a', 'gone'), raised(dict.pop, view, 'a'),
            dict.__delitem__(view, 'b'), raised(dict.__delitem__, view, 'b'),
            dict.setdefault(view, 'f', 6), dict.popitem(view), dict(obj.__dict__)]
    return out + [dict.clear(view), dict(obj.__dict__), raised(dict.popitem, view)]


r['through_the_type'] = through_the_type()


def through_the_type_globals():
    globals()['made_here'] = 1
    out = [dict.pop(globals(), 'made_here'), 'made_here' in globals()]
    globals()['made_here'] = 2
    return out + [dict.__delitem__(globals(), 'made_here'), 'made_here' in globals(),
                  raised(dict.pop, globals(), 'made_here')]


r['through_the_type_globals'] = through_the_type_globals()


class Loud(dict):
    def pop(self, key):
        return ('loud', key, len(self))


r['a_subclass_def_still_runs'] = Loud.pop(fresh().__dict__, 'a')


# --- unhashable keys ------------------------------------------------------

def unhashable(make):
    calls = [lambda d: [] in d, lambda d: d[[]], lambda d: d.get([]), lambda d: d.pop([]),
             lambda d: d.pop([], 1), lambda d: d.setdefault([], 1),
             lambda d: d.__setitem__([], 1), lambda d: d.__delitem__([])]
    return {raised(call, make()) for call in calls}


r['unhashable'] = [unhashable(lambda: fresh().__dict__), unhashable(globals)]

ABC = {'a': 1, 'b': 2, 'c': 3}
UNHASHABLE = ('TypeError', "cannot use 'list' as a dict key (unhashable type: 'list')")
EXPECTED = {
    'every_dict_method': [],
    'every_dict_method_globals': [],
    'deletes': [{'b': 2, 'c': 3}, False, 2, {}, False, {'a': 9}, 9],
    'answers_none': None,
    'missing_key': [('KeyError', 'zz'), ('KeyError', 0), ('KeyError', None)],
    'other_keys': {'c': 3},
    'through_a_held_dict': [True, False, ('KeyError', 'a')],
    'while_iterating': ('RuntimeError', 'dictionary changed size during iteration'),
    'a_delattr': [{'n': 1}, ('AttributeError', 'user')],
    'a_cached_property': [1, 1, 2],
    'what_the_attribute_reads': [
        'class', ('AttributeError', "'Counted' object has no attribute 'p'"), 'instance',
        'instance', 'class method', 'class method', {'q': 'q'}],
    'a_slot_is_not_in_it': [('KeyError', 'a'), 1, False],
    'other_owners': {(False, 2, False)},
    'popitem': [[('c', 3), ('b', 2), ('a', 1)], False,
                ('KeyError', 'popitem(): dictionary is empty')],
    'fromkeys': [{'a': None, 'b': None}, {'x': 0}, {'a': 1}],
    'merges': [{'a': 9, 'b': 2, 'c': 3, 'z': 1, 'only_the_copy': True}, {**ABC, 'z': 1}, ABC,
               ABC, True, {**ABC, 'z': 1}, {**ABC, 'z': 1}, NotImplemented, NotImplemented],
    'merges_with_a_subclass': [
        collections.OrderedDict(a=1, b=2, c=3, z=1), collections.OrderedDict(z=1, a=1, b=2, c=3),
        {**ABC, 'z': 1}, {**ABC, 'z': 1}, 'OrderedDict', True],
    'merge_refused': [
        ('TypeError', "unsupported operand type(s) for |: 'dict' and 'list'"),
        ('TypeError', "unsupported operand type(s) for |: 'list' and 'dict'")],
    'merges_in_place': [{'a': 5, 'b': 2, 'c': 3, 'z': 1, 'q': 7}, 1, 5, 7,
                        ('TypeError', "'int' object is not iterable")],
    'compares_with_a_subclass': [True, False, True],
    'compares_with_a_mapping': [True, True, False],
    'through_the_type': [
        1, 0, 2, True, 3, "{'a': 1, 'b': 2, 'c': 3}", ['a', 'b', 'c'], ['c', 'b', 'a'],
        ['a', 'b', 'c'], [1, 2, 3], [('a', 1), ('b', 2), ('c', 3)], ABC, False, True,
        {**ABC, 'z': 1}, 1, 'gone', ('KeyError', 'a'), None, ('KeyError', 'b'), 6, ('f', 6),
        {'c': 3, 'd': 4, 'e': 5}, None, {}, ('KeyError', 'popitem(): dictionary is empty')],
    'through_the_type_globals': [1, False, None, False, ('KeyError', 'made_here')],
    'a_subclass_def_still_runs': ('loud', 'a', 3),
    'unhashable': [{UNHASHABLE}, {UNHASHABLE}],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        ok = r[key] == EXPECTED[key]
        print('%-30s %s' % (key, 'OK' if ok else 'FAIL'))
        if not ok:
            print('    got  %r' % (r[key],))
            print('    want %r' % (EXPECTED[key],))
    print(SUMMARY)
