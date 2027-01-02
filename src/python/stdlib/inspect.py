# GRAIL: inspect, part Grail's own and part CPython 3.14.8's.
#
# It began as a stub of the predicates that packages call at runtime, and
# grew as they needed more.  What reads CPython's frame and code internals
# is Grail's own: the predicates, getsource and its file lookups, getattr_static,
# getfullargspec, getclosurevars, and signature()'s resolution, which reads the
# parameter spec Grail's compiler stamps on a def rather than a code object.
# The rest is CPython's, verbatim or with a GRAIL comment where it differs:
# __all__, the Parameter, Signature, BoundArguments and _ParameterKind classes,
# getmembers, getdoc, getcomments, getmodule, unwrap, getblock with
# BlockFinder, getcallargs, getargvalues, the generator and coroutine state
# and locals functions, getinnerframes, trace, FrameInfo and Traceback.

# Underscored so ``from inspect import *`` does not re-export them, which is
# what CPython's own inspect does with its imports.
import functools as _functools
import sys as _sys
import types as _types
# CPython 3.14 re-exports annotationlib's get_annotations as inspect's own:
# ``from inspect import get_annotations'' is the documented spelling, and the
# PEP 695 fixture module nested in test_inspect uses it.
from annotationlib import get_annotations  # re-exported
from collections import namedtuple as _namedtuple
from collections import OrderedDict as _OrderedDict
import enum
from keyword import iskeyword as _iskeyword


# CPython's own list, verbatim.  Grail defines every name in it.
__all__ = [
    "AGEN_CLOSED",
    "AGEN_CREATED",
    "AGEN_RUNNING",
    "AGEN_SUSPENDED",
    "ArgInfo",
    "Arguments",
    "Attribute",
    "BlockFinder",
    "BoundArguments",
    "BufferFlags",
    "CORO_CLOSED",
    "CORO_CREATED",
    "CORO_RUNNING",
    "CORO_SUSPENDED",
    "CO_ASYNC_GENERATOR",
    "CO_COROUTINE",
    "CO_GENERATOR",
    "CO_ITERABLE_COROUTINE",
    "CO_NESTED",
    "CO_NEWLOCALS",
    "CO_NOFREE",
    "CO_OPTIMIZED",
    "CO_VARARGS",
    "CO_VARKEYWORDS",
    "CO_HAS_DOCSTRING",
    "CO_METHOD",
    "ClassFoundException",
    "ClosureVars",
    "EndOfBlock",
    "FrameInfo",
    "FullArgSpec",
    "GEN_CLOSED",
    "GEN_CREATED",
    "GEN_RUNNING",
    "GEN_SUSPENDED",
    "Parameter",
    "Signature",
    "TPFLAGS_IS_ABSTRACT",
    "Traceback",
    "classify_class_attrs",
    "cleandoc",
    "currentframe",
    "findsource",
    "formatannotation",
    "formatannotationrelativeto",
    "formatargvalues",
    "get_annotations",
    "getabsfile",
    "getargs",
    "getargvalues",
    "getasyncgenlocals",
    "getasyncgenstate",
    "getattr_static",
    "getblock",
    "getcallargs",
    "getclasstree",
    "getclosurevars",
    "getcomments",
    "getcoroutinelocals",
    "getcoroutinestate",
    "getdoc",
    "getfile",
    "getframeinfo",
    "getfullargspec",
    "getgeneratorlocals",
    "getgeneratorstate",
    "getinnerframes",
    "getlineno",
    "getmembers",
    "getmembers_static",
    "getmodule",
    "getmodulename",
    "getmro",
    "getouterframes",
    "getsource",
    "getsourcefile",
    "getsourcelines",
    "indentsize",
    "isabstract",
    "isasyncgen",
    "isasyncgenfunction",
    "isawaitable",
    "isbuiltin",
    "isclass",
    "iscode",
    "iscoroutine",
    "iscoroutinefunction",
    "isdatadescriptor",
    "isframe",
    "isfunction",
    "isgenerator",
    "isgeneratorfunction",
    "isgetsetdescriptor",
    "ismemberdescriptor",
    "ismethod",
    "ismethoddescriptor",
    "ismethodwrapper",
    "ismodule",
    "ispackage",
    "isroutine",
    "istraceback",
    "markcoroutinefunction",
    "signature",
    "stack",
    "trace",
    "unwrap",
    "walktree",
]


# CPython's code-object flag bits, exposed here because that is where Python
# code reads them from (``from inspect import CO_COROUTINE``).  The values are
# CPython's and are part of the language surface, not an implementation
# detail -- test.test_builtin imports CO_COROUTINE and masks co_flags with it.
#
# THE FLAGS ARE REAL, AND THE PREDICATES NOW USE THEM.  This comment used to
# claim a Grail PyCode carries no flags word.  It does: FunctionDefAst >>
# emitCoFlags computes one from the AST, so ``async def f()`` reports 131
# (OPTIMIZED|NEWLOCALS|COROUTINE) where a plain def reports 3, with CO_GENERATOR
# and CO_ASYNC_GENERATOR set from whether the body yields.
#
# iscoroutinefunction / isgeneratorfunction / isasyncgenfunction are CPython's
# real implementation: a mask against co_flags, through _has_code_flag's
# method/partial unwrapping.  They were stubs for a recorded reason -- the
# honest mask once hung ``import django.http.response`` indefinitely -- and
# were unstubbed only after re-measuring: the import completes and
# test___all__ holds its 23 seconds, the asgiref loop having been fixed from
# underneath by the callable-classification work.  docs/Issues.md carries the
# full history.
CO_OPTIMIZED = 0x0001
CO_NEWLOCALS = 0x0002
CO_VARARGS = 0x0004
CO_VARKEYWORDS = 0x0008
CO_NESTED = 0x0010
CO_GENERATOR = 0x0020
CO_NOFREE = 0x0040
CO_COROUTINE = 0x0080
CO_ITERABLE_COROUTINE = 0x0100
CO_ASYNC_GENERATOR = 0x0200
CO_HAS_DOCSTRING = 0x4000000
CO_METHOD = 0x8000000


def ismethod(obj):
    """True if obj is a bound method -- CPython's own test,
    ``isinstance(obj, types.MethodType)``.

    It used to be ``type(obj).__name__ == 'BoundMethod'``, and Grail's type
    names do not line up with CPython's function/method split (#1458):

      * a MODULE-LEVEL def is a BoundMethod bound to its module, so it read as
        a method.  pluggy strips the first parameter of anything ismethod
        accepts, as ``self'' -- every pytest hookspec is a module function, so
        each lost its first argument and PytestPluginManager() refused its own
        hookimpls;
      * a DECORATED method read through an instance is a MethodBinding, so it
        read as neither method nor routine, and pluggy silently registered no
        @hookimpl on a plugin class.

    types.MethodType's metaclass draws CPython's line from what the binding is
    FOR (see _types._MethodTypeMeta), and FunctionType's from what the callable
    is; asking them keeps one classification rather than two."""
    return isinstance(obj, _types.MethodType)


def isfunction(obj):
    """True if obj is a Python function -- CPython's
    ``isinstance(obj, types.FunctionType)``.  That covers Grail's three
    spellings of one: a module-level def (a BoundMethod on its module), a
    nested def or lambda (an ExecBlock), and a method read through its class
    (an UnboundMethod, which classify_class_attrs needs counted or every such
    method reads as "data").  See _types._FunctionTypeMeta."""
    return isinstance(obj, _types.FunctionType)


def isclass(obj):
    return isinstance(obj, type)


def _unwrap_callable(obj):
    """obj with its method, functools.partialmethod and functools.partial
    wrappers taken off: what CPython's _has_code_flag reaches through
    functools._unwrap_partialmethod, its ismethod loop and
    functools._unwrap_partial.

    In any order, until none is left, because Grail's shapes are not
    CPython's.  A partialmethod read through an instance is a bound method
    whose __func__ is the partialmethod, and read through its class it is the
    partialmethod itself; CPython answers a partial, or a function naming it
    in ``__partialmethod__''.

    A function is not unwrapped.  Grail's functions answered ``__func__''
    until #2635 -- a module-level def answered itself, and a def read through
    its class an object that does not carry the function's attributes, so
    markcoroutinefunction's marker would have been lost -- and the isfunction
    test still guards any callable whose type reads as a function.

    Cheap tests first, because asgiref asks iscoroutinefunction of every
    callable it wraps.  The wrappers are told by type NAME, which costs a
    third of an isinstance of functools.partialmethod, and isfunction is
    asked only of an object with a ``__func__'' of its own."""
    for _ in range(16):
        name = type(obj).__name__
        if name == 'partial' or name == 'partialmethod':
            nxt = getattr(obj, 'func', None)
        else:
            nxt = getattr(obj, '__func__', None)
            if nxt is not None and nxt is not obj and isfunction(obj):
                break
        if nxt is None or nxt is obj:
            break
        obj = nxt
    return obj


def _has_code_flag(obj, flag, unwrapped=False):
    """CPython's _has_code_flag, in Grail's shapes (_unwrap_callable), then
    the code object's flags.  co_flags is real here -- FunctionDefAst >>
    emitCoFlags computes CPython's word, so an ``async def'' carries
    CO_COROUTINE, a yielding def CO_GENERATOR, and an async generator
    CO_ASYNC_GENERATOR."""
    try:
        if not unwrapped:
            obj = _unwrap_callable(obj)
        code = getattr(obj, '__code__', None)
        return bool(code is not None and (code.co_flags & flag))
    except Exception:
        return False


def iscoroutinefunction(obj):
    """CPython's own rule: the CO_COROUTINE bit of co_flags, or the explicit
    markcoroutinefunction() marker.

    This was a marker-only stub for a recorded reason: the honest mask once
    hung ``import django.http.response`` indefinitely (docs/Issues.md).
    Re-measured before unstubbing: the import completes and test___all__
    runs in its usual 23 seconds -- the loop was in what asgiref did with a
    truthful answer, and this month's callable-classification work
    (MethodType/FunctionType, __wrapped__, __globals__) fixed whatever it
    keyed on.  isgeneratorfunction and isasyncgenfunction are unstubbed
    with it: same mask, different bit.

    The marker is read through methods and partials, as CPython reads it:
    a marked function stays one when it is bound, or wrapped in a
    functools.partial.  Unwrapped once, for both: the walk is most of the
    cost of a call."""
    try:
        obj = _unwrap_callable(obj)
    except Exception:
        return False
    if _has_code_flag(obj, CO_COROUTINE, unwrapped=True):
        return True
    try:
        return getattr(obj, '_is_coroutine_marker', None) is True
    except Exception:
        return False


def markcoroutinefunction(func):
    """Mark func as a coroutine function for iscoroutinefunction().

    A method, classmethod or staticmethod is unwrapped first, and its
    function is what is marked and returned, as CPython does: so a marked
    classmethod reads, through its class, as a function that is marked.
    A function is not unwrapped (_unwrap_callable).

    The marker is a plain attribute.  Callables that reject attribute stores
    are left unmarked; they then test False, which keeps callers on their
    sync paths.
    """
    if hasattr(func, '__func__') and not isfunction(func):
        func = func.__func__
    try:
        func._is_coroutine_marker = True
    except Exception:
        pass
    return func


def iscoroutine(obj):
    """True for a coroutine OBJECT -- what ``async def f()'' answers.

    Was hardcoded False, which predates coroutine objects existing at all
    (async def used to compile as a plain def).  Now that it answers a real
    PythonCoroutine, the honest test is against types.CoroutineType, which
    _types.py derives from a live coroutine.

    This is a dispatch decision, not introspective trivia: asgiref, anyio and
    starlette all ask ``iscoroutine(result)'' to decide whether to await what
    a call returned.  Answering False about a real coroutine means the caller
    treats it as a plain value and the body never runs.
    """
    return isinstance(obj, _types.CoroutineType)


def isasyncgenfunction(obj):
    return _has_code_flag(obj, CO_ASYNC_GENERATOR)


def isasyncgen(obj):
    """True for an async-generator OBJECT -- what calling an ``async def'' that
    contains ``yield'' answers.  Was hardcoded False because no such object
    existed; PythonAsyncGenerator now does, and types.AsyncGeneratorType names
    it."""
    return isinstance(obj, _types.AsyncGeneratorType)


def isgeneratorfunction(obj):
    return _has_code_flag(obj, CO_GENERATOR)


def isgenerator(obj):
    """True for a generator OBJECT -- what calling a ``yield''-containing def
    answers.  Hardcoded False for the same historical reason as iscoroutine;
    types.GeneratorType now names the real class.

    THE COROUTINE EXCLUSION IS LOAD-BEARING, and it is a Grail-specific
    hazard rather than a transcription of CPython.  PythonCoroutine IS a
    PythonGenerator here -- that subclassing is deliberate, because "do not run
    the body at the call, run it when driven" is the contract the generator
    machinery already implements -- so a bare isinstance() check answers True
    about a coroutine, where CPython answers False.

    That would matter: code that branches on isgenerator() before
    iscoroutine() would take the generator arm for a coroutine and drive it as
    a plain iterator.  CPython's predicates are mutually exclusive and callers
    rely on it.

    PythonAsyncGenerator is excluded for exactly the same reason -- it is also a
    PythonGenerator subclass -- and it is the more dangerous of the two to get
    wrong, because an async generator DOES answer to send() and so would drive
    without complaint, handing back the internal PyAsyncYield tag as if it were
    an item."""
    return (isinstance(obj, _types.GeneratorType)
            and not isinstance(obj, _types.CoroutineType)
            and not isinstance(obj, _types.AsyncGeneratorType))


# ----- generator / coroutine / async-generator state ------------------------
#
# CPython's four-state model, and CPython's exact reading order: running
# first, then the 3.12+ *_suspended flag, then frame None-ness to split
# CLOSED from CREATED.  The bodies are CPython's verbatim -- they became
# possible the moment Grail's generator objects grew honest gi_running /
# gi_suspended / gi_frame (PythonGenerator.gs), which is where the real
# work lives.  A plain Grail coroutine reports CREATED -> RUNNING -> CLOSED
# and can only reach SUSPENDED through a @types.coroutine delegate's yield:
# with no event loop, an await runs straight through.

GEN_CREATED = 'GEN_CREATED'
GEN_RUNNING = 'GEN_RUNNING'
GEN_SUSPENDED = 'GEN_SUSPENDED'
GEN_CLOSED = 'GEN_CLOSED'


def getgeneratorstate(generator):
    """Get current state of a generator-iterator.

    Possible states are:
      GEN_CREATED: Waiting to start execution.
      GEN_RUNNING: Currently being executed by the interpreter.
      GEN_SUSPENDED: Currently suspended at a yield expression.
      GEN_CLOSED: Execution has completed.
    """
    if generator.gi_running:
        return GEN_RUNNING
    if generator.gi_suspended:
        return GEN_SUSPENDED
    if generator.gi_frame is None:
        return GEN_CLOSED
    return GEN_CREATED


CORO_CREATED = 'CORO_CREATED'
CORO_RUNNING = 'CORO_RUNNING'
CORO_SUSPENDED = 'CORO_SUSPENDED'
CORO_CLOSED = 'CORO_CLOSED'


def getcoroutinestate(coroutine):
    """Get current state of a coroutine object.

    Possible states are:
      CORO_CREATED: Waiting to start execution.
      CORO_RUNNING: Currently being executed by the interpreter.
      CORO_SUSPENDED: Currently suspended at an await expression.
      CORO_CLOSED: Execution has completed.
    """
    if coroutine.cr_running:
        return CORO_RUNNING
    if coroutine.cr_suspended:
        return CORO_SUSPENDED
    if coroutine.cr_frame is None:
        return CORO_CLOSED
    return CORO_CREATED


AGEN_CREATED = 'AGEN_CREATED'
AGEN_RUNNING = 'AGEN_RUNNING'
AGEN_SUSPENDED = 'AGEN_SUSPENDED'
AGEN_CLOSED = 'AGEN_CLOSED'


def getasyncgenstate(agen):
    """Get current state of an asynchronous generator object.

    Possible states are:
      AGEN_CREATED: Waiting to start execution.
      AGEN_RUNNING: Currently being executed by the interpreter.
      AGEN_SUSPENDED: Currently suspended at a yield expression.
      AGEN_CLOSED: Execution has completed.
    """
    if agen.ag_running:
        return AGEN_RUNNING
    if agen.ag_suspended:
        return AGEN_SUSPENDED
    if agen.ag_frame is None:
        return AGEN_CLOSED
    return AGEN_CREATED


def getgeneratorlocals(generator):
    """
    Get the mapping of generator local variables to their current values.

    A dict is returned, with the keys the local variable names and values the
    bound values."""

    if not isgenerator(generator):
        raise TypeError("{!r} is not a Python generator".format(generator))

    frame = getattr(generator, "gi_frame", None)
    if frame is not None:
        return generator.gi_frame.f_locals
    else:
        return {}


def getcoroutinelocals(coroutine):
    """
    Get the mapping of coroutine local variables to their current values.

    A dict is returned, with the keys the local variable names and values the
    bound values."""
    frame = getattr(coroutine, "cr_frame", None)
    if frame is not None:
        return frame.f_locals
    else:
        return {}


def getasyncgenlocals(agen):
    """
    Get the mapping of asynchronous generator local variables to their current
    values.

    A dict is returned, with the keys the local variable names and values the
    bound values."""

    if not isasyncgen(agen):
        raise TypeError(f"{agen!r} is not a Python async generator")

    frame = getattr(agen, "ag_frame", None)
    if frame is not None:
        return agen.ag_frame.f_locals
    else:
        return {}


def isbuiltin(obj):
    """CPython's test, ``isinstance(obj, types.BuiltinFunctionType)``.  Grail's
    builtin callables report that type since #1436 (BoundMethod >> __class__);
    before, this answered False for everything, and pydoc reached the same
    answers through ismethod(), which matched every BoundMethod."""
    return isinstance(obj, _types.BuiltinFunctionType)


def isawaitable(obj):
    """True for anything usable in an ``await`` expression -- CPython's
    predicate: a coroutine, a CO_ITERABLE_COROUTINE-flagged generator, or an
    object whose type has ``__await__''.  A plain generator answers False:
    its co_flags never carry the iterable-coroutine bit (the ``await''-side
    leniency for @types.coroutine is a separate, documented choice).
    test_asyncgen's test_async_gen_api_01 asks this about an aclose()
    awaitable.

    The last term asks the TYPE for ``__await__'', as ``await'' and
    Awaitable's __subclasshook__ do, and a None there blocks it.
    ``hasattr(obj, '__await__')'' answered True for a class that defines
    __await__, which is not itself awaitable, and for an instance given an
    ``__await__'' attribute (test_isawaitable).

    Not ``isinstance(obj, collections.abc.Awaitable)'', which would also
    count a class registered with Awaitable: measured, that took a call from
    about 30us to 170us, and asyncio asks this of ordinary values."""
    if iscoroutine(obj):
        return True
    if isgenerator(obj):
        return _types._grail_is_iterable_coroutine(obj)
    try:
        return getattr(type(obj), '__await__', None) is not None
    except Exception:
        return False


