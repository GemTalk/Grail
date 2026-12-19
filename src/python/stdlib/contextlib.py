# GRAIL reduced contextlib.
#
# Covers contextmanager / asynccontextmanager / ExitStack / closing /
# aclosing / suppress / nullcontext / chdir and the abstract base classes.
# BOTH decorators now run the real single-yield protocol.  The header used
# to say generators weren't wired and the decorators were no-op
# pass-throughs; that stopped being true for @contextmanager some time
# ago, and the async half was still claiming "Grail has no async context
# managers, and `async with` is emitted as plain `with`" long after Grail
# grew async generators (asend/athrow/aclose) and real `async with`
# dispatch to __aenter__/__aexit__.
#
# The cost of that stale pass-through was not a NotImplementedError, which
# is what an unfinished stub ought to cost.  Returning the undecorated
# function meant `async with database():` met a bare async_generator and
# raised TypeError -- "does not support the asynchronous context manager
# protocol (missed __aexit__ method)" -- from inside the caller's block,
# where it looked like the caller's bug.  Found as one of the last two
# failures in test.test_asyncio.test_taskgroups, whose
# test_taskgroup_context_manager_exit_raises is precisely an
# @asynccontextmanager whose cleanup raises.
#
# ExitStack and AsyncExitStack are PORTED FROM CPython rather than
# approximated -- see the comment above _BaseExitStack for what the previous
# reduced ExitStack got wrong and why a faithful port became possible.
#
# Also covered, at the end of the file: redirect_stdout / redirect_stderr.
#
# NOTE for anyone adding an import here: this file imports nothing with state of
# its own per session at module level, on purpose; the two imports it has are
# further down, each with why it is safe.  contextlib is a DEPLOYED module, so a
# module-level ``import sys'' is bound once, at deploy time, to the DEPLOY
# session's sys instance -- and that is not the object a later session's print()
# consults.  Measured: ``contextlib.sys is sys'' answers False from a script, and
# a redirect written against the module-level name silently retargeted the wrong
# sys.  The redirect managers below import sys INSIDE their methods for exactly
# that reason.


class _GeneratorContextManagerBase:
    """Shared construction for @contextmanager and @asynccontextmanager.

    CPython's name, and CPython's (func, args, kwds) constructor.  The two
    decorators differ only in how they DRIVE the generator they build --
    next/throw against anext/athrow -- so building it lives here and
    nothing else does."""

    def __init__(self, func, args, kwds):
        self.gen = func(*args, **kwds)
        self.func, self.args, self.kwds = func, args, kwds
        doc = getattr(func, "__doc__", None)
        if doc is None:
            doc = type(self).__doc__
        self.__doc__ = doc

    def _recreate_cm(self):
        # These instances are one-shot, so a decorator has to rebuild the
        # context manager for each call it wraps.
        return self.__class__(self.func, self.args, self.kwds)


def contextmanager(func):
    """Decorator: turn a single-yield generator function into a
    context-manager factory."""

    def helper(*args, **kw):
        return _GeneratorContextManager(func, args, kw)

    # CPython's contextmanager wraps with functools.wraps, so the factory carries
    # the decorated function's identity -- name, doc, and __wrapped__.  Grail's
    # did not, which left callers unable to see what it wraps: singledispatchmethod
    # decides whether it is over a class-side method by inspecting its target, and
    # an opaque ``helper`` made a @classmethod look like a plain function.
    import functools
    functools.update_wrapper(helper, func)
    return helper


def asynccontextmanager(func):
    """@asynccontextmanager decorator -- @contextmanager's async twin.

        @asynccontextmanager
        async def db():
            <setup>
            try:
                yield <value>
            finally:
                <cleanup>

    makes ``async with db() as v:`` run <setup>, bind <value>, then run
    <cleanup> on the way out however the block leaves."""

    def helper(*args, **kwds):
        return _AsyncGeneratorContextManager(func, args, kwds)

    # Same reason as @contextmanager's: the factory has to carry the
    # decorated function's identity or callers cannot see what it wraps.
    import functools
    functools.update_wrapper(helper, func)
    return helper


