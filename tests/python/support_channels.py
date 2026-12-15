"""Fixture: ``test.support.channels`` imports, with CPython's names and errors.

test_types' SubinterpreterTests imports ``concurrent.interpreters`` and then
``test.support.channels`` in setUpClass. Grail has the first (for anyio) but had
no second, so setUpClass raised ImportError, which unittest counts as an error.
The module now exists, and like Grail's concurrent.interpreters it can make
nothing: no channel can be created, and none is ever listed.

Every EXPECTED value is what CPython 3.14 prints (``--emit``).
"""

import inspect
import sys

r = {}


def _try(thunk):
    try:
        return ('ok', thunk())
    except BaseException as e:
        return (type(e).__name__, str(e))


def _set_up_class():
    # SubinterpreterTests.setUpClass, without the class.
    from concurrent import interpreters  # noqa: F401
    from test.support import channels
    return callable(staticmethod(channels.create))


def _channels():
    from test.support import channels
    return channels


ERRORS = ('ChannelError', 'ChannelNotFoundError', 'ChannelClosedError',
          'ChannelEmptyError', 'ChannelNotEmptyError',
          'ItemInterpreterDestroyed')

r['SubinterpreterTests.setUpClass imports it'] = _try(_set_up_class)
r['__all__'] = _try(lambda: sorted(_channels().__all__))
r['every name in __all__ is there'] = _try(
    lambda: [n for n in _channels().__all__ if not hasattr(_channels(), n)])
r['the errors are RuntimeErrors'] = _try(
    lambda: [issubclass(getattr(_channels(), n), RuntimeError) for n in ERRORS])
r['each is a ChannelError'] = _try(
    lambda: [issubclass(getattr(_channels(), n), _channels().ChannelError)
             for n in ERRORS])
r['their names'] = _try(
    lambda: [getattr(_channels(), n).__name__ for n in ERRORS])
r['no channels to list'] = _try(lambda: _channels().list_all())
r['the UNBOUND marker'] = _try(lambda: repr(_channels().UNBOUND))
r["create's signature"] = _try(
    lambda: str(inspect.signature(_channels().create)))
r['the ends are classes'] = _try(lambda: [
    isinstance(_channels().SendChannel, type),
    isinstance(_channels().RecvChannel, type)])
r['creating a channel'] = _try(
    lambda: [type(end).__name__ for end in _channels().create()])


EXPECTED = {
    'SubinterpreterTests.setUpClass imports it': ('ok', True),
    '__all__': ('ok', ['ChannelEmptyError', 'ChannelError', 'ChannelNotFoundError', 'ItemInterpreterDestroyed', 'RecvChannel', 'SendChannel', 'UNBOUND', 'UNBOUND_ERROR', 'UNBOUND_REMOVE', 'create', 'list_all']),
    'every name in __all__ is there': ('ok', []),
    'the errors are RuntimeErrors': ('ok', [True, True, True, True, True, True]),
    'each is a ChannelError': ('ok', [True, True, True, True, True, True]),
    'their names': ('ok', ['ChannelError', 'ChannelNotFoundError', 'ChannelClosedError', 'ChannelEmptyError', 'ChannelNotEmptyError', 'ItemInterpreterDestroyed']),
    'no channels to list': ('ok', []),
    'the UNBOUND marker': ('ok', 'test.support.channels.UNBOUND'),
    "create's signature": ('ok', '(*, unbounditems=test.support.channels.UNBOUND)'),
    'the ends are classes': ('ok', [True, True]),
}

KNOWN_DIVERGENCES = {
    # CPython: 'creating a channel': ('ok', ['RecvChannel', 'SendChannel']),
    # Grail has no subinterpreters, so nothing can be at the other end.
    'creating a channel': ('InterpreterError', 'subinterpreters are not supported in Grail'),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
# What the SUnit peer asserts for the divergence: Grail still answers it.
DIVERGING = '%d of %d diverging as Grail diverges' % (
    sum(r.get(k) == v for k, v in KNOWN_DIVERGENCES.items()),
    len(KNOWN_DIVERGENCES))
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(r) == sorted(list(EXPECTED) + list(KNOWN_DIVERGENCES)))


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for key, value in r.items():
            print('    %r: %r,' % (key, value))
        raise SystemExit
    for key in EXPECTED:
        actual = r[key]
        ok = actual == EXPECTED[key]
        print('%-5s %-45s -> %s' % ('OK' if ok else 'FAIL', key,
                                    'as expected' if ok else repr(actual)))
    for key, expected in KNOWN_DIVERGENCES.items():
        actual = r[key]
        print('%-5s %-45s -> %r' % ('OK' if actual == expected else 'XFAIL',
                                    key, actual))
    print(SUMMARY)
