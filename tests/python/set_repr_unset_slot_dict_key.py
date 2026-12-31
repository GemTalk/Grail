"""Three answers CPython's own tests ask for: the repr of a set that contains
itself (#3731), an instance __dict__ with a key that is not a string (#3732),
and the AttributeError of a slot that is not set (#3306).

Each check compares with CPython 3.14's answer.
"""


def _error(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


# --- the repr of a set that contains itself ---------------------------------

class Holder:
    def __init__(self):
        self.value = None

    def __repr__(self):
        return repr(self.value)


class SubSet(set):
    pass


class SubFrozen(frozenset):
    pass


def _cycle(cls, extra=()):
    h = Holder()
    s = cls([h, *extra])
    h.value = s
    return s


def _twice(cls):
    s = _cycle(cls)
    return repr(s), repr(s)


def _after_an_error():
    class Bad:
        fail = True

        def __repr__(self):
            if self.fail:
                raise ValueError('no repr')
            return 'fine'
    b = Bad()
    s = {b}
    first = _error(lambda: repr(s))
    Bad.fail = False
    return first, repr(s)


def _through_a_list():
    h = Holder()
    s = {h}
    h.value = [s, s]
    return repr(s)


def _through_a_dict():
    h = Holder()
    s = {h}
    h.value = {'k': s}
    return repr(s), repr(h.value)


def _shared():
    # The same frozenset twice in one container is not a cycle.
    f = frozenset([1])
    return repr([f, f]), repr({(f, 1): f})


# --- an instance __dict__ with a key that is not a string -------------------

class Plain:
    pass


def _dict_with(*keys):
    p = Plain()
    for k in keys:
        p.__dict__[k] = 'v'
    return p.__dict__


def _compare(keys, other):
    d = _dict_with(*keys)
    return d == other, other == d, d != other, other != d


# --- a slot that is not set -------------------------------------------------

class Slotted:
    __slots__ = ['a', '_b']


class Below(Slotted):
    __slots__ = ['c']


class Open(Slotted):
    pass


def _deleted():
    s = Slotted()
    s.a = 1
    del s.a
    return _error(lambda: s.a)


def _nested():
    class Inner:
        __slots__ = 'x'
    return _error(lambda: Inner().x)


_HERE = __name__ + '.' if __name__ != '__main__' else ''
_LOCAL = '_nested.<locals>.Inner'


def _miss(name, attribute):
    return "AttributeError: '%s' object has no attribute '%s'" % (name, attribute)


RESULTS = [
    ('set', repr(_cycle(set)), '{set(...)}'),
    ('frozenset', repr(_cycle(frozenset)), 'frozenset({frozenset(...)})'),
    ('set subclass', repr(_cycle(SubSet)), 'SubSet({SubSet(...)})'),
    ('frozenset subclass', repr(_cycle(SubFrozen)),
     'SubFrozen({SubFrozen(...)})'),
    ('str() of a cycle', str(_cycle(set)), '{set(...)}'),
    ('format of a cycle', '%s' % (_cycle(set),), '{set(...)}'),
    ('a second repr is the same', _twice(set), ('{set(...)}', '{set(...)}')),
    ('an error in an element leaves no mark', _after_an_error(),
     ('ValueError: no repr', '{fine}')),
    ('through a list', _through_a_list(), '{[set(...), set(...)]}'),
    ('through a dict', _through_a_dict(),
     ("{{'k': set(...)}}", "{'k': {{...}}}")),
    ('shared, not a cycle', _shared(),
     ('[frozenset({1}), frozenset({1})]',
      '{(frozenset({1}), 1): frozenset({1})}')),
    ('empty', (repr(set()), repr(frozenset()), repr(SubSet())),
     ('set()', 'frozenset()', 'SubSet()')),

    ('an int key', _compare([1], {1: 'v'}), (True, True, False, False)),
    ('int and str keys', _compare(['a', 1], {'a': 'v', 1: 'v'}),
     (True, True, False, False)),
    ('an int key is not its str', _compare([1], {'1': 'v'}),
     (False, False, True, True)),
    ('a str key is not its int', _compare(['1'], {1: 'v'}),
     (False, False, True, True)),
    ('a tuple key', _compare([(1, 2)], {(1, 2): 'v'}),
     (True, True, False, False)),
    ('two instance dicts', _dict_with('a', 2) == _dict_with('a', 2), True),
    ('two that differ', _dict_with('a', 2) == _dict_with('a', 3), False),

    ('unset slot', _error(lambda: Slotted().a), _miss(_HERE + 'Slotted', 'a')),
    ('underscored slot', _error(lambda: Slotted()._b),
     _miss(_HERE + 'Slotted', '_b')),
    ('deleted slot', _deleted(), _miss(_HERE + 'Slotted', 'a')),
    ('inherited slot', _error(lambda: Below().a), _miss(_HERE + 'Below', 'a')),
    ('own slot of a subclass', _error(lambda: Below().c),
     _miss(_HERE + 'Below', 'c')),
    ('slot of a subclass with a dict', _error(lambda: Open().a),
     _miss(_HERE + 'Open', 'a')),
    ('slot of a nested class', _nested(), _miss(_HERE + _LOCAL, 'x')),
    ('not a slot', _error(lambda: Slotted().zz), _miss('Slotted', 'zz')),
    ('not a slot, with a dict', _error(lambda: Open().zz), _miss('Open', 'zz')),
    ('no slots', _error(lambda: Plain().a), _miss('Plain', 'a')),
]


def mismatches():
    return ['%s: got %r, want %r' % (n, got, want)
            for n, got, want in RESULTS if got != want]


if __name__ == '__main__':
    for name, got, want in RESULTS:
        ok = got == want
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, want))