def isroutine(obj):
    """CPython's definition, plus one case: a method of a built-in CALLABLE type
    read through the type (``types.FunctionType.__call__'').  CPython's is a slot
    wrapper, which its ismethoddescriptor term covers; Grail's is a callable
    carrying ``__objclass__'' and no ``__code__'', of a type with no ``__get__''.

    The last term of CPython's is a singledispatchmethod read through its class
    or an instance.  It binds, so it is no descriptor, and it is an instance of a
    plain class, so it is no function either: without its own term it is "data"
    to classify_class_attrs, and pydoc prints its repr in place of its
    signature.

    Grail adds the same term for what functools.singledispatch answers.
    CPython's is a function, which isfunction counts; Grail's is an instance
    of a native class (test_isroutine_singledispatch)."""
    return (isbuiltin(obj)
            or isfunction(obj)
            or ismethod(obj)
            or ismethoddescriptor(obj)
            or ismethodwrapper(obj)
            or isinstance(obj, _functools._singledispatchmethod_get)
            or isinstance(obj, _functools._singledispatch_function)
            or _is_builtin_method_read_through_type(obj))


def _is_builtin_method_read_through_type(obj):
    return (not isinstance(obj, type) and callable(obj)
            and hasattr(obj, '__objclass__') and not hasattr(obj, '__code__'))


ClosureVars = _namedtuple('ClosureVars', 'nonlocals globals builtins unbound')


def getclosurevars(func):
    """
    Get the mapping of free variables to their current values.

    Returns a named tuple of dicts mapping the current nonlocal, global
    and builtin references as seen by the body of the function. A final
    set of unbound names that could not be resolved is also provided.

    GRAIL: ``nonlocals`` is CPython's answer -- co_freevars paired with
    __closure__, which Grail reports for a nested function's free variables
    and for a method's class cell.  CPython finds the other three fields' names
    in the bytecode: every LOAD_GLOBAL is a global or builtin, every LOAD_ATTR
    is unbound.  A Grail code object has no bytecode, so the compiler records
    the same two sets with co_names (CompileOrderNames), and
    ``code.___grailNameLoads___()`` answers them.
    """

    if ismethod(func):
        func = func.__func__

    if not isfunction(func):
        raise TypeError("{!r} is not a Python function".format(func))

    code = func.__code__
    # Nonlocal references are named in co_freevars and resolved
    # by looking them up in __closure__ by positional index
    if func.__closure__ is None:
        nonlocal_vars = {}
    else:
        nonlocal_vars = {
            var: cell.cell_contents
            for var, cell in zip(code.co_freevars, func.__closure__)
        }

    # Global and builtin references are named in co_names and resolved
    # by looking them up in __globals__ or __builtins__
    import builtins as _builtins
    global_ns = func.__globals__
    builtin_ns = global_ns.get("__builtins__", _builtins.__dict__)
    if ismodule(builtin_ns):
        builtin_ns = builtin_ns.__dict__
    global_vars = {}
    builtin_vars = {}
    unbound_names = set()
    loads = getattr(code, '___grailNameLoads___', None)
    global_names, attr_names = loads() if loads is not None else ((), ())
    unbound_names.update(attr_names)
    for name in global_names:
        try:
            global_vars[name] = global_ns[name]
        except KeyError:
            try:
                builtin_vars[name] = builtin_ns[name]
            except KeyError:
                unbound_names.add(name)

    return ClosureVars(nonlocal_vars, global_vars,
                       builtin_vars, unbound_names)


Arguments = _namedtuple('Arguments', 'args, varargs, varkw')


def getargs(co):
    """Get information about the arguments accepted by a code object.

    Three things are returned: (args, varargs, varkw), where
    'args' is the list of argument names. Keyword-only arguments are
    appended. 'varargs' and 'varkw' are the names of the * and **
    arguments or None.

    CPython's, unchanged.  It reads co_varnames, which Grail's code objects
    carry for a def's parameters (#1460); pytest's failure report calls it
    through FormattedExcinfo.repr_args."""
    if not iscode(co):
        raise TypeError('{!r} is not a code object'.format(co))

    names = co.co_varnames
    nargs = co.co_argcount
    nkwargs = co.co_kwonlyargcount
    args = list(names[:nargs])
    kwonlyargs = list(names[nargs:nargs+nkwargs])

    nargs += nkwargs
    varargs = None
    if co.co_flags & CO_VARARGS:
        varargs = co.co_varnames[nargs]
        nargs = nargs + 1
    varkw = None
    if co.co_flags & CO_VARKEYWORDS:
        varkw = co.co_varnames[nargs]
    return Arguments(args + kwonlyargs, varargs, varkw)


FullArgSpec = _namedtuple(
    'FullArgSpec',
    'args, varargs, varkw, defaults, kwonlyargs, kwonlydefaults, annotations')


def getfullargspec(func):
    """Get the names and default values of a callable object's parameters.

    CPython's algorithm over signature(), as CPython itself implements it:
    the 7-field FullArgSpec namedtuple, positional-only names first in
    ``args``, ``defaults`` / ``kwonlydefaults`` None when empty, and the
    ``__wrapped__`` chain NOT followed.

    This used to be a stub answering an object with empty fields that could
    not be unpacked.  Django's ``@register.simple_tag`` (and inclusion_tag,
    simple_block_tag) unpack it as a 7-tuple, so every such decorator raised,
    and Grail's decorator handler (issue #1369) silently left the function
    undecorated and the tag unregistered.

    For a BOUND method the receiver's parameter stays, as CPython's
    skip_bound_arg=False keeps it: the signature is the ``__func__''s.
    getcallargs depends on it, binding ``__self__'' to that first name; with
    the receiver dropped, a method's arguments all shifted one place.
    """
    try:
        if _is_bound_method(func):
            sig = signature(func.__func__, follow_wrapped=False)
        else:
            sig = signature(func, follow_wrapped=False)
    except Exception as ex:
        raise TypeError('unsupported callable') from ex

    args = []
    varargs = None
    varkw = None
    posonlyargs = []
    kwonlyargs = []
    annotations = {}
    defaults = ()
    kwdefaults = {}

    if sig.return_annotation is not sig.empty:
        annotations['return'] = sig.return_annotation

    for param in sig.parameters.values():
        kind = param.kind
        name = param.name
        if kind is Parameter.POSITIONAL_ONLY:
            posonlyargs.append(name)
            if param.default is not param.empty:
                defaults += (param.default,)
        elif kind is Parameter.POSITIONAL_OR_KEYWORD:
            args.append(name)
            if param.default is not param.empty:
                defaults += (param.default,)
        elif kind is Parameter.VAR_POSITIONAL:
            varargs = name
        elif kind is Parameter.KEYWORD_ONLY:
            kwonlyargs.append(name)
            if param.default is not param.empty:
                kwdefaults[name] = param.default
        elif kind is Parameter.VAR_KEYWORD:
            varkw = name
        if param.annotation is not param.empty:
            annotations[name] = param.annotation

    if not kwdefaults:
        kwdefaults = None
    if not defaults:
        defaults = None

    return FullArgSpec(posonlyargs + args, varargs, varkw, defaults,
                       kwonlyargs, kwdefaults, annotations)


ArgInfo = _namedtuple('ArgInfo', 'args varargs keywords locals')

def getargvalues(frame):
    """Get information about arguments passed into a particular frame.

    A tuple of four things is returned: (args, varargs, varkw, locals).
    'args' is a list of the argument names.
    'varargs' and 'varkw' are the names of the * and ** arguments or None.
    'locals' is the locals dictionary of the given frame."""
    args, varargs, varkw = getargs(frame.f_code)
    return ArgInfo(args, varargs, varkw, frame.f_locals)


def formatargvalues(args, varargs, varkw, locals,
                    formatarg=str,
                    formatvarargs=lambda name: '*' + name,
                    formatvarkw=lambda name: '**' + name,
                    formatvalue=lambda value: '=' + repr(value)):
    """Format an argument spec from the 4 values returned by getargvalues.

    The first four arguments are (args, varargs, varkw, locals).  The
    next four arguments are the corresponding optional formatting functions
    that are called to turn names and values into strings.  The ninth
    argument is an optional function to format the sequence of arguments."""
    def convert(name, locals=locals,
                formatarg=formatarg, formatvalue=formatvalue):
        return formatarg(name) + formatvalue(locals[name])
    specs = []
    for i in range(len(args)):
        specs.append(convert(args[i]))
    if varargs:
        specs.append(formatvarargs(varargs) + formatvalue(locals[varargs]))
    if varkw:
        specs.append(formatvarkw(varkw) + formatvalue(locals[varkw]))
    return '(' + ', '.join(specs) + ')'


def _missing_arguments(f_name, argnames, pos, values):
    names = [repr(name) for name in argnames if name not in values]
    missing = len(names)
    if missing == 1:
        s = names[0]
    elif missing == 2:
        s = "{} and {}".format(*names)
    else:
        tail = ", {} and {}".format(*names[-2:])
        del names[-2:]
        s = ", ".join(names) + tail
    raise TypeError("%s() missing %i required %s argument%s: %s" %
                    (f_name, missing,
                      "positional" if pos else "keyword-only",
                      "" if missing == 1 else "s", s))


def _too_many(f_name, args, kwonly, varargs, defcount, given, values):
    atleast = len(args) - defcount
    kwonly_given = len([arg for arg in kwonly if arg in values])
    if varargs:
        plural = atleast != 1
        sig = "at least %d" % (atleast,)
    elif defcount:
        plural = True
        sig = "from %d to %d" % (atleast, len(args))
    else:
        plural = len(args) != 1
        sig = str(len(args))
    kwonly_sig = ""
    if kwonly_given:
        msg = " positional argument%s (and %d keyword-only argument%s)"
        kwonly_sig = (msg % ("s" if given != 1 else "", kwonly_given,
                             "s" if kwonly_given != 1 else ""))
    raise TypeError("%s() takes %s positional argument%s but %d%s %s given" %
            (f_name, sig, "s" if plural else "", given, kwonly_sig,
             "was" if given == 1 and not kwonly_given else "were"))


def getcallargs(func, /, *positional, **named):
    """Get the mapping of arguments to values.

    A dict is returned, with keys the function argument names (including the
    names of the * and ** arguments, if any), and values the respective bound
    values from 'positional' and 'named'."""
    spec = getfullargspec(func)
    args, varargs, varkw, defaults, kwonlyargs, kwonlydefaults, ann = spec
    f_name = func.__name__
    arg2value = {}


    if ismethod(func) and func.__self__ is not None:
        # implicit 'self' (or 'cls' for classmethods) argument
        positional = (func.__self__,) + positional
    num_pos = len(positional)
    num_args = len(args)
    num_defaults = len(defaults) if defaults else 0

    n = min(num_pos, num_args)
    for i in range(n):
        arg2value[args[i]] = positional[i]
    if varargs:
        arg2value[varargs] = tuple(positional[n:])
    possible_kwargs = set(args + kwonlyargs)
    if varkw:
        arg2value[varkw] = {}
    for kw, value in named.items():
        if kw not in possible_kwargs:
            if not varkw:
                raise TypeError("%s() got an unexpected keyword argument %r" %
                                (f_name, kw))
            arg2value[varkw][kw] = value
            continue
        if kw in arg2value:
            raise TypeError("%s() got multiple values for argument %r" %
                            (f_name, kw))
        arg2value[kw] = value
    if num_pos > num_args and not varargs:
        _too_many(f_name, args, kwonlyargs, varargs, num_defaults,
                   num_pos, arg2value)
    if num_pos < num_args:
        req = args[:num_args - num_defaults]
        for arg in req:
            if arg not in arg2value:
                _missing_arguments(f_name, req, True, arg2value)
        for i, arg in enumerate(args[num_args - num_defaults:]):
            if arg not in arg2value:
                arg2value[arg] = defaults[i]
    missing = 0
    for kwarg in kwonlyargs:
        if kwarg not in arg2value:
            if kwonlydefaults and kwarg in kwonlydefaults:
                arg2value[kwarg] = kwonlydefaults[kwarg]
            else:
                missing += 1
    if missing:
        _missing_arguments(f_name, kwonlyargs, False, arg2value)
    return arg2value


class _FullArgSpec:
    """What the old stub getfullargspec answered.  KEPT because a deployed
    framework (Django's template library) committed instances of it: Grail
    refuses to drop a class whose instances live in the repository.  It
    unpacks now, as the named tuple does, so those instances still serve."""

    def __init__(self, args, varargs, varkw, defaults, kwonlyargs,
                 kwonlydefaults, annotations):
        self.args = args
        self.varargs = varargs
        self.varkw = varkw
        self.defaults = defaults
        self.kwonlyargs = kwonlyargs
        self.kwonlydefaults = kwonlydefaults
        self.annotations = annotations

    def __iter__(self):
        return iter((self.args, self.varargs, self.varkw, self.defaults,
                     self.kwonlyargs, self.kwonlydefaults, self.annotations))


class _ParameterKind(enum.IntEnum):
    # GRAIL: each value is spelled out beside its description.  CPython's
    # __new__ numbers the members len(cls.__members__), and Grail's enum has
    # no __members__ until every member is made (#2872).
    POSITIONAL_ONLY = 0, 'positional-only'
    POSITIONAL_OR_KEYWORD = 1, 'positional or keyword'
    VAR_POSITIONAL = 2, 'variadic positional'
    KEYWORD_ONLY = 3, 'keyword-only'
    VAR_KEYWORD = 4, 'variadic keyword'

    def __new__(cls, value, description):
        member = int.__new__(cls, value)
        member._value_ = value
        member.description = description
        return member

    def __str__(self):
        return self.name


_POSITIONAL_ONLY         = _ParameterKind.POSITIONAL_ONLY
_POSITIONAL_OR_KEYWORD   = _ParameterKind.POSITIONAL_OR_KEYWORD
_VAR_POSITIONAL          = _ParameterKind.VAR_POSITIONAL
_KEYWORD_ONLY            = _ParameterKind.KEYWORD_ONLY
_VAR_KEYWORD             = _ParameterKind.VAR_KEYWORD


class _empty:
    """CPython's ``Parameter.empty`` / ``Signature.empty`` -- the marker for
    "there is no default" and "there is no annotation".

    A MODULE-level sentinel rather than None, and that distinction is the whole
    point: ``Parameter('module', KEYWORD_ONLY, default=None)`` means the default
    IS None, and rendered as ``module=None``.  Grail used None as the marker, so
    that parameter rendered as a bare ``module`` -- indistinguishable from one
    with no default at all.  Defined before Parameter so it can be the actual
    default expression of __init__ rather than something patched in after."""


class _VoidType:
    """The "argument not supplied" sentinel for replace().

    It cannot be None and it cannot be Parameter.empty: both of those are
    legitimate values for a default or an annotation, so either one would make
    ``replace(default=None)`` indistinguishable from ``replace()``.  CPython
    keeps a private ``_void`` for exactly this reason.
    """

    def __repr__(self):
        return '<void>'


_void = _VoidType()


class Parameter:
    """Represents a parameter in a function signature.

    Has the following public attributes:

    * name : str
        The name of the parameter as a string.
    * default : object
        The default value for the parameter if specified.  If the
        parameter has no default value, this attribute is set to
        `Parameter.empty`.
    * annotation
        The annotation for the parameter if specified.  If the
        parameter has no annotation, this attribute is set to
        `Parameter.empty`.
    * kind
        Describes how argument values are bound to the parameter.
        Possible values: `Parameter.POSITIONAL_ONLY`,
        `Parameter.POSITIONAL_OR_KEYWORD`, `Parameter.VAR_POSITIONAL`,
        `Parameter.KEYWORD_ONLY`, `Parameter.VAR_KEYWORD`.
        Every value has a `description` attribute describing meaning.
    """

    __slots__ = ('_name', '_kind', '_default', '_annotation')

    POSITIONAL_ONLY         = _POSITIONAL_ONLY
    POSITIONAL_OR_KEYWORD   = _POSITIONAL_OR_KEYWORD
    VAR_POSITIONAL          = _VAR_POSITIONAL
    KEYWORD_ONLY            = _KEYWORD_ONLY
    VAR_KEYWORD             = _VAR_KEYWORD

    empty = _empty

    def __init__(self, name, kind, *, default=_empty, annotation=_empty):
        try:
            self._kind = _ParameterKind(kind)
        except ValueError:
            raise ValueError(f'value {kind!r} is not a valid Parameter.kind')
        if default is not _empty:
            if self._kind in (_VAR_POSITIONAL, _VAR_KEYWORD):
                msg = '{} parameters cannot have default values'
                msg = msg.format(self._kind.description)
                raise ValueError(msg)
        self._default = default
        self._annotation = annotation

        if name is _empty:
            raise ValueError('name is a required attribute for Parameter')

        if not isinstance(name, str):
            msg = 'name must be a str, not a {}'.format(type(name).__name__)
            raise TypeError(msg)

        if name[0] == '.' and name[1:].isdigit():
            # These are implicit arguments generated by comprehensions. In
            # order to provide a friendlier interface to users, we recast
            # their name as "implicitN" and treat them as positional-only.
            # See issue 19611.
            if self._kind != _POSITIONAL_OR_KEYWORD:
                msg = (
                    'implicit arguments must be passed as '
                    'positional or keyword arguments, not {}'
                )
                msg = msg.format(self._kind.description)
                raise ValueError(msg)
            self._kind = _POSITIONAL_ONLY
            name = 'implicit{}'.format(name[1:])
        elif name == '.format':
            # gh-151665: Hidden parameter of compiler-generated annotation and type
            # alias/typevar evaluators. Show it as "format".
            name = 'format'

        # It's possible for C functions to have a positional-only parameter
        # where the name is a keyword, so for compatibility we'll allow it.
        is_keyword = _iskeyword(name) and self._kind is not _POSITIONAL_ONLY
        if is_keyword or not name.isidentifier():
            raise ValueError('{!r} is not a valid parameter name'.format(name))

        self._name = name

    def __reduce__(self):
        return (type(self),
                (self._name, self._kind),
                {'_default': self._default,
                 '_annotation': self._annotation})

    def __setstate__(self, state):
        self._default = state['_default']
        self._annotation = state['_annotation']

    @property
    def name(self):
        return self._name

    @property
    def default(self):
        return self._default

    @property
    def annotation(self):
        return self._annotation

    @property
    def kind(self):
        return self._kind

    def replace(self, *, name=_void, kind=_void,
                annotation=_void, default=_void):
        """Creates a customized copy of the Parameter."""

        if name is _void:
            name = self._name

        if kind is _void:
            kind = self._kind

        if annotation is _void:
            annotation = self._annotation

        if default is _void:
            default = self._default

        return type(self)(name, kind, default=default, annotation=annotation)

    def __str__(self):
        return self._format()

    def _format(self, *, quote_annotation_strings=True):
        kind = self.kind
        formatted = self._name

        # Add annotation and default value
        if self._annotation is not _empty:
            annotation = formatannotation(self._annotation,
                                          quote_annotation_strings=quote_annotation_strings)
            formatted = '{}: {}'.format(formatted, annotation)

        if self._default is not _empty:
            if self._annotation is not _empty:
                formatted = '{} = {}'.format(formatted, repr(self._default))
            else:
                formatted = '{}={}'.format(formatted, repr(self._default))

        if kind == _VAR_POSITIONAL:
            formatted = '*' + formatted
        elif kind == _VAR_KEYWORD:
            formatted = '**' + formatted

        return formatted

    __replace__ = replace

    def __repr__(self):
        return '<{} "{}">'.format(self.__class__.__name__, self)

    def __hash__(self):
        return hash((self._name, self._kind, self._annotation, self._default))

    def __eq__(self, other):
        if self is other:
            return True
        if not isinstance(other, Parameter):
            return NotImplemented
        return (self._name == other._name and
                self._kind == other._kind and
                self._default == other._default and
                self._annotation == other._annotation)


