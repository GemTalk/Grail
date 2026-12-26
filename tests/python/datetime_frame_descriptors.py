"""datetime's fields and a frame's computed fields read off the class as
CPython's member and getset descriptors.

``timedelta.days``, ``.seconds`` and ``.microseconds`` are PyMemberDefs in
CPython's _datetime, and date's ``year``, ``month`` and ``day``, and time's
and datetime's ``hour`` to ``fold``, are PyGetSetDefs.  A frame's
``f_locals``, ``f_lineno``, ``f_globals`` and ``f_back`` are getsets too.  A
class read answers a ``member_descriptor`` or ``getset_descriptor``, which is
data; Grail answered a function for the datetime types and a
``method_descriptor`` for the frame, which inspect calls routines.
test_inspect's test_excluding_predicates checks ``type(tb.tb_frame).f_locals``
with isgetsetdescriptor and ``datetime.timedelta.days`` with
ismemberdescriptor, and that no other predicate answers True.

Each type's ``__dict__`` holds its own, and a type that inherits one reads its
base's: ``datetime.year is date.year``, while time and datetime each have
their own ``hour``.  Instance reads, a Python subclass, a subclass property
that shadows a field, and copy and pickle are checked as CONTROLS, already
right and kept that way.

A store through the member descriptor goes to the instance's own store,
which took it: ``timedelta.days.__set__(td, 9)`` rewrote the duration.  The
fields now refuse a store and a delete in CPython's words, ``readonly
attribute`` for timedelta's members and ``attribute 'year' of
'datetime.date' objects is not writable`` for the getters, and the
descriptors name a C type as CPython does, by module: ``<member 'days' of
'datetime.timedelta' objects>``.  A Python subclass's own property for one of
the names takes the store, as in CPython; a plain subclass refuses it.

Not checked, because Grail implements them as stored attributes with no
method for a class read to find: the frame's other fields (f_code, f_lasti,
f_trace, ...) and the traceback's.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import copy
import datetime
import inspect
import pickle
import pydoc
import sys
import types

PREDICATES = [
    'isabstract', 'isasyncgen', 'isasyncgenfunction', 'isbuiltin', 'isclass',
    'iscode', 'iscoroutine', 'iscoroutinefunction', 'isdatadescriptor',
    'isframe', 'isfunction', 'isgenerator', 'isgeneratorfunction',
    'isgetsetdescriptor', 'ismemberdescriptor', 'ismethod',
    'ismethoddescriptor', 'ismethodwrapper', 'ismodule', 'isroutine',
    'istraceback',
]

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def entry(cls, name):
    def describe():
        d = cls.__dict__[name]
        return [type(d).__name__, d is getattr(cls, name),
                d.__objclass__ is cls, d.__name__, d.__qualname__, d.__doc__,
                repr(d)]
    return outcome(describe)


def predicates(o):
    """The inspect predicates that answer True for o."""
    return [p for p in PREDICATES if getattr(inspect, p)(o)]


def summary_line(o):
    # test_pydoc's TestDescriptions._get_summary_line.
    return pydoc.plain(pydoc.render_doc(o)).split('\n')[2]


def home(cls, names):
    return sorted((a.name, a.kind, a.defining_class.__name__)
                  for a in inspect.classify_class_attrs(cls) if a.name in names)


def a_frame():
    return sys._getframe()


def caller():
    return a_frame()


FRAME = type(sys._getframe())
FRAME_NAMES = ['f_back', 'f_locals', 'f_lineno', 'f_globals']

# Each type's own entries.
r['entries of timedelta'] = [
    entry(datetime.timedelta, n) for n in ('days', 'seconds', 'microseconds')]
r['entries of date'] = [
    entry(datetime.date, n) for n in ('year', 'month', 'day')]
r['entries of time'] = [
    entry(datetime.time, n)
    for n in ('hour', 'minute', 'second', 'microsecond', 'tzinfo', 'fold')]
r['entries of datetime'] = [
    entry(datetime.datetime, n)
    for n in ('hour', 'minute', 'second', 'microsecond', 'tzinfo', 'fold')]
r['entries of frame'] = [entry(FRAME, n) for n in FRAME_NAMES]

# Inherited, or a type's own.
r['datetime reads date\'s year, month and day'] = [
    [datetime.datetime.__dict__.get(n) is None,
     getattr(datetime.datetime, n) is getattr(datetime.date, n),
     outcome(lambda: getattr(datetime.datetime, n).__objclass__.__name__)]
    for n in ('year', 'month', 'day')]
r['time and datetime each have their own hour'] = [
    datetime.datetime.hour is datetime.time.hour,
    outcome(lambda: datetime.datetime.hour.__objclass__.__name__),
    outcome(lambda: datetime.time.hour.__objclass__.__name__)]

# test_excluding_predicates: one predicate each, and no other.
r['predicates: timedelta.days'] = predicates(datetime.timedelta.days)
r['predicates: date.year'] = predicates(datetime.date.year)
r['predicates: datetime.hour'] = predicates(datetime.datetime.hour)
r['predicates: type(frame).f_locals'] = predicates(FRAME.f_locals)
r['predicates: type(frame).f_back'] = predicates(FRAME.f_back)
r['the types module names them'] = [
    type(datetime.timedelta.days) is types.MemberDescriptorType,
    type(datetime.date.year) is types.GetSetDescriptorType,
    type(FRAME.f_locals) is types.GetSetDescriptorType]

# Through the descriptor.
td = datetime.timedelta(3, 4, 5)
d = datetime.date(2024, 2, 29)
t = datetime.time(1, 2, 3, 4)
dt = datetime.datetime(2024, 2, 29, 5, 6, 7, 8)
r['get through the descriptor'] = [
    outcome(lambda: datetime.timedelta.days.__get__(td)),
    outcome(lambda: datetime.timedelta.seconds.__get__(td, datetime.timedelta)),
    outcome(lambda: datetime.timedelta.microseconds.__get__(td)),
    outcome(lambda: datetime.timedelta.days.__get__(None, datetime.timedelta)
            is datetime.timedelta.days),
    outcome(lambda: datetime.date.year.__get__(d)),
    outcome(lambda: datetime.date.year.__get__(dt)),
    outcome(lambda: datetime.time.minute.__get__(t)),
    outcome(lambda: datetime.datetime.minute.__get__(dt)),
    outcome(lambda: datetime.datetime.tzinfo.__get__(dt)),
]
r['set through the descriptor'] = [
    outcome(lambda: datetime.timedelta.days.__set__(td, 9)),
    outcome(lambda: datetime.date.year.__set__(d, 2000)),
    outcome(lambda: datetime.time.hour.__set__(t, 5)),
    td.days, d.year, t.hour,
]
r['a descriptor refuses another type'] = [
    outcome(lambda: datetime.timedelta.days.__get__(5)),
    outcome(lambda: datetime.time.hour.__get__(d)),
]


def message(f):
    """f's exception, in full."""
    try:
        f()
        return 'accepted'
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


