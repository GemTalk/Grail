"""``vars(x)'' is ``x.__dict__'', and every instance of a class that Python code
made from a built-in type has one (#3892).

vars() refused an instance of a subclass of int, float, str, bytes, bytearray,
set or frozenset.  An instance of a subclass of date, zip, map, property,
weakref.ref and others stored attributes but had no __dict__, and dir() did not
list them.  And vars() of an instance of a built-in type itself, which has no
__dict__, listed Grail's own fields of it.

EXPECTED is CPython 3.14's answers.  Run this file to compare, or with --emit to
print them.
"""

import array
import collections
import copy
import datetime
import functools
import io
import itertools
import pickle
import struct
import sys
import threading
import types
import weakref

r = {}


def func(*args):
    return args


class Target:
    pass


target = Target()

TYPES = {
    'int': (int, (3,)), 'float': (float, (3.5,)), 'complex': (complex, (1,)),
    'str': (str, ('ab',)), 'bytes': (bytes, (b'ab',)), 'bytearray': (bytearray, (b'ab',)),
    'list': (list, ([1],)), 'tuple': (tuple, ([1],)), 'dict': (dict, ({1: 2},)),
    'set': (set, ([1],)), 'frozenset': (frozenset, ([1],)), 'object': (object, ()),
    'property': (property, (func,)), 'enumerate': (enumerate, ([1],)), 'zip': (zip, ([1],)),
    'map': (map, (func, [1])), 'filter': (filter, (None, [1])),
    'date': (datetime.date, (2020, 1, 2)), 'time': (datetime.time, (1, 2)),
    'datetime': (datetime.datetime, (2020, 1, 2)), 'timedelta': (datetime.timedelta, (1,)),
    'tzinfo': (datetime.tzinfo, ()), 'deque': (collections.deque, ([1],)),
    'defaultdict': (collections.defaultdict, (int,)), 'count': (itertools.count, ()),
    'chain': (itertools.chain, ()), 'cycle': (itertools.cycle, ([],)),
    'repeat': (itertools.repeat, (1,)), 'islice': (itertools.islice, ([], 1)),
    'array': (array.array, ('i', [1])), 'ref': (weakref.ref, (target,)),
    'Struct': (struct.Struct, ('i',)),
}
# The types whose own instances have a __dict__, or whose __slots__ = ()
# subclasses keep one.
WITH_DICT = {
    'partial': (functools.partial, (func, 1)), 'Exception': (Exception, ('a',)),
    'local': (threading.local, ()), 'SimpleNamespace': (types.SimpleNamespace, ()),
    'StringIO': (io.StringIO, ('a',)),
}


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def plain(f):
    """A copy of the mapping f answers, or its error."""
    answer = outcome(f)
    return answer if isinstance(answer, str) else dict(answer)


def checks(cls, args):
    x = cls(*args)
    rows = [plain(lambda: x.__dict__), plain(lambda: vars(x))]
    x.extra = 7
    rows += [plain(lambda: x.__dict__), plain(lambda: vars(x)),
             outcome(lambda: getattr(x, '__dict__')['extra']), hasattr(x, '__dict__')]

    def through_vars():
        vars(x)['other'] = 8
        return x.other

    def through_dict():
        x.__dict__['third'] = 9
        return x.third
    rows += [outcome(through_vars), outcome(through_dict),
             [name for name in ('extra', 'other', 'third') if name in dir(x)]]
    del x.extra
    rows.append(plain(lambda: vars(x)))
    return rows


for name, (base, args) in list(TYPES.items()) + list(WITH_DICT.items()):
    class Statement(base):
        pass
    r['class C(%s)' % name] = checks(Statement, args)
    r["type('C', (%s,), {})" % name] = checks(type('C', (base,), {}), args)

for name, (base, args) in TYPES.items():
    class Slotted(base):
        __slots__ = ()
    r['%s with __slots__ = ()' % name] = [
        plain(lambda: vars(Slotted(*args))), hasattr(Slotted(*args), '__dict__')]
    r['%s itself' % name] = [plain(lambda: vars(base(*args))), hasattr(base(*args), '__dict__')]

r['None, True and a function'] = [
    plain(lambda: vars(None)), plain(lambda: vars(True)), plain(lambda: vars(func)),
    plain(lambda: vars(len)), plain(lambda: vars(iter([]))), plain(lambda: vars(...))]


class Answers:
    __dict__ = property(lambda self: {'a': 2})


class Refuses:
    @property
    def __dict__(self):
        raise AttributeError('mine')


class Breaks:
    @property
    def __dict__(self):
        raise ValueError('mine')


class IntAnswers(int):
    @property
    def __dict__(self):
        return {'a': 3}


r['a __dict__ property'] = [plain(lambda: vars(Answers())), plain(lambda: vars(Refuses())),
                            plain(lambda: vars(Breaks())), plain(lambda: vars(IntAnswers(1)))]


class Day(datetime.date):
    pass


class Number(int):
    pass


class Grand(Number):
    pass


class Called(functools.partial):
    pass


day = Day(2020, 1, 2)
day.note = ['n']
number = Number(5)
number.note = ['n']
grand = Grand(6)
grand.note = 1
called = Called(func, 1)
called.note = 2
r['copies'] = [
    vars(copy.copy(number)), vars(copy.deepcopy(number)), vars(pickle.loads(pickle.dumps(number))),
    vars(grand), str(day), str(copy.copy(day)), str(pickle.loads(pickle.dumps(day))),
    vars(copy.copy(called)), copy.copy(called)(3), vars(pickle.loads(pickle.dumps(called)))]


