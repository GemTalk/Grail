"""allow programmer to define multiple exit functions to be executed
upon normal program termination.

Two public functions, register and unregister, are defined.
"""

# CPython's is C (Modules/atexitmodule.c); this follows it.
#
# When they run: at the end of what ./grail runs -- a script, -c, -m or the
# prompt -- after the program's own report of an uncaught exception and before
# its exit status (scripts/grail.tpz, importlib class >> ___runExitFunctions___).
# os._exit() skips them, as CPython's does.  A session that is not such a run
# (a test shard, an embedder's, a GCI client's) has no end that Python code
# could be called from, so there they run only when _run_exitfuncs() is called.

import sys

from _grail_session import SessionDict

__all__ = ["register", "unregister"]

# CPython keeps the callbacks in the interpreter, not in the module, so two
# instances of the module share them (bpo-42639).  Here they are the session's,
# which also keeps them out of a commit.
#
#   'callbacks'  (func, args, kwargs) triples, the last registered first
#   'run'        _run_exitfuncs, for the launcher
_state = SessionDict("atexit")


def _callbacks():
    callbacks = _state.get("callbacks")
    if callbacks is None:
        # importlib makes it too, when it binds a deployed module whose body
        # registered callbacks (___replayExitCallbacksOf___:).
        callbacks = _state["callbacks"] = []
    if "run" not in _state:
        _state["run"] = _run_exitfuncs
    return callbacks


def register(*args, **kwargs):
    """Register a function to be executed upon normal program termination

    func - function to be called at exit
    args - optional arguments to pass to func
    kwargs - optional keyword arguments to pass to func

    func is returned to facilitate usage as a decorator."""
    if not args:
        raise TypeError("register() takes at least 1 argument (0 given)")
    func = args[0]
    if not callable(func):
        raise TypeError("the first argument must be callable")
    entry = (func, args[1:], kwargs)
    _callbacks().insert(0, entry)
    # A module body's are registered again where the deployed module is bound.
    sys.___noteExitCallback___(entry, True)
    return func


def unregister(func, /):
    """Unregister an exit function which was previously registered using
atexit.register

    func - function to be unregistered"""
    # The comparison can run Python code that unregisters callbacks or clears
    # them, so the entry found may have moved, or gone.
    callbacks = _callbacks()
    i = len(callbacks) - 1
    while i >= 0:
        entry = callbacks[i]
        if func is entry[0] or func == entry[0]:
            j = min(len(callbacks) - 1, i)
            while j >= 0:
                if callbacks[j] is entry:
                    del callbacks[j]
                    sys.___noteExitCallback___(entry, False)
                    i = j
                    break
                j -= 1
        i = min(i, len(callbacks)) - 1


def _clear():
    """Clear the list of previously registered exit functions."""
    callbacks = _callbacks()
    for entry in callbacks:
        sys.___noteExitCallback___(entry, False)
    del callbacks[:]


def _ncallbacks():
    """Return the number of registered exit functions."""
    return len(_callbacks())


def _run_exitfuncs():
    """Run all registered exit functions.

If a callback raises an exception, it is logged with sys.unraisablehook."""
    # Over a copy, then cleared: a callback registered by a callback is not run.
    for func, args, kwargs in list(_callbacks()):
        try:
            func(*args, **kwargs)
        except BaseException as exc:
            sys.___writeUnraisable___(
                exc, f"Exception ignored in atexit callback {func!r}")
    _clear()