r['refusals in CPython\'s words'] = [
    message(lambda: setattr(td, 'days', 9)),
    message(lambda: delattr(td, 'seconds')),
    message(lambda: datetime.timedelta.days.__set__(td, 9)),
    message(lambda: setattr(d, 'year', 9)),
    message(lambda: datetime.date.year.__set__(d, 9)),
    message(lambda: setattr(dt, 'year', 9)),
    message(lambda: setattr(dt, 'hour', 9)),
    message(lambda: delattr(t, 'fold')),
    message(lambda: datetime.timedelta.days.__get__(5)),
    message(lambda: datetime.time.hour.__get__(d)),
    td.days, td.seconds, d.year, dt.year, dt.hour, t.fold,
]

# Instance reads: CONTROLS.
f = caller()
r['instance reads'] = [
    td.days, td.seconds, td.microseconds, d.year, d.month, d.day,
    t.hour, t.minute, t.second, t.microsecond, t.tzinfo, t.fold,
    dt.year, dt.hour, dt.minute, dt.fold,
]
r['frame instance reads'] = [
    f.f_code.co_name, f.f_back.f_code.co_name, type(f.f_lineno).__name__,
    list(f.f_locals), f.f_globals is globals(),
    outcome(lambda: FRAME.f_lineno.__get__(f) == f.f_lineno),
    outcome(lambda: FRAME.f_globals.__get__(f) is globals()),
    outcome(lambda: FRAME.f_back.__get__(f).f_code.co_name),
]


