"""The event loop: a ready queue, a timer heap, and I/O readiness.

WHAT MAKES THIS A SELECTOR LOOP.  The loop waits in ``select'' whenever any
socket is registered, so a turn with nothing to run sleeps until the first
socket is ready OR the first timer is due, whichever comes first -- which is
the property that separates a loop that can serve from a loop that can only
schedule.  Underneath, ``select'' is GemStone's per-socket readiness registry
(``Processor whenReadable: sock signal: aSemaphore'', and whenWritable:), so
the gem sleeps rather than polls and other green threads keep running; see
select.py and _socket_module.gs.

ONE DEVIATION, inherited from select and documented there: the reader/writer
tables are keyed by file descriptor as in CPython, but what is WATCHED is the
socket OBJECT, because GemStone's readiness events are keyed by GsSocket and
not by descriptor.  add_reader accepts either -- an int is resolved back
through _socket's fd registry -- so the CPython spelling
``loop.add_reader(sock.fileno(), cb)'' works as well as passing the socket.

STILL MISSING: the loop half of transports.  ``sock_recv''/``sock_sendall''
and friends are here, which is what a hand-written server or a stream-based one
needs, and the protocol / transport / StreamReader CLASSES are CPython's, but
the loop has no create_server / create_connection / subprocess_exec yet, so an
ASGI server cannot be pointed at this loop unmodified.  See
docs/Support_FastAPI.md.

THREADS.  call_soon_threadsafe is real: the loop's wait (select._select_waking)
also ends when another green thread releases the loop's waker lock, which is
what run_in_executor, asyncio.to_thread and anyio's worker threads and blocking
portal rely on.

WHY A PURE-PYTHON LOOP RATHER THAN A SMALLTALK ONE.  The scheduling primitives
are GemStone's, but the thing being scheduled is a Python coroutine, and driving
one is ``coro.send(None)'' -- which is ordinary Python now that await
propagates suspensions.  Writing the loop in Python keeps it readable, keeps it
testable against CPython's own asyncio tests, and leaves one Smalltalk
dependency, which suspends only the calling green thread: select, in its
Grail-only waking form (select._select_waking), so that call_soon_threadsafe
from another green thread can end the wait.
"""

import contextvars as _contextvars
import errno as _errno
import heapq
import _thread
import select as _select
import time as _time
import weakref

# The longest single wait, as CPython's base_events.MAXIMUM_SELECT_TIMEOUT: a
# loop with a timer further off than this simply waits again.
MAXIMUM_SELECT_TIMEOUT = 24 * 3600

from asyncio import exceptions as _exceptions
import sys as _sys


def _submodule(name):
    """One of asyncio's modules that import this one (futures, tasks,
    base_events, timeouts), so it imports them at the call rather than at the
    top.  A loaded one comes from sys.modules: CPython's loop imported them at
    the top and never looks the package up at the call, so it keeps working
    while a caller has set sys.modules['asyncio'] to None (test_logging does,
    to make a record without asyncio)."""
    module = _sys.modules.get('asyncio.' + name)
    if module is None:
        module = __import__('asyncio.' + name, fromlist=[name])
    return module

# The loop currently RUNNING, and the loop merely SET for this session.  Two
# separate facts: get_running_loop() must raise when nothing is running even if
# a loop has been created, because that is the canonical "am I in async code?"
# test and library code (asgiref.local) depends on it raising.
#
# The RUNNING loop is per thread, as in CPython: keyed by _thread.get_ident()
# (the resuming thread's GsProcess, so a coroutine body shares its thread's
# entry).  It was one module global, so a loop running in one thread read as
# running in EVERY thread -- Starlette's TestClient runs each websocket
# connection's loop in a portal thread of its own, and the second
# ``client.websocket_connect'' raised "Already running asyncio in this
# thread" (FastAPI's websockets tutorial003).
_running_loops = {}
_event_loop = None

# CPython's global policy, created on first use and read directly by
# test.support.maybe_get_event_loop_policy().  Grail keeps no policy object:
# get_event_loop_policy() answers a fresh _Policy and set_event_loop_policy()
# ignores its argument, so this stays None -- which is what that helper's
# callers check for (test_async_case's test_loop_factory: a run with a
# loop_factory leaves no policy behind).
_event_loop_policy = None


def _running_here():
    return _running_loops.get(_thread.get_ident())