class suppress:
    """`with suppress(ValueError): ...` swallows the named
    exception types raised in the block."""

    def __init__(self, *exceptions):
        self.exceptions = exceptions

    def __enter__(self):
        return None

    def __exit__(self, exc_type, exc, tb):
        if exc_type is None:
            return False
        for et in self.exceptions:
            # isinstance handles the subclass case too, so the explicit
            # issubclass check from CPython's contextlib isn't needed here
            # (and Grail doesn't expose issubclass as a builtin yet).
            if isinstance(exc, et):
                return True
        # As CPython 3.12+: from a group, suppress just the matching leaves
        # and re-raise what is left, or everything if nothing is.
        if isinstance(exc, BaseExceptionGroup):
            match, rest = exc.split(self.exceptions)
            if rest is None:
                return True
            raise rest
        return False


class nullcontext:
    """`with nullcontext(x):` yields x and does nothing on exit."""

    def __init__(self, enter_result=None):
        self.enter_result = enter_result

    def __enter__(self):
        return self.enter_result

    def __exit__(self, exc_type, exc, tb):
        return False

    async def __aenter__(self):
        return self.enter_result

    async def __aexit__(self, *excinfo):
        pass


class ContextDecorator:
    """Base adding ``@cm``-style decorator behaviour to a context
    manager class (django.db.transaction.Atomic subclasses it)."""

    def _recreate_cm(self):
        return self

    def __call__(self, func):
        def inner(*args, **kwds):
            with self._recreate_cm():
                return func(*args, **kwds)
        try:
            inner.__name__ = func.__name__
        except (AttributeError, TypeError):
            pass
        return inner


class AsyncContextDecorator:
    """@cm-style decorator behaviour for an ASYNC context manager class.

    Deliberately NOT a subclass of ContextDecorator: the only method that
    matters here is __call__, and inheriting the synchronous one produced a
    wrapper that ran ``with self._recreate_cm()'' -- a plain ``with'' over
    an object that has only __aenter__/__aexit__.  Sharing the base looked
    like reuse and was the one thing that could not be shared."""

    def _recreate_cm(self):
        return self

    def __call__(self, func):
        async def inner(*args, **kwds):
            async with self._recreate_cm():
                return await func(*args, **kwds)
        try:
            inner.__name__ = func.__name__
        except (AttributeError, TypeError):
            pass
        return inner


# The two abstract context managers are upstream's, with ONE respelling:
# ``metaclass=ABCMeta'' where CPython writes ``(abc.ABC)''.  Grail's abc.ABC is
# a plain marker class (abc.py says why), so it carries none of the three things
# test_contextlib[_async]'s TestAbstract* cases check -- and an explicit ABCMeta
# carries all of them:
#   * instantiating a subclass that leaves __exit__/__aexit__ abstract raises
#     TypeError (Object >> ___allocateInstance___:kw: keys that on ABCMeta);
#   * __subclasshook__ is consulted, so a class that merely DEFINES the pair is
#     a subclass, and one that sets either to None is not;
#   * ``__slots__ = ()'' -- with the base slotless too, a slotted subclass has
#     no __dict__ and refuses a stray attribute.
# This import is at module level because a class statement needs its metaclass
# at creation and cannot defer it into a method.  It is
# safe where ``import sys'' was not: the
# NOTE at the top is about a deploy-time binding to a SESSION-specific instance,
# and ABCMeta / abstractmethod are classes and functions, identical in every
# session -- the abstractness gate matches ABCMeta by name in any case.
from abc import ABCMeta as _ABCMeta, abstractmethod as _abstractmethod
# CPython's contextlib has ``from functools import wraps'' at module level, so
# ``contextlib.wraps'' is functools.wraps, and test_socket decorates with it.
# Safe here for the same reason as the abc import above: wraps is a function,
# the same in every session.
from functools import wraps


def _check_methods(C, *methods):
    # _collections_abc._check_methods, inlined: Grail's _collections_abc is a
    # re-export shim that does not carry it.
    mro = C.__mro__
    for method in methods:
        for B in mro:
            if method in B.__dict__:
                if B.__dict__[method] is None:
                    return NotImplemented
                break
        else:
            return NotImplemented
    return True


