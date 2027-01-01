"""A slot and a __dict__ entry of the same name are two values (#3716).

The object below has a slot ``a'' and a __dict__.  Its slot is a descriptor of
the class, so ``e.a'' is the slot, and ``e.__dict__['a']'' is an entry that
``e.a'' never reads.  Also here: ``obj.__dict__ = d'' on an instance of a class
over each built-in.

Each line of EXPECTED is CPython's answer.
"""
import collections
import copy
import enum
import pickle

r = {}


def t(f):
    try:
        return f()
    except BaseException as e:
        return type(e).__name__ + ': ' + str(e)[:90]


def check(name, f):
    r[name] = repr(t(f))


def items(d):
    return sorted(d.items(), key=lambda p: str(p[0]))


NAMES = ('a', 'b')
WITH_DICT = ('a', 'b', '__dict__')


class Plain:
    pass


def statement(base, slots):
    class K(base):
        __slots__ = slots
    return K


def literal(base):
    class K(base):
        __slots__ = ('a', 'b')
    return K


def literal_dict(base):
    class K(base):
        __slots__ = ('a', 'b', '__dict__')
    return K


def subclass(k):
    class Sub(k):
        pass
    return Sub


def type_made(base, slots):
    return type('K', (base,), {'__slots__': slots})


KINDS = {
    'type': lambda b: type_made(b, NAMES),
    'type, __dict__': lambda b: type_made(b, WITH_DICT),
    'computed': lambda b: statement(b, NAMES),
    'computed, __dict__': lambda b: statement(b, WITH_DICT),
    'literal': literal,
    'literal, __dict__': literal_dict,
    'a subclass': lambda b: subclass(type_made(b, NAMES)),
}


def both(k):
    e = k()
    e.a = 1
    if not hasattr(e, '__dict__'):
        return 'no dict', t(lambda: setattr(e, 'zz', 1)), t(lambda: vars(e)), e.a
    e.zz = 2
    out = [items(e.__dict__), 'a' in e.__dict__]
    d = e.__dict__
    d['a'] = 9
    out += [e.a, d['a'], items(d), len(d)]
    d['b'] = 5
    out.append(t(lambda: e.b))
    e.b = 6
    out += [e.b, d['b']]
    del e.a
    out += [t(lambda: e.a), t(lambda: delattr(e, 'a')), d['a'], d.pop('b'), e.b, sorted(d)]
    e.a = 3
    d.clear()
    out += [e.a, e.b, dict(d)]
    e.__dict__ = {'a': 7, 'q': 8}
    out += [e.a, e.q, items(e.__dict__), [x for x in dir(e) if len(x) < 3]]
    del d
    return out


for base in (object, Plain, Exception, list, dict, set, str, float):
    for how, make in KINDS.items():
        check('%s: %s' % (base.__name__, how), lambda: both(make(base)))


def computed_over_exception():
    e = statement(Exception, NAMES)()
    e.a = 1
    return e


def whole_dict():
    "dict's methods, over an entry of a slot's name."
    e = computed_over_exception()
    d = e.__dict__
    out = [d.setdefault('a', 2), d.setdefault('a', 3), d.get('a'), d.get('b', 'no')]
    d.update(b=4)
    d.update({'a': 5, 'c': 6})
    d |= {'b': 7}
    out += [d == {'a': 5, 'b': 7, 'c': 6}, {'a': 5, 'b': 7, 'c': 6} == d, d == {'c': 6}]
    out += [sorted(d.keys()), sorted(d.values()), sorted(d), 'a' in d.keys(), [type(k) for k in d]]
    out += [items(d | {'x': 1}), items(d.copy()), items(dict(d)), items({**d})]
    out += [t(lambda: d.pop('nope')), d.pop('nope', None), d.pop('a'), t(lambda: d['a'])]
    del d['b']
    out += [t(lambda: d.__delitem__('b')), repr(d), d.popitem(), len(d), bool(d), e.a]
    return out


def repr_of_one():
    d = computed_over_exception().__dict__
    d['a'] = 'x'
    return repr(d), str(d)


class Name(str):
    pass


class LikeA:
    "Equal to 'a', and no str."

    def __hash__(self):
        return hash('a')

    def __eq__(self, other):
        return other == 'a'