class Handle:
    """A scheduled callback.  Cancellable, because a timer that fires after its
    waiter went away must do nothing rather than resurrect it."""

    def __init__(self, callback, args, loop, context=None):
        self._callback = callback
        self._args = args
        self._loop = loop
        self._cancelled = False
        # The context is captured HERE, at schedule time, not at run time.
        # That is the whole point of PEP 567 for callbacks: a callback sees the
        # contextvars its scheduler could see, not whatever happens to be
        # current several turns later when the loop gets to it.
        if context is None:
            context = _contextvars.copy_context()
        self._context = context

    def cancel(self):
        self._cancelled = True
        self._callback = None
        self._args = None
        self._context = None

    def cancelled(self):
        return self._cancelled

    def _run(self):
        if self._cancelled:
            return
        self._context.run(self._callback, *self._args)


class TimerHandle(Handle):
    """A Handle with a deadline.  Ordered by it, so the heap answers 'what is
    due next'."""

    def __init__(self, when, callback, args, loop, context=None):
        super().__init__(callback, args, loop, context)
        self._when = when

    def __lt__(self, other):
        return self._when < other._when

    def __le__(self, other):
        return self._when <= other._when

    def when(self):
        return self._when


class AbstractEventLoop:
    """Present so ``isinstance(loop, asyncio.AbstractEventLoop)`` answers."""