class AbstractContextManager(metaclass=_ABCMeta):
    """An abstract base class for context managers."""

    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's

    __slots__ = ()

    def __enter__(self):
        """Return `self` upon entering the runtime context."""
        return self

    @_abstractmethod
    def __exit__(self, exc_type, exc_value, traceback):
        """Raise any exception triggered within the runtime context."""
        return None

    @classmethod
    def __subclasshook__(cls, C):
        if cls is AbstractContextManager:
            return _check_methods(C, "__enter__", "__exit__")
        return NotImplemented


class AbstractAsyncContextManager(metaclass=_ABCMeta):
    """An abstract base class for asynchronous context managers."""

    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's

    __slots__ = ()

    async def __aenter__(self):
        """Return `self` upon entering the runtime context."""
        return self

    @_abstractmethod
    async def __aexit__(self, exc_type, exc_value, traceback):
        """Raise any exception triggered within the runtime context."""
        return None

    @classmethod
    def __subclasshook__(cls, C):
        if cls is AbstractAsyncContextManager:
            return _check_methods(C, "__aenter__", "__aexit__")
        return NotImplemented


# ---------------------------------------------------------------------------
# ExitStack / AsyncExitStack, PORTED FROM CPython 3.14 rather than
# approximated.  The previous ExitStack was a "bare minimum: track callbacks
# to run on exit" list, and the four things it got wrong were not corners:
#
#   * __exit__ passed (None, None, None) to every callback and wrapped each
#     in ``except Exception: pass``.  So a context manager could not SEE the
#     exception, could not SUPPRESS it by returning true, and an exception
#     raised BY a cleanup was swallowed silently -- three of the guarantees
#     the protocol exists to provide.
#   * callback() could not capture arguments, because a comment said Grail's
#     call-site ``*``-unpack was not ready.  It is, and has been for a while;
#     the constraint was stale, not real.
#   * push() called __enter__, which it must not: push registers an ALREADY
#     entered manager's __exit__.
#   * AsyncExitStack was an alias for this class, so ``async with`` on one
#     failed with "does not support the asynchronous context manager protocol
#     (missed __aexit__ method)" -- 26 of test_contextlib_async's failures.
#
# Porting rather than repairing is what makes the exception plumbing right:
# _fix_exception_context and the re-raise dance below are subtle (CPython
# issue 20317), and every language feature they need -- ``*args`` unpacking,
# sys.exception(), types.MethodType over an unbound dunder, __traceback__,
# and a bare ``raise`` preserving __context__ -- was measured working in
# Grail first.
#
# ONE DELIBERATE DEVIATION FROM THE UPSTREAM TEXT, forced by this file.
# (There were two.  ``__exit__(self, *exc_details)`` had to be spelled with
# three named parameters, because a Grail method whose only positional
# parameter was ``*args`` did not override a fixed-arity method inherited
# from a base -- every call reached AbstractContextManager.__exit__ and the
# stack unwound nothing, silently.  That was a codegen defect, since fixed:
# FunctionDefAst now offers fixed-arity forwarders for a varargs def too,
# so the upstream signature is back.)
#   * a plain list replaces collections.deque.  Only append/pop/truthiness
#     are used, which a list does identically, and this module may not carry
#     module-level imports (see the NOTE at the top -- contextlib is DEPLOYED,
#     so a module-level import binds to the deploy session's object).
#   * sys and MethodType are imported INSIDE the methods that need them, for
#     that same reason.