def other_keys():
    e = computed_over_exception()
    d = e.__dict__
    d[Name('a')] = 1
    out = [d['a'], d[Name('a')], [type(k) is not int for k in d]]
    out += [d[LikeA()], LikeA() in d, d.pop(LikeA()), 'a' in d]
    d[0] = 'zero'
    out += [d[0], e.a, t(lambda: e.b), items(d)]
    d['b'] = 'entry'
    out += [t(lambda: e.b), d['b'], len(d)]
    return out


def foreign_key_then_slot():
    e = computed_over_exception()
    e.__dict__[LikeA()] = 'foreign'
    del e.a
    return t(lambda: e.a), len(e.__dict__)


check("dict's methods", whole_dict)
check('repr', repr_of_one)
check('other keys', other_keys)
check("a key equal to the slot's name", foreign_key_then_slot)


PickledException = type_made(Exception, NAMES)
PickledException.__qualname__ = PickledException.__name__ = 'PickledException'
PickledException.__module__ = __name__


class PickledList(list):
    __slots__ = WITH_DICT


class PickledObject:
    __slots__ = ('a', 'b', '__dict__')


def state(e):
    d, s = e.__getstate__()
    return None if d is None else items(d), items(s)


def travels(k):
    e = k()
    e.a = 1
    out = [state(e)]
    e.zz = 2
    e.__dict__['a'] = 9
    e.__dict__[3] = 4
    out.append(state(e))
    for c in (copy.copy(e), copy.deepcopy(e), pickle.loads(pickle.dumps(e, 2)),
              pickle.loads(pickle.dumps(e, 5))):
        out.append((type(c) is k, c.a, t(lambda: c.b), c.zz, items(c.__dict__)))
        c.__dict__['a'] = 10
        c.a = 11
    out.append((e.a, items(e.__dict__)))
    return out


for k in (PickledObject, PickledList):
    check('copies of %s' % k.__name__, lambda: travels(k))


def copies_of_an_exception():
    e = PickledException()
    e.a = 1
    e.zz = 2
    e.__dict__['a'] = 9
    return state(e)


check('the state of an exception', copies_of_an_exception)


# An assigned __dict__.

def mk(b):
    class K(b):
        pass
    return K


def mk_slots(b):
    class K(b):
        __slots__ = ('a', '__dict__')
    return K


class Meta(type):
    pass


def replaced(k):
    e = k()
    e.zz = 1
    e.__dict__ = {'q': 8}
    out = [e.q, items(e.__dict__), t(lambda: e.zz), t(lambda: setattr(e, '__dict__', 5)), e.q]
    object.__setattr__(e, '__dict__', {'r': 1}) if isinstance(e, Plain) else setattr(e, '__dict__', {'r': 1})
    out += [e.r, t(lambda: e.q)]
    other = k()
    other.w = 3
    e.__dict__ = other.__dict__
    out += [e.w, t(lambda: e.r)]
    e.__dict__ = e.__dict__
    out.append(e.w)
    out.append(t(lambda: delattr(e, '__dict__')))
    out.append(items(e.__dict__))
    return out


for base in (object, Plain, Exception, list, dict, set, frozenset, str, bytes, int, float,
             complex, tuple, bytearray, collections.OrderedDict, collections.deque):
    check('assigned: %s' % base.__name__, lambda: replaced(mk(base)))
    if base not in (bytes, int, tuple):         # CPython has no slots there
        check('assigned: %s, slots' % base.__name__, lambda: replaced(mk_slots(base)))
    check('assigned: %s, type()' % base.__name__, lambda: replaced(type('K', (base,), {})))


class SlottedList(list):
    __slots__ = ('a',)


class SlottedTuple(tuple):
    __slots__ = ()


class Slotted:
    __slots__ = ('a',)


Pair = collections.namedtuple('Pair', 'x y')


class Number(enum.IntEnum):
    ONE = 1


def refused(o):
    return (t(lambda: setattr(o, '__dict__', {'q': 1})), t(lambda: o.q),
            t(lambda: delattr(o, '__dict__')))


for o in (SlottedList(), SlottedTuple(), Slotted(), Pair(1, 2), [], object(), 5, 'x'):
    check('no dict to assign: %s' % type(o).__name__, lambda: refused(o))
check('an IntEnum member', lambda: (refused(Number.ONE)[:2], Number.ONE.value))


