"""``X.__new__(cls, *args)'' of zip, map, filter, reversed, functools.partial,
classmethod, staticmethod and the datetime types checks cls (#3893).

CPython refuses a cls that is no subtype of X.  Grail ran X's constructor on
whatever it got: some answered an object of the wrong type, and others ended the
session.  int, float and the other value types are asked about a cls that is no
class at all.  The rows also cover what must go on working: a subclass's own __new__,
copies and pickles, and an enum with a date, time or timedelta base, whose
members are built by an explicit ``timedelta.__new__(cls, ...)''.

EXPECTED is CPython 3.14's answers.  Run this file to compare, or with --emit to
print them.
"""

import copy
import datetime
import enum
import functools
import pickle
import sys

r = {}

TYPES = {
    'zip': (zip, ('ab', [1, 2])), 'map': (map, (ord, 'ab')), 'filter': (filter, (None, [0, 1, 2])),
    'reversed': (reversed, ('ab',)), 'partial': (functools.partial, (divmod, 7)),
    'classmethod': (classmethod, (len,)), 'staticmethod': (staticmethod, (len,)),
    'date': (datetime.date, (2026, 1, 2)), 'time': (datetime.time, (3, 4)),
    'datetime': (datetime.datetime, (2026, 1, 2, 3)), 'timedelta': (datetime.timedelta, (1, 2)),
}


def attempt(f, *args, **kw):
    try:
        return f(*args, **kw)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def shown(v):
    """What a built object holds."""
    if isinstance(v, str):
        return v
    if isinstance(v, (zip, map, filter, reversed)):
        return [type(v).__name__, list(v)]
    if isinstance(v, functools.partial):
        return [type(v).__name__, attempt(v, 3)]
    if isinstance(v, (classmethod, staticmethod)):
        return [type(v).__name__, repr(v.__func__)]
    return [type(v).__name__, str(v)]


class Other: pass


def rows_for(name, t, args):
    class Plain(t): pass

    class Own(t):
        def __new__(cls, *a, **k): return super().__new__(cls, *a, **k)

    class Below(Own): pass

    class Wrong(t):
        def __new__(cls, *a): return super().__new__(Other, *a)
    new = t.__new__
    r[name + ' refuses'] = [shown(attempt(new, c, *args)) for c in (str, object, Other, int, list, type)]
    r[name + ' of no class'] = [attempt(new), attempt(new, 3), attempt(new, 3, *args), attempt(new, None),
                                attempt(new, args[0])]
    r[name + ' builds'] = [shown(attempt(new, c, *args)) for c in (t, Plain, Own, Below)]
    r[name + ' called'] = [shown(attempt(c, *args)) for c in (t, Plain, Own, Below)]
    r[name + ' through super'] = shown(attempt(Wrong, *args))
    r[name + ' is one object'] = [
        t.__new__ is t.__new__, Plain.__new__ is t.__new__, Own.__new__ is t.__new__,
        Below.__new__ is Own.__new__, type(new).__name__, new.__name__, new.__qualname__,
        repr(new).split(' at 0x')[0]]
    r[name + ' with too few'] = [shown(attempt(new, t)), shown(attempt(new, Plain))]


for name, (t, args) in TYPES.items():
    rows_for(name, t, args)

r['a datetime type of another'] = [
    shown(attempt(datetime.date.__new__, datetime.datetime, 2026, 1, 2)),
    shown(attempt(datetime.datetime.__new__, datetime.date, 2026, 1, 2)),
    shown(attempt(datetime.time.__new__, datetime.datetime, 1))]
r['keywords'] = [
    shown(attempt(datetime.date.__new__, datetime.date, year=2026, month=5, day=6)),
    shown(attempt(datetime.timedelta.__new__, datetime.timedelta, hours=5)),
    shown(attempt(datetime.time.__new__, datetime.time, minute=5, fold=1)),
    shown(attempt(functools.partial.__new__, functools.partial, dict, a=1)),
    attempt(list, zip.__new__(zip, 'ab', 'a', strict=True)),
    shown(attempt(datetime.date.__new__, str, year=2026, month=5, day=6))]


class Day(datetime.date):
    def __new__(cls, y): return datetime.date.__new__(cls, y, 1, 1)


class Span(datetime.timedelta): pass