class _BaseExitStack:
    """A base class for ExitStack and AsyncExitStack."""

    @staticmethod
    def _create_exit_wrapper(cm, cm_exit):
        from types import MethodType
        return MethodType(cm_exit, cm)

    @staticmethod
    def _create_cb_wrapper(callback, /, *args, **kwds):
        def _exit_wrapper(exc_type, exc, tb):
            callback(*args, **kwds)
        return _exit_wrapper

    def __init__(self):
        self._exit_callbacks = []

    def pop_all(self):
        """Preserve the context stack by transferring it to a new instance."""
        new_stack = type(self)()
        new_stack._exit_callbacks = self._exit_callbacks
        self._exit_callbacks = []
        return new_stack

    def push(self, exit):
        """Registers a callback with the standard __exit__ method signature.

        Can suppress exceptions the same way __exit__ method can.
        Also accepts any object with an __exit__ method (registering a call
        to the method instead of the object itself).
        """
        # We use an unbound method rather than a bound method to follow
        # the standard lookup behaviour for special methods.
        _cb_type = type(exit)

        try:
            exit_method = _cb_type.__exit__
        except AttributeError:
            # Not a context manager, so assume it's a callable.
            self._push_exit_callback(exit)
        else:
            self._push_cm_exit(exit, exit_method)
        return exit  # Allow use as a decorator.

    def enter_context(self, cm):
        """Enters the supplied context manager.

        If successful, also pushes its __exit__ method as a callback and
        returns the result of the __enter__ method.
        """
        # We look up the special methods on the type to match the with
        # statement.
        cls = type(cm)
        try:
            _enter = cls.__enter__
            _exit = cls.__exit__
        except AttributeError:
            raise TypeError("'" + cls.__module__ + "." + cls.__qualname__
                            + "' object does not support the context manager"
                            " protocol") from None
        result = _enter(cm)
        self._push_cm_exit(cm, _exit)
        return result

    def callback(self, callback, /, *args, **kwds):
        """Registers an arbitrary callback and arguments.

        Cannot suppress exceptions.
        """
        _exit_wrapper = self._create_cb_wrapper(callback, *args, **kwds)

        # We changed the signature, so using @wraps is not appropriate, but
        # setting __wrapped__ may still help with introspection.
        _exit_wrapper.__wrapped__ = callback
        self._push_exit_callback(_exit_wrapper)
        return callback  # Allow use as a decorator

    def _push_cm_exit(self, cm, cm_exit):
        """Helper to correctly register callbacks to __exit__ methods."""
        _exit_wrapper = self._create_exit_wrapper(cm, cm_exit)
        self._push_exit_callback(_exit_wrapper, True)

    def _push_exit_callback(self, callback, is_sync=True):
        self._exit_callbacks.append((is_sync, callback))


class ExitStack(_BaseExitStack, AbstractContextManager):
    """Context manager for dynamic management of a stack of exit callbacks."""

    def __enter__(self):
        return self

    def __exit__(self, *exc_details):
        import sys
        exc = exc_details[1]
        received_exc = exc is not None

        # We manipulate the exception state so it behaves as though
        # we were actually nesting multiple with statements
        frame_exc = sys.exception()

        def _fix_exception_context(new_exc, old_exc):
            # Context may not be correct, so find the end of the chain
            while 1:
                exc_context = new_exc.__context__
                if exc_context is None or exc_context is old_exc:
                    # Context is already set correctly (see issue 20317)
                    return
                if exc_context is frame_exc:
                    break
                new_exc = exc_context
            # Change the end of the chain to point to the exception
            # we expect it to reference
            new_exc.__context__ = old_exc

        # Callbacks are invoked in LIFO order to match the behaviour of
        # nested context managers
        suppressed_exc = False
        pending_raise = False
        while self._exit_callbacks:
            is_sync, cb = self._exit_callbacks.pop()
            try:
                if exc is None:
                    exc_details = None, None, None
                else:
                    exc_details = type(exc), exc, exc.__traceback__
                if cb(*exc_details):
                    suppressed_exc = True
                    pending_raise = False
                    exc = None
            except BaseException as new_exc:
                # simulate the stack of exceptions by setting the context
                _fix_exception_context(new_exc, exc)
                pending_raise = True
                exc = new_exc

        if pending_raise:
            try:
                # bare "raise exc" replaces our carefully set-up context
                fixed_ctx = exc.__context__
                raise exc
            except BaseException:
                exc.__context__ = fixed_ctx
                raise
        return received_exc and suppressed_exc

    def close(self):
        """Immediately unwind the context stack."""
        self.__exit__(None, None, None)