_KINDS = (Parameter.POSITIONAL_ONLY, Parameter.POSITIONAL_OR_KEYWORD,
          Parameter.VAR_POSITIONAL, Parameter.KEYWORD_ONLY,
          Parameter.VAR_KEYWORD)


def formatannotation(annotation, base_module=None, *, quote_annotation_strings=True):
    """Render an annotation as CPython does in a signature string.

    A class prints as its NAME (``int``, not ``<class 'int'>``); anything else
    prints as its repr -- so a string annotation prints WITH quotes, which is
    also what CPython does for one.

    Grail maps some builtins to a method handle rather than a class, so the
    test is "does it have a __name__" rather than isinstance(x, type): ``str``
    is a BoundMethod here and would otherwise have printed as its repr.

    A string prints bare when quote_annotation_strings is false, and a
    ForwardRef -- an annotation naming something undefined, as annotationlib's
    FORWARDREF format leaves it -- prints as the name it refers to, as CPython
    3.14's does: a dataclass's docstring reads ``C(x:undef)'', not
    ``C(x:ForwardRef('undef', ...))'' (test_dataclasses TestDocString).
    """
    if not quote_annotation_strings and isinstance(annotation, str):
        return annotation
    # CPython's first rule: a typing construct prints as its repr with the
    # ``typing.`` prefixes dropped -- ``int | None``, ``List[int]``.  It has to
    # come before the __name__ test, since a union answers __name__ 'Union'.
    if getattr(annotation, '__module__', None) == 'typing':
        import re
        return re.sub(r'[\w\.]+', lambda m: m.group().removeprefix('typing.'),
                      repr(annotation))
    # A parameterised builtin generic (``list[Item]``) prints as itself; read
    # as a class it printed ``list``, dropping the parameters.
    import types as _types
    if isinstance(annotation, _types.GenericAlias):
        return str(annotation)
    # A class prints bare when it is a builtin (or from base_module), and
    # module-qualified otherwise -- ``starlette.requests.Request``, as CPython.
    if isinstance(annotation, type):
        module = getattr(annotation, '__module__', None)
        qual = getattr(annotation, '__qualname__', None) or getattr(annotation, '__name__', None)
        if isinstance(qual, str):
            if module in ('builtins', base_module) or not isinstance(module, str):
                return qual
            return module + '.' + qual
    from annotationlib import ForwardRef
    if isinstance(annotation, ForwardRef):
        return annotation.__forward_arg__
    name = getattr(annotation, '__name__', None)
    if isinstance(name, str):
        return name
    return repr(annotation)


def formatannotationrelativeto(object):
    module = getattr(object, '__module__', None)
    def _formatannotation(annotation):
        return formatannotation(annotation, module)
    return _formatannotation


def _annotations_for_render(func):
    """func's annotations as CPython's signature() reads them by default:
    Format.VALUE, so one naming something unbound is that NameError.

    It used to fall back to the source text then, on the view that a signature
    is printed to diagnose such code.  CPython raises, and the callers that
    want the signature of code that cannot run yet say so: pydoc asks for
    Format.STRING, dataclasses for FORWARDREF, and FastAPI retries with
    FORWARDREF when it sees the NameError (test_inspect
    test_signature_annotation_format).
    """
    try:
        import annotationlib
        return annotationlib.get_annotations(func)
    except Exception:
        # An annotation that RAISES when evaluated is the caller's error, as in
        # CPython's signature(): FastAPI validates ``Annotated[int,
        # Path(default=1)]'' by letting Path's own assert fire there, and a
        # swallowed one registered the route anyway
        # (test_ambiguous_params).  Only an object with no annotate function of
        # its own -- a builtin, a callable get_annotations cannot read --
        # still answers none.
        if callable(getattr(func, '__annotate__', None)):
            raise
        return {}


def _unwrap(obj):
    """Follow the __wrapped__ chain, as signature(follow_wrapped=True) does.

    functools.wraps sets it, so ``signature(lru_cache(f))`` reports f's
    parameters rather than the wrapper's ``(*args, **kwargs)``.  Bounded in
    case a wrapper ever points at itself.

    It stops, as CPython's does, at an object with a ``__signature__'' of its
    own, whatever its value: a wrapper whose ``__signature__'' is None or not a
    Signature stops the walk too, and signature() then decides (it went on to
    the wrapped function, answering a signature where CPython raises TypeError,
    or ignoring a None that CPython honours).  It stops at a bound method
    (``functools.wraps(o.m)'' over a def wraps the BOUND method, whose
    signature has no ``self''), and at a class: the ``__wrapped__'' of the
    class classmethod is a descriptor for its instances.
    It also stops at a ``__wrapped__'' of None.  A chain that comes back on
    itself is CPython's ValueError (unwrap), where this used to stop quietly
    at the loop.
    """
    return unwrap(obj, stop=lambda f: (
        hasattr(f, '__signature__')
        or _is_bound_method(f)
        or getattr(f, '__wrapped__', None) is None))


def _signature_from_spec(func, annotation_format=None):
    """Build a Signature from the def-time parameter spec, or None.

    FunctionDefAst stamps ``__signature_spec__`` -- a tuple of
    ``(name, kind-index, default-source-text-or-None)`` in declaration order --
    on every def.  Grail has no code object to introspect, and the corpus never
    reads ``co_varnames``/``co_argcount`` anyway, so the compiler records what
    it already knows instead.

    A def with NO parameters carries no spec, so "no spec" alone cannot tell
    it from a callable nothing is known about; its code object can (see
    _declares_no_parameters).  Read as unknown, ``def f()'' had a signature
    that bound whatever it was given, so mock's autospec of one refused no
    call, and ``def f() -> User'' lost the annotation FastAPI takes a route's
    response model from.
    """
    spec = getattr(func, '__signature_spec__', None)
    if spec is None:
        if not _declares_no_parameters(func):
            return None
        spec = ()
    if annotation_format is not None:
        # ``signature(f, annotation_format=Format.FORWARDREF)'': the
        # annotations in the format asked for, as CPython's signature reads
        # them.  FastAPI retries with FORWARDREF when an annotation names
        # something defined only under TYPE_CHECKING; it was ignored, the
        # annotation stayed a string, and the route answered 500
        # (test_stringified_annotation_dependency_py314).
        import annotationlib
        ann = annotationlib.get_annotations(func, format=annotation_format)
    else:
        ann = _annotations_for_render(func)
    values = _default_values(func, spec)
    params = []
    for index, entry in enumerate(spec):
        name = entry[0]
        kind = _KINDS[entry[1]]
        # Two elements means "no default" -- see emitSignatureEntryFor:.
        default = entry[2] if len(entry) > 2 else None
        if default is None:
            default = _empty
        elif index in values:
            default = values[index]
        else:
            default = _DefaultText(default, func)
        params.append(Parameter(
            name, kind, default=default,
            annotation=ann.get(name, _empty)))
    return Signature(parameters=params,
                     return_annotation=ann.get('return', _empty))


def _declares_no_parameters(func):
    """Is func a def that takes nothing, rather than a callable Grail knows no
    parameters of?

    Both have no ``__signature_spec__''.  Only a def has a code object, and it
    counts the parameters.  Asked of functions alone: an instance that
    functools.update_wrapper gave a function's attributes takes what its
    class's ``__call__'' takes.
    """
    code = getattr(func, '__code__', None) if isfunction(func) else None
    return code is not None and not (
        code.co_argcount or code.co_kwonlyargcount
        or code.co_flags & (CO_VARARGS | CO_VARKEYWORDS))


def _default_values(func, spec):
    """{spec index: default VALUE} for the parameters whose value the function
    object can supply -- ``__defaults__`` and ``__kwdefaults__``, which Grail
    now carries for module functions, methods and closures alike.

    CPython's signature() reads exactly these, and a caller can tell: FastAPI
    finds ``Depends(...)`` / ``Query(...)`` by testing the default's TYPE, which
    no source text can pass.  A parameter whose value is not available keeps
    the _DefaultText stand-in.

    The positional defaults belong to the LAST positional parameters that
    have one, so they are matched from the end: a bound method's spec has
    already dropped its receiver, and a binding that dropped a defaulted first
    parameter shortens the spec, not the tuple.
    """
    found = {}
    try:
        pos_defaults = getattr(func, '__defaults__', None)
        kw_defaults = getattr(func, '__kwdefaults__', None)
    except BaseException:
        return found
    if isinstance(pos_defaults, tuple) and pos_defaults:
        positional = [i for i, e in enumerate(spec)
                      if e[1] in (0, 1) and len(e) > 2 and e[2] is not None]
        for i, value in zip(reversed(positional), reversed(pos_defaults)):
            found[i] = value
    if isinstance(kw_defaults, dict) and kw_defaults:
        for i, e in enumerate(spec):
            if e[1] == 3 and len(e) > 2 and e[2] is not None and e[0] in kw_defaults:
                found[i] = kw_defaults[e[0]]
    return found

class _DefaultText:
    """A default rendered from its SOURCE TEXT rather than its value.

    CPython prints ``repr(default)``.  Grail prints the text the def wrote,
    because the default is evaluated exactly once -- at def-time, into the
    wrapper block FunctionDefAst already emits -- and re-emitting the
    expression here to get a value would evaluate it a SECOND time, which is
    observable for a mutable or side-effecting default.

    The two now agree for every LITERAL default, which is almost every real
    signature -- ``c=True``, ``n=0``, ``s=''``, ``g=-5``, ``h=[1]``,
    ``i={'x': 1}``, ``j=(1, 2)``, and nested combinations of those.  They
    differ only for a COMPUTED default, where the text is not already its own
    repr: ``x=1+1`` prints ``1 + 1`` where CPython prints ``2``.

    That agreement is newer than this class.  The text came from the
    ANNOTATIONS unparser, whose assumptions do not hold for defaults, and it
    was wrong for most non-trivial shapes: every binary operator rendered as
    the PEP 604 union bar (``1+1`` -> ``1 | 1``), a string literal lost its
    quotes because an annotation's string is a forward reference (``'abc'`` ->
    ``abc``, and ``''`` -> nothing at all), a tuple rendered bare so the
    signature's apparent ARITY changed (``(1,2)`` -> ``1, 2``), and unary
    minus, lists and dicts fell to an ``<annotation>`` placeholder.  Defaults
    now have their own renderer (``___defaultSourceString___``) which delegates
    to the annotation form only where the two genuinely agree.

    Closing the remaining gap needs the EVALUATED defaults --
    ``__defaults__`` / ``__kwdefaults__``, which Grail does not expose at all --
    so that a value can be repr'd without re-evaluating the expression.
    """

    def __init__(self, text, owner=None):
        self._text = text
        self._owner = owner

    def _rendered(self):
        """The text, except for a BARE NAME default, which is rendered from the
        value the name is bound to.

        This is the one shape where the gap the class docstring describes can be
        closed without re-evaluating anything: a name lookup has no side effects
        and produces no new object, so reading ``func.__globals__[text]`` costs
        nothing a caller could observe -- unlike ``x=1+1``, where getting the
        value means running the expression a second time.

        It matters because the CPython idiom for an "argument not supplied"
        marker is exactly this: a module-level sentinel whose __repr__ is
        written to read well in a signature.  ``traceback.print_exception``
        declares ``value=_sentinel`` and CPython's own test asserts the
        signature says ``value=<implicit>``, which no amount of source text can
        produce.

        The one infidelity is TIME: CPython captured the value at def-time,
        while this reads the binding now.  A module that rebinds the name after
        the def would be reported at its current value.  That is a better wrong
        answer than the name, and rebinding a default's sentinel is not a thing
        real code does.

        ``__globals__`` rather than the module OBJECT, deliberately: a plain
        dict lookup cannot trigger a module-level ``__getattr__``, so nothing
        user-written runs here.  Anything that is not a plain identifier, or
        that the module does not bind (``None`` / ``True`` / a builtin), falls
        straight back to the text -- which is already its own repr in every such
        case."""
        text = self._text
        if self._owner is None or not text or not text.isidentifier():
            return text
        try:
            g = getattr(self._owner, '__globals__', None)
            if g is None or text not in g:
                return text
            return repr(g[text])
        except BaseException:
            return text

    def __repr__(self):
        return self._rendered()

    def __eq__(self, other):
        """Equal to another text, and equal to a VALUE that renders as that
        text.

        The second half is what lets an introspected signature compare equal to
        the same one built by hand: CPython's Parameter.__eq__ compares defaults
        by value, and an expected signature is written with values
        (``default=1``) while an introspected one carries the source text
        (``'1'``).  Comparing by rendered form is the faithful bridge -- and the
        only one available, since re-evaluating the text to get a value is
        exactly what this class exists to avoid.

        So it agrees wherever the text is already its own repr, which is every
        literal, and disagrees where it is not (``x=1+1`` holds '1+1', which no
        value renders as) -- the same boundary __repr__ has."""
        if isinstance(other, _DefaultText):
            return other._rendered() == self._rendered()
        try:
            return repr(other) == self._rendered()
        except BaseException:
            return NotImplemented

    def __ne__(self, other):
        result = self.__eq__(other)
        if result is NotImplemented:
            return result
        return not result

    def __hash__(self):
        return hash(self._rendered())


def _signature_from_callable(obj, *, follow_wrapped=True, globals=None,
                             locals=None, eval_str=False,
                             annotation_format=None, sigcls=None):
    """CPython-private constructor behind signature()."""
    return signature(obj, follow_wrapped=follow_wrapped, globals=globals,
                     locals=locals, eval_str=eval_str)


_NonUserDefinedCallables = (_types.WrapperDescriptorType,
                            _types.MethodWrapperType,
                            _types.ClassMethodDescriptorType,
                            _types.BuiltinFunctionType)


def _descriptor_get(descriptor, obj):
    if isclass(descriptor):
        return descriptor
    get = getattr(type(descriptor), '__get__', _sentinel)
    if get is _sentinel:
        return descriptor
    return get(descriptor, obj, type(obj))


def _signature_get_user_defined_method(cls, method_name, *, follow_wrapper_chains=True):
    """Private helper. Checks if ``cls`` has an attribute
    named ``method_name`` and returns it only if it is a
    pure python function.
    """
    if method_name == '__new__':
        meth = getattr(cls, method_name, None)
    else:
        meth = getattr_static(cls, method_name, None)
    if meth is None:
        return None

    # NOTE: The meth may wraps a non-user-defined callable.
    # In this case, we treat the meth as non-user-defined callable too.
    # (e.g. cls.__new__ generated by @warnings.deprecated)
    unwrapped_meth = None
    if follow_wrapper_chains:
        unwrapped_meth = unwrap(meth, stop=(lambda m: hasattr(m, "__signature__")
                                  or _signature_is_builtin(m)))

    if (isinstance(meth, _NonUserDefinedCallables)
          or isinstance(unwrapped_meth, _NonUserDefinedCallables)):
        # Once '__signature__' will be added to 'C'-level
        # callables, this check won't be necessary
        return None
    if method_name != '__new__':
        meth = _descriptor_get(meth, cls)
    return meth


# What calling a class takes in CPython, for classes that Grail implements
# otherwise -- natively, or with a constructor that reads *args -- so that
# neither their methods nor a docstring tells it.  For enum these are Lib/enum.py's
# own methods less the argument the call supplies; the others are the
# __text_signature__ of CPython's type.
_CLASS_TEXTS = (
    (enum.EnumType, '(cls, bases, classdict, *, boundary=None, '
                    '_simple=False, **kwds)'),
    (enum.EnumDict, '(cls_name=None)'),
    (enum.property, '(fget=None, fset=None, fdel=None, doc=None)'),
    (_types.MethodType, '(function, instance, /)'),
    (_types.FunctionType, '(code, globals, name=None, argdefs=None, '
                         'closure=None, kwdefaults=None)'),
    (_types.GenericAlias, '(origin, args, /)'),
    (_types.SimpleNamespace, '(mapping_or_iterable=(), /, **kwargs)'),
    (_types.ModuleType, '(name, doc=None)'),
    (_types.MappingProxyType, '(mapping)'),
    (_types.CodeType, '(argcount, posonlyargcount, kwonlyargcount, nlocals, '
                     'stacksize, flags, codestring, constants, names, '
                     'varnames, filename, name, qualname, firstlineno, '
                     'linetable, exceptiontable, freevars=(), cellvars=(), /)'),
)


def _class_text(cls):
    for known, text in _CLASS_TEXTS:
        if cls is known:
            return text
    return None


def _signature_from_class(cls, **kwargs):
    """The signature of CALLING a class, or None to fall through.

    CPython's rule (_signature_from_callable), in order:

      1. a ``__call__'' the METACLASS defines -- the class is called through
         it, so it is the signature;
      2. otherwise the ``__new__'' or ``__init__'' of the first class in the
         MRO whose ``__dict__'' holds either, when the class has a user-defined
         one (_signature_get_user_defined_method);
      3. otherwise the ``__text_signature__'' of the first class in the MRO,
         short of object, whose docstring opens with one, its names read in
         that class's module;
      4. otherwise the signature of ``object'', ``()'', for a class that
         inherits both methods from it, and a ValueError for anything else.

    Each method is read raw and bound as the call binds it (_descriptor_get),
    so a classmethod, staticmethod, bound method, partial, partialmethod or any
    other descriptor standing as the method reports what the call takes, less
    the parameter the call supplies: ``self'' for ``__init__'', ``cls'' for
    ``__new__'' and ``__call__''.  Grail's raw reads answer CPython's kinds --
    a class-body def is a function in the class's ``__dict__'', and the
    kernel's own methods are wrapper descriptors and builtins -- so they are
    found and bound exactly as CPython finds and binds them.

    Two GRAIL departures, both answering None so that signature() goes on to
    its next source.  A method Grail knows no parameters of -- a native one
    reading as a function with no parameter spec -- has an unknown signature,
    where CPython reads its text.  And step 4 is taken only when every class in
    the chain is written in Python: a native one (json.JSONEncoder) can take
    arguments and show neither method.
    """
    follow = kwargs.get('follow_wrapped', True)
    call = _signature_get_user_defined_method(
        type(cls), '__call__', follow_wrapper_chains=follow)
    # FunctionType's metaclass has a __call__ in Grail alone.
    if call is not None and _class_text(cls) is None:
        return _known(signature(call, **kwargs))
    new = _signature_get_user_defined_method(
        cls, '__new__', follow_wrapper_chains=follow)
    init = _signature_get_user_defined_method(
        cls, '__init__', follow_wrapper_chains=follow)
    mro = cls.__mro__
    for base in mro:
        text = _class_text(base)
        if text is not None:
            return _signature_fromstr(Signature, base, text)
        if new is not None and '__new__' in base.__dict__:
            return _known(_signature_bound_method(signature(new, **kwargs)))
        elif init is not None and '__init__' in base.__dict__:
            return _known(signature(init, **kwargs))
    # Neither method of its own: the first class in the MRO, short of object,
    # whose docstring opens with a signature, read with that class's module's
    # names (test_base_class_have_text_signature).
    for base in mro[:-1]:
        try:
            text_sig = base.__text_signature__
        except AttributeError:
            pass
        else:
            if text_sig:
                return _signature_fromstr(Signature, base, text_sig)
    stop = mro.index(type) if type in mro else len(mro) - 1
    if not all(hasattr(base, '___pyDefinedClass___') for base in mro[:stop]):
        return None
    if type in mro:
        raise ValueError(
            'callable {!r} is not supported by signature'.format(cls))
    obj_init, obj_new = cls.__init__, cls.__new__
    if follow:
        obj_init, obj_new = unwrap(obj_init), unwrap(obj_new)
    if obj_init is object.__init__ and obj_new is object.__new__:
        return Signature()
    raise ValueError('no signature found for builtin type {!r}'.format(cls))