def copies():
    d, s = Day(2026), Span(3, 4)
    return [shown(copy.copy(s)), shown(copy.deepcopy(s)),
            shown(pickle.loads(pickle.dumps(s))), shown(d), shown(s + s)]


class Period(datetime.timedelta, enum.Enum):
    def __new__(cls, days):
        obj = datetime.timedelta.__new__(cls, days)
        obj._value_ = days
        return obj
    WEEK = 7
    DAY = 1


class Holiday(datetime.date, enum.Enum):
    NEW_YEAR = 2027, 1, 1


def mixed(t, args):
    """An enum with base t whose members are built by t's __new__."""
    class E(t, enum.Enum):
        def __new__(cls, *a):
            obj = t.__new__(cls, *a)
            obj._value_ = a
            return obj
        ONE = args
    return [E.ONE.value, E(args) is E.ONE, isinstance(E.ONE, t)]


class Stamp(datetime.datetime): pass


r['date of a datetime subclass'] = attempt(datetime.date.__new__, Stamp, 2026, 1, 2)
r['members by __new__'] = [attempt(mixed, *TYPES[n]) for n in ('date', 'time', 'datetime', 'timedelta')]
VALUES = {int: '5', float: '5', complex: '5', str: 5, bytes: b'5', bytearray: b'5', tuple: 'ab',
          frozenset: 'a', list: 'ab', set: 'a', dict: {}, bool: 1}
for t, v in VALUES.items():
    r[t.__name__ + ' of no class'] = [attempt(t.__new__, *a) for a in (
        (), (3,), (3, v), (3, v, 1), (None, v), (v, v), ('x', 'y'), (3, 1, 2, 4))]
r['bool'] = [attempt(bool.__new__, bool, *a) for a in ((), (0,), ('x',), ([],), (1, 2))] + [
    attempt(bool.__new__, bool, x=1), attempt(bool.__new__, int, 1), attempt(int.__new__, bool, 1)]
r['one more argument'] = [
    attempt(int.__new__, int, 'ff', 16), attempt(str.__new__, str, b'a', 'ascii', 'strict'),
    attempt(bytes.__new__, bytes, 'a', 'ascii', 'strict'), attempt(complex.__new__, complex, 1, 2),
    attempt(float.__new__, float, 1, 2)]
r['too few arguments'] = [attempt(f, *a) for f in (datetime.date, datetime.datetime)
                          for a in ((), (2026,), (2026, 1))] + [attempt(functools.partial)]
r['too many arguments'] = [attempt(t, 3, 'ab') for t in (tuple, float, bool, frozenset)]


class Python: pass


r['a class of no base'] = [attempt(Python.__new__, 3), attempt(Python.__new__, 3, 4), attempt(Python.__new__)]
r['copies'] = attempt(copies)
r['enums'] = [Period.WEEK.value, str(Period.WEEK), Period(1) is Period.DAY,
              Holiday.NEW_YEAR.value, isinstance(Holiday.NEW_YEAR, datetime.date)]