class AsyncExitStack(_BaseExitStack, AbstractAsyncContextManager):
    """Async context manager for dynamic management of a stack of exit
    callbacks."""

    @staticmethod
    def _create_async_exit_wrapper(cm, cm_exit):
        from types import MethodType
        return MethodType(cm_exit, cm)

    @staticmethod
    def _create_async_cb_wrapper(callback, /, *args, **kwds):
        async def _exit_wrapper(exc_type, exc, tb):
            await callback(*args, **kwds)
        return _exit_wrapper

    async def enter_async_context(self, cm):
        """Enters the supplied async context manager.

        If successful, also pushes its __aexit__ method as a callback and
        returns the result of the __aenter__ method.
        """
        cls = type(cm)
        try:
            _enter = cls.__aenter__
            _exit = cls.__aexit__
        except AttributeError:
            raise TypeError("'" + cls.__module__ + "." + cls.__qualname__
                            + "' object does not support the asynchronous"
                            " context manager protocol") from None
        result = await _enter(cm)
        self._push_async_cm_exit(cm, _exit)
        return result

    def push_async_exit(self, exit):
        """Registers a coroutine function with the standard __aexit__ method
        signature.

        Can suppress exceptions the same way __aexit__ method can.
        Also accepts any object with an __aexit__ method (registering a call
        to the method instead of the object itself).
        """
        _cb_type = type(exit)
        try:
            exit_method = _cb_type.__aexit__
        except AttributeError:
            # Not an async context manager, so assume it's a coroutine function
            self._push_exit_callback(exit, False)
        else:
            self._push_async_cm_exit(exit, exit_method)
        return exit  # Allow use as a decorator

    def push_async_callback(self, callback, /, *args, **kwds):
        """Registers an arbitrary coroutine function and arguments.

        Cannot suppress exceptions.
        """
        _exit_wrapper = self._create_async_cb_wrapper(callback, *args, **kwds)

        # We changed the signature, so using @wraps is not appropriate, but
        # setting __wrapped__ may still help with introspection.
        _exit_wrapper.__wrapped__ = callback
        self._push_exit_callback(_exit_wrapper, False)
        return callback  # Allow use as a decorator

    async def aclose(self):
        """Immediately unwind the context stack."""
        await self.__aexit__(None, None, None)

    def _push_async_cm_exit(self, cm, cm_exit):
        """Helper to correctly register coroutine function to __aexit__
        method."""
        _exit_wrapper = self._create_async_exit_wrapper(cm, cm_exit)
        self._push_exit_callback(_exit_wrapper, False)

    async def __aenter__(self):
        return self

    async def __aexit__(self, *exc_details):
        import sys
        exc = exc_details[1]
        received_exc = exc is not None

        # We manipulate the exception state so it behaves as though
        # we were actually nesting multiple with statements
        frame_exc = sys.exception()

        def _fix_exception_context(new_exc, old_exc):
            # Context may not be correct, so find the end of the chain
            while 1:
                exc_context = new_exc.__context__
                if exc_context is None or exc_context is old_exc:
                    # Context is already set correctly (see issue 20317)
                    return
                if exc_context is frame_exc:
                    break
                new_exc = exc_context
            # Change the end of the chain to point to the exception
            # we expect it to reference
            new_exc.__context__ = old_exc

        # Callbacks are invoked in LIFO order to match the behaviour of
        # nested context managers
        suppressed_exc = False
        pending_raise = False
        while self._exit_callbacks:
            is_sync, cb = self._exit_callbacks.pop()
            try:
                if exc is None:
                    exc_details = None, None, None
                else:
                    exc_details = type(exc), exc, exc.__traceback__
                if is_sync:
                    cb_suppress = cb(*exc_details)
                else:
                    cb_suppress = await cb(*exc_details)

                if cb_suppress:
                    suppressed_exc = True
                    pending_raise = False
                    exc = None
            except BaseException as new_exc:
                _fix_exception_context(new_exc, exc)
                pending_raise = True
                exc = new_exc

        if pending_raise:
            try:
                # bare "raise exc" replaces our carefully set-up context
                fixed_ctx = exc.__context__
                raise exc
            except BaseException:
                exc.__context__ = fixed_ctx
                raise
        return received_exc and suppressed_exc