class TD(datetime.timedelta):
    pass


class OwnYear(datetime.date):
    @property
    def year(self):
        return 'own'


r['subclasses'] = [
    type(TD.days).__name__, TD.days is datetime.timedelta.days, TD(2).days,
    type(OwnYear.year).__name__, OwnYear(2020, 1, 1).year,
    type(OwnYear.month).__name__, OwnYear(2020, 3, 1).month,
]


class SettableDays(datetime.timedelta):
    @property
    def days(self):
        return getattr(self, '_days', 'own')

    @days.setter
    def days(self, value):
        self._days = value


def subclass_stores():
    plain_td, plain_d, settable = TD(1), OwnYear(2020, 1, 1), SettableDays(1)
    answers = [
        message(lambda: setattr(plain_td, 'days', 7)),
        message(lambda: delattr(plain_td, 'days')),
        message(lambda: setattr(plain_d, 'month', 7)),
        message(lambda: setattr(settable, 'days', 7)),
        settable.days,
        message(lambda: setattr(plain_td, 'note', 'kept')),
        plain_td.note,
    ]
    return answers


r['subclass stores'] = outcome(subclass_stores)

r['pydoc summary lines'] = [
    outcome(lambda: summary_line(o)) for o in (
        datetime.timedelta.days, datetime.date.year, datetime.time.hour,
        FRAME.f_locals)]

r['classify_class_attrs'] = [
    home(datetime.timedelta, ('days', 'total_seconds')),
    home(datetime.datetime, ('year', 'hour', 'date')),
]

r['copy and pickle unchanged'] = [
    repr(copy.copy(td)),
    repr(pickle.loads(pickle.dumps(td))),
    repr(pickle.loads(pickle.dumps(d))),
    repr(pickle.loads(pickle.dumps(t))),
    repr(pickle.loads(pickle.dumps(dt))),
]