EXPECTED = {
    'object: type':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'object: type, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'object: computed':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'object: computed, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'object: literal':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'object: literal, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'object: a subclass':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'Plain: type':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'Plain: type, __dict__':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'Plain: computed':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'Plain: computed, __dict__':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'Plain: literal':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.literal.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.literal.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'Plain: literal, __dict__':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'Plain: a subclass':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'Exception: type':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'Exception: type, __dict__':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'Exception: computed':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'Exception: computed, __dict__':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'Exception: literal':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.literal.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.literal.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'Exception: literal, __dict__':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'Exception: a subclass':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'list: type':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'list: type, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'list: computed':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'list: computed, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'list: literal':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'list: literal, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'list: a subclass':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'dict: type':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'dict: type, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'dict: computed':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'dict: computed, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'dict: literal':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'dict: literal, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'dict: a subclass':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'set: type':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'set: type, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'set: computed':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'set: computed, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'set: literal':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'set: literal, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'set: a subclass':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'str: type':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'str: type, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'str: computed':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'str: computed, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'str: literal':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'str: literal, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'str: a subclass':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'float: type':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'float: type, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'float: computed':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'float: computed, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'float: literal':
        '(\'no dict\', "AttributeError: \'K\' object has no attribute \'zz\' and no __dict__ for setting new attributes", \'TypeError: vars() argument must have __dict__ attribute\', 1)',
    'float: literal, __dict__':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.literal_dict.<locals>.K\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    'float: a subclass':
        '[[(\'zz\', 2)], False, 1, 9, [(\'a\', 9), (\'zz\', 2)], 2, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'b\'", 6, 5, "AttributeError: \'slot_is_not_a_dict_entry.subclass.<locals>.Sub\' object has no attribute \'a\'", \'AttributeError: a\', 9, 5, 6, [\'a\', \'zz\'], 3, 6, {}, 3, 8, [(\'a\', 7), (\'q\', 8)], [\'a\', \'b\', \'q\']]',
    "dict's methods":
        '[2, 2, 2, \'no\', True, True, False, [\'a\', \'b\', \'c\'], [5, 6, 7], [\'a\', \'b\', \'c\'], True, [<class \'str\'>, <class \'str\'>, <class \'str\'>], [(\'a\', 5), (\'b\', 7), (\'c\', 6), (\'x\', 1)], [(\'a\', 5), (\'b\', 7), (\'c\', 6)], [(\'a\', 5), (\'b\', 7), (\'c\', 6)], [(\'a\', 5), (\'b\', 7), (\'c\', 6)], "KeyError: \'nope\'", None, 5, "KeyError: \'a\'", "KeyError: \'b\'", "{\'c\': 6}", (\'c\', 6), 0, False, 1]',
    'repr':
        '("{\'a\': \'x\'}", "{\'a\': \'x\'}")',
    'other keys':
        '[1, 1, [True], 1, True, 1, False, \'zero\', 1, "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", [(0, \'zero\')], "AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'b\'", \'entry\', 2]',
    "a key equal to the slot's name":
        '("AttributeError: \'slot_is_not_a_dict_entry.statement.<locals>.K\' object has no attribute \'a\'", 1)',
    'copies of PickledObject':
        '[(None, [(\'a\', 1)]), ([(3, 4), (\'a\', 9), (\'zz\', 2)], [(\'a\', 1)]), (True, 1, "AttributeError: \'slot_is_not_a_dict_entry.PickledObject\' object has no attribute \'b\'", 2, [(3, 4), (\'a\', 9), (\'zz\', 2)]), (True, 1, "AttributeError: \'slot_is_not_a_dict_entry.PickledObject\' object has no attribute \'b\'", 2, [(3, 4), (\'a\', 9), (\'zz\', 2)]), (True, 1, "AttributeError: \'slot_is_not_a_dict_entry.PickledObject\' object has no attribute \'b\'", 2, [(3, 4), (\'a\', 9), (\'zz\', 2)]), (True, 1, "AttributeError: \'slot_is_not_a_dict_entry.PickledObject\' object has no attribute \'b\'", 2, [(3, 4), (\'a\', 9), (\'zz\', 2)]), (1, [(3, 4), (\'a\', 9), (\'zz\', 2)])]',
    'copies of PickledList':
        '[(None, [(\'a\', 1)]), ([(3, 4), (\'a\', 9), (\'zz\', 2)], [(\'a\', 1)]), (True, 1, "AttributeError: \'slot_is_not_a_dict_entry.PickledList\' object has no attribute \'b\'", 2, [(3, 4), (\'a\', 9), (\'zz\', 2)]), (True, 1, "AttributeError: \'slot_is_not_a_dict_entry.PickledList\' object has no attribute \'b\'", 2, [(3, 4), (\'a\', 9), (\'zz\', 2)]), (True, 1, "AttributeError: \'slot_is_not_a_dict_entry.PickledList\' object has no attribute \'b\'", 2, [(3, 4), (\'a\', 9), (\'zz\', 2)]), (True, 1, "AttributeError: \'slot_is_not_a_dict_entry.PickledList\' object has no attribute \'b\'", 2, [(3, 4), (\'a\', 9), (\'zz\', 2)]), (1, [(3, 4), (\'a\', 9), (\'zz\', 2)])]',
    'the state of an exception':
        "([('a', 9), ('zz', 2)], [('a', 1)])",
    'assigned: object':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: object, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: object, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: Plain':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: Plain, slots':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'assigned: Plain, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: Exception':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, \'TypeError: cannot delete __dict__\', [(\'w\', 3)]]',
    'assigned: Exception, slots':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'assigned: Exception, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, \'TypeError: cannot delete __dict__\', [(\'w\', 3)]]',
    'assigned: list':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: list, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: list, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: dict':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: dict, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: dict, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: set':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: set, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: set, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: frozenset':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: frozenset, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: frozenset, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: str':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: str, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: str, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: bytes':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: bytes, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: int':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: int, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: float':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: float, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: float, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: complex':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: complex, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: complex, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: tuple':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: tuple, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: bytearray':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: bytearray, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: bytearray, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: OrderedDict':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, \'TypeError: cannot delete __dict__\', [(\'w\', 3)]]',
    'assigned: OrderedDict, slots':
        "'TypeError: __dict__ slot disallowed: we already got one'",
    'assigned: OrderedDict, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, \'TypeError: cannot delete __dict__\', [(\'w\', 3)]]',
    'assigned: deque':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: deque, slots':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'assigned: deque, type()':
        '[8, [(\'q\', 8)], "AttributeError: \'K\' object has no attribute \'zz\'", "TypeError: __dict__ must be set to a dictionary, not a \'int\'", 8, 1, "AttributeError: \'K\' object has no attribute \'q\'", 3, "AttributeError: \'K\' object has no attribute \'r\'", 3, None, []]',
    'no dict to assign: SlottedList':
        '("AttributeError: \'SlottedList\' object has no attribute \'__dict__\' and no __dict__ for setting new attribute", "AttributeError: \'SlottedList\' object has no attribute \'q\'", "AttributeError: \'SlottedList\' object has no attribute \'__dict__\' and no __dict__ for setting new attribute")',
    'no dict to assign: SlottedTuple':
        '("AttributeError: \'SlottedTuple\' object has no attribute \'__dict__\' and no __dict__ for setting new attribut", "AttributeError: \'SlottedTuple\' object has no attribute \'q\'", "AttributeError: \'SlottedTuple\' object has no attribute \'__dict__\' and no __dict__ for setting new attribut")',
    'no dict to assign: Slotted':
        '("AttributeError: \'Slotted\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes", "AttributeError: \'Slotted\' object has no attribute \'q\'", "AttributeError: \'Slotted\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes")',
    'no dict to assign: Pair':
        '("AttributeError: \'Pair\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes", "AttributeError: \'Pair\' object has no attribute \'q\'", "AttributeError: \'Pair\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes")',
    'no dict to assign: list':
        '("AttributeError: \'list\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes", "AttributeError: \'list\' object has no attribute \'q\'", "AttributeError: \'list\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes")',
    'no dict to assign: object':
        '("AttributeError: \'object\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes", "AttributeError: \'object\' object has no attribute \'q\'", "AttributeError: \'object\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes")',
    'no dict to assign: int':
        '("AttributeError: \'int\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes", "AttributeError: \'int\' object has no attribute \'q\'", "AttributeError: \'int\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes")',
    'no dict to assign: str':
        '("AttributeError: \'str\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes", "AttributeError: \'str\' object has no attribute \'q\'", "AttributeError: \'str\' object has no attribute \'__dict__\' and no __dict__ for setting new attributes")',
    'an IntEnum member':
        '"AttributeError: \'Number\' object has no attribute \'_value_\'"',
}


def mismatches():
    return [(k, r.get(k), EXPECTED.get(k)) for k in list(EXPECTED) + [k for k in r if k not in EXPECTED]
            if r.get(k) != EXPECTED.get(k)]


if __name__ == '__main__':
    bad = {m[0]: m for m in mismatches()}
    for k in r:
        print(('FAIL ' + k + '\n  got      %s\n  expected %s' % bad[k][1:]) if k in bad else 'OK   ' + k)