class _GeneratorContextManager(
    _GeneratorContextManagerBase,
    AbstractContextManager,
    ContextDecorator,
):
    """Wraps a generator that has yielded exactly once.  __enter__
    advances to the yield and returns the yielded value; __exit__
    advances past the yield (or throws an exception in) to run any
    cleanup code.

    The name is CPython's, and so is the (func, args, kwds) constructor:
    code that subclasses this — test_with's MockContextManager does, and
    calls the unbound __enter__/__exit__ on itself — needs both.  Grail
    called it _GeneratorCM and took an already-built generator, which was
    private-in-practice but not importable under the documented name.

    The bases are CPython's too, which is why this class sits below the
    ABCs rather than beside @contextmanager.  Without ContextDecorator a
    ``@woohoo()``-decorated function met "'_GeneratorContextManager' object
    is not callable"; the async twin already had its three bases."""

    def __enter__(self):
        # As CPython: drop the references to the arguments.  Only the
        # never-entered instance a decorator holds needs them, to rebuild
        # itself in _recreate_cm; an entered one is single-use, and keeping
        # them pinned the call's arguments for the life of the block
        # (test_nokeepref).
        del self.args, self.kwds, self.func
        try:
            return next(self.gen)
        except StopIteration:
            raise RuntimeError("generator didn't yield") from None

    def __exit__(self, typ, value, traceback):
        if typ is None:
            try:
                next(self.gen)
            except StopIteration:
                return False
            else:
                raise RuntimeError("generator didn't stop")
        else:
            if value is None:
                # Only the exception type was supplied; the generator has
                # to be thrown an instance.
                value = typ()
            try:
                self.gen.throw(value)
            except StopIteration as exc:
                # Suppress StopIteration *unless* it is the exception we
                # threw in: __exit__() must not swallow that one.
                return exc is not value
            except RuntimeError as exc:
                # Don't re-raise the passed-in exception.  Its traceback goes
                # back to the one the with statement passed in, here and
                # below: throw() added the generator's frames and this
                # __exit__'s on top of it, and the with statement re-raises
                # the exception as it arrived (CPython does the same).
                if exc is value:
                    exc.__traceback__ = traceback
                    return False
                # Avoid suppressing if a StopIteration exception was passed
                # to throw() and later wrapped into a RuntimeError (see
                # PEP 479 / bpo-27122).
                if isinstance(value, StopIteration) and exc.__cause__ is value:
                    value.__traceback__ = traceback
                    return False
                raise
            except BaseException as exc:
                # Only re-raise if it's *not* the exception that was passed
                # to throw(): the generator re-raising it means it did not
                # handle it, so __exit__ must not suppress.
                if exc is not value:
                    raise
                exc.__traceback__ = traceback
                return False
            raise RuntimeError("generator didn't stop after throw()")


# Grail's former private name for the above, kept so any in-tree caller
# that predates the rename keeps working.
_GeneratorCM = _GeneratorContextManager


class _AsyncGeneratorContextManager(
    _GeneratorContextManagerBase,
    AbstractAsyncContextManager,
    AsyncContextDecorator,
):
    """Helper for the @asynccontextmanager decorator."""

    async def __aenter__(self):
        # Drop the argument references, as CPython and the synchronous
        # __enter__ do: an entered instance cannot be recreated anyway.
        del self.args, self.kwds, self.func
        try:
            return await anext(self.gen)
        except StopAsyncIteration:
            raise RuntimeError("generator didn't yield") from None

    async def __aexit__(self, typ, value, traceback):
        if typ is None:
            try:
                await anext(self.gen)
            except StopAsyncIteration:
                return False
            else:
                try:
                    raise RuntimeError("generator didn't stop")
                finally:
                    await self.gen.aclose()
        else:
            if value is None:
                # Only the type was supplied; athrow needs an instance, and
                # we need one we can compare identities against below.
                value = typ()
            try:
                await self.gen.athrow(value)
            except StopAsyncIteration as exc:
                # Suppress it UNLESS it is the very exception we threw in:
                # a StopAsyncIteration raised inside the block must not be
                # swallowed just because it looks like generator exhaustion.
                return exc is not value
            except RuntimeError as exc:
                # Do not re-raise what we threw in (CPython issue 27122).
                if exc is value:
                    exc.__traceback__ = traceback
                    return False
                # PEP 479: a Stop(Async)Iteration thrown in can come back
                # wrapped in a RuntimeError.  Only treat it as ours when the
                # thing it wraps really is the exception we threw.
                if (
                    isinstance(value, (StopIteration, StopAsyncIteration))
                    and exc.__cause__ is value
                ):
                    value.__traceback__ = traceback
                    return False
                raise
            except BaseException as exc:
                # athrow has to RAISE to signal "not handled", but __aexit__
                # signals that by returning false.  Re-raise only what is
                # NOT the exception we threw in; anything else is a genuine
                # failure of the cleanup code and belongs to the caller.
                if exc is not value:
                    raise
                exc.__traceback__ = traceback
                return False
            try:
                raise RuntimeError("generator didn't stop after athrow()")
            finally:
                await self.gen.aclose()


