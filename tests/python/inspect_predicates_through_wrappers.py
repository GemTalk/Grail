"""inspect's predicates see through wrappers, and ask the type where CPython does.

* ``isawaitable`` is collections.abc.Awaitable, which looks ``__await__'' up
  on the TYPE.  A class that defines it is not awaitable itself, and an
  instance given an ``__await__'' attribute is not awaitable either.
* ``iscoroutinefunction``, ``isgeneratorfunction`` and
  ``isasyncgenfunction`` see through a functools.partialmethod, read
  through an instance or through its class.
* ``markcoroutinefunction`` marks the function of a classmethod or
  staticmethod, and the mark is read through methods and partials.  A
  module-level def is marked and returned as itself.
* ``isroutine`` counts what functools.singledispatch answers.
* ``isabstract`` reads the class's own ``__abstractmethods__'', so it is
  right during ``__init_subclass__'', before ABCMeta.__new__ sets it.

test_inspect's test_isawaitable, test_iscoroutine,
test_isroutine_singledispatch and test_isabstract_during_init_subclass.

Not covered, because Grail still differs: ``isfunction`` of what
singledispatch answers is False (CPython's is a function).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import abc
import collections.abc
import functools
import inspect
import sys
import types

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


# --- isawaitable -----------------------------------------------------------

class Future:
    def __await__(self):
        yield


class NotFuture:
    pass


not_future = NotFuture()
not_future.__await__ = lambda: None


async def coroutine_function(x):
    return x


def generator_function(x):
    yield x


async def async_generator_function(x):
    yield x


coro = coroutine_function(1)
r['isawaitable: instance of a class with __await__'] = inspect.isawaitable(Future())
r['isawaitable: the class itself'] = inspect.isawaitable(Future)
r['isawaitable: an instance attribute __await__'] = inspect.isawaitable(not_future)
r['isawaitable: a coroutine, a generator'] = [
    inspect.isawaitable(coro), inspect.isawaitable(generator_function(1))]
coro.close()

# --- partialmethod ---------------------------------------------------------


class PM:
    coro = functools.partialmethod(coroutine_function)
    gen = functools.partialmethod(generator_function)
    agen = functools.partialmethod(async_generator_function)


def kinds(f):
    return [inspect.iscoroutinefunction(f), inspect.isgeneratorfunction(f),
            inspect.isasyncgenfunction(f)]


r['partialmethod of a coroutine function, through an instance'] = kinds(PM().coro)
r['partialmethod of a coroutine function, through the class'] = kinds(PM.coro)
r['partialmethod of a generator function, through an instance'] = kinds(PM().gen)
r['partialmethod of a generator function, through the class'] = kinds(PM.gen)
r['partialmethod of an async generator function, through an instance'] = kinds(PM().agen)
r['partialmethod of an async generator function, through the class'] = kinds(PM.agen)
r['partial of partial of a coroutine function'] = kinds(
    functools.partial(functools.partial(coroutine_function)))

# --- markcoroutinefunction -------------------------------------------------


class Marked:
    @inspect.markcoroutinefunction
    @classmethod
    def classy(cls):
        pass

    @inspect.markcoroutinefunction
    @staticmethod
    def static():
        pass

    @inspect.markcoroutinefunction
    def method(self):
        pass


r['marked classmethod, through the class and an instance'] = [
    inspect.iscoroutinefunction(Marked.classy),
    inspect.iscoroutinefunction(Marked().classy)]
r['marked staticmethod, through the class and an instance'] = [
    inspect.iscoroutinefunction(Marked.static),
    inspect.iscoroutinefunction(Marked().static)]
r['marked method, through the class and an instance'] = [
    inspect.iscoroutinefunction(Marked.method),
    inspect.iscoroutinefunction(Marked().method)]


def module_level():
    pass


marked = inspect.markcoroutinefunction(module_level)
r['marked module-level def: the same function, marked'] = [
    marked is module_level, inspect.iscoroutinefunction(module_level)]
r['marked function, through partial of partial'] = inspect.iscoroutinefunction(
    functools.partial(functools.partial(module_level)))
r['unmarked function'] = inspect.iscoroutinefunction(generator_function)

# --- isroutine -------------------------------------------------------------


def spam(a):
    pass


class Dispatch:
    @functools.singledispatchmethod
    def method(self, arg):
        pass


r['isroutine: singledispatch'] = inspect.isroutine(functools.singledispatch(spam))
r['isroutine: singledispatchmethod, through the class and an instance'] = [
    inspect.isroutine(Dispatch.method), inspect.isroutine(Dispatch().method)]

# --- isabstract ------------------------------------------------------------

checks = []


class AbstractChecker(metaclass=abc.ABCMeta):
    def __init_subclass__(cls):
        checks.append(inspect.isabstract(cls))


class AbstractExample(AbstractChecker):
    @abc.abstractmethod
    def foo(self):
        pass


class ConcreteExample(AbstractExample):
    def foo(self):
        pass


r['isabstract in __init_subclass__: abstract, then concrete'] = list(checks)
checks.clear()


class AbstractChild(AbstractExample):
    pass


class AbstractGrandchild(AbstractChild):
    pass


class ConcreteGrandchild(ConcreteExample):
    pass


r['isabstract in __init_subclass__: inherited abstract, and concrete'] = list(checks)
r['isabstract after creation'] = [
    inspect.isabstract(AbstractExample), inspect.isabstract(ConcreteExample),
    inspect.isabstract(AbstractChild), inspect.isabstract(ConcreteGrandchild)]
r['isabstract: builtins, ABCs and non-classes'] = [
    inspect.isabstract(int), inspect.isabstract(object), inspect.isabstract(type),
    inspect.isabstract(collections.abc.Sequence), inspect.isabstract(list),
    inspect.isabstract(abc.ABC), inspect.isabstract(1), inspect.isabstract(None)]


class Manual:
    pass


Manual.__abstractmethods__ = frozenset({'x'})
r['isabstract: __abstractmethods__ assigned to a plain class'] = inspect.isabstract(Manual)


EXPECTED = {
    'isabstract after creation': [True, False, True, False],
    'isabstract in __init_subclass__: abstract, then concrete': [True, False],
    'isabstract in __init_subclass__: inherited abstract, and concrete': [True, True, False],
    'isabstract: __abstractmethods__ assigned to a plain class': True,
    'isabstract: builtins, ABCs and non-classes': [False, False, False, True, False, False, False, False],
    'isawaitable: a coroutine, a generator': [True, False],
    'isawaitable: an instance attribute __await__': False,
    'isawaitable: instance of a class with __await__': True,
    'isawaitable: the class itself': False,
    'isroutine: singledispatch': True,
    'isroutine: singledispatchmethod, through the class and an instance': [True, True],
    'marked classmethod, through the class and an instance': [True, True],
    'marked function, through partial of partial': True,
    'marked method, through the class and an instance': [True, True],
    'marked module-level def: the same function, marked': [True, True],
    'marked staticmethod, through the class and an instance': [True, True],
    'partial of partial of a coroutine function': [True, False, False],
    'partialmethod of a coroutine function, through an instance': [True, False, False],
    'partialmethod of a coroutine function, through the class': [True, False, False],
    'partialmethod of a generator function, through an instance': [False, True, False],
    'partialmethod of a generator function, through the class': [False, True, False],
    'partialmethod of an async generator function, through an instance': [False, False, True],
    'partialmethod of an async generator function, through the class': [False, False, True],
    'unmarked function': False,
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