def _takes_no_arguments(cls):
    """Is cls a class with object's own ``__init__'' and ``__new__'', which is
    called with nothing?  CPython gives such a class object's signature.

    Every class between it and object has to be written in Python as well: a
    native one (json.JSONEncoder) can take arguments and show neither method.
    """
    mro = cls.__mro__
    return (type not in mro
            and _unwrap(cls.__init__) is object.__init__
            and _unwrap(cls.__new__) is object.__new__
            and all(hasattr(base, '___pyDefinedClass___') for base in mro[:-1]))


def _is_bound_method(obj):
    """Is obj a method bound to a receiver, so that its signature is that of its
    ``__func__`` less the receiver?

    types.MethodType, without what Grail answers that for and CPython does not:
    types.MethodType itself, and the ``__call__'' of a builtin, of a function or
    of a bound method, which are method-wrappers.  signature() reads those as
    builtins."""
    return (ismethod(obj)
            and not isinstance(obj, type)
            and not isinstance(obj, _types.MethodWrapperType)
            and not _is_builtin_method_read_through_type(obj))


def _signature_bound_method(sig):
    """``sig'', the signature of a function, as the signature of a method bound
    from it: without the parameter the receiver fills.  CPython's, so a leading
    ``*args'' stays -- it takes the receiver with whatever else is passed -- and
    a function with no place for a receiver is a ValueError.

    Nothing is dropped from a signature whose parameters are not known."""
    if sig._unknown_parameters():
        return sig
    params = list(sig.parameters.values())
    if not params or params[0].kind in (_VAR_KEYWORD, _KEYWORD_ONLY):
        raise ValueError('invalid method signature')
    if params[0].kind is not _VAR_POSITIONAL:
        del params[0]
    return sig.replace(parameters=params)


def _known(sig):
    """sig, or None when it is the last resort, which says nothing about what
    is taken: the caller then tries its next source."""
    return None if sig._unknown_parameters() else sig


def _unknown_signature():
    """The signature of a callable Grail knows no parameters of.  It prints as
    ``()'' and binds any call; see Signature._bind."""
    sig = Signature()
    sig._unknown = True
    return sig


def _signature_from_partialmethod(method, **kwargs):
    """The signature of a functools.partialmethod read through its class: the
    wrapped function's less what the partialmethod supplies, still with the
    ``self'' or ``cls'' the call has to pass.  CPython's rule; Grail answers the
    partialmethod object itself where CPython answers a function that names it
    in ``__partialmethod__''.

    Over a classmethod it is read already bound to the class, so ``cls'' stays
    here and signature() drops it as any receiver.  Over a staticmethod nothing
    is passed, and there is no such parameter to keep."""
    func = method.func
    if isinstance(func, staticmethod):
        return _signature_get_partial(signature(func.__func__, **kwargs), method)
    if isinstance(func, classmethod):
        func = func.__func__
    wrapped_sig = signature(func, **kwargs)
    sig = _signature_get_partial(wrapped_sig, method, (None,))
    if sig._unknown_parameters():
        return sig
    first = next(iter(wrapped_sig.parameters.values()))
    if first.kind is _VAR_POSITIONAL:
        return sig
    if method.args.count(_functools.Placeholder):
        first = first.replace(kind=_POSITIONAL_ONLY)
    return sig.replace(parameters=[first, *sig.parameters.values()])


def signature(obj, *args, **kwargs):
    """Return a Signature for ``obj``.

    Resolution order, CPython's:

      1. a bound method: the signature of its ``__func__'', less the parameter
         the receiver fills.  Before anything else, because the function may be
         a decorator's wrapper: unwrapping the METHOD answered the def under it
         whole, so ``signature(o.m)'' began with ``self'' wherever m was under
         functools.wraps, lru_cache or contextmanager;
      2. whatever the ``__wrapped__`` chain leads to, so a decorated function
         reports the signature of what it wraps rather than
         ``(*args, **kwargs)``;
      3. an explicit ``__signature__``, which must be a Signature;
      4. a functools.partialmethod or functools.partial, from what it wraps;
      5. a function's own ``__text_signature__'', then the def-time parameter
         SPEC the compiler stamped on it -- real parameter names, kinds and
         defaults (see _signature_from_spec) -- and for an object that
         duck-types a function, its code object;
      6. for a class, its metaclass ``__call__'', ``__new__'' or ``__init__'',
         by CPython's rule (_signature_from_class); for a builtin, CPython's
         own text; for an instance, its own ``__text_signature__'' or its
         class's ``__call__'';
      7. a signature that says nothing is known (_unknown_signature), where
         CPython raises ValueError.

    An object that is not callable has no signature, and that is CPython's
    TypeError.
    """
    if not callable(obj):
        raise TypeError('{!r} is not a callable object'.format(obj))

    if _is_bound_method(obj):
        return _signature_bound_method(signature(obj.__func__, **kwargs))

    if kwargs.get('follow_wrapped', True):
        obj = _unwrap(obj)
        if _is_bound_method(obj):
            return signature(obj, **kwargs)

    # An explicit __signature__ must be a Signature, or None for "not set", as
    # in CPython's _signature_from_callable: anything else is a TypeError, not
    # a reason to look further (test_custom_getattr sets it to 42).  One
    # exemption, and it is Grail's: EnumType's metaclass properties read off
    # EnumType itself as builtin properties, where CPython's enum.property
    # refuses that read with AttributeError, so ``signature(EnumType)'' never
    # sees one there (#3164; drop the exemption when that is fixed).
    try:
        sig = obj.__signature__
    except AttributeError:
        sig = None
    if sig is not None:
        if isinstance(sig, Signature):
            return sig
        if not (isinstance(sig, property) and isinstance(obj, type)
                and issubclass(obj, enum.EnumType)):
            raise TypeError(
                'unexpected object {!r} in __signature__ '
                'attribute'.format(sig))

    if isinstance(obj, _functools.partialmethod):
        return _signature_from_partialmethod(obj, **kwargs)

    # A functools.partial: the wrapped callable's signature less what the
    # partial supplies, as CPython's _signature_from_callable does.  It
    # answered ``()'', so FastAPI saw no parameters on ``partial(main, "foo")''
    # and never read the query string (test_callable_endpoint).
    if isinstance(obj, _functools.partial):
        return _signature_get_partial(signature(obj.func, **kwargs), obj)

    # A Python function's own __text_signature__ is what it takes, as in
    # CPython's _signature_from_function.
    if isfunction(obj):
        text = getattr(obj, '__text_signature__', None)
        if text and isinstance(text, str):
            return _signature_fromstr(Signature, obj, text)

    from_spec = _signature_from_spec(obj, kwargs.get('annotation_format'))
    if from_spec is not None:
        if kwargs.get('eval_str'):
            from_spec = _signature_eval_str(from_spec, obj,
                                            kwargs.get('globals'),
                                            kwargs.get('locals'))
        return from_spec

    # An object that duck-types a function -- a code object, name, defaults
    # and keyword defaults of its own, as Cython's functions have -- is read
    # from its code object, as CPython reads it.  A Grail function never gets
    # here: its parameter spec has answered.
    if not isfunction(obj) and _signature_is_functionlike(obj):
        return _signature_from_function(
            Signature, obj, globals=kwargs.get('globals'),
            locals=kwargs.get('locals'), eval_str=kwargs.get('eval_str', False),
            annotation_format=kwargs.get('annotation_format'))

    if isinstance(obj, type):
        import builtins as _builtins
        if getattr(_builtins, getattr(obj, '__name__', ''), None) is obj:
            sig = _signature_from_builtins_table(obj, 'builtin type', True)
            if sig is not None:
                return sig
        sig = _signature_from_type_table(obj, 'builtin type', True)
        if sig is not None:
            return sig
        sig = _signature_from_class(obj, **kwargs)
        if sig is not None:
            return sig
        text = getattr(obj, '__text_signature__', None)
        if not isinstance(text, str) and _takes_no_arguments(obj):
            return Signature()
    else:
        # A builtin's own __text_signature__, as CPython's
        # _signature_from_builtin reads it -- a C extension's function carries
        # one in its docstring (numpy.ma builds its wrappers from
        # signature(np.arange).parameters).
        if isbuiltin(obj):
            text = getattr(obj, '__text_signature__', None)
            if isinstance(text, str):
                sig = _signature_from_text(text)
                if sig is not None:
                    return sig
        # ``sorted.__call__'' is (*args, **kwargs), from the table too; mock
        # asks it what an autospec of sorted takes.
        if (_signature_is_builtin(obj)
                or _is_builtin_method_read_through_type(obj)):
            bound = getattr(obj, '__self__', None) is not None
            # The types of a C module first: the builtins table can answer a
            # method of theirs with the text of object's method of that name,
            # and ``date.__format__'' has no text where object's is
            # (self, format_spec, /).
            sig = _signature_from_type_table(obj, 'builtin', bound)
            if sig is not None:
                return sig
            sig = _signature_from_builtins_table(obj, 'builtin', bound)
            if sig is not None:
                return sig
            sig = _signature_from_module_table(obj)
            if sig is not None:
                return sig
        text = getattr(obj, '__call_signature__', None)
        if isinstance(text, str):
            # Real Parameters, so getfullargspec can read them.
            sig = _signature_from_text(text)
            if sig is not None:
                return sig
        else:
            call = getattr(type(obj), '__call__', None)
            text = getattr(call, '__text_signature__', None) if call is not None else None
        if not isinstance(text, str):
            sig = _signature_from_call_method(obj, **kwargs)
            if sig is not None:
                return sig
    if isinstance(text, str):
        return Signature(text=text)
    return _unknown_signature()


def _signature_get_partial(wrapped_sig, partial, extra_args=()):
    """Private helper to calculate how 'wrapped_sig' signature will
    look like after applying a 'functools.partial' object (or alike)
    on it.

    CPython 3.14's, but for a function Grail knows no parameters of: what is
    left of those is not known either.
    """
    if wrapped_sig._unknown_parameters():
        return _unknown_signature()

    import functools
    from collections import OrderedDict
    placeholder = getattr(functools, 'Placeholder', object())

    old_params = wrapped_sig.parameters
    new_params = OrderedDict(old_params.items())

    partial_args = partial.args or ()
    partial_keywords = partial.keywords or {}

    if extra_args:
        partial_args = extra_args + partial_args

    try:
        ba = wrapped_sig.bind_partial(*partial_args, **partial_keywords)
    except TypeError as ex:
        msg = 'partial object {!r} has incorrect arguments'.format(partial)
        raise ValueError(msg) from ex

    transform_to_kwonly = False
    for param_name, param in old_params.items():
        try:
            arg_value = ba.arguments[param_name]
        except KeyError:
            pass
        else:
            if param.kind is _POSITIONAL_ONLY:
                # If positional-only parameter is bound by partial,
                # it effectively disappears from the signature
                # However, if it is a Placeholder it is not removed
                # And also looses default value
                if arg_value is placeholder:
                    new_params[param_name] = param.replace(default=_empty)
                else:
                    new_params.pop(param_name)
                continue

            if param.kind is _POSITIONAL_OR_KEYWORD:
                if param_name in partial_keywords:
                    # This parameter, and all parameters after it, become
                    # keyword-only (and var-positional is removed).
                    transform_to_kwonly = True
                    # Set the new default value
                    new_params[param_name] = param.replace(default=arg_value)
                else:
                    # was passed as a positional argument
                    # Do not pop if it is a Placeholder
                    #   also change kind to positional only
                    #   and remove default
                    if arg_value is placeholder:
                        new_param = param.replace(
                            kind=_POSITIONAL_ONLY,
                            default=_empty
                        )
                        new_params[param_name] = new_param
                    else:
                        new_params.pop(param_name)
                    continue

            if param.kind is _KEYWORD_ONLY:
                # Set the new default value
                new_params[param_name] = param.replace(default=arg_value)

        if transform_to_kwonly:
            assert param.kind is not _POSITIONAL_ONLY

            if param.kind is _POSITIONAL_OR_KEYWORD:
                new_param = new_params[param_name].replace(kind=_KEYWORD_ONLY)
                new_params[param_name] = new_param
                new_params.move_to_end(param_name)
            elif param.kind in (_KEYWORD_ONLY, _VAR_KEYWORD):
                new_params.move_to_end(param_name)
            elif param.kind is _VAR_POSITIONAL:
                new_params.pop(param.name)

    return wrapped_sig.replace(parameters=new_params.values())


def _signature_is_builtin(obj):
    """CPython's test for a callable implemented in C -- a builtin function or
    method, or a method or slot descriptor of a builtin type."""
    return (isbuiltin(obj) or ismethoddescriptor(obj)
            or isinstance(obj, (_types.MethodDescriptorType, _types.WrapperDescriptorType,
                                _types.MethodWrapperType, _types.ClassMethodDescriptorType)))


def _signature_builtin_table_owner(head):
    """The built-in type the text-signature table means by ``head'' (the part
    of a key before the dot), or None.  The table holds the builtins module's
    types, the singletons' types, which builtins does not name, and the types
    of the callables and descriptors."""
    import builtins as _builtins
    owner = getattr(_builtins, head, None)
    if isinstance(owner, type):
        return owner
    for each in (type(None), type(Ellipsis), type(NotImplemented),
                 _types.WrapperDescriptorType, _types.MethodWrapperType,
                 _types.MethodDescriptorType, _types.ClassMethodDescriptorType,
                 _types.BuiltinFunctionType, _types.GetSetDescriptorType,
                 _types.MemberDescriptorType, _types.MethodType,
                 _types.FunctionType):
        if each.__name__ == head:
            return each
    return None


def _signature_builtins_table_key(obj, name, table):
    """The table's key for a built-in method bound to a class or an object, or
    name.

    GRAIL: such a method is qualified by what it is bound to -- a class's own
    name, ``C.__subclasshook__'', or an object's type, ``function.__format__'',
    ``D.__reduce_ex__'' -- as CPython's is, while the table keys it by the
    builtin type that defines it: ``object.__subclasshook__'',
    ``object.__format__''.  CPython reads the text off the method itself.

    The defining type is the first builtin on the mro whose own methods include
    it, which is what a key in the table records: an object's type's mro, or a
    class's mro and then its metaclass's, which is where attribute lookup on a
    class finds a non-data descriptor.  A method-wrapper is already named by
    the type that defines its slot (``object.__eq__''), and found as it is,
    but a builtin method bound to an object inherits under its type's name, so
    ``f.__format__'' and ``f.__eq__'' read () (#3104)."""
    bound = getattr(obj, '__self__', None)
    method = getattr(obj, '__name__', None)
    if (type(obj) not in (_types.BuiltinFunctionType, _types.MethodWrapperType)
            or isinstance(bound, _types.ModuleType) or not isinstance(method, str)):
        return name
    if isinstance(bound, type):
        mro = bound.__mro__ + type(bound).__mro__
    else:
        mro = type(bound).__mro__
    for klass in mro:
        key = klass.__name__ + '.' + method
        if key in table and _signature_builtin_table_owner(klass.__name__) is klass:
            return key
    return name


def _signature_from_builtins_table(obj, kind, skip_bound_arg):
    """The Signature of one of the builtins (a function of the builtins module,
    a builtin type, or a method of one) from the text CPython's own carries --
    Grail's are Smalltalk methods with none -- or None for a callable that is no
    builtin of that name.  A builtin whose text is None has no signature, and
    that is CPython's ValueError (_signature_from_builtin), not ``()''.  See
    scripts/generate_builtin_text_signatures.py."""
    import builtins as _builtins
    from _grail_text_signatures import TEXT_SIGNATURES
    name = getattr(obj, '__qualname__', None)
    if isinstance(name, str) and name not in TEXT_SIGNATURES:
        name = _signature_builtins_table_key(obj, name, TEXT_SIGNATURES)
    if not isinstance(name, str) or name not in TEXT_SIGNATURES:
        return None
    head = name.partition('.')[0]
    # Builtins does not name every type the table holds.  The singletons'
    # types are there so that None's methods report CPython's parameters --
    # ``None.__bool__'' is (self, /), a builtin whose __self__ is None keeping
    # its receiver, which rlcompleter completes as ``None.__bool__(''.  The
    # callables' and descriptors' are there too: ``object.__init__.__get__'' is
    # a method-wrapper named ``wrapper_descriptor.__get__'',
    # (instance, owner=None, /).
    owner = getattr(_builtins, head, None)
    if owner is None:
        owner = _signature_builtin_table_owner(head)
    if owner is None or (head == name and owner is not obj):
        return None
    text = TEXT_SIGNATURES[name]
    if text is None:
        raise ValueError('no signature found for {} {!r}'.format(kind, obj))
    if text.startswith('($type') and hasattr(obj, '__self__'):
        # A ($type text is a class method's, and one BOUND -- it has a
        # __self__, where the unbound classmethod_descriptor has none -- is
        # bound to its class in CPython, read off an instance or not, so its
        # receiver goes.  Grail binds one read off None to None itself, which
        # would otherwise read as unbound: ``None.__init_subclass__'' is ().
        skip_bound_arg = True
    sig = _signature_from_text(text, skip_bound_arg)
    if sig is None:
        # ``str.startswith'' is ``($self, prefix[, start[, end]], /)'', an
        # optional-group text that CPython's parser refuses too.
        raise ValueError('{!r} builtin has invalid signature'.format(obj))
    return sig


def _signature_type_table(klass):
    """The text-signature table of the C module that defines ``klass'', or
    None: the module the class reports as its __module__, when it is listed
    and the class is the one that module binds by that name, so a class of
    one's own called ``date'' in a module of one's own called ``datetime''
    is not taken for it."""
    import sys as _sys
    from _grail_text_signatures import TYPE_TEXT_SIGNATURES
    module = getattr(klass, '__module__', None)
    table = TYPE_TEXT_SIGNATURES.get(module) if isinstance(module, str) else None
    if table is None:
        return None
    qualname = getattr(klass, '__qualname__', None)
    if not isinstance(qualname, str) or getattr(_sys.modules.get(module), qualname, None) is not klass:
        return None
    return table


