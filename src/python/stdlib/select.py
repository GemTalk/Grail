"""select() and poll() for Grail: CPython's Modules/selectmodule.c, for Unix.

The readiness of a descriptor is the operating system's own answer, from
select(2) or poll(2) asked with a timeout of zero, so a socket, a pipe, a file
and a descriptor that is not open all read as they do in CPython.

The waiting is Grail's.  Python threads are GsProcesses in ONE operating system
thread, so waiting inside the system call would stop them all.  Instead the
scheduler wakes the caller when a socket of this session becomes ready
(``Processor whenReadable:signal:''), and a descriptor it cannot watch, such as
a pipe, is asked about every few milliseconds.  That is
``PyRawSocket class >> ___await___'' and its callers.

Absent: epoll, kqueue, kevent and devpoll.  ``selectors.DefaultSelector'' is
therefore PollSelector.
"""

import _socket
import errno
import math
import operator
import os
import sys
import warnings

__all__ = ['error', 'poll', 'select', 'PIPE_BUF', 'POLLERR', 'POLLHUP',
           'POLLIN', 'POLLNVAL', 'POLLOUT', 'POLLPRI', 'POLLRDBAND',
           'POLLRDNORM', 'POLLWRBAND', 'POLLWRNORM']

error = OSError

POLLIN = 1
POLLPRI = 2
POLLOUT = 4
POLLERR = 8
POLLHUP = 16
POLLNVAL = 32
POLLRDNORM = 64
POLLRDBAND = 128
if sys.platform == 'darwin':
    PIPE_BUF = 512
    POLLWRNORM = 4
    POLLWRBAND = 256
else:
    PIPE_BUF = 4096
    POLLWRNORM = 256
    POLLWRBAND = 512
    POLLMSG = 1024
    POLLRDHUP = 8192
    __all__ += ['POLLMSG', 'POLLRDHUP']

_FD_SETSIZE = 1024


def _descriptor(obj, stacklevel):
    """PyObject_AsFileDescriptor."""
    if isinstance(obj, int):
        if isinstance(obj, bool):
            warnings.warn('bool is used as a file descriptor', RuntimeWarning,
                          stacklevel=stacklevel + 1)
        fd = int(obj)
    else:
        try:
            fileno = obj.fileno
        except AttributeError:
            raise TypeError('argument must be an int, or have a fileno() '
                            'method.') from None
        fd = fileno()
        if not isinstance(fd, int):
            raise TypeError('fileno() returned a non-integer')
    if not -0x80000000 <= fd <= 0x7fffffff:
        raise OverflowError('Python int too large to convert to C int')
    if fd < 0:
        raise ValueError(
            'file descriptor cannot be a negative integer (%d)' % fd)
    return fd


def _nanoseconds(timeout, unit, message):
    """timeout, counted in units of `unit` nanoseconds, as a PyTime_t.  Rounds
    away from zero, so that a short wait is not a poll."""
    if isinstance(timeout, float):
        if timeout != timeout:
            raise ValueError('Invalid value NaN (not a number)')
        ns = timeout * unit
        if -2.0 ** 63 <= ns < 2.0 ** 63:
            return math.ceil(ns) if ns >= 0 else math.floor(ns)
    else:
        try:
            ns = operator.index(timeout) * unit
        except TypeError:
            raise TypeError(message) from None
        if -2 ** 63 <= ns < 2 ** 63:
            return ns
    raise OverflowError('timestamp out of range for C PyTime_t')


