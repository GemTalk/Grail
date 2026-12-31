"""str() of a str subclass instance raises what the class's __str__ raises (#3836).

Grail answered the instance's own characters instead, for str() and for '%s'.
Verified by running this file with CPython.
"""
from enum import Enum, StrEnum
import collections

RESULTS = {}
CALLS = []


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = (type(got) is type(expected) and got == expected) or ascii(got)


class Raises(str):
    def __str__(self):
        CALLS.append(1)
        raise ValueError('mine')


class WrongType(str):
    def __str__(self):
        return 5


class Missing(str):
    def __str__(self):
        return self.no_such_name


class Child(Raises):
    pass


class Other:
    def __str__(self):
        raise ValueError('mine')


class Mixed(str, Enum):
    A = 'a'

    def __str__(self):
        raise ValueError('mine')


class Strs(StrEnum):
    A = 'a'

    def __str__(self):
        raise ValueError('mine')


class Plain(str):
    pass


class Exiting(str):
    def __str__(self):
        raise SystemExit(3)


class Shown(collections.UserString):
    def __str__(self):
        raise ValueError('mine')


MINE = ('ValueError', 'mine')
check('str', lambda: str(Raises('a')), MINE)
check('called_once', lambda: len(CALLS), 1)
check('child', lambda: str(Child('a')), MINE)
check('percent', lambda: '%s' % Raises('a'), MINE)
check('percent_tuple', lambda: '%s %s' % ('x', Raises('a')), MINE)
check('fstring', lambda: f'{Raises("a")!s}', MINE)
check('format', lambda: format(Raises('a')), MINE)
check('format_method', lambda: '{!s}'.format(Raises('a')), MINE)
check('subclass_of', lambda: Plain(Raises('a')), MINE)
check('print', lambda: print(Raises('a')), MINE)
check('map', lambda: list(map(str, [Raises('a')])), MINE)
check('wrong_type', lambda: str(WrongType('a')), ('TypeError', '__str__ returned non-string (type int)'))
check('attribute_error', lambda: str(Missing('a')),
      ('AttributeError', "'Missing' object has no attribute 'no_such_name'"))
check('not_a_str', lambda: str(Other()), MINE)
check('str_enum_mixin', lambda: str(Mixed.A), MINE)
check('strenum', lambda: str(Strs.A), MINE)
check('user_string', lambda: str(Shown('a')), MINE)
check('join_does_not_ask', lambda: ''.join([Raises('a')]), 'a')
check('plain', lambda: str(Plain('a')), 'a')
check('exact', lambda: str('a'), 'a')
try:
    str(Exiting('a'))
except SystemExit as e:
    check('system_exit', lambda code=e.code: code, 3)
else:
    check('system_exit', lambda: 'answered', 3)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        print('OK' if _got is True else 'FAIL', _name, '' if _got is True else _got)