EXPECTED = {
    'zip refuses':
        ['TypeError: zip.__new__(str): str is not a subtype of zip', 'TypeError: zip.__new__(object): object is not a subtype of zip', 'TypeError: zip.__new__(Other): Other is not a subtype of zip', 'TypeError: zip.__new__(int): int is not a subtype of zip', 'TypeError: zip.__new__(list): list is not a subtype of zip', 'TypeError: zip.__new__(type): type is not a subtype of zip'],
    'zip of no class':
        ['TypeError: zip.__new__(): not enough arguments', 'TypeError: zip.__new__(X): X is not a type object (int)', 'TypeError: zip.__new__(X): X is not a type object (int)', 'TypeError: zip.__new__(X): X is not a type object (NoneType)', 'TypeError: zip.__new__(X): X is not a type object (str)'],
    'zip builds':
        [['zip', [('a', 1), ('b', 2)]], ['Plain', [('a', 1), ('b', 2)]], ['Own', [('a', 1), ('b', 2)]], ['Below', [('a', 1), ('b', 2)]]],
    'zip called':
        [['zip', [('a', 1), ('b', 2)]], ['Plain', [('a', 1), ('b', 2)]], ['Own', [('a', 1), ('b', 2)]], ['Below', [('a', 1), ('b', 2)]]],
    'zip through super':
        'TypeError: zip.__new__(Other): Other is not a subtype of zip',
    'zip is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'zip.__new__', '<built-in method __new__ of type object'],
    'zip with too few':
        [['zip', []], ['Plain', []]],
    'map refuses':
        ['TypeError: map.__new__(str): str is not a subtype of map', 'TypeError: map.__new__(object): object is not a subtype of map', 'TypeError: map.__new__(Other): Other is not a subtype of map', 'TypeError: map.__new__(int): int is not a subtype of map', 'TypeError: map.__new__(list): list is not a subtype of map', 'TypeError: map.__new__(type): type is not a subtype of map'],
    'map of no class':
        ['TypeError: map.__new__(): not enough arguments', 'TypeError: map.__new__(X): X is not a type object (int)', 'TypeError: map.__new__(X): X is not a type object (int)', 'TypeError: map.__new__(X): X is not a type object (NoneType)', 'TypeError: map.__new__(X): X is not a type object (builtin_function_or_method)'],
    'map builds':
        [['map', [97, 98]], ['Plain', [97, 98]], ['Own', [97, 98]], ['Below', [97, 98]]],
    'map called':
        [['map', [97, 98]], ['Plain', [97, 98]], ['Own', [97, 98]], ['Below', [97, 98]]],
    'map through super':
        'TypeError: map.__new__(Other): Other is not a subtype of map',
    'map is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'map.__new__', '<built-in method __new__ of type object'],
    'map with too few':
        ['TypeError: map() must have at least two arguments.', 'TypeError: map() must have at least two arguments.'],
    'filter refuses':
        ['TypeError: filter.__new__(str): str is not a subtype of filter', 'TypeError: filter.__new__(object): object is not a subtype of filter', 'TypeError: filter.__new__(Other): Other is not a subtype of filter', 'TypeError: filter.__new__(int): int is not a subtype of filter', 'TypeError: filter.__new__(list): list is not a subtype of filter', 'TypeError: filter.__new__(type): type is not a subtype of filter'],
    'filter of no class':
        ['TypeError: filter.__new__(): not enough arguments', 'TypeError: filter.__new__(X): X is not a type object (int)', 'TypeError: filter.__new__(X): X is not a type object (int)', 'TypeError: filter.__new__(X): X is not a type object (NoneType)', 'TypeError: filter.__new__(X): X is not a type object (NoneType)'],
    'filter builds':
        [['filter', [1, 2]], ['Plain', [1, 2]], ['Own', [1, 2]], ['Below', [1, 2]]],
    'filter called':
        [['filter', [1, 2]], ['Plain', [1, 2]], ['Own', [1, 2]], ['Below', [1, 2]]],
    'filter through super':
        'TypeError: filter.__new__(Other): Other is not a subtype of filter',
    'filter is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'filter.__new__', '<built-in method __new__ of type object'],
    'filter with too few':
        ['TypeError: filter expected 2 arguments, got 0', 'TypeError: filter expected 2 arguments, got 0'],
    'reversed refuses':
        ['TypeError: reversed.__new__(str): str is not a subtype of reversed', 'TypeError: reversed.__new__(object): object is not a subtype of reversed', 'TypeError: reversed.__new__(Other): Other is not a subtype of reversed', 'TypeError: reversed.__new__(int): int is not a subtype of reversed', 'TypeError: reversed.__new__(list): list is not a subtype of reversed', 'TypeError: reversed.__new__(type): type is not a subtype of reversed'],
    'reversed of no class':
        ['TypeError: reversed.__new__(): not enough arguments', 'TypeError: reversed.__new__(X): X is not a type object (int)', 'TypeError: reversed.__new__(X): X is not a type object (int)', 'TypeError: reversed.__new__(X): X is not a type object (NoneType)', 'TypeError: reversed.__new__(X): X is not a type object (str)'],
    'reversed builds':
        [['reversed', ['b', 'a']], ['Plain', ['b', 'a']], ['Own', ['b', 'a']], ['Below', ['b', 'a']]],
    'reversed called':
        [['reversed', ['b', 'a']], ['Plain', ['b', 'a']], ['Own', ['b', 'a']], ['Below', ['b', 'a']]],
    'reversed through super':
        'TypeError: reversed.__new__(Other): Other is not a subtype of reversed',
    'reversed is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'reversed.__new__', '<built-in method __new__ of type object'],
    'reversed with too few':
        ['TypeError: reversed expected 1 argument, got 0', 'TypeError: reversed expected 1 argument, got 0'],
    'partial refuses':
        ['TypeError: functools.partial.__new__(str): str is not a subtype of functools.partial', 'TypeError: functools.partial.__new__(object): object is not a subtype of functools.partial', 'TypeError: functools.partial.__new__(Other): Other is not a subtype of functools.partial', 'TypeError: functools.partial.__new__(int): int is not a subtype of functools.partial', 'TypeError: functools.partial.__new__(list): list is not a subtype of functools.partial', 'TypeError: functools.partial.__new__(type): type is not a subtype of functools.partial'],
    'partial of no class':
        ['TypeError: functools.partial.__new__(): not enough arguments', 'TypeError: functools.partial.__new__(X): X is not a type object (int)', 'TypeError: functools.partial.__new__(X): X is not a type object (int)', 'TypeError: functools.partial.__new__(X): X is not a type object (NoneType)', 'TypeError: functools.partial.__new__(X): X is not a type object (builtin_function_or_method)'],
    'partial builds':
        [['partial', (2, 1)], ['Plain', (2, 1)], ['Own', (2, 1)], ['Below', (2, 1)]],
    'partial called':
        [['partial', (2, 1)], ['Plain', (2, 1)], ['Own', (2, 1)], ['Below', (2, 1)]],
    'partial through super':
        'TypeError: functools.partial.__new__(Other): Other is not a subtype of functools.partial',
    'partial is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'partial.__new__', '<built-in method __new__ of type object'],
    'partial with too few':
        ["TypeError: type 'partial' takes at least one argument", "TypeError: type 'partial' takes at least one argument"],
    'classmethod refuses':
        ['TypeError: classmethod.__new__(str): str is not a subtype of classmethod', 'TypeError: classmethod.__new__(object): object is not a subtype of classmethod', 'TypeError: classmethod.__new__(Other): Other is not a subtype of classmethod', 'TypeError: classmethod.__new__(int): int is not a subtype of classmethod', 'TypeError: classmethod.__new__(list): list is not a subtype of classmethod', 'TypeError: classmethod.__new__(type): type is not a subtype of classmethod'],
    'classmethod of no class':
        ['TypeError: classmethod.__new__(): not enough arguments', 'TypeError: classmethod.__new__(X): X is not a type object (int)', 'TypeError: classmethod.__new__(X): X is not a type object (int)', 'TypeError: classmethod.__new__(X): X is not a type object (NoneType)', 'TypeError: classmethod.__new__(X): X is not a type object (builtin_function_or_method)'],
    'classmethod builds':
        [['classmethod', 'None'], ['Plain', 'None'], ['Own', 'None'], ['Below', 'None']],
    'classmethod called':
        [['classmethod', '<built-in function len>'], ['Plain', '<built-in function len>'], ['Own', '<built-in function len>'], ['Below', '<built-in function len>']],
    'classmethod through super':
        'TypeError: classmethod.__new__(Other): Other is not a subtype of classmethod',
    'classmethod is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'classmethod.__new__', '<built-in method __new__ of type object'],
    'classmethod with too few':
        [['classmethod', 'None'], ['Plain', 'None']],
    'staticmethod refuses':
        ['TypeError: staticmethod.__new__(str): str is not a subtype of staticmethod', 'TypeError: staticmethod.__new__(object): object is not a subtype of staticmethod', 'TypeError: staticmethod.__new__(Other): Other is not a subtype of staticmethod', 'TypeError: staticmethod.__new__(int): int is not a subtype of staticmethod', 'TypeError: staticmethod.__new__(list): list is not a subtype of staticmethod', 'TypeError: staticmethod.__new__(type): type is not a subtype of staticmethod'],
    'staticmethod of no class':
        ['TypeError: staticmethod.__new__(): not enough arguments', 'TypeError: staticmethod.__new__(X): X is not a type object (int)', 'TypeError: staticmethod.__new__(X): X is not a type object (int)', 'TypeError: staticmethod.__new__(X): X is not a type object (NoneType)', 'TypeError: staticmethod.__new__(X): X is not a type object (builtin_function_or_method)'],
    'staticmethod builds':
        [['staticmethod', 'None'], ['Plain', 'None'], ['Own', 'None'], ['Below', 'None']],
    'staticmethod called':
        [['staticmethod', '<built-in function len>'], ['Plain', '<built-in function len>'], ['Own', '<built-in function len>'], ['Below', '<built-in function len>']],
    'staticmethod through super':
        'TypeError: staticmethod.__new__(Other): Other is not a subtype of staticmethod',
    'staticmethod is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'staticmethod.__new__', '<built-in method __new__ of type object'],
    'staticmethod with too few':
        [['staticmethod', 'None'], ['Plain', 'None']],
    'date refuses':
        ['TypeError: datetime.date.__new__(str): str is not a subtype of datetime.date', 'TypeError: datetime.date.__new__(object): object is not a subtype of datetime.date', 'TypeError: datetime.date.__new__(Other): Other is not a subtype of datetime.date', 'TypeError: datetime.date.__new__(int): int is not a subtype of datetime.date', 'TypeError: datetime.date.__new__(list): list is not a subtype of datetime.date', 'TypeError: datetime.date.__new__(type): type is not a subtype of datetime.date'],
    'date of no class':
        ['TypeError: datetime.date.__new__(): not enough arguments', 'TypeError: datetime.date.__new__(X): X is not a type object (int)', 'TypeError: datetime.date.__new__(X): X is not a type object (int)', 'TypeError: datetime.date.__new__(X): X is not a type object (NoneType)', 'TypeError: datetime.date.__new__(X): X is not a type object (int)'],
    'date builds':
        [['date', '2026-01-02'], ['Plain', '2026-01-02'], ['Own', '2026-01-02'], ['Below', '2026-01-02']],
    'date called':
        [['date', '2026-01-02'], ['Plain', '2026-01-02'], ['Own', '2026-01-02'], ['Below', '2026-01-02']],
    'date through super':
        'TypeError: datetime.date.__new__(Other): Other is not a subtype of datetime.date',
    'date is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'date.__new__', '<built-in method __new__ of type object'],
    'date with too few':
        ["TypeError: function missing required argument 'year' (pos 1)", "TypeError: function missing required argument 'year' (pos 1)"],
    'time refuses':
        ['TypeError: datetime.time.__new__(str): str is not a subtype of datetime.time', 'TypeError: datetime.time.__new__(object): object is not a subtype of datetime.time', 'TypeError: datetime.time.__new__(Other): Other is not a subtype of datetime.time', 'TypeError: datetime.time.__new__(int): int is not a subtype of datetime.time', 'TypeError: datetime.time.__new__(list): list is not a subtype of datetime.time', 'TypeError: datetime.time.__new__(type): type is not a subtype of datetime.time'],
    'time of no class':
        ['TypeError: datetime.time.__new__(): not enough arguments', 'TypeError: datetime.time.__new__(X): X is not a type object (int)', 'TypeError: datetime.time.__new__(X): X is not a type object (int)', 'TypeError: datetime.time.__new__(X): X is not a type object (NoneType)', 'TypeError: datetime.time.__new__(X): X is not a type object (int)'],
    'time builds':
        [['time', '03:04:00'], ['Plain', '03:04:00'], ['Own', '03:04:00'], ['Below', '03:04:00']],
    'time called':
        [['time', '03:04:00'], ['Plain', '03:04:00'], ['Own', '03:04:00'], ['Below', '03:04:00']],
    'time through super':
        'TypeError: datetime.time.__new__(Other): Other is not a subtype of datetime.time',
    'time is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'time.__new__', '<built-in method __new__ of type object'],
    'time with too few':
        [['time', '00:00:00'], ['Plain', '00:00:00']],
    'datetime refuses':
        ['TypeError: datetime.datetime.__new__(str): str is not a subtype of datetime.datetime', 'TypeError: datetime.datetime.__new__(object): object is not a subtype of datetime.datetime', 'TypeError: datetime.datetime.__new__(Other): Other is not a subtype of datetime.datetime', 'TypeError: datetime.datetime.__new__(int): int is not a subtype of datetime.datetime', 'TypeError: datetime.datetime.__new__(list): list is not a subtype of datetime.datetime', 'TypeError: datetime.datetime.__new__(type): type is not a subtype of datetime.datetime'],
    'datetime of no class':
        ['TypeError: datetime.datetime.__new__(): not enough arguments', 'TypeError: datetime.datetime.__new__(X): X is not a type object (int)', 'TypeError: datetime.datetime.__new__(X): X is not a type object (int)', 'TypeError: datetime.datetime.__new__(X): X is not a type object (NoneType)', 'TypeError: datetime.datetime.__new__(X): X is not a type object (int)'],
    'datetime builds':
        [['datetime', '2026-01-02 03:00:00'], ['Plain', '2026-01-02 03:00:00'], ['Own', '2026-01-02 03:00:00'], ['Below', '2026-01-02 03:00:00']],
    'datetime called':
        [['datetime', '2026-01-02 03:00:00'], ['Plain', '2026-01-02 03:00:00'], ['Own', '2026-01-02 03:00:00'], ['Below', '2026-01-02 03:00:00']],
    'datetime through super':
        'TypeError: datetime.datetime.__new__(Other): Other is not a subtype of datetime.datetime',
    'datetime is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'datetime.__new__', '<built-in method __new__ of type object'],
    'datetime with too few':
        ["TypeError: function missing required argument 'year' (pos 1)", "TypeError: function missing required argument 'year' (pos 1)"],
    'timedelta refuses':
        ['TypeError: datetime.timedelta.__new__(str): str is not a subtype of datetime.timedelta', 'TypeError: datetime.timedelta.__new__(object): object is not a subtype of datetime.timedelta', 'TypeError: datetime.timedelta.__new__(Other): Other is not a subtype of datetime.timedelta', 'TypeError: datetime.timedelta.__new__(int): int is not a subtype of datetime.timedelta', 'TypeError: datetime.timedelta.__new__(list): list is not a subtype of datetime.timedelta', 'TypeError: datetime.timedelta.__new__(type): type is not a subtype of datetime.timedelta'],
    'timedelta of no class':
        ['TypeError: datetime.timedelta.__new__(): not enough arguments', 'TypeError: datetime.timedelta.__new__(X): X is not a type object (int)', 'TypeError: datetime.timedelta.__new__(X): X is not a type object (int)', 'TypeError: datetime.timedelta.__new__(X): X is not a type object (NoneType)', 'TypeError: datetime.timedelta.__new__(X): X is not a type object (int)'],
    'timedelta builds':
        [['timedelta', '1 day, 0:00:02'], ['Plain', '1 day, 0:00:02'], ['Own', '1 day, 0:00:02'], ['Below', '1 day, 0:00:02']],
    'timedelta called':
        [['timedelta', '1 day, 0:00:02'], ['Plain', '1 day, 0:00:02'], ['Own', '1 day, 0:00:02'], ['Below', '1 day, 0:00:02']],
    'timedelta through super':
        'TypeError: datetime.timedelta.__new__(Other): Other is not a subtype of datetime.timedelta',
    'timedelta is one object':
        [True, True, False, True, 'builtin_function_or_method', '__new__', 'timedelta.__new__', '<built-in method __new__ of type object'],
    'timedelta with too few':
        [['timedelta', '0:00:00'], ['Plain', '0:00:00']],
    'a datetime type of another':
        ['TypeError: datetime.date.__new__(datetime.datetime) is not safe, use datetime.datetime.__new__()', 'TypeError: datetime.datetime.__new__(datetime.date): datetime.date is not a subtype of datetime.datetime', 'TypeError: datetime.time.__new__(datetime.datetime): datetime.datetime is not a subtype of datetime.time'],
    'keywords':
        [['date', '2026-05-06'], ['timedelta', '5:00:00'], ['time', '00:05:00'], ['partial', "TypeError: 'int' object is not iterable"], 'ValueError: zip() argument 2 is shorter than argument 1', 'TypeError: datetime.date.__new__(str): str is not a subtype of datetime.date'],
    'date of a datetime subclass':
        'TypeError: datetime.date.__new__(Stamp) is not safe, use Stamp.__new__()',
    'members by __new__':
        [[(2026, 1, 2), True, True], [(3, 4), True, True], [(2026, 1, 2, 3), True, True], [(1, 2), True, True]],
    'int of no class':
        ['TypeError: int.__new__(): not enough arguments', 'TypeError: int.__new__(X): X is not a type object (int)', 'TypeError: int.__new__(X): X is not a type object (int)', 'TypeError: int.__new__(X): X is not a type object (int)', 'TypeError: int.__new__(X): X is not a type object (NoneType)', 'TypeError: int.__new__(X): X is not a type object (str)', 'TypeError: int.__new__(X): X is not a type object (str)', 'TypeError: int.__new__(X): X is not a type object (int)'],
    'float of no class':
        ['TypeError: float.__new__(): not enough arguments', 'TypeError: float.__new__(X): X is not a type object (int)', 'TypeError: float.__new__(X): X is not a type object (int)', 'TypeError: float.__new__(X): X is not a type object (int)', 'TypeError: float.__new__(X): X is not a type object (NoneType)', 'TypeError: float.__new__(X): X is not a type object (str)', 'TypeError: float.__new__(X): X is not a type object (str)', 'TypeError: float.__new__(X): X is not a type object (int)'],
    'complex of no class':
        ['TypeError: complex.__new__(): not enough arguments', 'TypeError: complex.__new__(X): X is not a type object (int)', 'TypeError: complex.__new__(X): X is not a type object (int)', 'TypeError: complex.__new__(X): X is not a type object (int)', 'TypeError: complex.__new__(X): X is not a type object (NoneType)', 'TypeError: complex.__new__(X): X is not a type object (str)', 'TypeError: complex.__new__(X): X is not a type object (str)', 'TypeError: complex.__new__(X): X is not a type object (int)'],
    'str of no class':
        ['TypeError: str.__new__(): not enough arguments', 'TypeError: str.__new__(X): X is not a type object (int)', 'TypeError: str.__new__(X): X is not a type object (int)', 'TypeError: str.__new__(X): X is not a type object (int)', 'TypeError: str.__new__(X): X is not a type object (NoneType)', 'TypeError: str.__new__(X): X is not a type object (int)', 'TypeError: str.__new__(X): X is not a type object (str)', 'TypeError: str.__new__(X): X is not a type object (int)'],
    'bytes of no class':
        ['TypeError: bytes.__new__(): not enough arguments', 'TypeError: bytes.__new__(X): X is not a type object (int)', 'TypeError: bytes.__new__(X): X is not a type object (int)', 'TypeError: bytes.__new__(X): X is not a type object (int)', 'TypeError: bytes.__new__(X): X is not a type object (NoneType)', 'TypeError: bytes.__new__(X): X is not a type object (bytes)', 'TypeError: bytes.__new__(X): X is not a type object (str)', 'TypeError: bytes.__new__(X): X is not a type object (int)'],
    'bytearray of no class':
        ['TypeError: bytearray.__new__(): not enough arguments', 'TypeError: bytearray.__new__(X): X is not a type object (int)', 'TypeError: bytearray.__new__(X): X is not a type object (int)', 'TypeError: bytearray.__new__(X): X is not a type object (int)', 'TypeError: bytearray.__new__(X): X is not a type object (NoneType)', 'TypeError: bytearray.__new__(X): X is not a type object (bytes)', 'TypeError: bytearray.__new__(X): X is not a type object (str)', 'TypeError: bytearray.__new__(X): X is not a type object (int)'],
    'tuple of no class':
        ['TypeError: tuple.__new__(): not enough arguments', 'TypeError: tuple.__new__(X): X is not a type object (int)', 'TypeError: tuple.__new__(X): X is not a type object (int)', 'TypeError: tuple.__new__(X): X is not a type object (int)', 'TypeError: tuple.__new__(X): X is not a type object (NoneType)', 'TypeError: tuple.__new__(X): X is not a type object (str)', 'TypeError: tuple.__new__(X): X is not a type object (str)', 'TypeError: tuple.__new__(X): X is not a type object (int)'],
    'frozenset of no class':
        ['TypeError: frozenset.__new__(): not enough arguments', 'TypeError: frozenset.__new__(X): X is not a type object (int)', 'TypeError: frozenset.__new__(X): X is not a type object (int)', 'TypeError: frozenset.__new__(X): X is not a type object (int)', 'TypeError: frozenset.__new__(X): X is not a type object (NoneType)', 'TypeError: frozenset.__new__(X): X is not a type object (str)', 'TypeError: frozenset.__new__(X): X is not a type object (str)', 'TypeError: frozenset.__new__(X): X is not a type object (int)'],
    'list of no class':
        ['TypeError: list.__new__(): not enough arguments', 'TypeError: list.__new__(X): X is not a type object (int)', 'TypeError: list.__new__(X): X is not a type object (int)', 'TypeError: list.__new__(X): X is not a type object (int)', 'TypeError: list.__new__(X): X is not a type object (NoneType)', 'TypeError: list.__new__(X): X is not a type object (str)', 'TypeError: list.__new__(X): X is not a type object (str)', 'TypeError: list.__new__(X): X is not a type object (int)'],
    'set of no class':
        ['TypeError: set.__new__(): not enough arguments', 'TypeError: set.__new__(X): X is not a type object (int)', 'TypeError: set.__new__(X): X is not a type object (int)', 'TypeError: set.__new__(X): X is not a type object (int)', 'TypeError: set.__new__(X): X is not a type object (NoneType)', 'TypeError: set.__new__(X): X is not a type object (str)', 'TypeError: set.__new__(X): X is not a type object (str)', 'TypeError: set.__new__(X): X is not a type object (int)'],
    'dict of no class':
        ['TypeError: dict.__new__(): not enough arguments', 'TypeError: dict.__new__(X): X is not a type object (int)', 'TypeError: dict.__new__(X): X is not a type object (int)', 'TypeError: dict.__new__(X): X is not a type object (int)', 'TypeError: dict.__new__(X): X is not a type object (NoneType)', 'TypeError: dict.__new__(X): X is not a type object (dict)', 'TypeError: dict.__new__(X): X is not a type object (str)', 'TypeError: dict.__new__(X): X is not a type object (int)'],
    'bool of no class':
        ['TypeError: bool.__new__(): not enough arguments', 'TypeError: bool.__new__(X): X is not a type object (int)', 'TypeError: bool.__new__(X): X is not a type object (int)', 'TypeError: bool.__new__(X): X is not a type object (int)', 'TypeError: bool.__new__(X): X is not a type object (NoneType)', 'TypeError: bool.__new__(X): X is not a type object (int)', 'TypeError: bool.__new__(X): X is not a type object (str)', 'TypeError: bool.__new__(X): X is not a type object (int)'],
    'bool':
        [False, False, True, False, 'TypeError: bool expected at most 1 argument, got 2', 'TypeError: bool() takes no keyword arguments', 'TypeError: bool.__new__(int): int is not a subtype of bool', 'TypeError: int.__new__(bool) is not safe, use bool.__new__()'],
    'one more argument':
        [255, 'a', b'a', (1+2j), 'TypeError: float expected at most 1 argument, got 2'],
    'too few arguments':
        ["TypeError: function missing required argument 'year' (pos 1)", "TypeError: function missing required argument 'month' (pos 2)", "TypeError: function missing required argument 'day' (pos 3)", "TypeError: function missing required argument 'year' (pos 1)", "TypeError: function missing required argument 'month' (pos 2)", "TypeError: function missing required argument 'day' (pos 3)", "TypeError: type 'partial' takes at least one argument"],
    'too many arguments':
        ['TypeError: tuple expected at most 1 argument, got 2', 'TypeError: float expected at most 1 argument, got 2', 'TypeError: bool expected at most 1 argument, got 2', 'TypeError: frozenset expected at most 1 argument, got 2'],
    'a class of no base':
        ['TypeError: object.__new__(X): X is not a type object (int)', 'TypeError: object.__new__(X): X is not a type object (int)', 'TypeError: object.__new__(): not enough arguments'],
    'copies':
        [['Span', '3 days, 0:00:04'], ['Span', '3 days, 0:00:04'], ['Span', '3 days, 0:00:04'], ['Day', '2026-01-01'], ['timedelta', '6 days, 0:00:08']],
    'enums':
        [7, 'Period.WEEK', True, datetime.date(2027, 1, 1), True],
}

RESULTS = {name: r.get(name) == EXPECTED[name] for name in EXPECTED}
RESULTS['every row has an expected value'] = set(r) == set(EXPECTED)


def mismatches():
    return ['%s: got %r, not %r' % (name, r.get(name), EXPECTED.get(name))
            for name, passed in RESULTS.items() if not passed]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        print('EXPECTED = {')
        for name in r:
            print('    %r:\n        %r,' % (name, r[name]))
        print('}')
        sys.exit()
    for name, passed in RESULTS.items():
        print(('OK   ' if passed else 'FAIL ') + name
              + ('' if passed else '\n     got      %r\n     expected %r'
                 % (r.get(name), EXPECTED.get(name))))
