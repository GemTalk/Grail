"""GRAIL test.support.channels: the public names, with no subinterpreters.

CPython's module is a front end over the C module _interpchannels, which passes
objects between subinterpreters. Grail has no subinterpreters. Its
concurrent.interpreters exists only so that anyio can import, and it raises
InterpreterError for anything that would need a second interpreter. This module
follows the same rule. The names exist, and the exceptions have CPython's
bases. No channel can be created, and list_all() is always empty, because no
channel ever exists.

Why the module exists: test_types' SubinterpreterTests skips when
``from concurrent import interpreters`` raises ModuleNotFoundError. Grail's
import succeeds, so setUpClass went on to ``from test.support import
channels``. That raised ImportError, which unittest counts as an error, even
though the class's one test is CPython-only and is skipped anyway.
"""

from concurrent.interpreters import InterpreterError as _InterpreterError

__all__ = [
    'UNBOUND', 'UNBOUND_ERROR', 'UNBOUND_REMOVE',
    'create', 'list_all',
    'SendChannel', 'RecvChannel',
    'ChannelError', 'ChannelNotFoundError', 'ChannelEmptyError',
    'ItemInterpreterDestroyed',
]

_UNSUPPORTED = 'subinterpreters are not supported in Grail'


# In CPython these come from _interpchannels, with RuntimeError as the base.
class ChannelError(RuntimeError):
    """Indicates that a channel-related error happened."""


class ChannelNotFoundError(ChannelError):
    """The channel was not found."""


class ChannelClosedError(ChannelError):
    """The channel is closed."""


class ChannelEmptyError(ChannelError):
    """The channel is empty."""


class ChannelNotEmptyError(ChannelError):
    """The channel is not empty."""


class ItemInterpreterDestroyed(ChannelError):
    """Raised from get() and get_nowait()."""


class _Unbound:
    """The markers for an item whose interpreter was destroyed. CPython's
    UNBOUND repr is the module-qualified name, as here."""

    def __init__(self, name):
        self._name = name

    def __repr__(self):
        return self._name


UNBOUND = _Unbound(__name__ + '.UNBOUND')
UNBOUND_ERROR = object()
UNBOUND_REMOVE = object()


def create(*, unbounditems=UNBOUND):
    """Return (recv, send) for a new cross-interpreter channel."""
    raise _InterpreterError(_UNSUPPORTED)


def list_all():
    """Return a list of (recv, send) for all open channels."""
    return []


class _ChannelEnd:
    """The base class for RecvChannel and SendChannel. Grail cannot make one,
    since no channel exists."""

    def __new__(cls, cid):
        raise _InterpreterError(_UNSUPPORTED)


class RecvChannel(_ChannelEnd):
    """The receiving end of a cross-interpreter channel."""


class SendChannel(_ChannelEnd):
    """The sending end of a cross-interpreter channel."""