EXPECTED = {
    'a descriptor refuses another type': ['TypeError', 'TypeError'],
    'classify_class_attrs': [[('days', 'data', 'timedelta'), ('total_seconds', 'method', 'timedelta')], [('date', 'method', 'datetime'), ('hour', 'data', 'datetime'), ('year', 'data', 'date')]],
    'copy and pickle unchanged': ['datetime.timedelta(days=3, seconds=4, microseconds=5)', 'datetime.timedelta(days=3, seconds=4, microseconds=5)', 'datetime.date(2024, 2, 29)', 'datetime.time(1, 2, 3, 4)', 'datetime.datetime(2024, 2, 29, 5, 6, 7, 8)'],
    "datetime reads date's year, month and day": [[True, True, 'date'], [True, True, 'date'], [True, True, 'date']],
    'entries of date': [['getset_descriptor', True, True, 'year', 'date.year', None, "<attribute 'year' of 'datetime.date' objects>"], ['getset_descriptor', True, True, 'month', 'date.month', None, "<attribute 'month' of 'datetime.date' objects>"], ['getset_descriptor', True, True, 'day', 'date.day', None, "<attribute 'day' of 'datetime.date' objects>"]],
    'entries of datetime': [['getset_descriptor', True, True, 'hour', 'datetime.hour', None, "<attribute 'hour' of 'datetime.datetime' objects>"], ['getset_descriptor', True, True, 'minute', 'datetime.minute', None, "<attribute 'minute' of 'datetime.datetime' objects>"], ['getset_descriptor', True, True, 'second', 'datetime.second', None, "<attribute 'second' of 'datetime.datetime' objects>"], ['getset_descriptor', True, True, 'microsecond', 'datetime.microsecond', None, "<attribute 'microsecond' of 'datetime.datetime' objects>"], ['getset_descriptor', True, True, 'tzinfo', 'datetime.tzinfo', None, "<attribute 'tzinfo' of 'datetime.datetime' objects>"], ['getset_descriptor', True, True, 'fold', 'datetime.fold', None, "<attribute 'fold' of 'datetime.datetime' objects>"]],
    'entries of frame': [['getset_descriptor', True, True, 'f_back', 'frame.f_back', None, "<attribute 'f_back' of 'frame' objects>"], ['getset_descriptor', True, True, 'f_locals', 'frame.f_locals', 'Return the mapping used by the frame to look up local variables.', "<attribute 'f_locals' of 'frame' objects>"], ['getset_descriptor', True, True, 'f_lineno', 'frame.f_lineno', 'Return the current line number in the frame.', "<attribute 'f_lineno' of 'frame' objects>"], ['getset_descriptor', True, True, 'f_globals', 'frame.f_globals', 'Return the global variables in the frame.', "<attribute 'f_globals' of 'frame' objects>"]],
    'entries of time': [['getset_descriptor', True, True, 'hour', 'time.hour', None, "<attribute 'hour' of 'datetime.time' objects>"], ['getset_descriptor', True, True, 'minute', 'time.minute', None, "<attribute 'minute' of 'datetime.time' objects>"], ['getset_descriptor', True, True, 'second', 'time.second', None, "<attribute 'second' of 'datetime.time' objects>"], ['getset_descriptor', True, True, 'microsecond', 'time.microsecond', None, "<attribute 'microsecond' of 'datetime.time' objects>"], ['getset_descriptor', True, True, 'tzinfo', 'time.tzinfo', None, "<attribute 'tzinfo' of 'datetime.time' objects>"], ['getset_descriptor', True, True, 'fold', 'time.fold', None, "<attribute 'fold' of 'datetime.time' objects>"]],
    'entries of timedelta': [['member_descriptor', True, True, 'days', 'timedelta.days', 'Number of days.', "<member 'days' of 'datetime.timedelta' objects>"], ['member_descriptor', True, True, 'seconds', 'timedelta.seconds', 'Number of seconds (>= 0 and less than 1 day).', "<member 'seconds' of 'datetime.timedelta' objects>"], ['member_descriptor', True, True, 'microseconds', 'timedelta.microseconds', 'Number of microseconds (>= 0 and less than 1 second).', "<member 'microseconds' of 'datetime.timedelta' objects>"]],
    'frame instance reads': ['a_frame', 'caller', 'int', [], True, True, True, 'caller'],
    'get through the descriptor': [3, 4, 5, True, 2024, 2024, 2, 6, None],
    'instance reads': [3, 4, 5, 2024, 2, 29, 1, 2, 3, 4, None, 0, 2024, 5, 6, 0],
    'predicates: date.year': ['isdatadescriptor', 'isgetsetdescriptor'],
    'predicates: datetime.hour': ['isdatadescriptor', 'isgetsetdescriptor'],
    'predicates: timedelta.days': ['isdatadescriptor', 'ismemberdescriptor'],
    'predicates: type(frame).f_back': ['isdatadescriptor', 'isgetsetdescriptor'],
    'predicates: type(frame).f_locals': ['isdatadescriptor', 'isgetsetdescriptor'],
    'pydoc summary lines': ['days', 'year', 'hour', 'f_locals'],
    "refusals in CPython's words": ['AttributeError: readonly attribute', 'AttributeError: readonly attribute', 'AttributeError: readonly attribute', "AttributeError: attribute 'year' of 'datetime.date' objects is not writable", "AttributeError: attribute 'year' of 'datetime.date' objects is not writable", "AttributeError: attribute 'year' of 'datetime.date' objects is not writable", "AttributeError: attribute 'hour' of 'datetime.datetime' objects is not writable", "AttributeError: attribute 'fold' of 'datetime.time' objects is not writable", "TypeError: descriptor 'days' for 'datetime.timedelta' objects doesn't apply to a 'int' object", "TypeError: descriptor 'hour' for 'datetime.time' objects doesn't apply to a 'datetime.date' object", 3, 4, 2024, 2024, 5, 0],
    'set through the descriptor': ['AttributeError', 'AttributeError', 'AttributeError', 3, 2024, 1],
    'subclass stores': ['AttributeError: readonly attribute', 'AttributeError: readonly attribute', "AttributeError: attribute 'month' of 'datetime.date' objects is not writable", 'accepted', 7, 'accepted', 'kept'],
    'subclasses': ['member_descriptor', True, 2, 'property', 'own', 'getset_descriptor', 3],
    'the types module names them': [True, True, True],
    'time and datetime each have their own hour': [False, 'datetime', 'time'],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