def _signature_from_type_table(obj, kind, skip_bound_arg):
    """The Signature of a type a C module defines, or of one of its methods --
    ``datetime.date.isoformat'' is (self, /), ``datetime.datetime.now''
    (tz=None) -- from the text CPython's carries, or None for anything the
    table does not name, which keeps what it had.  Grail writes those types
    and their methods in Smalltalk, with no text, and answered () for all of
    them (#3196).  As for the builtins, an entry of None is CPython's
    ValueError, and so is False, a text CPython's own parser refuses
    (``date.replace'''s defaults are ``unchanged'').

    A method is found by the type it is read from -- the class or object a
    bound one is bound to, an unbound one's __objclass__, or else the class
    its qualname names in its module -- and then on each class of that type's
    mro, as CPython finds the method that runs: Grail defines ``strftime''
    again on datetime, where CPython's datetime inherits date's, and the text
    is date's.  The bound receiver comes first because Grail's class method
    bound to its class reports the METACLASS as its __objclass__.

    ``__new__'' drops its receiver bound or not: CPython's is always the
    type's own, bound to it (``date.__new__'' is (*args, **kwargs)), where
    Grail's is a function.  See scripts/generate_builtin_text_signatures.py."""
    if isinstance(obj, type):
        table = _signature_type_table(obj)
        if table is None or obj.__qualname__ not in table:
            return None
        key = obj.__qualname__
    else:
        method = getattr(obj, '__name__', None)
        if not isinstance(method, str):
            return None
        owner = getattr(obj, '__objclass__', None)
        bound = getattr(obj, '__self__', None)
        if isinstance(bound, type):
            mro = bound.__mro__
        elif bound is not None and not ismodule(bound):
            mro = type(bound).__mro__
        elif isinstance(owner, type):
            mro = owner.__mro__
        else:
            import sys as _sys
            module = getattr(obj, '__module__', None)
            qualname = getattr(obj, '__qualname__', None)
            if not (isinstance(module, str) and isinstance(qualname, str)):
                return None
            head, dot, tail = qualname.rpartition('.')
            owner = getattr(_sys.modules.get(module), head, None) if dot and tail == method else None
            if not isinstance(owner, type):
                return None
            mro = owner.__mro__
        for klass in mro:
            table = _signature_type_table(klass)
            key = klass.__qualname__ + '.' + method
            if table is not None and key in table:
                break
        else:
            return None
        if method == '__new__' or (isinstance(table[key], str) and table[key].startswith('($type')
                                   and getattr(obj, '__self__', None) is not None):
            # A class method bound to its class, read off it or off an
            # instance, or the type's own __new__.
            skip_bound_arg = True
    text = table[key]
    if text is None:
        raise ValueError('no signature found for {} {!r}'.format(kind, obj))
    sig = None if text is False else _signature_from_text(text, skip_bound_arg)
    if sig is None:
        raise ValueError('{!r} builtin has invalid signature'.format(obj))
    return sig


def _signature_from_module_table(obj):
    """The Signature of a module's function CPython writes in C -- ``math.sin''
    is (x, /), ``os.stat'' (path, *, dir_fd=None, follow_symlinks=True) -- from
    the text CPython's carries, found by the module the function reports and
    its qualname; or None for a function the table does not name, which keeps
    what it had.  Grail's are Smalltalk methods with no text, and answered ()
    for all of them.  As for the builtins, a function whose text is None has
    no signature, and that is CPython's ValueError.  See
    scripts/generate_builtin_text_signatures.py."""
    if not ismodule(getattr(obj, '__self__', None)):
        return None
    module = getattr(obj, '__module__', None)
    name = getattr(obj, '__qualname__', None)
    if not (isinstance(module, str) and isinstance(name, str)):
        return None
    from _grail_text_signatures import MODULE_TEXT_SIGNATURES
    table = MODULE_TEXT_SIGNATURES.get(module)
    if table is None or name not in table:
        return None
    text = table[name]
    if text is None:
        raise ValueError('no signature found for builtin {!r}'.format(obj))
    # The receiver is the module, which a module's function never takes.  False
    # is a text CPython's own parser refuses (os.chmod's), which compiling it
    # here would accept.
    sig = None if text is False else _signature_from_text(text, True, obj.__self__)
    if sig is None:
        raise ValueError('{!r} builtin has invalid signature'.format(obj))
    return sig


def _signature_strip_non_python_syntax(signature):
    """
    Private helper function. Takes a signature in Argument Clinic's
    extended signature format.

    Returns a tuple of two things:
      * that signature re-rendered in standard Python syntax, and
      * the index of the "self" parameter (generally 0), or None if
        the function does not have a "self" parameter.
    """

    if not signature:
        return signature, None

    import token, tokenize  # GRAIL: per call, as the module does not need them

    self_parameter = None

    lines = [l.encode('ascii') for l in signature.split('\n') if l]
    generator = iter(lines).__next__
    token_stream = tokenize.tokenize(generator)

    text = []
    add = text.append

    current_parameter = 0
    OP = token.OP
    ERRORTOKEN = token.ERRORTOKEN

    # token stream always starts with ENCODING token, skip it
    t = next(token_stream)
    assert t.type == tokenize.ENCODING

    for t in token_stream:
        type, string = t.type, t.string

        if type == OP:
            if string == ',':
                current_parameter += 1

        if (type == OP) and (string == '$'):
            assert self_parameter is None
            self_parameter = current_parameter
            continue

        add(string)
        if (string == ','):
            add(' ')
    clean_signature = ''.join(text).strip().replace("\n", "")
    return clean_signature, self_parameter


def _signature_is_functionlike(obj):
    """Private helper to test if `obj` is a duck type of FunctionType.
    A good example of such objects are functions compiled with
    Cython, which have all attributes that a pure Python function
    would have, but have their code statically compiled.
    """

    if not callable(obj) or isclass(obj):
        # All function-like objects are obviously callables,
        # and not classes.
        return False

    name = getattr(obj, '__name__', None)
    code = getattr(obj, '__code__', None)
    defaults = getattr(obj, '__defaults__', _void) # Important to use _void ...
    kwdefaults = getattr(obj, '__kwdefaults__', _void) # ... and not None here

    return (isinstance(code, _types.CodeType) and
            isinstance(name, str) and
            (defaults is None or isinstance(defaults, tuple)) and
            (kwdefaults is None or isinstance(kwdefaults, dict)))


def _signature_fromstr(cls, obj, s, skip_bound_arg=True):
    """Private helper to parse content of '__text_signature__'
    and return a Signature based on it.
    """
    Parameter = cls._parameter_cls

    clean_signature, self_parameter = _signature_strip_non_python_syntax(s)

    import ast, itertools

    program = "def foo" + clean_signature + ": pass"

    try:
        module = ast.parse(program)
    except SyntaxError:
        module = None

    if not isinstance(module, ast.Module):
        raise ValueError("{!r} builtin has invalid signature".format(obj))

    f = module.body[0]

    parameters = []
    empty = Parameter.empty

    module = None
    module_dict = {}

    module_name = getattr(obj, '__module__', None)
    if not module_name:
        objclass = getattr(obj, '__objclass__', None)
        module_name = getattr(objclass, '__module__', None)

    if module_name:
        module = _sys.modules.get(module_name, None)
        if module:
            module_dict = module.__dict__
    sys_module_dict = _sys.modules.copy()

    def parse_name(node):
        assert isinstance(node, ast.arg)
        if node.annotation is not None:
            raise ValueError("Annotations are not currently supported")
        return node.arg

    def wrap_value(s):
        try:
            value = eval(s, module_dict)
        except NameError:
            try:
                value = eval(s, sys_module_dict)
            except NameError:
                raise ValueError

        if isinstance(value, (str, int, float, bytes, bool, type(None))):
            return ast.Constant(value)
        raise ValueError

    class RewriteSymbolics(ast.NodeTransformer):
        def visit_Attribute(self, node):
            a = []
            n = node
            while isinstance(n, ast.Attribute):
                a.append(n.attr)
                n = n.value
            if not isinstance(n, ast.Name):
                raise ValueError
            a.append(n.id)
            value = ".".join(reversed(a))
            return wrap_value(value)

        def visit_Name(self, node):
            if not isinstance(node.ctx, ast.Load):
                raise ValueError()
            return wrap_value(node.id)

        def visit_BinOp(self, node):
            # Support constant folding of a couple simple binary operations
            # commonly used to define default values in text signatures
            left = self.visit(node.left)
            right = self.visit(node.right)
            if not isinstance(left, ast.Constant) or not isinstance(right, ast.Constant):
                raise ValueError
            if isinstance(node.op, ast.Add):
                return ast.Constant(left.value + right.value)
            elif isinstance(node.op, ast.Sub):
                return ast.Constant(left.value - right.value)
            elif isinstance(node.op, ast.BitOr):
                return ast.Constant(left.value | right.value)
            raise ValueError

    def p(name_node, default_node, default=empty):
        name = parse_name(name_node)
        if default_node and default_node is not _empty:
            try:
                default_node = RewriteSymbolics().visit(default_node)
                default = ast.literal_eval(default_node)
            except ValueError:
                raise ValueError("{!r} builtin has invalid signature".format(obj)) from None
        parameters.append(Parameter(name, kind, default=default, annotation=empty))

    # non-keyword-only parameters
    total_non_kw_args = len(f.args.posonlyargs) + len(f.args.args)
    required_non_kw_args = total_non_kw_args - len(f.args.defaults)
    defaults = itertools.chain(itertools.repeat(None, required_non_kw_args), f.args.defaults)

    kind = Parameter.POSITIONAL_ONLY
    for (name, default) in zip(f.args.posonlyargs, defaults):
        p(name, default)

    kind = Parameter.POSITIONAL_OR_KEYWORD
    for (name, default) in zip(f.args.args, defaults):
        p(name, default)

    # *args
    if f.args.vararg:
        kind = Parameter.VAR_POSITIONAL
        p(f.args.vararg, empty)

    # keyword-only arguments
    kind = Parameter.KEYWORD_ONLY
    for name, default in zip(f.args.kwonlyargs, f.args.kw_defaults):
        p(name, default)

    # **kwargs
    if f.args.kwarg:
        kind = Parameter.VAR_KEYWORD
        p(f.args.kwarg, empty)

    if self_parameter is not None:
        # Possibly strip the bound argument:
        #    - We *always* strip first bound argument if
        #      it is a module.
        #    - We don't strip first bound argument if
        #      skip_bound_arg is False.
        assert parameters
        # GRAIL: a Python function answers its module as __self__, where
        # CPython's has none; only a builtin's receiver is bound here.
        _self = None if isfunction(obj) else getattr(obj, '__self__', None)
        self_isbound = _self is not None
        self_ismodule = ismodule(_self)
        if self_isbound and (self_ismodule or skip_bound_arg):
            parameters.pop(0)
        else:
            # for builtins, self parameter is always positional-only!
            p = parameters[0].replace(kind=Parameter.POSITIONAL_ONLY)
            parameters[0] = p

    return cls(parameters, return_annotation=cls.empty)


def _signature_from_function(cls, func, skip_bound_arg=True,
                             globals=None, locals=None, eval_str=False,
                             *, annotation_format=None):
    """Private helper: constructs Signature for the given python function."""

    is_duck_function = False
    if not isfunction(func):
        if _signature_is_functionlike(func):
            is_duck_function = True
        else:
            # If it's not a pure Python function, and not a duck type
            # of pure function (Cython and Mock functions, for instance), then:
            raise TypeError('{!r} is not a Python function'.format(func))

    s = getattr(func, "__text_signature__", None)
    if s:
        return _signature_fromstr(cls, func, s, skip_bound_arg)

    Parameter = cls._parameter_cls

    # Parameter information.
    func_code = func.__code__
    pos_count = func_code.co_argcount
    arg_names = func_code.co_varnames
    posonly_count = func_code.co_posonlyargcount
    positional = arg_names[:pos_count]
    keyword_only_count = func_code.co_kwonlyargcount
    keyword_only = arg_names[pos_count:pos_count + keyword_only_count]
    if annotation_format is None:
        from annotationlib import Format
        annotation_format = Format.VALUE
    annotations = get_annotations(func, globals=globals, locals=locals, eval_str=eval_str,
                                  format=annotation_format)
    defaults = func.__defaults__
    kwdefaults = func.__kwdefaults__

    if defaults:
        pos_default_count = len(defaults)
    else:
        pos_default_count = 0

    parameters = []

    non_default_count = pos_count - pos_default_count
    posonly_left = posonly_count

    # Non-keyword-only parameters w/o defaults.
    for name in positional[:non_default_count]:
        kind = _POSITIONAL_ONLY if posonly_left else _POSITIONAL_OR_KEYWORD
        annotation = annotations.get(name, _empty)
        parameters.append(Parameter(name, annotation=annotation,
                                    kind=kind))
        if posonly_left:
            posonly_left -= 1

    # ... w/ defaults.
    for offset, name in enumerate(positional[non_default_count:]):
        kind = _POSITIONAL_ONLY if posonly_left else _POSITIONAL_OR_KEYWORD
        annotation = annotations.get(name, _empty)
        parameters.append(Parameter(name, annotation=annotation,
                                    kind=kind,
                                    default=defaults[offset]))
        if posonly_left:
            posonly_left -= 1

    # *args
    if func_code.co_flags & CO_VARARGS:
        name = arg_names[pos_count + keyword_only_count]
        annotation = annotations.get(name, _empty)
        parameters.append(Parameter(name, annotation=annotation,
                                    kind=_VAR_POSITIONAL))

    # Keyword-only parameters.
    for name in keyword_only:
        default = _empty
        if kwdefaults is not None:
            default = kwdefaults.get(name, _empty)

        annotation = annotations.get(name, _empty)
        parameters.append(Parameter(name, annotation=annotation,
                                    kind=_KEYWORD_ONLY,
                                    default=default))
    # **kwargs
    if func_code.co_flags & CO_VARKEYWORDS:
        index = pos_count + keyword_only_count
        if func_code.co_flags & CO_VARARGS:
            index += 1

        name = arg_names[index]
        annotation = annotations.get(name, _empty)
        parameters.append(Parameter(name, annotation=annotation,
                                    kind=_VAR_KEYWORD))

    # Is 'func' is a pure Python function - don't validate the
    # parameters list (for correct order and defaults), it should be OK.
    return cls(parameters,
               return_annotation=annotations.get('return', _empty),
               __validate_parameters__=is_duck_function)


def _signature_from_text(text, skip_bound_arg=True, module=None):
    """A Signature with real Parameters from a builtin's text signature --
    ``(start_or_stop, /, stop=None, step=1, *, dtype=None)'' -- or None when
    the text is not a parameter list Python can compile.

    CPython parses it (_signature_fromstr); this compiles a function with that
    parameter list and asks for ITS signature, which the def-time spec answers
    with the names, kinds and defaults.  A leading ``$module'' / ``$self'' /
    ``$type'' parameter is the bound receiver, which a bound builtin drops.
    Unbound -- ``str.split'', a method descriptor -- it stays, as ``self'',
    positional-only as CPython makes it (_signature_fromstr).

    A default may name a constant -- zlib.compress's is
    ``level=Z_DEFAULT_COMPRESSION'' -- which CPython's wrap_value evaluates in
    the function's module, then among the modules sys.modules holds; given
    ``module'', each name the text uses is looked up there, so the default is
    the constant's value (-1).  One name at a time, never a copy of the
    module's namespace: ``vars(sys)'' lists names whose read ends the program
    (#2751)."""
    s = text.strip()
    if not (s.startswith('(') and s.endswith(')')):
        return None
    if s.startswith('($') and not skip_bound_arg and not s.startswith('($module'):
        first, comma, rest = s[2:-1].partition(',')
        rest = rest.lstrip()
        if comma and '/' not in [part.strip() for part in rest.split(',')]:
            rest = '/, ' + rest
        s = '(' + first.strip() + (', ' + rest if comma else ', /') + ')'
    elif s.startswith('($'):
        comma = s.find(',')
        if comma == -1:
            s = '()'
        else:
            rest = s[comma + 1:].lstrip()
            # ``($module, /, x)'': the '/' only marked $module positional.
            if rest.startswith('/'):
                rest = rest[1:].lstrip()
                if rest.startswith(','):
                    rest = rest[1:].lstrip()
            s = '(' + rest
    ns = {}
    if module is not None:
        import re
        for name in set(re.findall(r'[A-Za-z_]\w*', s)):
            if hasattr(module, name):
                ns[name] = getattr(module, name)
            elif name in _sys.modules:
                ns[name] = _sys.modules[name]
    try:
        exec('def _grail_text_signature' + s + ': pass', ns)
    except Exception:
        return None
    return signature(ns['_grail_text_signature'])


def _signature_eval_str(sig, func, globals=None, locals=None):
    """``signature(f, eval_str=True)'': every STRING annotation evaluated in
    f's globals, as CPython's get_annotations(eval_str=True) does -- an
    unbound name raises NameError, which FastAPI catches to retry with
    ``annotation_format=FORWARDREF''.  Ignored, a ``-> "User"'' route kept the
    string, and its response model was never built."""
    if globals is None:
        globals = getattr(func, '__globals__', None)
        if globals is None:
            globals = {}

    def value(annotation):
        if isinstance(annotation, str):
            return eval(annotation, globals, locals)
        return annotation

    params = [p.replace(annotation=value(p.annotation))
              if isinstance(p.annotation, str) else p
              for p in sig.parameters.values()]
    return sig.replace(parameters=params,
                       return_annotation=value(sig.return_annotation))


def _signature_from_call_method(obj, **kwargs):
    """A callable INSTANCE's signature, by CPython's rule: its own
    ``__text_signature__'' if it has one, else its class's ``__call__'' read
    raw and bound to it as the call binds it (_descriptor_get) -- so a
    classmethod, staticmethod, bound method, partial or slot standing as
    ``__call__'' reports what the call takes.  None when the class defines
    none, or when what it defines has no signature Grail knows.

    Without it every such object answered ``()``, so getfullargspec reported
    no ``**kwargs`` -- and botocore checks each event handler with exactly
    that, so it refused its own ClientMethodAlias and ``boto3.client()``
    raised ValueError.

    Grail's stand-ins for CPython's callable types are skipped: they live in
    _types.py with ``__module__`` 'builtins', and the ``__call__`` they declare
    only answers Callable's structural check, describing no real call.  A
    function or method never gets here -- its own parameter spec has already
    answered."""
    cls = type(obj)
    if getattr(cls, '__module__', None) == 'builtins':
        return None
    call = getattr_static(cls, '__call__', None)
    if call is None:
        return None
    try:
        text = obj.__text_signature__
    except AttributeError:
        pass
    else:
        if text and isinstance(text, str):
            return _signature_fromstr(Signature, obj, text)
    return _known(signature(_descriptor_get(call, obj), **kwargs))

class BoundArguments:
    """The result of Signature.bind: the parameters' names mapped to the
    arguments bound to them.  CPython's.

    * arguments -- an ordered, mutable dict of name to value; defaults are
      not in it until apply_defaults() puts them there;
    * signature -- the Signature that made it;
    * args, kwargs -- the call rebuilt from ``arguments``.
    """

    __slots__ = ('arguments', '_signature', '__weakref__')

    def __init__(self, signature, arguments):
        self.arguments = arguments
        self._signature = signature

    @property
    def signature(self):
        return self._signature

    @property
    def args(self):
        args = []
        for param_name, param in self._signature.parameters.items():
            if param.kind is _VAR_KEYWORD or param.kind is _KEYWORD_ONLY:
                break
            try:
                arg = self.arguments[param_name]
            except KeyError:
                # The rest go to kwargs.
                break
            else:
                if param.kind is _VAR_POSITIONAL:
                    args.extend(arg)
                else:
                    args.append(arg)
        return tuple(args)

    @property
    def kwargs(self):
        kwargs = {}
        kwargs_started = False
        for param_name, param in self._signature.parameters.items():
            if not kwargs_started:
                if param.kind is _VAR_KEYWORD or param.kind is _KEYWORD_ONLY:
                    kwargs_started = True
                elif param_name not in self.arguments:
                    kwargs_started = True
                    continue

            if not kwargs_started:
                continue

            try:
                arg = self.arguments[param_name]
            except KeyError:
                pass
            else:
                if param.kind is _VAR_KEYWORD:
                    kwargs.update(arg)
                else:
                    kwargs[param_name] = arg
        return kwargs

    def apply_defaults(self):
        """Fill in the defaults of the parameters left unbound: the declared
        default, ``()`` for *args and ``{}`` for **kwargs.  A required
        parameter bind_partial left unbound stays unbound."""
        arguments = self.arguments
        new_arguments = []
        for name, param in self._signature.parameters.items():
            try:
                new_arguments.append((name, arguments[name]))
            except KeyError:
                if param.default is not _empty:
                    val = param.default
                elif param.kind is _VAR_POSITIONAL:
                    val = ()
                elif param.kind is _VAR_KEYWORD:
                    val = {}
                else:
                    continue
                new_arguments.append((name, val))
        self.arguments = dict(new_arguments)

    def __eq__(self, other):
        if self is other:
            return True
        if not isinstance(other, BoundArguments):
            return NotImplemented
        return (self.signature == other.signature
                and self.arguments == other.arguments)

    __hash__ = None

    def __setstate__(self, state):
        self._signature = state['_signature']
        self.arguments = state['arguments']

    def __getstate__(self):
        return {'_signature': self._signature, 'arguments': self.arguments}

    def __repr__(self):
        args = []
        for arg, value in self.arguments.items():
            args.append('{}={!r}'.format(arg, value))
        return '<{} ({})>'.format(self.__class__.__name__, ', '.join(args))