class EventLoop(AbstractEventLoop):
    def __init__(self):
        self._ready = []
        self._scheduled = []
        # fd -> (Handle, watchable).  Two tables, because a socket can be
        # waited on for reading and writing at once and the callbacks differ.
        self._readers = {}
        self._writers = {}
        self._stopping = False
        self._closed = False
        self._task_factory = None
        self._exception_handler = None
        self._debug = False
        # Async generators first-iterated while this loop runs, registered by
        # the sys.set_asyncgen_hooks firstiter hook installed in run_forever.
        # WEAK, as CPython keeps it: one that is abandoned is collected, and
        # the finalizer hook schedules its aclose() then; shutdown_asyncgens()
        # closes whatever is still alive at the end.  (This was a strong set
        # while a suspended generator could never be collected -- its parked
        # process was a GC root -- and the sweep was the only closing point.)
        self._asyncgens = weakref.WeakSet()
        # The self-pipe, Grail-style: a lock the loop HOLDS, which
        # call_soon_threadsafe releases to end the loop's wait.  See
        # _write_to_self and select._select_waking.
        self._waker = _thread.allocate_lock()
        self._waker.acquire()
        # True while the loop is blocked in that wait -- see call_soon.
        self._waiting = False
        # run_in_executor(None, ...)'s pool, made on first use as CPython's.
        self._default_executor = None
        self._executor_shutdown_called = False

    # --- clock ------------------------------------------------------------

    def time(self):
        return _time.monotonic()

    # --- scheduling -------------------------------------------------------

    def call_soon(self, callback, *args, context=None):
        self._check_closed()
        handle = Handle(callback, args, self, context)
        self._ready.append(handle)
        # A loop blocked in its wait is not the caller, so this came from
        # another green thread -- the non-threadsafe call CPython leaves
        # undefined, and makes all the time: an anyio memory stream fed from
        # one loop wakes a receiver waiting on another this way (Starlette's
        # TestClient, two websocket sessions broadcasting to each other).
        # CPython's loop sleeps through it until something else wakes it;
        # waking it now costs nothing and does not depend on that timing.
        if self._waiting:
            self._write_to_self()
        return handle

    def call_soon_threadsafe(self, callback, *args, context=None):
        """call_soon, plus a wake-up: the caller is another green thread
        (anyio's worker threads, concurrent.futures, a blocking portal), and
        the loop may be waiting with nothing else due to wake it.  Green
        threads switch only at blocking points, so the append cannot interleave
        with the loop's own handling of _ready."""
        handle = self.call_soon(callback, *args, context=context)
        self._write_to_self()
        return handle

    def _write_to_self(self):
        # Release only a held waker: one already released has a wake-up
        # pending, and a second release would leave a stray signal behind.
        if self._waker.locked():
            self._waker.release()

    def call_later(self, delay, callback, *args, context=None):
        return self.call_at(self.time() + delay, callback, *args, context=context)

    def call_at(self, when, callback, *args, context=None):
        self._check_closed()
        timer = TimerHandle(when, callback, args, self, context)
        heapq.heappush(self._scheduled, timer)
        return timer

    # --- I/O readiness ----------------------------------------------------

    def _fileobj_to_fd(self, fileobj):
        """CPython keys these tables by descriptor, and so do we -- an int and
        the socket it came from must name the SAME registration or a caller
        that adds by socket and removes by fd leaks a watcher."""
        if isinstance(fileobj, int):
            return fileobj
        try:
            return int(fileobj.fileno())
        except (AttributeError, TypeError, ValueError):
            raise ValueError('invalid file object: %r' % (fileobj,))

    def _watchable(self, fileobj):
        """The object the readiness registry can actually watch.

        GemStone's readiness events are keyed by GsSocket rather than by
        descriptor, so ``select'' here takes socket OBJECTS (its own module
        docstring explains why an int cannot be registered).  This is where a
        descriptor is turned back into one: _socket keeps an fd registry --
        it has to, because accept() hands socket.py a descriptor to rebuild
        from -- so an fd belonging to a socket this session created resolves,
        and anything else raises rather than silently watching nothing.
        """
        if not isinstance(fileobj, int):
            return fileobj
        import _socket
        try:
            return _socket.socket(fileno=fileobj)
        except OSError as exc:
            raise ValueError(
                'file descriptor %r is not a socket this session knows: '
                'readiness events are keyed by socket, not by descriptor '
                '(%s)' % (fileobj, exc))

    def add_reader(self, fileobj, callback, *args):
        self._check_closed()
        fd = self._fileobj_to_fd(fileobj)
        self._readers[fd] = (Handle(callback, args, self), self._watchable(fileobj))

    def remove_reader(self, fileobj):
        """True if there was one to remove.  Callers use the answer -- and a
        remove must not raise for an fd that was never added, because the
        canonical shape is a ``finally'' that runs however the wait ended."""
        if self._closed:
            return False
        return self._readers.pop(self._fileobj_to_fd(fileobj), None) is not None

    def add_writer(self, fileobj, callback, *args):
        self._check_closed()
        fd = self._fileobj_to_fd(fileobj)
        self._writers[fd] = (Handle(callback, args, self), self._watchable(fileobj))

    def remove_writer(self, fileobj):
        if self._closed:
            return False
        return self._writers.pop(self._fileobj_to_fd(fileobj), None) is not None

    def _poll_io(self, timeout):
        """Wait for readiness, then promote the callbacks that fired.

        THIS IS THE ONLY PLACE A SERVING LOOP BLOCKS.  ``timeout'' is None only
        when there is nothing else at all to do, so the loop is free to sleep
        until a socket speaks; it is 0 when work is already queued, which makes
        this a poll.  Anything in between is a timer deadline, so a timer
        cannot be starved by an idle socket -- the wait ends at whichever comes
        first.

        Registrations are LEVEL-triggered, as CPython's selectors are: a socket
        that is still readable fires again next turn.  The waiters below remove
        their own registration once satisfied, so this does not re-run a
        finished read.
        """
        readers = []
        writers = []
        r_of = {}
        w_of = {}
        for fd, (_handle, watchable) in self._readers.items():
            readers.append(watchable)
            r_of[id(watchable)] = fd
        for fd, (_handle, watchable) in self._writers.items():
            writers.append(watchable)
            w_of[id(watchable)] = fd

        self._waiting = True
        try:
            ready_r, ready_w = _select._select_waking(
                readers, writers, timeout, self._waker)
        finally:
            self._waiting = False

        for obj in ready_r:
            entry = self._readers.get(r_of.get(id(obj)))
            if entry is not None:
                self._ready.append(entry[0])
        for obj in ready_w:
            entry = self._writers.get(w_of.get(id(obj)))
            if entry is not None:
                self._ready.append(entry[0])

    # --- objects ----------------------------------------------------------

    def create_future(self):
        futures = _submodule('futures')
        return futures.Future(loop=self)

    def create_task(self, coro, name=None, context=None):
        # The task factory was STORED and never consulted, so
        # ``set_task_factory`` was a no-op -- which made
        # ``loop.set_task_factory(asyncio.eager_task_factory)`` silently do
        # nothing rather than fail.  test_taskgroups' whole
        # TestEagerTaskTaskGroup class does exactly that.
        tasks = _submodule('tasks')
        factory = self._task_factory
        if factory is None:
            return tasks.Task(coro, loop=self, name=name, context=context)
        # name goes to the CONSTRUCTOR rather than a set_name afterwards: an
        # eager factory runs the coroutine before returning, so a name applied
        # after the fact would arrive too late for anything the body itself
        # reads off its own task.
        return factory(self, coro, name=name, context=context)

    def set_task_factory(self, factory):
        self._task_factory = factory

    def get_task_factory(self):
        return self._task_factory

    # --- running ----------------------------------------------------------

    def is_running(self):
        return any(loop is self for loop in _running_loops.values())

    def is_closed(self):
        return self._closed

    def _check_closed(self):
        if self._closed:
            raise RuntimeError('Event loop is closed')

    def stop(self):
        self._stopping = True

    def close(self):
        if self.is_running():
            raise RuntimeError('Cannot close a running event loop')
        if self._closed:
            return
        self._closed = True
        self._ready = []
        self._scheduled = []
        self._readers = {}
        self._writers = {}
        executor = self._default_executor
        if executor is not None:
            self._default_executor = None
            executor.shutdown(wait=False)

    # --- executors (CPython's) --------------------------------------------

    def _check_default_executor(self):
        if self._executor_shutdown_called:
            raise RuntimeError('Executor shutdown has been called')

    def run_in_executor(self, executor, func, *args):
        """Run func(*args) on executor -- a worker green thread of the default
        ThreadPoolExecutor when None -- and answer an asyncio future for it.
        The worker hands its result back through call_soon_threadsafe."""
        import concurrent.futures
        futures = _submodule('futures')
        self._check_closed()
        if executor is None:
            executor = self._default_executor
            # Only check when the default executor is being used
            self._check_default_executor()
            if executor is None:
                executor = concurrent.futures.ThreadPoolExecutor(
                    thread_name_prefix='asyncio'
                )
                self._default_executor = executor
        return futures.wrap_future(
            executor.submit(func, *args), loop=self)

    def set_default_executor(self, executor):
        import concurrent.futures
        if not isinstance(executor, concurrent.futures.ThreadPoolExecutor):
            raise TypeError('executor must be ThreadPoolExecutor')
        self._default_executor = executor

    async def shutdown_default_executor(self, timeout=None):
        """Schedule the shutdown of the default executor.

        The timeout parameter specifies the amount of time the executor will
        be given to finish joining. The default value is None, which means
        that the executor will be given an unlimited amount of time.
        """
        import threading
        timeouts = _submodule('timeouts')
        self._executor_shutdown_called = True
        if self._default_executor is None:
            return
        future = self.create_future()
        thread = threading.Thread(target=self._do_shutdown, args=(future,))
        thread.start()
        try:
            async with timeouts.timeout(timeout):
                await future
        except TimeoutError:
            import warnings
            warnings.warn("The executor did not finishing joining "
                          f"its threads within {timeout} seconds.",
                          RuntimeWarning, stacklevel=2)
            self._default_executor.shutdown(wait=False)
        else:
            thread.join()

    def _do_shutdown(self, future):
        futures = _submodule('futures')
        try:
            self._default_executor.shutdown(wait=True)
            if not self.is_closed():
                self.call_soon_threadsafe(futures._set_result_unless_cancelled,
                                          future, None)
        except Exception as ex:
            if not self.is_closed() and not future.cancelled():
                self.call_soon_threadsafe(future.set_exception, ex)

    def run_forever(self):
        self._check_closed()
        if self.is_running():
            raise RuntimeError('This event loop is already running')
        ident = _thread.get_ident()
        if _running_loops.get(ident) is not None:
            raise RuntimeError(
                'Cannot run the event loop while another loop is running')
        import sys as _sys
        old_hooks = _sys.get_asyncgen_hooks()
        _running_loops[ident] = self
        self._stopping = False
        try:
            # Inside the protected region: anything raising between the
            # _running_loop assignment and here would skip the finally and
            # poison every later run with 'another loop is running'.
            _sys.set_asyncgen_hooks(firstiter=self._asyncgen_firstiter_hook,
                                    finalizer=self._asyncgen_finalizer_hook)
            while True:
                self._run_once()
                if self._stopping:
                    break
        finally:
            _running_loops.pop(ident, None)
            self._stopping = False
            _sys.set_asyncgen_hooks(firstiter=old_hooks[0],
                                    finalizer=old_hooks[1])

    def run_until_complete(self, future):
        """Run until ``future`` completes, then answer its result.

        A coroutine is wrapped in a Task first, which is what makes
        ``loop.run_until_complete(main())`` work at all -- a bare coroutine has
        nothing to drive it.
        """
        base_events = _submodule('base_events')
        tasks = _submodule('tasks')
        self._check_closed()
        future = tasks.ensure_future(future, loop=self)
        # base_events._run_until_complete_cb, by IDENTITY, as CPython adds it:
        # anyio recognises the root task by finding that very function among
        # a task's done callbacks (_backends._asyncio.find_root_task).
        future.add_done_callback(base_events._run_until_complete_cb)
        try:
            self.run_forever()
        finally:
            future.remove_done_callback(base_events._run_until_complete_cb)
        if not future.done():
            raise RuntimeError('Event loop stopped before Future completed.')
        return future.result()

    def _run_once(self):
        """One turn: wait for whatever is next, promote it, run what is ready.

        THE WAIT IS THE ONLY PLACE THIS LOOP BLOCKS, and how long for is
        decided by what there is to do: 0 if work is already queued -- so
        ``asyncio.sleep(0)`` never sleeps and a busy loop never waits -- the
        first timer's deadline if there is one, and otherwise unbounded.

        It always waits inside select, on the registered sockets (if any) AND
        the waker lock, so the loop wakes on readiness, on the timer, or on a
        call_soon_threadsafe from another green thread, whichever comes first.
        That suspends only this green thread (select arms GemStone's readiness
        events), so waiting here does not freeze the gem.

        Only ONE ready item's worth of work is promoted per turn (the snapshot
        below), because a callback that calls call_soon must not have its own
        callback run in the same turn -- that is how a ``sleep(0)`` loop would
        starve the timer heap.
        """
        timeout = 0 if self._ready else None
        if timeout is None and self._scheduled:
            # Capped as CPython's base_events caps it: a timer due at
            # infinity -- anyio.sleep_forever() is asyncio.sleep(math.inf),
            # and every Starlette TestClient websocket session ends in one --
            # reached select as an infinite timeout, which it cannot convert:
            # OverflowError out of run_forever stopped the portal's loop
            # under a test still using it.
            timeout = min(max(0, self._scheduled[0]._when - self.time()),
                          MAXIMUM_SELECT_TIMEOUT)

        if self._readers or self._writers:
            self._poll_io(timeout)
        elif timeout is None or timeout > 0:
            # Nothing to watch: wait for the first timer, or -- with none --
            # for call_soon_threadsafe, which is the only way work can arrive
            # from outside (a worker green thread finishing, a blocking portal
            # submitting).  A loop with neither waits forever, as CPython's.
            self._waiting = True
            try:
                _select._select_waking((), (), timeout, self._waker)
            finally:
                self._waiting = False

        now = self.time()
        while self._scheduled and self._scheduled[0]._when <= now:
            timer = heapq.heappop(self._scheduled)
            if not timer._cancelled:
                self._ready.append(timer)

        # Snapshot: callbacks added during this turn run on the NEXT one.
        pending = self._ready
        self._ready = []
        for handle in pending:
            if not handle._cancelled:
                handle._run()

    # --- error reporting --------------------------------------------------

    def set_debug(self, enabled):
        """CPython gates several checks on this (and asyncio.run(debug=True)
        sets it), so code that turns it on must not fail on the attribute."""
        self._debug = bool(enabled)

    def get_debug(self):
        return self._debug

    def _asyncgen_firstiter_hook(self, agen):
        self._asyncgens.add(agen)

    def _asyncgen_finalizer_hook(self, agen):
        # CPython's: an async generator of this loop was collected before it
        # finished, so close it -- as a task, because aclose() runs the body's
        # ``finally`` and that may await.  What the close raises reaches the
        # exception handler through the task, like any other task's error.
        self._asyncgens.discard(agen)
        if not self.is_closed():
            self.call_soon_threadsafe(self.create_task, agen.aclose())

    async def shutdown_asyncgens(self):
        """Close every async generator first-iterated under this loop.

        CPython's contract: asyncio.run() awaits this after cancelling
        tasks, so a generator that is still alive at the end -- one nobody
        abandoned, or one collected too late for the finalizer hook to have
        scheduled its close -- still runs its ``finally`` blocks.  A close
        that raises is reported through the exception handler with CPython's
        message and context keys, and does not stop the sweep.
        """
        closing = [ag for ag in self._asyncgens]
        self._asyncgens.clear()
        for agen in closing:
            try:
                await agen.aclose()
            except Exception as exc:
                self.call_exception_handler({
                    'message': 'an error occurred during closing of '
                               'asynchronous generator %r' % (agen,),
                    'exception': exc,
                    'asyncgen': agen,
                })

    def set_exception_handler(self, handler):
        self._exception_handler = handler

    def get_exception_handler(self):
        return self._exception_handler

    def default_exception_handler(self, context):
        import sys
        message = context.get('message') or 'Unhandled error in event loop'
        sys.stderr.write('%s: %r\n' % (message, context.get('exception')))

    def call_exception_handler(self, context):
        if self._exception_handler is None:
            self.default_exception_handler(context)
        else:
            self._exception_handler(self, context)

    # --- socket operations, as coroutines ---------------------------------
    #
    # Every one of these is the same shape: try the call, and if the socket
    # says it would have blocked, wait for readiness and try again.  That shape
    # is why PyRawSocket had to start raising BlockingIOError for the
    # non-blocking state instead of TimeoutError -- the two are siblings under
    # OSError, so the except clause below simply did not match and the first
    # attempt escaped as a timeout.
    #
    # CPython writes these as callback chains (_sock_recv_ready and friends)
    # because it cannot afford a coroutine frame per pending operation in C.
    # Here the loop is Python and a suspended coroutine is already a suspended
    # GsProcess, so the loop form is both shorter and easier to follow.

    def _check_nonblocking(self, sock):
        """Refuse a blocking socket -- ALWAYS, where CPython refuses only under
        set_debug(True).

        A deliberate deviation, and the reason is the cost of being wrong.  In
        CPython a blocking recv here stalls the loop; here it stalls the loop
        AND everything cooperating with it, with no thread left to notice, so
        the symptom is a hang rather than a slow call.  A ValueError at the call
        site names the mistake; a hang does not.  CPython's own message is used
        so the failure reads the same."""
        if sock.gettimeout() != 0:
            raise ValueError('the socket must be non-blocking')

    async def _wait_readable(self, sock):
        future = self.create_future()
        self.add_reader(sock, _set_result_unless_done, future, True)
        try:
            await future
        finally:
            # Removed here, BEFORE the caller can close the socket: fileno()
            # answers -1 once closed, so a later remove would look up the wrong
            # key and leave the watcher registered for good.
            self.remove_reader(sock)

    async def _wait_writable(self, sock):
        future = self.create_future()
        self.add_writer(sock, _set_result_unless_done, future, True)
        try:
            await future
        finally:
            self.remove_writer(sock)

    async def sock_recv(self, sock, n):
        self._check_nonblocking(sock)
        while True:
            try:
                return sock.recv(n)
            except (BlockingIOError, InterruptedError):
                await self._wait_readable(sock)

    async def sock_recv_into(self, sock, buf):
        self._check_nonblocking(sock)
        while True:
            try:
                return sock.recv_into(buf)
            except (BlockingIOError, InterruptedError):
                await self._wait_readable(sock)

    async def sock_sendall(self, sock, data):
        """Answers None, as CPython does: either everything was sent or it
        raised.  Which is why ``send`` rather than ``sendall`` is the primitive
        underneath -- a partial sendall cannot report how far it got, so the
        remainder has to be tracked out here."""
        self._check_nonblocking(sock)
        view = memoryview(data)
        total = len(view)
        sent = 0
        while sent < total:
            try:
                sent += sock.send(view[sent:])
            except (BlockingIOError, InterruptedError):
                await self._wait_writable(sock)
        return None

    async def sock_accept(self, sock):
        """The accepted socket comes back NON-BLOCKING, as in CPython: a server
        that then read from it with a blocking recv would stall every other
        connection on the loop."""
        self._check_nonblocking(sock)
        while True:
            try:
                conn, addr = sock.accept()
                conn.setblocking(False)
                return conn, addr
            except (BlockingIOError, InterruptedError):
                await self._wait_readable(sock)

    # A connect is re-polled at least this often even if no readiness event
    # arrives.  Short, because it only runs while a connect is outstanding, and
    # a connect is a brief thing; the timer is a safety net, not the mechanism.
    _CONNECT_POLL_INTERVAL = 0.05

    async def _wait_connectable(self, sock):
        """Wait until an outstanding connect has RESOLVED -- and never wait on
        readiness ALONE.

        Both registrations are needed: a connect that completes makes the socket
        writable, and one that is refused makes it readable.  But whether an
        ERRORED socket reports ready at all turns out to be platform-dependent,
        and a wait that depends on it is a HANG when it is wrong -- which is
        exactly what happened: a readiness rule measured on macOS hung CI on
        Linux, because "no event" is indistinguishable from "still connecting".

        So a timer runs alongside the two registrations and the caller re-polls
        the connect whenever any of them fires.  The primitive's verdict is
        authoritative; this just guarantees it gets asked again.  A missed
        readiness event now costs one extra poll rather than the whole loop."""
        future = self.create_future()
        self.add_reader(sock, _set_result_unless_done, future, True)
        self.add_writer(sock, _set_result_unless_done, future, True)
        timer = self.call_later(self._CONNECT_POLL_INTERVAL,
                                _set_result_unless_done, future, True)
        try:
            await future
        finally:
            timer.cancel()
            self.remove_reader(sock)
            self.remove_writer(sock)

    async def sock_connect(self, sock, address):
        """The ordinary asyncio shape, and it does not block the loop.

        GemStone issues every connect non-blocking and reports EINPROGRESS as
        "started, not finished", so `connect` on a non-blocking socket starts
        the connect and raises BlockingIOError -- exactly what this loop wants.
        The wait then happens in select along with everything else, so other
        tasks keep running while a connect is outstanding.

        Retrying `connect` is the poll, and it reads the same answer CPython's
        own asyncio reads after writability: SO_ERROR (PyRawSocket >>
        ___connectCode___:).  So the sequence is CPython's -- EINPROGRESS, then
        EALREADY while it is still going, then EISCONN once it is done, or the
        real errno if it failed.

        EISCONN is success HERE even though it is an error to `connect`: it says
        the connect this coroutine started has completed.  And because EISCONN is
        an ordinary OSError rather than a BlockingIOError, the loop below cannot
        spin on it -- a connect that resolves always leaves through one of the
        two returns or the raise.
        """
        self._check_nonblocking(sock)
        while True:
            try:
                sock.connect(address)
                return None
            except BlockingIOError:
                await self._wait_connectable(sock)
            except OSError as exc:
                if exc.errno == _errno.EISCONN:
                    return None
                raise