def _milliseconds(timeout):
    """select()'s timeout, in seconds, as the milliseconds to wait or None."""
    if timeout is None:
        return None
    ns = _nanoseconds(timeout, 1_000_000_000, 'timeout must be a float or None')
    if ns < 0:
        raise ValueError('timeout must be non-negative')
    return -(-ns // 1_000_000)


def _descriptors(objs):
    """(objects, their descriptors) of one of select()'s first three arguments.

    A list is read as it stands at each step, because a fileno() may change it.
    """
    if not isinstance(objs, (list, tuple)):
        try:
            iterator = iter(objs)
        except TypeError:
            raise TypeError('arguments 1-3 must be sequences') from None
        objs = list(iterator)
    found = []
    fds = []
    i = 0
    while i < len(objs):
        obj = objs[i]
        fd = _descriptor(obj, 3)
        if fd >= _FD_SETSIZE:
            raise ValueError('filedescriptor out of range in select()')
        if i >= _FD_SETSIZE:
            raise ValueError('too many file descriptors in select()')
        found.append(obj)
        fds.append(fd)
        i += 1
    return found, fds


def select(rlist, wlist, xlist, timeout=None, /):
    """Wait until one or more file descriptors are ready for some kind of I/O.

    The first three arguments are iterables of file descriptors to be waited
    for:
    rlist -- wait until ready for reading
    wlist -- wait until ready for writing
    xlist -- wait for an "exceptional condition"
    If only one kind of condition is required, pass [] for the other lists.

    A file descriptor is either a socket or file object, or a small integer
    gotten from a fileno() method call on one of those.

    The optional 4th argument specifies a timeout in seconds; it may be
    a floating-point number to specify fractions of seconds.  If it is absent
    or None, the call will never time out.

    The return value is a tuple of three lists corresponding to the first
    three arguments; each contains the subset of the corresponding file
    descriptors that are ready.
    """
    ms = _milliseconds(timeout)
    robjs, rfds = _descriptors(rlist)
    wobjs, wfds = _descriptors(wlist)
    xobjs, xfds = _descriptors(xlist)
    r, w, x = _socket._select_fds(rfds, wfds, xfds, ms)
    return [robjs[i] for i in r], [wobjs[i] for i in w], [xobjs[i] for i in x]


def _select_waking(rfds, wfds, timeout, waker):
    """Grail-only: the asyncio loop's wait, on two collections of descriptors,
    which another thread can end early.  Answers the ready ones: (readable,
    writable).

    ``waker`` is a ``_thread`` lock the caller HOLDS; releasing it from any
    other thread wakes this wait, and a release that lands before the wait
    makes it return at once.  It comes back held.  call_soon_threadsafe wakes
    the loop so, where CPython's writes to a self-pipe.

    A descriptor that has been closed is never ready, as with CPython's epoll
    and kqueue."""
    events = {fd: POLLIN for fd in rfds}
    for fd in wfds:
        events[fd] = events.get(fd, 0) | POLLOUT
    happened = _socket._poll_fds(list(events), list(events.values()),
                                 _milliseconds(timeout), waker)
    readable = []
    writable = []
    for (fd, wanted), got in zip(events.items(), happened):
        # An error or a hangup makes both ready, as in EpollSelector.
        if got & ~POLLOUT and wanted & POLLIN:
            readable.append(fd)
        if got & ~POLLIN and wanted & POLLOUT:
            writable.append(fd)
    return readable, writable


class _Poll:
    """What poll() answers."""

    __slots__ = ('_events', '_running')

    def __new__(cls, /, *args, **kwargs):
        raise TypeError("cannot create 'select.poll' instances")

    def register(self, fd, eventmask=POLLIN | POLLPRI | POLLOUT, /):
        """Register a file descriptor with the polling object.

          fd
            either an integer, or an object with a fileno() method returning an int
          eventmask
            an optional bitmask describing the type of events to check for
        """
        fd = _descriptor(fd, 2)
        self._events[fd] = _event_mask(eventmask)

    def modify(self, fd, eventmask, /):
        """Modify an already registered file descriptor.

          fd
            either an integer, or an object with a fileno() method returning an int
          eventmask
            a bitmask describing the type of events to check for
        """
        fd = _descriptor(fd, 2)
        eventmask = _event_mask(eventmask)
        if fd not in self._events:
            raise OSError(errno.ENOENT, os.strerror(errno.ENOENT))
        self._events[fd] = eventmask

    def unregister(self, fd, /):
        """Remove a file descriptor being tracked by the polling object."""
        del self._events[_descriptor(fd, 2)]

    def poll(self, timeout=None, /):
        """Polls the set of registered file descriptors.

          timeout
            The maximum time to wait in milliseconds, or else None (or a negative
            value) to wait indefinitely.

        Returns a list containing any descriptors that have events or errors to
        report, as a list of (fd, event) 2-tuples.
        """
        ms = None
        if timeout is not None:
            ns = _nanoseconds(timeout, 1_000_000,
                              'timeout must be an integer or None')
            ms = -(-ns // 1_000_000) if ns >= 0 else ns // 1_000_000
            if not -0x80000000 <= ms <= 0x7fffffff:
                raise OverflowError('timeout is too large')
            if ms < 0:
                ms = None
        if self._running:
            raise RuntimeError('concurrent poll() invocation')
        fds = list(self._events)
        self._running = True
        try:
            happened = _socket._poll_fds(fds, list(self._events.values()), ms,
                                         None)
        finally:
            self._running = False
        return [(fd, events) for fd, events in zip(fds, happened) if events]


_Poll.__name__ = _Poll.__qualname__ = 'poll'


def _event_mask(value):
    mask = operator.index(value)
    if mask < 0:
        raise ValueError('Cannot convert negative int')
    if mask > 0xffff:
        raise OverflowError('Python int too large for C unsigned short')
    return mask


def poll():
    """Returns a polling object.

    This object supports registering and unregistering file descriptors, and then
    polling them for I/O events.
    """
    self = object.__new__(_Poll)
    self._events = {}
    self._running = False
    return self
