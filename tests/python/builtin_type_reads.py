"""Methods read off a built-in type: dict.__setitem__, object.__new__ (#2809).

Grail remembers such a method for the session after the first read. Each check
reads a name at least twice, so the second answer is the remembered one, and
asks that nothing a program can see depends on it.
"""


def outcome(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def twice(f):
    """What f answers, when it answers the same both times."""
    first, second = outcome(f), outcome(f)
    return first if first == second else ('differs', first, second)


r = {}


class D(dict):
    def __setitem__(self, k, v):
        dict.__setitem__(self, k, v * 2)

    def __getitem__(self, k):
        return dict.__getitem__(self, k) + 1


class T(tuple):
    def __getitem__(self, i):
        return 'mine'


class Plain:
    pass


d = D()
for i in range(3):
    d[i] = i
r['subclass_calls_base'] = [d[i] for i in range(3)], dict(d)
t = T((1, 2))
r['base_not_override'] = twice(lambda: (t[0], tuple.__getitem__(t, 0), T.__getitem__(t, 0)))
r['same_object'] = [f() is f() for f in (
    lambda: tuple.__getitem__, lambda: dict.update, lambda: object.__new__,
    lambda: str.upper, lambda: ValueError.__init__)]
r['inherited'] = twice(lambda: (T.count is tuple.count, D.update is dict.update,
                                T.__getitem__ is tuple.__getitem__))
r['new'] = twice(lambda: (type(object.__new__(Plain)).__name__, tuple.__new__(T, 'ab') == ('a', 'b'),
                          type(tuple.__new__(T, 'ab')).__name__, int.__new__(int, '7')))
r['classmethod'] = twice(lambda: (dict.fromkeys('ab', 1), type(D.fromkeys('ab', 1)).__name__,
                                  int.from_bytes(b'\x01\x00', 'big'), bytes.fromhex('0a')))
r['wrong_receiver'] = twice(lambda: tuple.__getitem__([1], 0))
r['no_receiver'] = twice(lambda: str.upper())
r['missing'] = twice(lambda: tuple.append)
r['missing_default'] = twice(lambda: getattr(tuple, 'append', 'none'))
r['hasattr'] = twice(lambda: (hasattr(int, '__getitem__'), hasattr(int, '__add__'),
                              hasattr(tuple, '__setitem__'), hasattr(list, '__setitem__')))
r['hash_none'] = twice(lambda: (list.__hash__, dict.__hash__, set.__hash__,
                                tuple.__hash__((1, 2)) == hash((1, 2))))
r['values'] = twice(lambda: (int.__name__, str.__module__, bool.__mro__ == (bool, int, object),
                             tuple.__base__ is object, type(dict.__doc__).__name__))
r['getattr_names'] = twice(lambda: (getattr(str, 'up' + 'per')('a'), getattr(str, 'upper') is str.upper))
r['names'] = twice(lambda: (dict.update.__name__, dict.update.__qualname__, tuple.__len__.__qualname__,
                            tuple.__len__.__objclass__ is tuple))
r['store_refused'] = twice(lambda: setattr(dict, 'update', 1)), dict.update.__name__
r['delete_refused'] = twice(lambda: delattr(dict, 'update')), dict.update.__name__
r['type'] = twice(lambda: (type.__call__(Plain).__class__ is Plain, type.__repr__(int), type.mro(bool)[1] is int))


# A class a program can change is read every time.

class Base:
    def f(self):
        return 'old'


class Sub(Base, dict):
    pass


r['changed_class'] = [Base.f(1), Sub.f(1)]
Base.f = lambda self: 'new'
r['changed_class'] += [Base.f(1), Sub.f(1)]
Sub.update = lambda self: 'sub'
r['changed_class'] += [Sub.update(1), dict.update.__name__, Sub.get is dict.get]
del Sub.update
r['changed_class'] += [Sub.update is dict.update]


class Meta(type):
    def update(cls):
        return 'meta'


class M(dict, metaclass=Meta):
    pass


r['metaclass'] = twice(lambda: (M.update is dict.update, Meta.__call__ is type.__call__,
                                outcome(lambda: type.update)))

EXPECTED = {
    'subclass_calls_base':
        ([1, 3, 5], {0: 0, 1: 2, 2: 4}),
    'base_not_override':
        ('mine', 1, 'mine'),
    'same_object':
        [True, True, True, True, True],
    'inherited':
        (True, True, False),
    'new':
        ('Plain', True, 'T', 7),
    'classmethod':
        ({'a': 1, 'b': 1}, 'D', 256, b'\n'),
    'wrong_receiver':
        "TypeError: descriptor '__getitem__' requires a 'tuple' object but received a 'list'",
    'no_receiver':
        'TypeError: unbound method str.upper() needs an argument',
    'missing':
        "AttributeError: type object 'tuple' has no attribute 'append'",
    'missing_default':
        'none',
    'hasattr':
        (False, True, False, True),
    'hash_none':
        (None, None, None, True),
    'values':
        ('int', 'builtins', True, True, 'str'),
    'getattr_names':
        ('A', True),
    'names':
        ('update', 'dict.update', 'tuple.__len__', True),
    'store_refused':
        ("TypeError: cannot set 'update' attribute of immutable type 'dict'", 'update'),
    'delete_refused':
        ("TypeError: cannot set 'update' attribute of immutable type 'dict'", 'update'),
    'type':
        (True, "<class 'int'>", True),
    'changed_class':
        ['old', 'old', 'new', 'new', 'sub', 'update', True, True],
    'metaclass':
        (True, True, "AttributeError: type object 'type' has no attribute 'update'"),
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')