class Signature:
    """A Signature object represents the overall signature of a function.
    It stores a Parameter object for each parameter accepted by the
    function, as well as information specific to the function itself.

    A Signature object has the following public attributes and methods:

    * parameters : OrderedDict
        An ordered mapping of parameters' names to the corresponding
        Parameter objects (keyword-only arguments are in the same order
        as listed in `code.co_varnames`).
    * return_annotation : object
        The annotation for the return type of the function if specified.
        If the function has no annotation for its return type, this
        attribute is set to `Signature.empty`.
    * bind(*args, **kwargs) -> BoundArguments
        Creates a mapping from positional and keyword arguments to
        parameters.
    * bind_partial(*args, **kwargs) -> BoundArguments
        Creates a partial mapping from positional and keyword arguments
        to parameters (simulating 'functools.partial' behavior.)
    """

    # GRAIL: two slots beside CPython's.  ``_text'' is a signature known only
    # as rendered text: a builtin's text signature that no def can compile
    # (_signature_from_text).  ``_unknown'' is signature()'s last resort, for a
    # callable whose parameters nothing records, where CPython raises
    # ValueError.  Both bind any call (_bind).
    __slots__ = ('_return_annotation', '_parameters', '_text', '_unknown')

    _parameter_cls = Parameter
    _bound_arguments_cls = BoundArguments

    empty = _empty

    def __init__(self, parameters=None, *, return_annotation=_empty,
                 __validate_parameters__=True, text=None):
        """Constructs Signature from the given list of Parameter
        objects and 'return_annotation'.  All arguments are optional.
        """

        if parameters is None:
            params = _OrderedDict()
        else:
            if __validate_parameters__:
                params = _OrderedDict()
                top_kind = _POSITIONAL_ONLY
                seen_default = False
                seen_var_parameters = set()

                for param in parameters:
                    kind = param.kind
                    name = param.name

                    if kind in (_VAR_POSITIONAL, _VAR_KEYWORD):
                        if kind in seen_var_parameters:
                            msg = f'more than one {kind.description} parameter'
                            raise ValueError(msg)

                        seen_var_parameters.add(kind)

                    if kind < top_kind:
                        msg = (
                            'wrong parameter order: {} parameter before {} '
                            'parameter'
                        )
                        msg = msg.format(top_kind.description,
                                         kind.description)
                        raise ValueError(msg)
                    elif kind > top_kind:
                        top_kind = kind

                    if kind in (_POSITIONAL_ONLY, _POSITIONAL_OR_KEYWORD):
                        if param.default is _empty:
                            if seen_default:
                                # No default for this parameter, but the
                                # previous parameter of had a default
                                msg = 'non-default argument follows default ' \
                                      'argument'
                                raise ValueError(msg)
                        else:
                            # There is a default for this parameter.
                            seen_default = True

                    if name in params:
                        msg = 'duplicate parameter name: {!r}'.format(name)
                        raise ValueError(msg)

                    params[name] = param
            else:
                params = _OrderedDict((param.name, param) for param in parameters)

        self._parameters = _types.MappingProxyType(params)
        self._return_annotation = return_annotation
        self._text = text
        self._unknown = False

    @classmethod
    def from_callable(cls, obj, **kwargs):
        """Constructs Signature for the given callable object.

        GRAIL: through signature(), whose resolution is Grail's own, then
        rebuilt as *cls* when that is a subclass, as CPython's sigcls makes
        it.  test_functools constructs every signature this way."""
        sig = signature(obj, **kwargs)
        if type(sig) is not cls:
            rebuilt = cls(sig.parameters.values(),
                          return_annotation=sig.return_annotation,
                          __validate_parameters__=False, text=sig._text)
            rebuilt._unknown = sig._unknown
            sig = rebuilt
        return sig

    @property
    def parameters(self):
        return self._parameters

    @property
    def return_annotation(self):
        return self._return_annotation

    def replace(self, *, parameters=_void, return_annotation=_void):
        """Creates a customized copy of the Signature.
        Pass 'parameters' and/or 'return_annotation' arguments
        to override them in the new copy.
        """

        # GRAIL: a text-only signature keeps its text while its parameters
        # stay; changed parameters make the cached rendering wrong.
        text = None
        if parameters is _void:
            parameters = self.parameters.values()
            text = self._text

        if return_annotation is _void:
            return_annotation = self._return_annotation

        return type(self)(parameters,
                          return_annotation=return_annotation, text=text)

    __replace__ = replace

    def _hash_basis(self):
        params = tuple(param for param in self.parameters.values()
                             if param.kind != _KEYWORD_ONLY)

        kwo_params = {param.name: param for param in self.parameters.values()
                                        if param.kind == _KEYWORD_ONLY}

        return params, kwo_params, self.return_annotation

    def __hash__(self):
        if self._text is not None:
            return hash(self._text)  # GRAIL: see __slots__
        params, kwo_params, return_annotation = self._hash_basis()
        kwo_params = frozenset(kwo_params.values())
        return hash((params, kwo_params, return_annotation))

    def __eq__(self, other):
        if self is other:
            return True
        if not isinstance(other, Signature):
            return NotImplemented
        if self._text is not None or other._text is not None:
            return str(self) == str(other)  # GRAIL: see __slots__
        return self._hash_basis() == other._hash_basis()

    def _bind(self, args, kwargs, *, partial=False):
        """Private method. Don't use directly."""

        # GRAIL: a text-only signature, or the last resort for a callable no
        # parameters are known of, binds any call as ``(*args, **kwargs)''
        # rather than refusing one it cannot judge.  The arguments are kept:
        # bound to nothing, a mock specced on such a callable passed
        # assert_called_with whatever it was asked.
        if self._unknown_parameters():
            return _ANY_CALL._bind(args, kwargs, partial=partial)

        arguments = {}

        parameters = iter(self.parameters.values())
        parameters_ex = ()
        arg_vals = iter(args)

        pos_only_param_in_kwargs = []

        while True:
            # Let's iterate through the positional arguments and corresponding
            # parameters
            try:
                arg_val = next(arg_vals)
            except StopIteration:
                # No more positional arguments
                try:
                    param = next(parameters)
                except StopIteration:
                    # No more parameters. That's it. Just need to check that
                    # we have no `kwargs` after this while loop
                    break
                else:
                    if param.kind == _VAR_POSITIONAL:
                        # That's OK, just empty *args.  Let's start parsing
                        # kwargs
                        break
                    elif param.name in kwargs:
                        if param.kind == _POSITIONAL_ONLY:
                            if param.default is _empty:
                                msg = f'missing a required positional-only argument: {param.name!r}'
                                raise TypeError(msg)
                            # Raise a TypeError once we are sure there is no
                            # **kwargs param later.
                            pos_only_param_in_kwargs.append(param)
                            continue
                        parameters_ex = (param,)
                        break
                    elif (param.kind == _VAR_KEYWORD or
                                                param.default is not _empty):
                        # That's fine too - we have a default value for this
                        # parameter.  So, lets start parsing `kwargs`, starting
                        # with the current parameter
                        parameters_ex = (param,)
                        break
                    else:
                        # No default, not VAR_KEYWORD, not VAR_POSITIONAL,
                        # not in `kwargs`
                        if partial:
                            parameters_ex = (param,)
                            break
                        else:
                            if param.kind == _KEYWORD_ONLY:
                                argtype = ' keyword-only'
                            else:
                                argtype = ''
                            msg = 'missing a required{argtype} argument: {arg!r}'
                            msg = msg.format(arg=param.name, argtype=argtype)
                            raise TypeError(msg) from None
            else:
                # We have a positional argument to process
                try:
                    param = next(parameters)
                except StopIteration:
                    raise TypeError('too many positional arguments') from None
                else:
                    if param.kind in (_VAR_KEYWORD, _KEYWORD_ONLY):
                        # Looks like we have no parameter for this positional
                        # argument
                        raise TypeError(
                            'too many positional arguments') from None

                    if param.kind == _VAR_POSITIONAL:
                        # We have an '*args'-like argument, let's fill it with
                        # all positional arguments we have left and move on to
                        # the next phase
                        values = [arg_val]
                        values.extend(arg_vals)
                        arguments[param.name] = tuple(values)
                        break

                    if param.name in kwargs and param.kind != _POSITIONAL_ONLY:
                        raise TypeError(
                            'multiple values for argument {arg!r}'.format(
                                arg=param.name)) from None

                    arguments[param.name] = arg_val

        # Now, we iterate through the remaining parameters to process
        # keyword arguments
        kwargs_param = None
        for param in (*parameters_ex, *parameters):  # GRAIL: no itertools import
            if param.kind == _VAR_KEYWORD:
                # Memorize that we have a '**kwargs'-like parameter
                kwargs_param = param
                continue

            if param.kind == _VAR_POSITIONAL:
                # Named arguments don't refer to '*args'-like parameters.
                # We only arrive here if the positional arguments ended
                # before reaching the last parameter before *args.
                continue

            param_name = param.name
            try:
                arg_val = kwargs.pop(param_name)
            except KeyError:
                # We have no value for this parameter.  It's fine though,
                # if it has a default value, or it is an '*args'-like
                # parameter, left alone by the processing of positional
                # arguments.
                if (not partial and param.kind != _VAR_POSITIONAL and
                                                    param.default is _empty):
                    raise TypeError('missing a required argument: {arg!r}'. \
                                    format(arg=param_name)) from None

            else:
                arguments[param_name] = arg_val

        if kwargs:
            if kwargs_param is not None:
                # Process our '**kwargs'-like parameter
                arguments[kwargs_param.name] = kwargs
            elif pos_only_param_in_kwargs:
                raise TypeError(
                    'got some positional-only arguments passed as '
                    'keyword arguments: {arg!r}'.format(
                        arg=', '.join(
                            param.name
                            for param in pos_only_param_in_kwargs
                        ),
                    ),
                )
            else:
                raise TypeError(
                    'got an unexpected keyword argument {arg!r}'.format(
                        arg=next(iter(kwargs))))

        return self._bound_arguments_cls(self, arguments)

    def _unknown_parameters(self):
        # GRAIL: see __slots__
        return self._unknown or (self._text is not None and not self._parameters)

    def bind(self, /, *args, **kwargs):
        """Get a BoundArguments object, that maps the passed `args`
        and `kwargs` to the function's signature.  Raises `TypeError`
        if the passed arguments can not be bound.
        """
        return self._bind(args, kwargs)

    def bind_partial(self, /, *args, **kwargs):
        """Get a BoundArguments object, that partially maps the
        passed `args` and `kwargs` to the function's signature.
        Raises `TypeError` if the passed arguments can not be bound.
        """
        return self._bind(args, kwargs, partial=True)

    def __reduce__(self):
        return (type(self),
                (tuple(self._parameters.values()),),
                {'_return_annotation': self._return_annotation})

    def __setstate__(self, state):
        self._return_annotation = state['_return_annotation']

    def __repr__(self):
        return '<{} {}>'.format(self.__class__.__name__, self)

    def __str__(self):
        return self.format()

    def format(self, *, max_width=None, quote_annotation_strings=True):
        """Create a string representation of the Signature object.

        If *max_width* integer is passed,
        signature will try to fit into the *max_width*.
        If signature is longer than *max_width*,
        all parameters will be on separate lines.

        If *quote_annotation_strings* is False, annotations
        in the signature are displayed without opening and closing quotation
        marks. This is useful when the signature was created with the
        STRING format or when ``from __future__ import annotations`` was used.
        """
        if self._text is not None:
            return self._text  # GRAIL: see __slots__
        result = []
        render_pos_only_separator = False
        render_kw_only_separator = True
        for param in self.parameters.values():
            formatted = param._format(quote_annotation_strings=quote_annotation_strings)

            kind = param.kind

            if kind == _POSITIONAL_ONLY:
                render_pos_only_separator = True
            elif render_pos_only_separator:
                # It's not a positional-only parameter, and the flag
                # is set to 'True' (there were pos-only params before.)
                result.append('/')
                render_pos_only_separator = False

            if kind == _VAR_POSITIONAL:
                # OK, we have an '*args'-like parameter, so we won't need
                # a '*' to separate keyword-only arguments
                render_kw_only_separator = False
            elif kind == _KEYWORD_ONLY and render_kw_only_separator:
                # We have a keyword-only parameter to render and we haven't
                # rendered an '*args'-like parameter before, so add a '*'
                # separator to the parameters list ("foo(arg1, *, arg2)" case)
                result.append('*')
                # This condition should be only triggered once, so
                # reset the flag
                render_kw_only_separator = False

            result.append(formatted)

        if render_pos_only_separator:
            # There were only positional-only parameters, hence the
            # flag was not reset to 'False'
            result.append('/')

        rendered = '({})'.format(', '.join(result))
        if max_width is not None and len(rendered) > max_width:
            rendered = '(\n    {}\n)'.format(',\n    '.join(result))

        if self.return_annotation is not _empty:
            anno = formatannotation(self.return_annotation,
                                    quote_annotation_strings=quote_annotation_strings)
            rendered += ' -> {}'.format(anno)

        return rendered


# The old private name, kept because Grail code and third-party call sites
# both reference it.
_Signature = Signature

# What a signature whose parameters are not known binds a call as.
_ANY_CALL = Signature([Parameter('args', Parameter.VAR_POSITIONAL),
                       Parameter('kwargs', Parameter.VAR_KEYWORD)])


# The old private name.
_BoundArguments = BoundArguments


def getblock(lines):
    """Extract the block of code at the top of the given list of lines.

    CPython's: tokenize's tokens, fed to BlockFinder.  Grail's used to find
    the end with the parser instead, from when its tokenize was a stub with no
    generate_tokens.  That took in every comment line after the block and
    stopped one-line and unbalanced blocks in the wrong place (test_inspect's
    TestOneliners, TestBuggyCases and TestBlockComments).  tokenize is
    imported here, as BlockFinder imports it, because it costs a compile the
    first time a session imports it.
    """
    import tokenize
    blockfinder = BlockFinder()
    try:
        tokens = tokenize.generate_tokens(iter(lines).__next__)
        for _token in tokens:
            blockfinder.tokeneater(*_token)
    except (EndOfBlock, IndentationError):
        pass
    except SyntaxError as e:
        if "unmatched" not in e.msg:
            raise e from None
        _, *_token_info = _token
        try:
            blockfinder.tokeneater(tokenize.NEWLINE, *_token_info)
        except (EndOfBlock, IndentationError):
            pass
    return lines[:blockfinder.last]


def getsourcelines(object):
    """Return a list of source lines and starting line number for an object.

    CPython's.  It did not exist, and FastAPI names the endpoint behind a
    validation error through it -- inside ``except Exception'', so the
    AttributeError left every error message without the function, file and
    line it is meant to carry (test_validation_error_context).
    """
    object = unwrap(object)
    lines, lnum = findsource(object)

    if istraceback(object):
        object = object.tb_frame

    # for module or frame that corresponds to module, return all source lines
    if (ismodule(object) or
        (isframe(object) and object.f_code.co_name == "<module>")):
        return lines, 0
    else:
        return getblock(lines[lnum:]), lnum + 1


def getsource(object):
    """Return the text of the source code for an object.

    CPython's.  It answered '' for everything.
    """
    lines, lnum = getsourcelines(object)
    return ''.join(lines)


def getfile(object):
    """Work out which source or compiled file an object was defined in.

    CPython's, line for line.  It used to answer '<unknown>' for everything,
    so pytest -- which names every traceback entry's file through
    ``inspect.getfile(code)'' -- printed ``<unknown>:361'' for each frame of a
    failure report.  A Grail module with no __file__ (most deployed stdlib
    modules) answers the TypeError CPython gives a built-in one.
    """
    if ismodule(object):
        if getattr(object, '__file__', None):
            return object.__file__
        raise TypeError('{!r} is a built-in module'.format(object))
    if isclass(object):
        if hasattr(object, '__module__'):
            module = _sys.modules.get(object.__module__)
            if getattr(module, '__file__', None):
                return module.__file__
            if object.__module__ == '__main__':
                raise OSError('source code not available')
        raise TypeError('{!r} is a built-in class'.format(object))
    if ismethod(object):
        object = object.__func__
    if isfunction(object):
        object = object.__code__
    if istraceback(object):
        object = object.tb_frame
    if isframe(object):
        object = object.f_code
    if iscode(object):
        return object.co_filename
    raise TypeError('module, class, method, function, traceback, frame, or '
                    'code object was expected, got {}'.format(
                    type(object).__name__))


class EndOfBlock(Exception): pass


class BlockFinder:
    """Provide a tokeneater() method to detect the end of a code block.

    CPython's, verbatim.  pytest's getstatementrange_ast constructs one to
    find where a failing statement ends, then feeds it tokenize's tokens
    inside ``except Exception: pass''.  The construction is outside the try,
    so while this class was missing, the run ended with an INTERNALERROR.
    tokenize is imported per call, as the class only reads its token-type
    constants once it is fed.
    """
    def __init__(self):
        self.indent = 0
        self.singleline = False
        self.started = False
        self.passline = False
        self.indecorator = False
        self.last = 1
        self.body_col0 = None

    def tokeneater(self, type, token, srowcol, erowcol, line):
        import tokenize
        if not self.started and not self.indecorator:
            if type in (tokenize.INDENT, tokenize.COMMENT, tokenize.NL):
                pass
            elif token == "async":
                pass
            # skip any decorators
            elif token == "@":
                self.indecorator = True
            else:
                # For "def" and "class" scan to the end of the block.
                # For "lambda" and generator expression scan to
                # the end of the logical line.
                self.singleline = token not in ("def", "class")
                self.started = True
            self.passline = True    # skip to the end of the line
        elif type == tokenize.NEWLINE:
            self.passline = False   # stop skipping when a NEWLINE is seen
            self.last = srowcol[0]
            if self.singleline:
                raise EndOfBlock
            # hitting a NEWLINE when in a decorator without args
            # ends the decorator
            if self.indecorator:
                self.indecorator = False
        elif self.passline:
            pass
        elif type == tokenize.INDENT:
            if self.body_col0 is None and self.started:
                self.body_col0 = erowcol[1]
            self.indent = self.indent + 1
            self.passline = True
        elif type == tokenize.DEDENT:
            self.indent = self.indent - 1
            # the end of matching indent/dedent pairs end a block
            # (note that this only works for "def"/"class" blocks,
            #  not e.g. for "if: else:" or "try: finally:" blocks)
            if self.indent <= 0:
                raise EndOfBlock
        elif type == tokenize.COMMENT:
            if self.body_col0 is not None and srowcol[1] >= self.body_col0:
                # Include comments if indented at least as much as the block
                self.last = srowcol[0]
        elif self.indent == 0 and type not in (tokenize.COMMENT, tokenize.NL):
            # any other token on the same indentation level end the previous
            # block as well, except the pseudo-tokens COMMENT and NL.
            raise EndOfBlock