def _set_result_unless_done(future, value):
    """A readiness callback that cannot hurt a waiter which has already been
    cancelled or resolved.  Level-triggered registrations can fire once more
    before a remove takes effect, and setting a result twice raises
    InvalidStateError."""
    if not future.done():
        future.set_result(value)


# --- the accessors --------------------------------------------------------

def new_event_loop():
    return EventLoop()


def get_running_loop():
    """The loop running RIGHT NOW, or RuntimeError.

    Raising is the contract, not a limitation: this is the canonical "am I
    inside async code?" test, and callers such as asgiref.local rely on the
    exception to take their synchronous path.
    """
    loop = _running_here()
    if loop is None:
        raise RuntimeError('no running event loop')
    return loop


def _get_running_loop():
    """CPython's private accessor: the loop or None, no raising."""
    return _running_here()


def get_event_loop():
    """The running loop if there is one, else the one set for this session,
    creating it on first use."""
    global _event_loop
    running = _running_here()
    if running is not None:
        return running
    if _event_loop is None:
        _event_loop = new_event_loop()
    return _event_loop


def set_event_loop(loop):
    global _event_loop
    _event_loop = loop


def get_event_loop_policy():
    return _Policy()


def set_event_loop_policy(policy):
    pass


def _get_event_loop_policy():
    """3.14 renamed the policy accessors to private names while deprecating
    them.  Both spellings are provided: the public pair is what older library
    code calls, the private pair is what CPython's own test suite calls --
    test_asyncgen's tearDown does ``asyncio.events._set_event_loop_policy(None)``
    for every test in AsyncGenAsyncioTest, so its absence failed 17 tests in
    teardown rather than in anything they were testing."""
    return get_event_loop_policy()


def _set_event_loop_policy(policy):
    set_event_loop_policy(policy)


class _Policy:
    """Just enough policy object for code that reaches through it."""

    def get_event_loop(self):
        return get_event_loop()

    def set_event_loop(self, loop):
        set_event_loop(loop)

    def new_event_loop(self):
        return new_event_loop()