# closing and aclosing are CLASSES, as CPython's are.  They were factory
# functions returning a private context class, so an instance's __doc__
# was that class's (None) rather than closing's -- test_instance_docs
# passed only while a module-level def's own __doc__ was None too.
class closing(AbstractContextManager):
    """Context to automatically close something at the end of a block.

    Code like this:

        with closing(<module>.open(<arguments>)) as f:
            <block>

    is equivalent to this:

        f = <module>.open(<arguments>)
        try:
            <block>
        finally:
            f.close()

    """
    def __init__(self, thing):
        self.thing = thing
    def __enter__(self):
        return self.thing
    def __exit__(self, *exc_info):
        self.thing.close()


class aclosing(AbstractAsyncContextManager):
    """Async context manager for safely finalizing an asynchronously cleaned-up
    resource such as an async generator, calling its ``aclose()`` method.

    Code like this:

        async with aclosing(<module>.fetch(<arguments>)) as agen:
            <block>

    is equivalent to this:

        agen = <module>.fetch(<arguments>)
        try:
            <block>
        finally:
            await agen.aclose()

    """
    def __init__(self, thing):
        self.thing = thing
    async def __aenter__(self):
        return self.thing
    async def __aexit__(self, *exc_info):
        await self.thing.aclose()


class chdir(AbstractContextManager):
    """Non thread-safe context manager to change the current working directory.

    CPython's.  It raised NotImplementedError, but os.chdir/os.getcwd are
    native in Grail, so there was nothing missing beneath it.  ``os`` is
    imported in the methods, for the deploy-time reason in the NOTE at the
    top of this file."""

    def __init__(self, path):
        self.path = path
        self._old_cwd = []

    def __enter__(self):
        import os
        self._old_cwd.append(os.getcwd())
        os.chdir(self.path)

    def __exit__(self, *excinfo):
        import os
        os.chdir(self._old_cwd.pop())


class _RedirectStream:
    """Shared machinery for redirect_stdout and redirect_stderr.

    The saved targets are a STACK, not a single slot, which is what makes the
    manager re-entrant -- ``with redirect_stdout(a): with redirect_stdout(b):``
    unwinds to a and then to the original.  CPython does the same, and the
    stack costs one list.
    """

    _stream = None

    def __init__(self, new_target):
        self._new_target = new_target
        self._old_targets = []

    def __enter__(self):
        # Imported HERE, not at module scope.  contextlib is deployed, so a
        # module-level binding would be the deploy session's sys instance --
        # a different object from the one print() reads in this session, so
        # the redirect would set a name nothing consults.  A call-time import
        # resolves through this session's sys.modules.
        import sys
        self._old_targets.append(getattr(sys, self._stream))
        setattr(sys, self._stream, self._new_target)
        return self._new_target

    def __exit__(self, exctype, excinst, exctb):
        import sys
        setattr(sys, self._stream, self._old_targets.pop())
        return False


class redirect_stdout(_RedirectStream):
    """Temporarily send ``sys.stdout`` somewhere else.

        with redirect_stdout(io.StringIO()) as buf:
            print("captured")

    Grail note: this rebinds the NAME ``sys.stdout``, so it captures whatever
    consults that name -- ``print()`` does.  Anything writing to a file handle
    it grabbed earlier, or to Smalltalk's ``GsFile stdout``, is unaffected, the
    same way CPython cannot redirect a C extension's own ``stdout``.
    """

    _stream = "stdout"


class redirect_stderr(_RedirectStream):
    """Temporarily send ``sys.stderr`` somewhere else.  See redirect_stdout."""

    _stream = "stderr"
