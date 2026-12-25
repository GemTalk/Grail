"""A built-in type's class methods are classmethod descriptors in its __dict__.

CPython keeps each class method of a type it writes in C as a
classmethod_descriptor in the type's __dict__: ``__class_getitem__`` on the
generic containers, ``__prepare__`` on type, ``_from_flags`` on memoryview,
and the alternate constructors of datetime's date, datetime and time.  pickle
refuses one, inspect.classify_class_attrs reports it as a class method, and
pydoc describes it as an unbound class method of its type.

Grail's entry was a method_descriptor naming a Smalltalk class
(``<method '__class_getitem__' of 'OrderedCollection class' objects>``), a
plain function (every datetime constructor), or missing (dict's
``__class_getitem__``).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import datetime
import inspect
import pickle
import pydoc
import sys
import types

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def call(thunk):
    """repr() of what thunk answers, or its error."""
    try:
        return repr(thunk())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


ENTRIES = [
    (BaseExceptionGroup, '__class_getitem__'),
    (types.AsyncGeneratorType, '__class_getitem__'),
    (classmethod, '__class_getitem__'),
    (types.CoroutineType, '__class_getitem__'),
    (dict, '__class_getitem__'),
    (enumerate, '__class_getitem__'),
    (frozenset, '__class_getitem__'),
    (types.GeneratorType, '__class_getitem__'),
    (list, '__class_getitem__'),
    (types.MappingProxyType, '__class_getitem__'),
    (memoryview, '__class_getitem__'),
    (memoryview, '_from_flags'),
    (set, '__class_getitem__'),
    (staticmethod, '__class_getitem__'),
    (tuple, '__class_getitem__'),
    (type, '__prepare__'),
    (datetime.date, 'fromisocalendar'),
    (datetime.date, 'fromisoformat'),
    (datetime.date, 'fromordinal'),
    (datetime.date, 'fromtimestamp'),
    (datetime.date, 'strptime'),
    (datetime.date, 'today'),
    (datetime.datetime, 'combine'),
    (datetime.datetime, 'fromisoformat'),
    (datetime.datetime, 'fromtimestamp'),
    (datetime.datetime, 'now'),
    (datetime.datetime, 'strptime'),
    (datetime.datetime, 'utcfromtimestamp'),
    (datetime.datetime, 'utcnow'),
    (datetime.time, 'fromisoformat'),
    (datetime.time, 'strptime'),
]

for T, n in ENTRIES:
    key = '%s.%s' % (T.__qualname__, n)
    v = T.__dict__.get(n)
    r[key + ': type'] = type(v).__name__
    r[key + ': repr'] = err(lambda: repr(v))
    r[key + ': __name__, __qualname__'] = err(lambda: (v.__name__, v.__qualname__))
    r[key + ': __objclass__ is T'] = err(lambda: v.__objclass__ is T)
    r[key + ': pickle'] = err(lambda: pickle.dumps(v) and 'pickled')
    r[key + ': kind'] = [a.kind for a in inspect.classify_class_attrs(T) if a.name == n]

# Called directly, through __get__, and through __get__ with a subclass.
r['dict.__class_getitem__(dict, int)'] = call(lambda: vars(dict)['__class_getitem__'](dict, int))
r['list.__class_getitem__.__get__(None, list)(int)'] = call(
    lambda: vars(list)['__class_getitem__'].__get__(None, list)(int))
r['set.__class_getitem__(set, int)'] = call(lambda: vars(set)['__class_getitem__'](set, int))
r['tuple.__class_getitem__(tuple, int)'] = call(lambda: vars(tuple)['__class_getitem__'](tuple, int))
r['frozenset.__class_getitem__(frozenset, str)'] = call(
    lambda: vars(frozenset)['__class_getitem__'](frozenset, str))
r['enumerate.__class_getitem__(enumerate, int)'] = call(
    lambda: vars(enumerate)['__class_getitem__'](enumerate, int))


class L(list):
    pass


r['list.__class_getitem__(L, int) == L[int]'] = err(lambda: vars(list)['__class_getitem__'](L, int) == L[int])
r['list.__class_getitem__(int, int)'] = call(lambda: vars(list)['__class_getitem__'](int, int))
r['list.__class_getitem__()'] = call(lambda: vars(list)['__class_getitem__']())
r['type.__prepare__(type, "X", ())'] = call(lambda: vars(type)['__prepare__'](type, 'X', ()))
d = datetime.date
r['date.fromordinal(date, 1)'] = call(lambda: vars(d)['fromordinal'](d, 1))
r['date.fromisoformat.__get__(None, date)("2020-02-03")'] = call(
    lambda: vars(d)['fromisoformat'].__get__(None, d)('2020-02-03'))
r['date.fromisocalendar(date, 2020, 1, 1)'] = call(lambda: vars(d)['fromisocalendar'](d, 2020, 1, 1))
r['type(date.today(date))'] = call(lambda: type(vars(d)['today'](d)).__name__)
dt = datetime.datetime
r['datetime.combine(datetime, date, time)'] = call(
    lambda: vars(dt)['combine'](dt, datetime.date(2020, 1, 2), datetime.time(3, 4)))
r['datetime.fromisoformat(datetime, "2020-01-02T03:04")'] = call(
    lambda: vars(dt)['fromisoformat'](dt, '2020-01-02T03:04'))
r['type(datetime.now(datetime))'] = call(lambda: type(vars(dt)['now'](dt)).__name__)
r['datetime.strptime(datetime, "2020", "%Y")'] = call(lambda: vars(dt)['strptime'](dt, '2020', '%Y'))
r['datetime.now(date)'] = call(lambda: vars(dt)['now'](d))
r['time.fromisoformat(time, "03:04")'] = call(lambda: vars(datetime.time)['fromisoformat'](datetime.time, '03:04'))

# The class methods every type already had are unchanged.
r['dict.fromkeys(dict, "ab")'] = call(lambda: vars(dict)['fromkeys'](dict, 'ab'))
r['type(vars(int)["from_bytes"])'] = type(vars(int)['from_bytes']).__name__
r['type(vars(str)["maketrans"])'] = type(vars(str)['maketrans']).__name__

# Types CPython gives no __class_getitem__ of their own still have none.
for T in (int, str, bytes, float, object, range):
    r['%s: __class_getitem__ in __dict__' % T.__name__] = '__class_getitem__' in vars(T)


def summary(o):
    return pydoc.plain(pydoc.render_doc(o)).split('\n')[2]


r['pydoc dict.__class_getitem__'] = err(lambda: summary(dict.__dict__['__class_getitem__']))
r['pydoc list.__class_getitem__'] = err(lambda: summary(list.__dict__['__class_getitem__']))
r['pydoc type.__prepare__'] = err(lambda: summary(type.__dict__['__prepare__']))

EXPECTED = {
    'BaseExceptionGroup.__class_getitem__: type': 'classmethod_descriptor',
    'BaseExceptionGroup.__class_getitem__: repr': "<method '__class_getitem__' of 'BaseExceptionGroup' objects>",
    'BaseExceptionGroup.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'BaseExceptionGroup.__class_getitem__'),
    'BaseExceptionGroup.__class_getitem__: __objclass__ is T': True,
    'BaseExceptionGroup.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'BaseExceptionGroup.__class_getitem__: kind': ['class method'],
    'async_generator.__class_getitem__: type': 'classmethod_descriptor',
    'async_generator.__class_getitem__: repr': "<method '__class_getitem__' of 'async_generator' objects>",
    'async_generator.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'async_generator.__class_getitem__'),
    'async_generator.__class_getitem__: __objclass__ is T': True,
    'async_generator.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'async_generator.__class_getitem__: kind': ['class method'],
    'classmethod.__class_getitem__: type': 'classmethod_descriptor',
    'classmethod.__class_getitem__: repr': "<method '__class_getitem__' of 'classmethod' objects>",
    'classmethod.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'classmethod.__class_getitem__'),
    'classmethod.__class_getitem__: __objclass__ is T': True,
    'classmethod.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'classmethod.__class_getitem__: kind': ['class method'],
    'coroutine.__class_getitem__: type': 'classmethod_descriptor',
    'coroutine.__class_getitem__: repr': "<method '__class_getitem__' of 'coroutine' objects>",
    'coroutine.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'coroutine.__class_getitem__'),
    'coroutine.__class_getitem__: __objclass__ is T': True,
    'coroutine.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'coroutine.__class_getitem__: kind': ['class method'],
    'dict.__class_getitem__: type': 'classmethod_descriptor',
    'dict.__class_getitem__: repr': "<method '__class_getitem__' of 'dict' objects>",
    'dict.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'dict.__class_getitem__'),
    'dict.__class_getitem__: __objclass__ is T': True,
    'dict.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'dict.__class_getitem__: kind': ['class method'],
    'enumerate.__class_getitem__: type': 'classmethod_descriptor',
    'enumerate.__class_getitem__: repr': "<method '__class_getitem__' of 'enumerate' objects>",
    'enumerate.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'enumerate.__class_getitem__'),
    'enumerate.__class_getitem__: __objclass__ is T': True,
    'enumerate.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'enumerate.__class_getitem__: kind': ['class method'],
    'frozenset.__class_getitem__: type': 'classmethod_descriptor',
    'frozenset.__class_getitem__: repr': "<method '__class_getitem__' of 'frozenset' objects>",
    'frozenset.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'frozenset.__class_getitem__'),
    'frozenset.__class_getitem__: __objclass__ is T': True,
    'frozenset.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'frozenset.__class_getitem__: kind': ['class method'],
    'generator.__class_getitem__: type': 'classmethod_descriptor',
    'generator.__class_getitem__: repr': "<method '__class_getitem__' of 'generator' objects>",
    'generator.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'generator.__class_getitem__'),
    'generator.__class_getitem__: __objclass__ is T': True,
    'generator.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'generator.__class_getitem__: kind': ['class method'],
    'list.__class_getitem__: type': 'classmethod_descriptor',
    'list.__class_getitem__: repr': "<method '__class_getitem__' of 'list' objects>",
    'list.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'list.__class_getitem__'),
    'list.__class_getitem__: __objclass__ is T': True,
    'list.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'list.__class_getitem__: kind': ['class method'],
    'mappingproxy.__class_getitem__: type': 'classmethod_descriptor',
    'mappingproxy.__class_getitem__: repr': "<method '__class_getitem__' of 'mappingproxy' objects>",
    'mappingproxy.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'mappingproxy.__class_getitem__'),
    'mappingproxy.__class_getitem__: __objclass__ is T': True,
    'mappingproxy.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'mappingproxy.__class_getitem__: kind': ['class method'],
    'memoryview.__class_getitem__: type': 'classmethod_descriptor',
    'memoryview.__class_getitem__: repr': "<method '__class_getitem__' of 'memoryview' objects>",
    'memoryview.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'memoryview.__class_getitem__'),
    'memoryview.__class_getitem__: __objclass__ is T': True,
    'memoryview.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'memoryview.__class_getitem__: kind': ['class method'],
    'memoryview._from_flags: type': 'classmethod_descriptor',
    'memoryview._from_flags: repr': "<method '_from_flags' of 'memoryview' objects>",
    'memoryview._from_flags: __name__, __qualname__': ('_from_flags', 'memoryview._from_flags'),
    'memoryview._from_flags: __objclass__ is T': True,
    'memoryview._from_flags: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'memoryview._from_flags: kind': ['class method'],
    'set.__class_getitem__: type': 'classmethod_descriptor',
    'set.__class_getitem__: repr': "<method '__class_getitem__' of 'set' objects>",
    'set.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'set.__class_getitem__'),
    'set.__class_getitem__: __objclass__ is T': True,
    'set.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'set.__class_getitem__: kind': ['class method'],
    'staticmethod.__class_getitem__: type': 'classmethod_descriptor',
    'staticmethod.__class_getitem__: repr': "<method '__class_getitem__' of 'staticmethod' objects>",
    'staticmethod.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'staticmethod.__class_getitem__'),
    'staticmethod.__class_getitem__: __objclass__ is T': True,
    'staticmethod.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'staticmethod.__class_getitem__: kind': ['class method'],
    'tuple.__class_getitem__: type': 'classmethod_descriptor',
    'tuple.__class_getitem__: repr': "<method '__class_getitem__' of 'tuple' objects>",
    'tuple.__class_getitem__: __name__, __qualname__': ('__class_getitem__', 'tuple.__class_getitem__'),
    'tuple.__class_getitem__: __objclass__ is T': True,
    'tuple.__class_getitem__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'tuple.__class_getitem__: kind': ['class method'],
    'type.__prepare__: type': 'classmethod_descriptor',
    'type.__prepare__: repr': "<method '__prepare__' of 'type' objects>",
    'type.__prepare__: __name__, __qualname__': ('__prepare__', 'type.__prepare__'),
    'type.__prepare__: __objclass__ is T': True,
    'type.__prepare__: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'type.__prepare__: kind': ['class method'],
    'date.fromisocalendar: type': 'classmethod_descriptor',
    'date.fromisocalendar: repr': "<method 'fromisocalendar' of 'datetime.date' objects>",
    'date.fromisocalendar: __name__, __qualname__': ('fromisocalendar', 'date.fromisocalendar'),
    'date.fromisocalendar: __objclass__ is T': True,
    'date.fromisocalendar: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'date.fromisocalendar: kind': ['class method'],
    'date.fromisoformat: type': 'classmethod_descriptor',
    'date.fromisoformat: repr': "<method 'fromisoformat' of 'datetime.date' objects>",
    'date.fromisoformat: __name__, __qualname__': ('fromisoformat', 'date.fromisoformat'),
    'date.fromisoformat: __objclass__ is T': True,
    'date.fromisoformat: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'date.fromisoformat: kind': ['class method'],
    'date.fromordinal: type': 'classmethod_descriptor',
    'date.fromordinal: repr': "<method 'fromordinal' of 'datetime.date' objects>",
    'date.fromordinal: __name__, __qualname__': ('fromordinal', 'date.fromordinal'),
    'date.fromordinal: __objclass__ is T': True,
    'date.fromordinal: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'date.fromordinal: kind': ['class method'],
    'date.fromtimestamp: type': 'classmethod_descriptor',
    'date.fromtimestamp: repr': "<method 'fromtimestamp' of 'datetime.date' objects>",
    'date.fromtimestamp: __name__, __qualname__': ('fromtimestamp', 'date.fromtimestamp'),
    'date.fromtimestamp: __objclass__ is T': True,
    'date.fromtimestamp: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'date.fromtimestamp: kind': ['class method'],
    'date.strptime: type': 'classmethod_descriptor',
    'date.strptime: repr': "<method 'strptime' of 'datetime.date' objects>",
    'date.strptime: __name__, __qualname__': ('strptime', 'date.strptime'),
    'date.strptime: __objclass__ is T': True,
    'date.strptime: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'date.strptime: kind': ['class method'],
    'date.today: type': 'classmethod_descriptor',
    'date.today: repr': "<method 'today' of 'datetime.date' objects>",
    'date.today: __name__, __qualname__': ('today', 'date.today'),
    'date.today: __objclass__ is T': True,
    'date.today: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'date.today: kind': ['class method'],
    'datetime.combine: type': 'classmethod_descriptor',
    'datetime.combine: repr': "<method 'combine' of 'datetime.datetime' objects>",
    'datetime.combine: __name__, __qualname__': ('combine', 'datetime.combine'),
    'datetime.combine: __objclass__ is T': True,
    'datetime.combine: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'datetime.combine: kind': ['class method'],
    'datetime.fromisoformat: type': 'classmethod_descriptor',
    'datetime.fromisoformat: repr': "<method 'fromisoformat' of 'datetime.datetime' objects>",
    'datetime.fromisoformat: __name__, __qualname__': ('fromisoformat', 'datetime.fromisoformat'),
    'datetime.fromisoformat: __objclass__ is T': True,
    'datetime.fromisoformat: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'datetime.fromisoformat: kind': ['class method'],
    'datetime.fromtimestamp: type': 'classmethod_descriptor',
    'datetime.fromtimestamp: repr': "<method 'fromtimestamp' of 'datetime.datetime' objects>",
    'datetime.fromtimestamp: __name__, __qualname__': ('fromtimestamp', 'datetime.fromtimestamp'),
    'datetime.fromtimestamp: __objclass__ is T': True,
    'datetime.fromtimestamp: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'datetime.fromtimestamp: kind': ['class method'],
    'datetime.now: type': 'classmethod_descriptor',
    'datetime.now: repr': "<method 'now' of 'datetime.datetime' objects>",
    'datetime.now: __name__, __qualname__': ('now', 'datetime.now'),
    'datetime.now: __objclass__ is T': True,
    'datetime.now: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'datetime.now: kind': ['class method'],
    'datetime.strptime: type': 'classmethod_descriptor',
    'datetime.strptime: repr': "<method 'strptime' of 'datetime.datetime' objects>",
    'datetime.strptime: __name__, __qualname__': ('strptime', 'datetime.strptime'),
    'datetime.strptime: __objclass__ is T': True,
    'datetime.strptime: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'datetime.strptime: kind': ['class method'],
    'datetime.utcfromtimestamp: type': 'classmethod_descriptor',
    'datetime.utcfromtimestamp: repr': "<method 'utcfromtimestamp' of 'datetime.datetime' objects>",
    'datetime.utcfromtimestamp: __name__, __qualname__': ('utcfromtimestamp', 'datetime.utcfromtimestamp'),
    'datetime.utcfromtimestamp: __objclass__ is T': True,
    'datetime.utcfromtimestamp: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'datetime.utcfromtimestamp: kind': ['class method'],
    'datetime.utcnow: type': 'classmethod_descriptor',
    'datetime.utcnow: repr': "<method 'utcnow' of 'datetime.datetime' objects>",
    'datetime.utcnow: __name__, __qualname__': ('utcnow', 'datetime.utcnow'),
    'datetime.utcnow: __objclass__ is T': True,
    'datetime.utcnow: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'datetime.utcnow: kind': ['class method'],
    'time.fromisoformat: type': 'classmethod_descriptor',
    'time.fromisoformat: repr': "<method 'fromisoformat' of 'datetime.time' objects>",
    'time.fromisoformat: __name__, __qualname__': ('fromisoformat', 'time.fromisoformat'),
    'time.fromisoformat: __objclass__ is T': True,
    'time.fromisoformat: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'time.fromisoformat: kind': ['class method'],
    'time.strptime: type': 'classmethod_descriptor',
    'time.strptime: repr': "<method 'strptime' of 'datetime.time' objects>",
    'time.strptime: __name__, __qualname__': ('strptime', 'time.strptime'),
    'time.strptime: __objclass__ is T': True,
    'time.strptime: pickle': "TypeError: cannot pickle 'classmethod_descriptor' object",
    'time.strptime: kind': ['class method'],
    'dict.__class_getitem__(dict, int)': 'dict[int]',
    'list.__class_getitem__.__get__(None, list)(int)': 'list[int]',
    'set.__class_getitem__(set, int)': 'set[int]',
    'tuple.__class_getitem__(tuple, int)': 'tuple[int]',
    'frozenset.__class_getitem__(frozenset, str)': 'frozenset[str]',
    'enumerate.__class_getitem__(enumerate, int)': 'enumerate[int]',
    'list.__class_getitem__(L, int) == L[int]': True,
    'list.__class_getitem__(int, int)': "TypeError: descriptor '__class_getitem__' requires a subtype of 'list' but received 'int'",
    'list.__class_getitem__()': "TypeError: descriptor '__class_getitem__' of 'list' object needs an argument",
    'type.__prepare__(type, "X", ())': '{}',
    'date.fromordinal(date, 1)': 'datetime.date(1, 1, 1)',
    'date.fromisoformat.__get__(None, date)("2020-02-03")': 'datetime.date(2020, 2, 3)',
    'date.fromisocalendar(date, 2020, 1, 1)': 'datetime.date(2019, 12, 30)',
    'type(date.today(date))': "'date'",
    'datetime.combine(datetime, date, time)': 'datetime.datetime(2020, 1, 2, 3, 4)',
    'datetime.fromisoformat(datetime, "2020-01-02T03:04")': 'datetime.datetime(2020, 1, 2, 3, 4)',
    'type(datetime.now(datetime))': "'datetime'",
    'datetime.strptime(datetime, "2020", "%Y")': 'datetime.datetime(2020, 1, 1, 0, 0)',
    'datetime.now(date)': "TypeError: descriptor 'now' requires a subtype of 'datetime.datetime' but received 'datetime.date'",
    'time.fromisoformat(time, "03:04")': 'datetime.time(3, 4)',
    'dict.fromkeys(dict, "ab")': "{'a': None, 'b': None}",
    'type(vars(int)["from_bytes"])': 'classmethod_descriptor',
    'type(vars(str)["maketrans"])': 'staticmethod',
    'int: __class_getitem__ in __dict__': False,
    'str: __class_getitem__ in __dict__': False,
    'bytes: __class_getitem__ in __dict__': False,
    'float: __class_getitem__ in __dict__': False,
    'object: __class_getitem__ in __dict__': False,
    'range: __class_getitem__ in __dict__': False,
    'pydoc dict.__class_getitem__': '__class_getitem__(type, object, /) unbound builtins.dict method',
    'pydoc list.__class_getitem__': '__class_getitem__(type, object, /) unbound builtins.list method',
    'pydoc type.__prepare__': '__prepare__(cls, name, bases, /, **kwds) unbound builtins.type method',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)