def update(x):
    vars(x).update(name='n', size=2)
    return x.name, x.size, sorted(vars(x))


r['update through vars()'] = [update(Number(1)), update(Day(2021, 1, 1)), update(Called(func))]


def native_classes():
    """Classes that CPython writes in Python and Grail does not, and built-in
    types whose instances have no __dict__."""
    import importlib.util
    import warnings
    import zlib

    class C:
        partial = functools.partialmethod(func, 1, a=2)

        @functools.singledispatchmethod
        def single(self, x):
            pass

    def names(x, *wanted):
        return [n in vars(x) and vars(x)[n] is getattr(x, n) for n in wanted]

    async def coroutine():
        pass

    def refused(x):
        try:
            return sorted(vars(x))
        except TypeError as e:
            return str(e), hasattr(x, '__dict__')

    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        warnings.warn('text')
    message = vars(caught[0])
    started = coroutine()
    r['a partialmethod'] = names(C.__dict__['partial'], 'func', 'args', 'keywords')
    r['a singledispatchmethod'] = names(C.__dict__['single'], 'func', 'dispatcher')
    r['a bound singledispatchmethod'] = type(vars(C().single)) is type(vars(C()))
    r['a module spec'] = names(importlib.util.find_spec('string'), 'name', 'loader', 'origin',
                               'loader_state', 'submodule_search_locations')
    r['a caught warning'] = [list(message)[:7], message['_category_name'], str(message['message']),
                             message['category'] is UserWarning, message['source']]
    r['no __dict__'] = [refused(x for x in []), refused(started), refused(zlib.decompressobj())]
    started.close()


native_classes()

EXPECTED = {
    'a partialmethod': [True] * 3,
    'a singledispatchmethod': [True] * 2,
    'a bound singledispatchmethod': True,
    'a module spec': [True] * 5,
    'a caught warning': [['message', 'category', 'filename', 'lineno', 'file', 'line', 'source'],
                         'UserWarning', 'text', True, None],
    'no __dict__': [('vars() argument must have __dict__ attribute', False)] * 3,
    'class C(int)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (int,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(float)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (float,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(complex)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (complex,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(str)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (str,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(bytes)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (bytes,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(bytearray)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (bytearray,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(list)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (list,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(tuple)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (tuple,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(dict)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (dict,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(set)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (set,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(frozenset)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (frozenset,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(object)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (object,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(property)':
        [{'__doc__': None}, {'__doc__': None}, {'__doc__': None, 'extra': 7}, {'__doc__': None, 'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'__doc__': None, 'other': 8, 'third': 9}],
    "type('C', (property,), {})":
        [{'__doc__': None}, {'__doc__': None}, {'__doc__': None, 'extra': 7}, {'__doc__': None, 'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'__doc__': None, 'other': 8, 'third': 9}],
    'class C(enumerate)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (enumerate,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(zip)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (zip,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(map)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (map,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(filter)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (filter,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(date)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (date,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(time)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (time,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(datetime)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (datetime,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(timedelta)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (timedelta,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(tzinfo)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (tzinfo,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(deque)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (deque,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(defaultdict)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (defaultdict,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(count)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (count,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(chain)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (chain,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(cycle)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (cycle,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(repeat)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (repeat,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(islice)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (islice,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(array)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (array,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(ref)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (ref,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(Struct)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (Struct,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(partial)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (partial,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(Exception)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (Exception,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(local)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (local,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(SimpleNamespace)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (SimpleNamespace,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'class C(StringIO)':
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    "type('C', (StringIO,), {})":
        [{}, {}, {'extra': 7}, {'extra': 7}, 7, True, 8, 9, ['extra', 'other', 'third'], {'other': 8, 'third': 9}],
    'int with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'int itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'float with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'float itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'complex with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'complex itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'str with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'str itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'bytes with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'bytes itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'bytearray with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'bytearray itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'list with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'list itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'tuple with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'tuple itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'dict with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'dict itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'set with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'set itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'frozenset with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'frozenset itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'object with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'object itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'property with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'property itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'enumerate with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'enumerate itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'zip with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'zip itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'map with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'map itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'filter with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'filter itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'date with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'date itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'time with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'time itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'datetime with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'datetime itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'timedelta with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'timedelta itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'tzinfo with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'tzinfo itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'deque with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'deque itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'defaultdict with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'defaultdict itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'count with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'count itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'chain with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'chain itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'cycle with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'cycle itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'repeat with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'repeat itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'islice with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'islice itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'array with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'array itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'ref with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'ref itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'Struct with __slots__ = ()':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'Struct itself':
        ['TypeError: vars() argument must have __dict__ attribute', False],
    'None, True and a function':
        ['TypeError: vars() argument must have __dict__ attribute', 'TypeError: vars() argument must have __dict__ attribute', {}, 'TypeError: vars() argument must have __dict__ attribute', 'TypeError: vars() argument must have __dict__ attribute', 'TypeError: vars() argument must have __dict__ attribute'],
    'a __dict__ property':
        [{'a': 2}, 'TypeError: vars() argument must have __dict__ attribute', 'ValueError: mine', {'a': 3}],
    'copies':
        [{'note': ['n']}, {'note': ['n']}, {'note': ['n']}, {'note': 1}, '2020-01-02', '2020-01-02', '2020-01-02', {'note': 2}, (1, 3), {'note': 2}],
    'update through vars()':
        [('n', 2, ['name', 'size']), ('n', 2, ['name', 'size']), ('n', 2, ['name', 'size'])],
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