def findsource(object):
    """Return the entire source file and starting line number for an object.

    CPython's, line for line: the lines come from linecache, and a code
    object's start is its co_firstlineno.  Missing before, so pytest -- whose
    own findsource calls this and shows ``???'' when it raises -- printed no
    source line for any frame of a failure report.
    """
    import linecache

    file = getsourcefile(object)
    if file:
        # Invalidate cache if needed.
        linecache.checkcache(file)
    else:
        file = getfile(object)
        # Allow filenames in form of "<something>" to pass through.
        # `doctest` monkeypatches `linecache` module to enable
        # inspection, so let `linecache.getlines` to be called.
        if not (file.startswith('<') and file.endswith('>')):
            raise OSError('source code not available')

    module = getmodule(object, file)
    if module:
        lines = linecache.getlines(file, module.__dict__)
        if not lines and file.startswith('<') and hasattr(object, "__code__"):
            lines = linecache._getlines_from_code(object.__code__)
    else:
        lines = linecache.getlines(file)
    if not lines:
        raise OSError('could not get source code')

    if ismodule(object):
        return lines, 0

    if isclass(object):
        try:
            lnum = vars(object)['__firstlineno__'] - 1
        except (TypeError, KeyError):
            raise OSError('source code not available')
        if lnum >= len(lines):
            raise OSError('lineno is out of bounds')
        return lines, lnum

    if ismethod(object):
        object = object.__func__
    if isfunction(object):
        object = object.__code__
    if istraceback(object):
        object = object.tb_frame
    if isframe(object):
        object = object.f_code
    if iscode(object):
        if not hasattr(object, 'co_firstlineno'):
            raise OSError('could not find function definition')
        lnum = object.co_firstlineno - 1
        if lnum >= len(lines):
            raise OSError('lineno is out of bounds')
        return lines, lnum
    raise OSError('could not find code object')


class ClassFoundException(Exception):
    pass


# CPython's, which carry ``positions'' beside the tuple fields: a
# dis.Positions, PEP 657's line and column range for the position the frame
# or traceback entry is at.
_Traceback = _namedtuple('_Traceback', 'filename lineno function code_context index')

class Traceback(_Traceback):
    def __new__(cls, filename, lineno, function, code_context, index, *, positions=None):
        instance = super().__new__(cls, filename, lineno, function, code_context, index)
        instance.positions = positions
        return instance

    def __repr__(self):
        return ('Traceback(filename={!r}, lineno={!r}, function={!r}, '
               'code_context={!r}, index={!r}, positions={!r})'.format(
                self.filename, self.lineno, self.function, self.code_context,
                self.index, self.positions))


_FrameInfo = _namedtuple('_FrameInfo', ('frame',) + Traceback._fields)
class FrameInfo(_FrameInfo):
    def __new__(cls, frame, filename, lineno, function, code_context, index, *, positions=None):
        instance = super().__new__(cls, frame, filename, lineno, function, code_context, index)
        instance.positions = positions
        return instance

    def __repr__(self):
        return ('FrameInfo(frame={!r}, filename={!r}, lineno={!r}, function={!r}, '
               'code_context={!r}, index={!r}, positions={!r})'.format(
                self.frame, self.filename, self.lineno, self.function,
                self.code_context, self.index, self.positions))


