"""A raised exception's ``__del__`` runs once it is collected.

Grail runs a ``__del__`` only for an instance watched when it was made
(Object >> ___grailWatchForDel___).  The class call watches its instance, so
``e = E(); raise e`` was finalized.  Three paths allocate an exception without
calling its class, and none of them watched it:

* ``raise E(...)``, which RaiseAst compiles to a construct-and-signal;
* ``raise E``, which signalled the class through the kernel's #signal;
* ``Exception.__new__(E)``, an explicit ``__new__``, as a subclass's own
  ``__new__`` calls it through super().

So an exception raised in any of the usual ways was caught, dropped and
collected without its ``__del__`` ever running.  test_unittest's
test_no_exception_leak counts its exceptions with ``__del__`` and read 1 where
CPython reads 0.

Each check raises (or makes) exceptions of a class with a ``__del__``, drops
them, collects, and reports how many ``__del__`` calls it saw.

test.support.gc_collect() is the collection.  Every EXPECTED value was
produced by running this file under CPython 3.14 (``--emit``), not written by
hand.
"""

import sys
import unittest

from test.support import gc_collect

EXPECTED = {
    'Exception.__new__(E) is finalized': 1,
    'a subclass inheriting __del__, raised as a bare class': 1,
    'a user __new__ calling super().__new__(cls)': 1,
    'e = E(); raise e': 1,
    'fifty raises, fifty __del__ calls': 50,
    'raise E inside an except clause': 1,
    'raise E with a user __init__': 1,
    'raise E() from ValueError()': 1,
    'raise E(): the call form': 1,
    'raise E: the bare class': 1,
    'raise KeyError still raises KeyError': ('KeyError', ()),
    "unittest's TestCase.run keeps no exception (test_no_exception_leak)": (0, 0),
}

LOG = []


class E(Exception):
    def __del__(self):
        LOG.append(1)


class Sub(E):
    pass


class WithInit(Exception):
    def __init__(self, *args):
        super().__init__(*args)
        self.extra = 1

    def __del__(self):
        LOG.append(1)


class WithNew(Exception):
    def __new__(cls, *args):
        return super().__new__(cls, *args)

    def __del__(self):
        LOG.append(1)


def _count(body):
    LOG.clear()
    body()
    gc_collect()
    return len(LOG)


def _raise_call():
    try:
        raise E('m')
    except E:
        pass


def _raise_class():
    try:
        raise E
    except E:
        pass


def _raise_from():
    try:
        raise E() from ValueError('cause')
    except E:
        pass


def _raise_in_except():
    try:
        try:
            raise KeyError('k')
        except KeyError:
            raise E
    except E:
        pass


def _raise_with_init():
    try:
        raise WithInit
    except WithInit:
        pass


def _raise_sub_class():
    try:
        raise Sub
    except Sub:
        pass


def _explicit_new():
    Exception.__new__(E)


def _user_new():
    try:
        raise WithNew('m')
    except WithNew:
        pass


def _bound_then_raise():
    try:
        e = E()
        raise e
    except E:
        pass


def _fifty():
    for i in range(50):
        try:
            raise E(i)
        except E:
            pass


def _builtin():
    try:
        raise KeyError
    except KeyError as exc:
        return (type(exc).__name__, exc.args)


def _unittest_leak():
    # test_unittest's test_no_exception_leak, as it stands.
    class MyException(Exception):
        ninstance = 0

        def __init__(self):
            MyException.ninstance += 1
            Exception.__init__(self)

        def __del__(self):
            MyException.ninstance -= 1

    class TestCase(unittest.TestCase):
        def test1(self):
            raise MyException()

        @unittest.expectedFailure
        def test2(self):
            raise MyException()

    seen = []
    for method_name in ('test1', 'test2'):
        testcase = TestCase(method_name)
        testcase.run()
        gc_collect()
        seen.append(MyException.ninstance)
    return tuple(seen)


CHECKS = [
    ('raise E(): the call form', lambda: _count(_raise_call)),
    ('raise E: the bare class', lambda: _count(_raise_class)),
    ('raise E() from ValueError()', lambda: _count(_raise_from)),
    ('raise E inside an except clause', lambda: _count(_raise_in_except)),
    ('raise E with a user __init__', lambda: _count(_raise_with_init)),
    ('a subclass inheriting __del__, raised as a bare class',
     lambda: _count(_raise_sub_class)),
    ('Exception.__new__(E) is finalized', lambda: _count(_explicit_new)),
    ('a user __new__ calling super().__new__(cls)', lambda: _count(_user_new)),
    ('e = E(); raise e', lambda: _count(_bound_then_raise)),
    ('fifty raises, fifty __del__ calls', lambda: _count(_fifty)),
    ('raise KeyError still raises KeyError', _builtin),
    ("unittest's TestCase.run keeps no exception (test_no_exception_leak)",
     _unittest_leak),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
