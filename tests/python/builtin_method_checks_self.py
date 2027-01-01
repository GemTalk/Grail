"""A built-in type's method called through the type refuses another type's object.

``float.hex('x')'' is ``descriptor 'hex' for 'float' objects doesn't apply to
a 'str' object''.  Grail ran the method on the string, which ended the process
on a MessageNotUnderstood or answered nonsense (#4074).  Every method
descriptor of every built-in type is called here on an object of every other.
Left out are __sizeof__, __reduce__ and __reduce_ex__, which several types
inherit from object in Grail: object's take any object.

Compared with CPython 3.14: run this file with either.
"""

import collections

METHODS = {
    int: '''__ceil__ __floor__ __format__ __getnewargs__ __round__ __trunc__
        as_integer_ratio bit_count bit_length conjugate is_integer to_bytes''',
    str: '''__format__ __getnewargs__ capitalize casefold center count encode
        endswith expandtabs find format format_map index isalnum isalpha isascii
        isdecimal isdigit isidentifier islower isnumeric isprintable isspace istitle
        isupper join ljust lower lstrip partition removeprefix removesuffix replace
        rfind rindex rjust rpartition rsplit rstrip split splitlines startswith strip
        swapcase title translate upper zfill''',
    bytes: '''__bytes__ __getnewargs__ capitalize center count decode endswith expandtabs
        find hex index isalnum isalpha isascii isdigit islower isspace istitle isupper
        join ljust lower lstrip partition removeprefix removesuffix replace rfind
        rindex rjust rpartition rsplit rstrip split splitlines startswith strip
        swapcase title translate upper zfill''',
    list: '''__getitem__ __reversed__ append clear copy count extend index
        insert pop remove reverse sort''',
    tuple: '''__getnewargs__ count index''',
    dict: '''__contains__ __getitem__ __reversed__ clear copy get items keys pop
        popitem setdefault update values''',
    set: '''__contains__ add clear copy difference difference_update
        discard intersection intersection_update isdisjoint issubset issuperset pop
        remove symmetric_difference symmetric_difference_update union update''',
    float: '''__ceil__ __floor__ __format__ __getnewargs__ __round__ __trunc__
        as_integer_ratio conjugate hex is_integer''',
    complex: '''__complex__ __format__ __getnewargs__ conjugate''',
    frozenset: '''__contains__ copy difference intersection isdisjoint
        issubset issuperset symmetric_difference union''',
    bytearray: '''__alloc__ append capitalize center clear
        copy count decode endswith expandtabs extend find hex index insert isalnum
        isalpha isascii isdigit islower isspace istitle isupper join ljust lower
        lstrip partition pop remove removeprefix removesuffix replace resize reverse
        rfind rindex rjust rpartition rsplit rstrip split splitlines startswith strip
        swapcase title translate upper zfill''',
    range: '''__reversed__ count index''',
    slice: '''indices''',
    memoryview: '''__enter__ __exit__ cast count hex index release tobytes tolist toreadonly''',
}

OTHERS = [5, 'x', b'x', [3], (3,), {1: 2}, {3}, 1.5, None, 2j, True, frozenset([3]), bytearray(b'a'), range(3),
          len, int, slice(1), memoryview(b'ab'), iter([1]), collections.OrderedDict(), object(), NotImplemented]


class Text(str):
    pass


class Number(int):
    pass


class Plain:
    pass


def refusal(t, name, value):
    try:
        getattr(t, name)(value)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return 'ran'


def deviations(t):
    """The calls that are not refused in CPython's words."""
    found = []
    for name in METHODS[t].split():
        for value in OTHERS + [Text('q'), Number(3), Plain(), Plain]:
            if isinstance(value, t):
                continue
            tp = type(value)
            shown = tp.__name__ if tp.__module__ in ('builtins', __name__) else tp.__module__ + '.' + tp.__name__
            expected = "TypeError: descriptor '%s' for '%s' objects doesn't apply to a '%s' object" % (
                name, t.__name__, shown)
            got = refusal(t, name, value)
            if got != expected:
                found.append((name, shown, got))
    return found


def call(f, *args):
    try:
        v = f(*args)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return v if isinstance(v, (int, str, bytes, float, list, tuple, dict, bytearray)) else repr(v)


r = {}
for t in METHODS:
    r[t.__name__] = deviations(t)

# What the type's own instances, and a subclass's, still do.
r['own'] = [call(str.upper, Text('q')), call(int.bit_length, Number(3)), call(int.bit_length, True),
            call(list.copy, [1]), call(dict.copy, collections.OrderedDict(a=1)), call(set.copy, {1}),
            call(float.hex, 1.5), call(bytes.hex, b'x'), call(tuple.count, (1, 1), 1), call(str.join, ',', 'ab'),
            call(frozenset.union, frozenset([1]), [2]), call(bytearray.copy, bytearray(b'a')),
            call(dict.get, collections.Counter('aab'), 'a'), call(list.index, collections.UserList([1]), 1)]
# Class and static methods take no instance.
r['class methods'] = [call(dict.fromkeys, 'ab'), call(str.maketrans, 'a', 'b'), call(bytes.fromhex, '78'),
                      call(float.fromhex, '0x1.8p+0'), call(int.from_bytes, b'x'), call(bytearray.fromhex, '78')]
r['map'] = [call(lambda: list(map(str.upper, ['a', 5]))), call(lambda: sorted(['b', b'a'], key=str.lower)),
            call(lambda: list(map(str.upper, ['a', 'b'])))]
r['object'] = [call(object.__dir__, 5)[:0], call(object.__format__, 5, '') == '5']

EXPECTED = {
    'int':
        [],
    'str':
        [],
    'bytes':
        [],
    'list':
        [],
    'tuple':
        [],
    'dict':
        [],
    'set':
        [],
    'float':
        [],
    'complex':
        [],
    'frozenset':
        [],
    'bytearray':
        [],
    'range':
        [],
    'slice':
        [],
    'memoryview':
        [],
    'own':
        ['Q', 2, 1, [1], {'a': 1}, '{1}', '0x1.8000000000000p+0', '78', 2, 'a,b', 'frozenset({1, 2})', bytearray(b'a'), 2, "TypeError: descriptor 'index' for 'list' objects doesn't apply to a 'UserList' object"],
    'class methods':
        [{'a': None, 'b': None}, {97: 98}, b'x', 1.5, 120, bytearray(b'x')],
    'map':
        ["TypeError: descriptor 'upper' for 'str' objects doesn't apply to a 'int' object", "TypeError: descriptor 'lower' for 'str' objects doesn't apply to a 'bytes' object", ['A', 'B']],
    'object':
        [[], True],
}


def mismatches():
    return [(k, r.get(k), v) for k, v in EXPECTED.items() if r.get(k) != v] + [k for k in r if k not in EXPECTED]


if __name__ == '__main__':
    import sys
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