def getframeinfo(frame, context=1):
    """(filename, lineno, function, code_context, index) for a frame or a
    traceback, as CPython's inspect.getframeinfo answers.

    code_context is up to ``context`` source lines centred on the current one,
    read through linecache as CPython reads them, and index is the current
    line's position in it.  Both are None when the source cannot be found --
    generated code, or a file that has gone -- rather than a plausible wrong
    line.

    ``positions`` is a dis.Positions, as CPython's is.  A traceback entry
    carries its columns (tb_colno and tb_end_colno), and a live frame derives
    them from the position it is at (_frame_positions).  Where neither can say,
    the columns are None and the line is the record's own, which is what
    CPython answers for an instruction with no position.
    """
    if hasattr(frame, 'tb_frame'):
        lineno = frame.tb_lineno
        positions = (lineno, getattr(frame, 'tb_end_lineno', None),
                     getattr(frame, 'tb_colno', None),
                     getattr(frame, 'tb_end_colno', None))
        frame = frame.tb_frame
    else:
        lineno = getattr(frame, 'f_lineno', None)
        positions = _frame_positions(frame)
    code = getattr(frame, 'f_code', None)
    if code is None or lineno is None:
        raise TypeError('{!r} is not a frame or traceback object'.format(frame))
    if positions[0] is None:
        positions = (lineno,) + tuple(positions[1:])
    lineno = positions[0]
    filename = code.co_filename
    code_context = index = None
    if context > 0:
        import linecache
        lines = linecache.getlines(filename)
        if lines and 0 < lineno <= len(lines):
            start = max(0, min(lineno - 1 - context // 2, len(lines) - context))
            code_context = lines[start:start + context]
            index = lineno - 1 - start
    import dis
    return Traceback(filename, lineno, code.co_name, code_context, index,
                     positions=dis.Positions(*positions))


def _frame_positions(frame):
    """(lineno, end_lineno, col_offset, end_col_offset) for the position a
    live frame is at, as CPython's ``frame.f_code.co_positions()`` answers for
    ``frame.f_lasti``.  Grail has no instructions to index, so the frame
    derives it from the method and ip it is running (PyFrame >>
    ___grailPositions___).  Nones for anything else answering to f_code."""
    get = getattr(frame, '___grailPositions___', None)
    if get is None:
        return (None, None, None, None)
    return tuple(get())


def getouterframes(frame, context=1):
    """The frame and all its callers, innermost first, as FrameInfo records:
    each one is getframeinfo()'s record for the frame, with the frame in
    front, as CPython builds them.  code_context and index are the source
    lines around the frame's line, and None when its source cannot be read.
    """
    out = []
    f = frame
    # A frame chain is finite, but a bug that made it circular would hang
    # the interpreter inside a debugger, which is the worst possible place
    # for it -- so bound the walk the way sys.setrecursionlimit does.
    for _ in range(1000):
        if f is None:
            break
        info = getframeinfo(f, context)
        out.append(FrameInfo(f, *info, positions=info.positions))
        f = getattr(f, 'f_back', None)
    return out


def stack(context=1):
    """The caller's stack, innermost first -- CPython's inspect.stack().

    Used as a debugger would: ``[f[3] for f in inspect.stack()]`` names the
    functions in flight.  Grail reconstructs the frames from the VM
    (sys._getframe), including across the process boundary at every
    ``yield from``, so a delegating generator is visible here exactly as it
    is in CPython -- test_yield_from's test_delegator_is_visible_to_debugger.

    GRAIL: a MODULE BODY is not a frame, so the '<module>' entry CPython
    ends its stack with is absent here.  That is the same gap sys._getframe
    has (a module-level _getframe(0) reports the stack is not deep enough)
    and is not specific to this function.
    """
    try:
        frame = _sys._getframe(1)
    except BaseException:
        return []
    return getouterframes(frame, context)


def currentframe():
    """The CALLER's frame, as CPython's inspect.currentframe() answers.

    Was a hardcoded None, which reads as "there is no frame" rather than
    "frames are not supported" -- and callers branch on it silently.
    """
    try:
        return _sys._getframe(1)
    except BaseException:
        return None


def getlineno(frame):
    """Get the line number from a frame object, allowing for optimization."""
    # FrameType.f_lineno is now a descriptor that grovels co_lnotab
    return frame.f_lineno


def getinnerframes(tb, context=1):
    """Get a list of records for a traceback's frame and all lower frames.

    Each record contains a frame object, filename, line number, function
    name, a list of lines of context, and index within the context."""
    framelist = []
    while tb:
        traceback_info = getframeinfo(tb, context)
        frameinfo = (tb.tb_frame,) + traceback_info
        framelist.append(FrameInfo(*frameinfo, positions=traceback_info.positions))
        tb = tb.tb_next
    return framelist


def trace(context=1):
    """Return a list of records for the stack below the current exception."""
    exc = _sys.exception()
    tb = None if exc is None else exc.__traceback__
    return getinnerframes(tb, context)


_sentinel = object()
_dunder_dict_of_class = type.__dict__["__dict__"].__get__
_dunder_mro_of_class = type.__dict__["__mro__"].__get__


def _static_getmro(klass):
    try:
        return _dunder_mro_of_class(klass)
    except (AttributeError, TypeError):
        return (klass,)


def _getattr_static_class_dict(entry, cache):
    # A class's __dict__ is built afresh on every read under Grail, so one
    # getattr_static call reads each class's at most once.
    d = cache.get(id(entry))
    if d is None:
        try:
            d = _dunder_dict_of_class(entry)
        except (AttributeError, TypeError):
            d = {}
        cache[id(entry)] = d
    return d


def _check_instance(obj, attr):
    instance_dict = {}
    try:
        instance_dict = object.__getattribute__(obj, "__dict__")
    except AttributeError:
        pass
    try:
        return dict.get(instance_dict, attr, _sentinel)
    except TypeError:
        return instance_dict.get(attr, _sentinel)


def _check_class(klass, attr, cache):
    for entry in _static_getmro(klass):
        if _shadowed_dict(type(entry), cache) is _sentinel:
            d = _getattr_static_class_dict(entry, cache)
            if attr in d:
                return d[attr]
    return _sentinel


def _shadowed_dict(klass, cache):
    # A class body that binds ``__dict__`` itself (a property, say) hides the
    # instance dict.  The ordinary getset descriptor a class's own __dict__
    # lists for the storage it introduces does not, and CPython's check
    # excludes it exactly so: its type, its name, its own class.  Grail's class
    # dict lists that descriptor now; without the exclusion every such class
    # read as shadowed, getattr_static never consulted an instance dict, and
    # every runtime-checkable Protocol with a data member refused an instance
    # that had it.
    for entry in _static_getmro(klass):
        # ``type`` and ``object`` list their own ``__dict__`` -- the getset
        # descriptor CPython's check excludes by type -- so an entry on one
        # of those roots is never a shadowing binding.  Counting type's made
        # every class look shadowed, and getattr_static then never read a
        # class's __dict__ at all.
        if entry is type or entry is object:
            continue
        # module's own ``__dict__`` is the namespace it stores, as CPython's
        # md_dict member is, and above module CPython has only object.
        # Grail's lists an accessor function there, and its MRO goes on into
        # the implementation's SymbolDictionary and IdentityDictionary, whose
        # ``__dict__`` entries both read as shadowing bindings -- so
        # getattr_static found nothing on any module, and pluggy 1.7, which
        # finds hookspecs with it, refused pytest's own (``did not find any
        # 'pytest' hooks``).
        if entry is _types.ModuleType:
            return _sentinel
        d = _getattr_static_class_dict(entry, cache)
        if '__dict__' in d:
            class_dict = d['__dict__']
            if not (type(class_dict) is _types.GetSetDescriptorType
                    and class_dict.__name__ == '__dict__'
                    and class_dict.__objclass__ is entry):
                return class_dict
    return _sentinel


def getattr_static(obj, attr, default=_sentinel):
    """Retrieve attributes without triggering dynamic lookup via the
       descriptor protocol,  __getattr__ or __getattribute__.

       Note: this function may not be able to retrieve all attributes
       that getattr can fetch (like dynamically created attributes)
       and may find attributes that getattr can't (like descriptors
       that raise AttributeError). It can also return descriptor objects
       instead of instance members in some cases. See the
       documentation for details.

       CPython's algorithm, over the instance dict and each class's own
       __dict__ along the MRO.  This used to be ``getattr(obj, name)`` with
       a default of None, which ran every descriptor and __getattr__ it was
       meant to bypass and answered None for an attribute that did not exist
       -- so typing's runtime-checkable protocols, which read members
       through it, found every member on every object.
    """
    cache = {}
    instance_result = _sentinel

    objtype = type(obj)
    if type not in _static_getmro(objtype):
        klass = objtype
        dict_attr = _shadowed_dict(klass, cache)
        if dict_attr is _sentinel:
            instance_result = _check_instance(obj, attr)
    else:
        klass = obj

    klass_result = _check_class(klass, attr, cache)

    if instance_result is not _sentinel and klass_result is not _sentinel:
        if _check_class(type(klass_result), "__get__", cache) is not _sentinel and (
            _check_class(type(klass_result), "__set__", cache) is not _sentinel
            or _check_class(type(klass_result), "__delete__", cache) is not _sentinel
        ):
            return klass_result

    if instance_result is not _sentinel:
        return instance_result
    if klass_result is not _sentinel:
        return klass_result

    if obj is klass:
        # for types we check the metaclass too
        for entry in _static_getmro(type(klass)):
            if _shadowed_dict(type(entry), cache) is _sentinel:
                d = _getattr_static_class_dict(entry, cache)
                if attr in d:
                    return d[attr]
    if default is not _sentinel:
        return default
    raise AttributeError(attr)


def cleandoc(doc):
    """Clean up indentation from docstrings.

    Any whitespace that can be uniformly removed from the second line
    onwards is removed.

    CPython 3.14's.  Grail's was a simplified dedent that called a line blank
    when ``strip()`` emptied it -- so a line holding only a form feed was
    blanked, and the ``\f`` FastAPI and pydantic cut a docstring at was gone
    (test_openapi_model_description_trim_on_formfeed).  CPython strips SPACES
    only and calls only an empty line blank.
    """
    lines = doc.expandtabs().split('\n')

    # Find minimum indentation of any non-blank lines after first line.
    margin = _sys.maxsize
    for line in lines[1:]:
        content = len(line.lstrip(' '))
        if content:
            indent = len(line) - content
            margin = min(margin, indent)
    # Remove indentation.
    if lines:
        lines[0] = lines[0].lstrip(' ')
    if margin < _sys.maxsize:
        for i in range(1, len(lines)):
            lines[i] = lines[i][margin:]
    # Remove any trailing or leading blank lines.
    while lines and not lines[-1]:
        lines.pop()
    while lines and not lines[0]:
        lines.pop(0)
    return '\n'.join(lines)


def indentsize(line):
    """Return the indent size, in spaces, at the start of a line of text."""
    expline = line.expandtabs()
    return len(expline) - len(expline.lstrip())


def unwrap(func, *, stop=None):
    """Get the object wrapped by *func*.

   Follows the chain of :attr:`__wrapped__` attributes returning the last
   object in the chain.

   *stop* is an optional callback accepting an object in the wrapper chain
   as its sole argument that allows the unwrapping to be terminated early if
   the callback returns a true value. If the callback never returns a true
   value, the last object in the chain is returned as usual. For example,
   :func:`signature` uses this to stop unwrapping if any object in the
   chain has a ``__signature__`` attribute defined.

   :exc:`ValueError` is raised if a cycle is encountered.

    """
    f = func  # remember the original func for error reporting
    # Memoise by id to tolerate non-hashable objects, but store objects to
    # ensure they aren't destroyed, which would allow their IDs to be reused.
    memo = {id(f): f}
    recursion_limit = _sys.getrecursionlimit()
    while not isinstance(func, type) and hasattr(func, '__wrapped__'):
        if stop is not None and stop(func):
            break
        func = func.__wrapped__
        id_func = id(func)
        if (id_func in memo) or (len(memo) >= recursion_limit):
            raise ValueError('wrapper loop when unwrapping {!r}'.format(f))
        memo[id_func] = func
    return func


# Information about modules
modulesbyfile = {}
_filesbymodname = {}

def getmodule(object, _filename=None):
    """Return the module an object was defined in, or None if not found."""
    import os
    if ismodule(object):
        return object
    if hasattr(object, '__module__'):
        return _sys.modules.get(object.__module__)

    # Try the filename to modulename cache
    if _filename is not None and _filename in modulesbyfile:
        return _sys.modules.get(modulesbyfile[_filename])
    # Try the cache again with the absolute file name
    try:
        file = getabsfile(object, _filename)
    except (TypeError, FileNotFoundError):
        return None
    if file in modulesbyfile:
        return _sys.modules.get(modulesbyfile[file])
    # Update the filename to module name cache and check yet again
    # Copy _sys.modules in order to cope with changes while iterating
    for modname, module in _sys.modules.copy().items():
        if ismodule(module) and hasattr(module, '__file__'):
            f = module.__file__
            if f == _filesbymodname.get(modname, None):
                # Have already mapped this module, so skip it
                continue
            _filesbymodname[modname] = f
            f = getabsfile(module)
            # Always map to the name the module knows itself by
            modulesbyfile[f] = modulesbyfile[
                os.path.realpath(f)] = module.__name__
    if file in modulesbyfile:
        return _sys.modules.get(modulesbyfile[file])
    # Check the main module
    # GRAIL: .get, not [] -- a Grail session that is not running a script
    # (the CPython-suite harness, an embedded session) has no __main__.
    main = _sys.modules.get('__main__')
    if not hasattr(object, '__name__'):
        return None
    if main is not None and hasattr(main, object.__name__):
        mainobject = getattr(main, object.__name__)
        if mainobject is object:
            return main
    # Check builtins
    builtin = _sys.modules['builtins']
    if hasattr(builtin, object.__name__):
        builtinobject = getattr(builtin, object.__name__)
        if builtinobject is object:
            return builtin


def getmodulename(path):
    """Return the module name for a given file, or None."""
    import importlib.machinery
    import os
    fname = os.path.basename(path)
    # Check for paths that look like an actual module file
    suffixes = [(-len(suffix), suffix)
                    for suffix in importlib.machinery.all_suffixes()]
    suffixes.sort() # try longest suffixes first, in case they overlap
    for neglen, suffix in suffixes:
        if fname.endswith(suffix):
            return fname[:neglen]
    return None


def _findclass(func):
    cls = _sys.modules.get(func.__module__)
    if cls is None:
        return None
    for name in func.__qualname__.split('.')[:-1]:
        cls = getattr(cls, name)
    if not isclass(cls):
        return None
    return cls

def _finddoc(obj):
    import types
    if isclass(obj):
        for base in obj.__mro__:
            if base is not object:
                try:
                    doc = base.__doc__
                except AttributeError:
                    continue
                if doc is not None:
                    return doc
        return None

    if ismethod(obj):
        name = obj.__func__.__name__
        self = obj.__self__
        if (isclass(self) and
            getattr(getattr(self, name, None), '__func__') is obj.__func__):
            # classmethod
            cls = self
        else:
            cls = self.__class__
    elif isfunction(obj):
        name = obj.__name__
        cls = _findclass(obj)
        if cls is None or getattr(cls, name) is not obj:
            return None
    elif isbuiltin(obj):
        name = obj.__name__
        self = obj.__self__
        if (isclass(self) and
            self.__qualname__ + '.' + name == obj.__qualname__):
            # classmethod
            cls = self
        else:
            cls = self.__class__
    # Should be tested before isdatadescriptor().
    elif isinstance(obj, property):
        name = obj.__name__
        cls = _findclass(obj.fget)
        if cls is None or getattr(cls, name) is not obj:
            return None
    elif ismethoddescriptor(obj) or isdatadescriptor(obj):
        name = obj.__name__
        cls = obj.__objclass__
        if getattr(cls, name) is not obj:
            return None
        if ismemberdescriptor(obj):
            slots = getattr(cls, '__slots__', None)
            if isinstance(slots, dict) and name in slots:
                return slots[name]
    else:
        return None
    for base in cls.__mro__:
        try:
            doc = getattr(base, name).__doc__
        except AttributeError:
            continue
        if doc is not None:
            return doc
    return None

def getdoc(object):
    """Get the documentation string for an object.

    All tabs are expanded to spaces.  To clean up docstrings that are
    indented to line up with blocks of code, any whitespace than can be
    uniformly removed from the second line onwards is removed."""
    try:
        doc = object.__doc__
    except AttributeError:
        return None
    if doc is None:
        try:
            doc = _finddoc(object)
        except (AttributeError, TypeError):
            return None
    if not isinstance(doc, str):
        return None
    return cleandoc(doc)


def getmro(cls):
    """The class's __mro__ as a tuple -- CPython's inspect.getmro."""
    try:
        return tuple(cls.__mro__)
    except AttributeError:
        return (cls,)


def _getmembers(obj, predicate, getter):
    """Return (name, value) pairs from dir(obj), optionally filtered.

    CPython's version does two things beyond walking ``dir()``, and both exist
    for attributes ``dir()`` alone cannot reach:

    * a name that ``dir()`` offers but ``getattr()`` refuses is looked up in the
      MRO's ``__dict__``s rather than dropped.  A descriptor may decline to
      produce a value while still being a real member -- CPython's comment is
      "some descriptors don't return meaningful values and are only implemented
      for the sake of __dir__".

    * every ``DynamicClassAttribute`` in a base's ``__dict__`` is ADDED to the
      candidate names.  Such a descriptor deliberately hides itself from the
      class (it routes class access to the metaclass) so ``dir()`` never offers
      it -- ``Enum.name`` and ``Enum.value`` are the canonical pair, which is
      why ``inspect.getmembers(SomeEnum)`` reports them in CPython.

    Grail did neither, so a class attribute reachable only through those two
    paths was simply absent.
    """
    # Imported here, not at module scope: types reaches enum for
    # DynamicClassAttribute, and inspect is imported early enough that the
    # module-level cycle bites.
    import types

    is_class = isinstance(obj, type)
    mro = ((obj,) + tuple(getmro(obj))) if is_class else ()
    names = list(dir(obj))
    # DynamicClassAttributes hide from dir(), so collect them off the bases --
    # of a CLASS only, as CPython does: an instance's ``__bases__'' is whatever
    # its __getattr__ makes of the name (test_getmembers_VirtualAttribute's B
    # answers None for everything).
    if is_class:
        try:
            for base in obj.__bases__:
                for k, v in base.__dict__.items():
                    if isinstance(v, types.DynamicClassAttribute):
                        names.append(k)
        except AttributeError:
            pass
    results = []
    processed = set()
    for name in names:
        try:
            value = getter(obj, name)
            # A name reached twice (dir() and the sweep above) takes the
            # __dict__ route, so the descriptor itself is reported.
            if name in processed:
                raise AttributeError(name)
        except AttributeError:
            for base in mro:
                try:
                    d = base.__dict__
                except AttributeError:
                    continue
                if name in d:
                    value = d[name]
                    break
            else:
                # A missing slot, or a __dir__ offering a name nothing backs.
                continue
        if predicate is None or predicate(value):
            results.append((name, value))
        processed.add(name)
    results.sort(key=lambda pair: pair[0])
    return results


def getmembers(object, predicate=None):
    """Return all members of an object as (name, value) pairs sorted by name.
    Optionally, only return members that satisfy a given predicate."""
    return _getmembers(object, predicate, getattr)


def getmembers_static(object, predicate=None):
    """Return all members of an object as (name, value) pairs sorted by name
    without triggering dynamic lookup via the descriptor protocol,
    __getattr__ or __getattribute__. Optionally, only return members that
    satisfy a given predicate.

    Note: this function may not be able to retrieve all members
       that getmembers can fetch (like dynamically created attributes)
       and may find members that getmembers can't (like descriptors
       that raise AttributeError). It can also return descriptor objects
       instead of instance members in some cases.
    """
    return _getmembers(object, predicate, getattr_static)


# Imported HERE rather than at module scope, and the reason is the same one
# getmembers records for ``types'': inspect is imported early, and a
# module-level import of collections makes the cycle bite.  A module-level
# ``Attribute = namedtuple(...)'' would need collections at import time, so the
# class is built on first use and cached.
_Attribute = None


def _attribute_class():
    global _Attribute
    if _Attribute is None:
        from collections import namedtuple
        _Attribute = namedtuple(
            'Attribute', 'name kind defining_class object')
    return _Attribute


class _AttributeFactory:
    """``inspect.Attribute`` -- a namedtuple, built on first use.

    ``from inspect import Attribute`` has to give something importable at
    module-import time, and isinstance/equality have to behave as the real
    namedtuple's, so this forwards both construction and instance checks to it.
    """

    def __call__(self, *args, **kwargs):
        return _attribute_class()(*args, **kwargs)

    def __instancecheck__(self, obj):
        return isinstance(obj, _attribute_class())


Attribute = _AttributeFactory()


def classify_class_attrs(cls):
    """Return a list of Attribute(name, kind, defining_class, object) tuples.

    Ported from CPython rather than approximated, because every part of it is
    load-bearing for the one question it answers -- WHERE did this attribute
    come from, and what KIND is it:

    * the search covers the metaclass MRO as well as the class MRO, so an
      attribute stored on the metaclass reports that metaclass as its home
      rather than None.  ``EnumType.__members__`` is the example that matters:
      it is a property on the metaclass, not on the enum.
    * ``kind`` is read off the __dict__ entry, not off the getattr result,
      because the two differ exactly where the answer is interesting -- a
      staticmethod reached through getattr is a plain function, and a
      classmethod is a bound method.  CPython's comment: "Static and class
      methods are dramatic examples."
    * DynamicClassAttributes are appended to the candidate names, for the same
      reason getmembers does it: they hide from dir(), so nothing else offers
      them.  Enum.name and Enum.value are the pair this exists for.

    Grail did not have this at all, so ``from inspect import Attribute`` was an
    ImportError and test_enum's TestStdLib.test_inspect_classify_class_attrs
    never ran a line of its body.

    Two CPython types are consulted through getattr rather than named directly:
    BuiltinMethodType and ClassMethodDescriptorType are how CPython recognises
    a C-level static or class method, and Grail's types module may not define
    either.  Absent, the isinstance test simply never matches those, which is
    right -- Grail has no C-level descriptors to find.
    """

    import types

    mro = getmro(cls)
    metamro = getmro(type(cls)) # for attributes stored in the metaclass
    metamro = tuple(cls for cls in metamro if cls not in (type, object))
    class_bases = (cls,) + mro
    all_bases = class_bases + metamro
    names = list(dir(cls))
    for base in mro:
        try:
            items = base.__dict__.items()
        except AttributeError:
            continue
        for k, v in items:
            if isinstance(v, types.DynamicClassAttribute) and v.fget is not None:
                names.append(k)

    _builtin_method = getattr(types, 'BuiltinMethodType', None)
    _classmethod_descr = getattr(types, 'ClassMethodDescriptorType', None)
    static_kinds = tuple(
        k for k in (staticmethod, _builtin_method) if k is not None)
    class_kinds = tuple(
        k for k in (classmethod, _classmethod_descr) if k is not None)

    result = []
    processed = set()

    for name in names:
        homecls = None
        get_obj = None
        dict_obj = None
        if name not in processed:
            try:
                if name == '__dict__':
                    raise Exception("__dict__ is special, don't want the proxy")
                get_obj = getattr(cls, name)
            except Exception:
                pass
            else:
                homecls = getattr(get_obj, "__objclass__", homecls)
                if homecls not in class_bases:
                    homecls = None
                    last_cls = None
                    for srch_cls in class_bases:
                        srch_obj = getattr(srch_cls, name, None)
                        if srch_obj is get_obj:
                            last_cls = srch_cls
                    for srch_cls in metamro:
                        # CPython's: the metaclass's __getattr__ HOOK, unbound,
                        # which finds an attribute a metaclass computes rather
                        # than stores (test_classify_VirtualAttribute).  A
                        # metaclass without one raises AttributeError here.
                        try:
                            srch_obj = srch_cls.__getattr__(cls, name)
                        except AttributeError:
                            continue
                        if srch_obj is get_obj:
                            last_cls = srch_cls
                    if last_cls is not None:
                        homecls = last_cls
        for base in all_bases:
            try:
                d = base.__dict__
            except AttributeError:
                continue
            if name in d:
                dict_obj = d[name]
                if homecls not in metamro:
                    homecls = base
                break
        if homecls is None:
            continue
        obj = get_obj if get_obj is not None else dict_obj
        if static_kinds and isinstance(dict_obj, static_kinds):
            kind = "static method"
            obj = dict_obj
        elif class_kinds and isinstance(dict_obj, class_kinds):
            kind = "class method"
            obj = dict_obj
        elif isinstance(dict_obj, property):
            kind = "property"
            obj = dict_obj
        elif isroutine(obj):
            kind = "method"
        else:
            kind = "data"
        result.append(_attribute_class()(name, kind, homecls, obj))
        processed.add(name)
    return result


def isdatadescriptor(object):
    """Return true if the object is a data descriptor.

    CPython's own two-line test, verbatim: a data descriptor is anything whose
    TYPE implements __set__ or __delete__, with classes / methods / functions
    excluded up front so the categories stay mutually exclusive.

    This was ``return False'' -- a stub, and one that read as harmless because
    the honest answer for most objects IS False.  It is not harmless where the
    caller uses it to CLASSIFY rather than to guard.  pydoc.classify_class_attrs
    turns a data descriptor into kind 'data descriptor', and a property with no
    setter into 'readonly property'; with the stub, every property kept the kind
    'property', which pydoc's docclass has no section for.  The attribute was
    then left unconsumed by all six spill passes and docclass died on its own
    ``assert attrs == []'' -- for any class with a property, which for enums is
    every one of them (EnumType.__members__).

    Grail's property and enum.property both implement __set__ and __delete__
    (they share an abstract base), so the real test answers correctly for either
    without a special case.
    """
    if isclass(object) or ismethod(object) or isfunction(object):
        # mutual exclusion
        return False
    tp = type(object)
    return hasattr(tp, "__set__") or hasattr(tp, "__delete__")


def ismethoddescriptor(object):
    """Return true if the object is a method descriptor.

    But not if ismethod() or isclass() or isfunction() are true.

    CPython's own test: the TYPE has a __get__ and neither a __set__ nor a
    __delete__.  So a staticmethod, classmethod, partialmethod, cached_property
    or singledispatchmethod as a class's __dict__ holds it, a built-in type's
    method read through the type, and an instance of any user class with only a
    __get__.

    It was a stub that answered True for one built-in kind, because the test
    would have been True for every ordinary method.  isfunction and ismethod
    have since come to tell the truth about those, and they are excluded first."""
    if isclass(object) or ismethod(object) or isfunction(object):
        # mutual exclusion
        return False
    tp = type(object)
    return (hasattr(tp, "__get__")
            and not hasattr(tp, "__set__")
            and not hasattr(tp, "__delete__"))


TPFLAGS_IS_ABSTRACT = 1 << 20

def isabstract(object):
    """Return true if the object is an abstract base class (ABC).

    CPython's, with one respelling: the
    TPFLAGS_IS_ABSTRACT bit -- which CPython's type sets exactly when
    ``__abstractmethods__`` is assigned a non-empty set -- is read as that set
    being non-empty.  It was a stub answering False for every class, which no
    caller outside test_abc depends on.

    The set is read from the class's OWN dict.  CPython's type answers
    ``__abstractmethods__'' only for the class that was given one, but a
    Grail class inherits its base's.  So during ``__init_subclass__'', before
    ABCMeta.__new__ has computed the new class's set, the base's answered,
    and the result was the base's: an abstract class read as concrete and a
    concrete subclass of it as abstract (test_isabstract_during_init_subclass)."""
    if not isinstance(object, type):
        return False
    own = object.__dict__.get('__abstractmethods__')
    if own:
        return True
    import abc
    if not issubclass(type(object), abc.ABCMeta):
        return False
    if own is not None:
        # ABCMeta.__new__ has finished running, so the set above was accurate.
        return False
    # ABCMeta.__new__ has not finished yet -- probably __init_subclass__ -- so
    # look for abstract methods by hand.
    for name, value in object.__dict__.items():
        if getattr(value, "__isabstractmethod__", False):
            return True
    for base in object.__bases__:
        for name in getattr(base, "__abstractmethods__", ()):
            value = getattr(object, name, None)
            if getattr(value, "__isabstractmethod__", False):
                return True
    return False


# Public name: `from inspect import Signature` (test_functools) -- the
# stub class doubles as the public type.
Signature = _Signature


# --- Object-kind predicates ------------------------------------------------------------
#
# Ported because pydoc asks all of them.  Each is CPython's one-line isinstance
# test against the corresponding types.* entry, and Grail's types module already
# defines every one -- so these were missing rather than unimplementable, and
# ``inspect.ismodule'' being absent is what stopped pydoc.Helper on its first
# call.
#
# The types module is imported inside each function, as the rest of this module
# does: inspect is imported early enough in the bootstrap that a module-level
# import of it makes the cycle bite.


def ismodule(object):
    """Return true if the object is a module."""
    import types
    return isinstance(object, types.ModuleType)


def ispackage(object):
    """Return true if the object is a package."""
    return ismodule(object) and hasattr(object, "__path__")


def iscode(object):
    """Return true if the object is a code object."""
    import types
    return isinstance(object, types.CodeType)


def isframe(object):
    """Return true if the object is a frame object."""
    import types
    return isinstance(object, types.FrameType)


def istraceback(object):
    """Return true if the object is a traceback."""
    import types
    return isinstance(object, types.TracebackType)


def isgetsetdescriptor(object):
    """Return true if the object is a getset descriptor."""
    import types
    return isinstance(object, types.GetSetDescriptorType)


def ismemberdescriptor(object):
    """Return true if the object is a member descriptor."""
    import types
    return isinstance(object, types.MemberDescriptorType)


def ismethodwrapper(object):
    """Return true if the object is a method wrapper."""
    import types
    return isinstance(object, types.MethodWrapperType)


# --- Source location -------------------------------------------------------------------


def getsourcefile(object):
    """Return the filename that can be used to locate an object's source.
    Return None if no way can be identified to get the source.

    CPython's, line for line, now that getfile is real.
    """
    import importlib.machinery
    import linecache
    import os

    filename = getfile(object)
    all_bytecode_suffixes = importlib.machinery.BYTECODE_SUFFIXES[:]
    if any(filename.endswith(s) for s in all_bytecode_suffixes):
        filename = (os.path.splitext(filename)[0] +
                    importlib.machinery.SOURCE_SUFFIXES[0])
    elif any(filename.endswith(s) for s in
                 importlib.machinery.EXTENSION_SUFFIXES):
        return None
    elif filename.endswith(".fwork"):
        # Apple mobile framework markers are another type of non-source file
        return None

    # return a filename found in the linecache even if it doesn't exist on disk
    if filename in linecache.cache:
        return filename
    if os.path.exists(filename):
        return filename
    # only return a non-existent filename if the module has a PEP 302 loader
    module = getmodule(object, filename)
    if getattr(module, '__loader__', None) is not None:
        return filename
    elif getattr(getattr(module, "__spec__", None), "loader", None) is not None:
        return filename


def getabsfile(object, _filename=None):
    """Return an absolute, normalised path to the object's source file."""

    import os
    if _filename is None:
        _filename = getsourcefile(object) or getfile(object)
    if not _filename:
        return _filename
    return os.path.normcase(os.path.abspath(_filename))


def getcomments(object):
    """Get lines of comments immediately preceding an object's source code.

    Returns None when source can't be found.
    """
    try:
        lines, lnum = findsource(object)
    except (OSError, TypeError):
        return None

    if ismodule(object):
        # Look for a comment block at the top of the file.
        start = 0
        if lines and lines[0][:2] == '#!': start = 1
        while start < len(lines) and lines[start].strip() in ('', '#'):
            start = start + 1
        if start < len(lines) and lines[start][:1] == '#':
            comments = []
            end = start
            while end < len(lines) and lines[end][:1] == '#':
                comments.append(lines[end].expandtabs())
                end = end + 1
            return ''.join(comments)

    # Look for a preceding block of comments at the same indentation.
    elif lnum > 0:
        indent = indentsize(lines[lnum])
        end = lnum - 1
        if end >= 0 and lines[end].lstrip()[:1] == '#' and \
            indentsize(lines[end]) == indent:
            comments = [lines[end].expandtabs().lstrip()]
            if end > 0:
                end = end - 1
                comment = lines[end].expandtabs().lstrip()
                while comment[:1] == '#' and indentsize(lines[end]) == indent:
                    comments[:0] = [comment]
                    end = end - 1
                    if end < 0: break
                    comment = lines[end].expandtabs().lstrip()
            while comments and comments[0].strip() == '#':
                comments[:1] = []
            while comments and comments[-1].strip() == '#':
                comments[-1:] = []
            return ''.join(comments)


# --- Class hierarchies -----------------------------------------------------------------


def walktree(classes, children, parent):
    """Recursive helper for getclasstree()."""

    results = []
    classes = sorted(classes, key=lambda c: (getattr(c, '__module__', ''),
                                             getattr(c, '__name__', '')))
    for c in classes:
        results.append((c, c.__bases__))
        if c in children:
            results.append(walktree(children[c], children, c))
    return results


def getclasstree(classes, unique=False):
    """Arrange the given list of classes into a hierarchy of nested lists.

    Where a nested list appears, it contains classes derived from the class
    whose entry immediately precedes the list.  Each entry is a 2-tuple
    containing a class and a tuple of its base classes.  If the `unique'
    argument is true, exactly one entry appears in the returned structure
    for each class in the given list.  Otherwise, classes using multiple
    inheritance and their descendants will appear multiple times.

    A faithful port; ``sorted'' replaces CPython's in-place
    ``classes.sort(key=attrgetter(...))'' so the caller's list is not
    reordered as a side effect and no operator import is needed.
    """

    children = {}
    roots = []
    for c in classes:
        if c.__bases__:
            for parent in c.__bases__:
                if parent not in children:
                    children[parent] = []
                if c not in children[parent]:
                    children[parent].append(c)
                if unique and parent in classes:
                    break
        elif c not in roots:
            roots.append(c)
    for parent in children:
        if parent not in classes:
            roots.append(parent)
    return walktree(roots, children, None)


# CPython 3.14.4's BufferFlags, verbatim: the PyBUF_* flags a __buffer__
# method is handed (PEP 688), which test_buffer and any exporter written for
# 3.12+ read as ``inspect.BufferFlags.WRITABLE''.


class BufferFlags(enum.IntFlag):
    SIMPLE = 0x0
    WRITABLE = 0x1
    FORMAT = 0x4
    ND = 0x8
    STRIDES = 0x10 | ND
    C_CONTIGUOUS = 0x20 | STRIDES
    F_CONTIGUOUS = 0x40 | STRIDES
    ANY_CONTIGUOUS = 0x80 | STRIDES
    INDIRECT = 0x100 | STRIDES
    CONTIG = ND | WRITABLE
    CONTIG_RO = ND
    STRIDED = STRIDES | WRITABLE
    STRIDED_RO = STRIDES
    RECORDS = STRIDES | WRITABLE | FORMAT
    RECORDS_RO = STRIDES | FORMAT
    FULL = INDIRECT | WRITABLE | FORMAT
    FULL_RO = INDIRECT | FORMAT
    READ = 0x100
    WRITE = 0x200
