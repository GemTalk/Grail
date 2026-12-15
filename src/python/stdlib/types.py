# Minimal `types` stub for Grail.  CPython's `types` exposes the
# concrete type objects for things like functions, methods, code
# objects, generators, modules, etc., for isinstance dispatch.
#
# Grail has its own internal representations for most of these and
# no public class object matching CPython's exactly.  Stub each
# name as an empty class so ``isinstance(obj, types.X)`` returns
# False (no real instance ever inherits from a stub), which matches
# the conservative branch downstream code (Jinja2 sandbox / utils,
# Werkzeug attribute filters) takes when introspection can't
# classify a value.  Expand individual types to real Grail classes
# as call sites need them.
#
# TracebackType, CodeType, CellType and ModuleType are expanded (below), and
# MethodType is real because it is CALLED rather than isinstance-tested.  The
# rest are still stubs, and the
# distinction is deliberate rather than alphabetical: a name is worth
# converting when Grail HAS the object and only the name was missing, so that
# `isinstance` stops lying about something real.  Converting one that has no
# Grail counterpart would replace a False that is honest with an error.


class _FunctionTypeMeta(type):
    """isinstance support for FunctionType against Grail's own callables.

    CPython's FunctionType covers module-level defs, nested defs, lambdas --
    and a plain method READ THROUGH ITS CLASS (``B.m``), which is just a
    function in Python 3.  Grail spells those as three different things, so
    the check enumerates them rather than pretending one class covers it:

      * a module-level def is a BoundMethod whose ``__self__`` IS the module
        (Grail binds functions to their module; CPython does not bind them at
        all, which is why the module test carries the decision);
      * a nested def or a lambda is an ExecBlock;
      * ``B.m`` is an UnboundMethod.

    Everything else is excluded the way CPython excludes it: classes,
    partials, classmethod/staticmethod wrappers, and anything bound to a
    non-module (those are methods, not functions)."""

    def __instancecheck__(cls, obj):
        if type(obj) is cls:
            return True
        # A BoundMethod reports the CPython type it stands for (issue #1436),
        # so a bound method or a builtin is decided by its type alone.
        if type(obj) in (MethodType, BuiltinFunctionType):
            return False
        if isinstance(obj, type):
            return False
        if not callable(obj):
            return False
        if hasattr(obj, '__self__'):
            return isinstance(obj.__self__, ModuleType)
        # A BUILT-IN type's method read through the type -- ``object.__hash__``,
        # ``list.append`` -- is a slot wrapper / method descriptor in CPython,
        # not a function.  Grail reports it as an UnboundMethod like ``B.m``;
        # what tells them apart is the code object, which only a Python def
        # has.  CPython's dataclasses relies on the difference: it reads
        # ``f.__code__`` from every FunctionType in a class dict, and pydantic's
        # InstanceOf binds ``__hash__ = object.__hash__``.
        if hasattr(obj, '__objclass__') and not hasattr(obj, '__code__'):
            return False
        # 'function' is what the ExecBlock family and UnboundMethod now report
        # (their Python-visible name was corrected); the Smalltalk spellings
        # stay in the tuple for anything that escapes the mapping.
        return type(obj).__name__ in ('function', 'ExecBlock', 'UnboundMethod')

    def __call__(cls, *args, **kwargs):
        """FunctionType(code, globals, name=None, argdefs=None, closure=None,
        kwdefaults=None) -- a callable built from a code object.

        CPython's function type is constructible, and that is the documented
        way to run a module compiled with PyCF_ALLOW_TOP_LEVEL_AWAIT: the code
        object carries CO_COROUTINE, so calling the function it wraps answers a
        coroutine to drive.  Grail has no bytecode to bind, so for a code
        object compile() made the callable re-enters it through eval(), which
        is the same execution path and answers the same thing -- including
        that coroutine.  A DEF's code object has no source to re-enter; the
        callable calls the def's own compiled body where that is right, and
        refuses where it is not (_function_from_def).

        The arguments are bound and checked as func_new binds and checks them
        (Objects/funcobject.c, through its Argument Clinic parser), with
        CPython's messages, and the name and the defaults are kept on the
        callable.  The closure is checked but never bound: Grail cannot give a
        compiled body cells other than the ones it closed over, so a code
        object with free variables is one _function_from_def refuses.  There
        is no fall-through to ordinary instantiation because CPython has none
        either: a function is never made any other way."""
        return _function_from(**_function_arguments(args, kwargs))


# FunctionType's parameters in Argument Clinic's order (Objects/funcobject.c,
# func_new); the first two are required.
_FUNCTION_PARAMETERS = ('code', 'globals', 'name', 'argdefs', 'closure',
                        'kwdefaults')


def _function_arguments(args, kwargs):
    """FunctionType's arguments by name, bound as _PyArg_UnpackKeywords binds
    them (Python/getargs.c) and refused with its messages, in its order."""
    given = len(args) + len(kwargs)
    if given > len(_FUNCTION_PARAMETERS):
        raise TypeError('function() takes at most %d arguments (%d given)'
                        % (len(_FUNCTION_PARAMETERS), given))
    arguments = dict(zip(_FUNCTION_PARAMETERS, args))
    for position, parameter in enumerate(_FUNCTION_PARAMETERS[:2], 1):
        if parameter not in arguments and parameter not in kwargs:
            raise TypeError("function() missing required argument '%s' (pos %d)"
                            % (parameter, position))
    for keyword in kwargs:
        if keyword in arguments:
            raise TypeError("argument for function() given by name ('%s') and "
                            "position (%d)"
                            % (keyword, _FUNCTION_PARAMETERS.index(keyword) + 1))
    for keyword in kwargs:
        if keyword not in _FUNCTION_PARAMETERS:
            raise TypeError("function() got an unexpected keyword argument '%s'"
                            % keyword)
    arguments.update(kwargs)
    return arguments


def _function_from(code, globals, name=None, argdefs=None, closure=None,
                   kwdefaults=None):
    """func_new's checks, then the callable (see _FunctionTypeMeta.__call__)."""
    if not isinstance(code, CodeType):
        raise TypeError("function() argument 'code' must be code, not %s"
                        % type(code).__name__)
    if not isinstance(globals, dict):
        raise TypeError("function() argument 'globals' must be dict, not %s"
                        % type(globals).__name__)
    if name is not None and not isinstance(name, str):
        raise TypeError('arg 3 (name) must be None or string')
    if argdefs is not None and not isinstance(argdefs, tuple):
        raise TypeError('arg 4 (defaults) must be None or tuple')
    freevars = len(code.co_freevars)
    if not isinstance(closure, tuple):
        if freevars and closure is None:
            raise TypeError('arg 5 (closure) must be tuple')
        if closure is not None:
            raise TypeError('arg 5 (closure) must be None or tuple')
    if kwdefaults is not None and not isinstance(kwdefaults, dict):
        raise TypeError('arg 6 (kwdefaults) must be None or dict')
    given = 0 if closure is None else len(closure)
    if given != freevars:
        raise ValueError('%s requires closure of length %d, not %d'
                         % (code.co_name, freevars, given))
    for cell in closure or ():
        if not isinstance(cell, CellType):
            raise TypeError('arg 5 (closure) expected cell, found %s'
                            % type(cell).__name__)
    if code.co_flags & _CO_NEWLOCALS:
        return _function_from_def(code, globals, name, argdefs, kwdefaults)
    function = lambda *a, **k: eval(code, globals)
    function.__name__ = code.co_name if name is None else name
    function.__defaults__ = argdefs
    function.__kwdefaults__ = kwdefaults
    return function


# The co_flags bits read here (Include/cpython/code.h).  NEWLOCALS is set on
# every function's code object and on no module's, so it is what tells a def's
# code from one compile() made -- in CPython as in Grail.
_CO_NEWLOCALS = 0x0002
_CO_VARARGS = 0x0004
_CO_VARKEYWORDS = 0x0008


def _function_from_def(code, globals, name, argdefs, kwdefaults):
    """FunctionType over a DEF's code object.

    CPython runs the code under the globals it is given.  Grail has no
    bytecode to do that with: a def compiles to a Smalltalk method or block
    whose global reads are bound to its own module.  So the function built
    here calls the def's own compiled body, and only where that computes what
    CPython would:

      * the def reads nothing but its arguments -- no global, no builtin, no
        free variable, no nested scope, no import -- so no globals can change
        what it does; or
      * the globals given are the def's own, which is the usual way of copying
        a function: ``FunctionType(f.__code__, f.__globals__, ...)``.

    Anything else gets a function that refuses when called, rather than one
    that would quietly read the wrong module's names.  Refusing at the CALL
    keeps construction CPython's: nothing about the code object is wrong, and
    a caller may only want the function's attributes.

    The arguments are bound as CPython binds them for this code, with the new
    function's own __defaults__ and __kwdefaults__ and its messages, and every
    parameter is then passed to the reused body explicitly -- so the original
    def's defaults, which are not this function's, never apply."""
    import grail
    original = grail._function_for_code(code)
    if original is not None and (grail._code_reads_only_its_arguments(code)
                                 or globals is original.__globals__):
        function = _calling(original, code)
        function.__doc__ = original.__doc__
    else:
        function = _refusing(code)
    grail._stamp_reused_function(function, code, globals,
                                 _signature_spec(code, argdefs, kwdefaults))
    function.__name__ = code.co_name if name is None else name
    function.__qualname__ = code.co_qualname
    function.__module__ = globals.get('__name__')
    function.__defaults__ = argdefs
    function.__kwdefaults__ = kwdefaults
    return function


def _calling(original, code):
    """A function calling ``original``, the def ``code`` was compiled from,
    with the arguments a call of ``code`` binds (_bind_arguments)."""
    def function(*args, **kwargs):
        positional, keywords = _bind_arguments(
            code, function.__qualname__, function.__defaults__,
            function.__kwdefaults__, args, kwargs)
        return original(*positional, **keywords)
    return function


def _refusing(code):
    """A function that says, when called, why Grail cannot run ``code`` under
    the globals it was given (_function_from_def)."""
    def function(*args, **kwargs):
        raise TypeError(
            'Grail cannot run the code of %s() under these globals: it can '
            'reuse a compiled def only under that def\'s own module globals, '
            'or for a def that reads nothing but its arguments'
            % code.co_qualname)
    return function


def _signature_spec(code, argdefs, kwdefaults):
    """The parameter spec inspect.signature reads for a function over
    ``code`` with these defaults -- ``(name, kind)``, or ``(name, kind,
    default text)`` for a parameter with a default, in declaration order, as
    FunctionDefAst stamps one on a def (inspect._signature_from_spec).  The
    values themselves are read from __defaults__ and __kwdefaults__; the text
    is only their fallback."""
    names = code.co_varnames
    argcount = code.co_argcount
    posonly = code.co_posonlyargcount
    kwonly = code.co_kwonlyargcount
    argdefs = argdefs or ()
    first_default = argcount - len(argdefs)
    spec = []
    for index, name in enumerate(names[:argcount]):
        kind = 0 if index < posonly else 1
        if index >= first_default:
            spec.append((name, kind, repr(argdefs[index - first_default])))
        else:
            spec.append((name, kind))
    extra = argcount + kwonly
    if code.co_flags & _CO_VARARGS:
        spec.append((names[extra], 2))
        extra += 1
    for name in names[argcount:argcount + kwonly]:
        if kwdefaults is not None and name in kwdefaults:
            spec.append((name, 3, repr(kwdefaults[name])))
        else:
            spec.append((name, 3))
    if code.co_flags & _CO_VARKEYWORDS:
        spec.append((names[extra], 4))
    return tuple(spec)


_UNBOUND = object()


def _bind_arguments(code, qualname, defaults, kwdefaults, args, kwargs):
    """``(positional, keywords)``: every parameter of ``code`` bound for a call
    with ``args`` and ``kwargs`` -- extra positionals after the positional
    parameters, extra keywords among the keyword-only ones -- as CPython binds
    them (Python/ceval.c, initialize_locals), refused with its messages and in
    its order: the keywords one by one, then too many positionals, then the
    missing positionals, then the missing keyword-only ones."""
    argcount = code.co_argcount
    posonly = code.co_posonlyargcount
    flags = code.co_flags
    names = code.co_varnames
    positional_names = names[:argcount]
    kwonly_names = names[argcount:argcount + code.co_kwonlyargcount]
    slots = list(args[:argcount])
    given = len(slots)
    slots.extend([_UNBOUND] * (argcount - given))
    keywords = {}
    extra_keywords = {}
    for key, value in kwargs.items():
        if key in kwonly_names:
            keywords[key] = value
        elif key in positional_names[posonly:]:
            index = positional_names.index(key)
            if slots[index] is not _UNBOUND:
                raise TypeError("%s() got multiple values for argument '%s'"
                                % (qualname, key))
            slots[index] = value
        elif flags & _CO_VARKEYWORDS:
            extra_keywords[key] = value
        else:
            passed = [n for n in positional_names[:posonly] if n in kwargs]
            if passed:
                raise TypeError(
                    "%s() got some positional-only arguments passed as keyword "
                    "arguments: '%s'" % (qualname, ', '.join(passed)))
            suggestion = _keyword_suggestion(code, key)
            raise TypeError("%s() got an unexpected keyword argument '%s'%s"
                            % (qualname, key,
                               ". Did you mean '%s'?" % suggestion
                               if suggestion else ''))
    if len(args) > argcount and not flags & _CO_VARARGS:
        raise TypeError(_too_many_positional(
            qualname, argcount, defaults, len(args), len(keywords)))
    if given < argcount:
        defaults = defaults or ()
        required = argcount - len(defaults)
        missing = [positional_names[index] for index in range(given, required)
                   if slots[index] is _UNBOUND]
        if missing:
            raise TypeError(_missing_arguments(qualname, 'positional', missing))
        for index in range(max(given, required), argcount):
            if slots[index] is _UNBOUND:
                slots[index] = defaults[index - required]
    missing = []
    for key in kwonly_names:
        if key in keywords:
            continue
        if kwdefaults is not None and key in kwdefaults:
            keywords[key] = kwdefaults[key]
        else:
            missing.append(key)
    if missing:
        raise TypeError(_missing_arguments(qualname, 'keyword-only', missing))
    keywords.update(extra_keywords)
    return slots + list(args[argcount:]), keywords


def _keyword_suggestion(code, keyword):
    """The parameter CPython offers as "Did you mean" for an unexpected
    ``keyword`` (Python/ceval.c, initialize_locals), or None: of the
    parameters a keyword can bind, the first closest within about a third of
    the characters involved (Python/suggestions.c, _Py_CalculateSuggestions).
    C counts UTF-8 bytes where this counts characters, so the two can differ
    for a non-ASCII name."""
    from traceback import _MAX_CANDIDATE_ITEMS, _MOVE_COST, _levenshtein_distance
    candidates = code.co_varnames[code.co_posonlyargcount:
                                  code.co_argcount + code.co_kwonlyargcount]
    if len(candidates) >= _MAX_CANDIDATE_ITEMS:
        return None
    best = best_distance = None
    for name in candidates:
        limit = (len(keyword) + len(name) + 3) * _MOVE_COST // 6
        if best is not None:
            limit = min(limit, best_distance - 1)
        distance = _levenshtein_distance(keyword, name, limit)
        if distance <= limit:
            best, best_distance = name, distance
    return best


def _too_many_positional(qualname, argcount, defaults, given, kwonly_given):
    """CPython's too_many_positional message (Python/ceval.c)."""
    defcount = len(defaults) if defaults else 0
    if defcount:
        signature = 'from %d to %d' % (argcount - defcount, argcount)
        plural = True
    else:
        signature = '%d' % argcount
        plural = argcount != 1
    if kwonly_given:
        kwonly = ' positional argument%s (and %d keyword-only argument%s)' % (
            's' if given != 1 else '', kwonly_given,
            's' if kwonly_given != 1 else '')
    else:
        kwonly = ''
    return '%s() takes %s positional argument%s but %d%s %s given' % (
        qualname, signature, 's' if plural else '', given, kwonly,
        'was' if given == 1 and not kwonly_given else 'were')


def _missing_arguments(qualname, kind, names):
    """CPython's missing_arguments message (Python/ceval.c, format_missing)."""
    quoted = [repr(name) for name in names]
    if len(quoted) == 1:
        listed = quoted[0]
    elif len(quoted) == 2:
        listed = '%s and %s' % (quoted[0], quoted[1])
    else:
        listed = '%s, %s, and %s' % (', '.join(quoted[:-2]), quoted[-2],
                                     quoted[-1])
    return '%s() missing %d required %s argument%s: %s' % (
        qualname, len(names), kind, '' if len(names) == 1 else 's', listed)


class FunctionType(metaclass=_FunctionTypeMeta):
    # CPython's own text for ``type(f).__doc__'', assigned rather than written
    # as a docstring so its indented lines are kept as they are.
    __doc__ = ('Create a function object.\n'
               '\n'
               '  code\n'
               '    a code object\n'
               '  globals\n'
               '    the globals dictionary\n'
               '  name\n'
               '    a string that overrides the name from the code object\n'
               '  argdefs\n'
               '    a tuple that specifies the default argument values\n'
               '  closure\n'
               '    a tuple that supplies the bindings for free variables\n'
               '  kwdefaults\n'
               '    a dictionary that specifies the default keyword argument values')

    # Declared so the class ANSWERS the protocol a function has: Callable's
    # __subclasshook__ reads ``__call__`` off each MRO class's __dict__, and
    # issubclass(FunctionType, Callable) is True in CPython (test_typing's
    # test_self_subclass).  Never invoked -- no instance of this class exists;
    # every real function is one of the Grail callables the metaclass admits.
    def __call__(self, /, *args, **kwargs):
        raise TypeError("'function' object is not callable")


# CPython's names for the type: ``type(f)`` answers this class for every Grail
# function that reports it (BoundMethod >> __class__), and its repr, __name__
# and __module__ are what CPython prints for ``type(f)`` -- not 'FunctionType'.
FunctionType.__name__ = FunctionType.__qualname__ = 'function'
FunctionType.__module__ = 'builtins'
# Its methods too, as CPython's slot wrappers are: ``function.__call__'', not
# the lexical ``FunctionType.__call__'' a def is named by (#2331).  The same
# for every class below that stands in for a built-in type under its name.
import grail as _grail
_grail._methods_named_by_type(FunctionType)


# CPython's LambdaType IS FunctionType -- the same object under two names, a
# lambda being nothing but an anonymous function.  A separate stub here made
# ``isinstance(lam, types.LambdaType)`` disagree with
# ``isinstance(lam, types.FunctionType)``, which no CPython program can
# observe.
LambdaType = FunctionType


class _MethodTypeMeta(type):
    """isinstance support for MethodType against Grail's BoundMethods.

    CPython's line is implementation language: a METHOD object (Python-level,
    carries ``__func__``) is a MethodType; a BUILTIN bound to something
    carries ``__self__`` but no ``__func__`` and is not.  Grail's BoundMethod
    carries both for everything it binds, so the same line has to be drawn
    from what the binding is FOR:

      * bound to a MODULE: that is Grail's spelling of a plain function --
        CPython does not bind those at all.  Not a method;
      * ``__func__`` owned by the Smalltalk kernel (qualname beginning
        'Object class.'): Grail's spelling of a C builtin --
        ``object.__init_subclass__`` read through any class is the case in
        play.  CPython classifies those builtin_function_or_method, so: not
        a method;
      * anything else carrying both attributes is a real bound method --
        an instance method read off an instance, a classmethod read off its
        class, or an implicit classmethod like a class-defined
        __init_subclass__.

    PEP 702's @deprecated branches on exactly this check to decide whether a
    class's existing __init_subclass__ is a Python-level hook (unwrap
    __func__, reinstall as classmethod) or object's builtin (wrap as a plain
    function taking no arguments), and both of its branches only work when
    the answer here matches CPython's."""

    def __instancecheck__(cls, obj):
        if type(obj) is cls:
            return True
        # A BoundMethod reports the CPython type it stands for (issue #1436):
        # one that reports a function or a builtin is not a method, whatever
        # attributes it carries -- ``[].append'' has __func__ and __self__.
        if type(obj) in (FunctionType, BuiltinFunctionType):
            return False
        func = getattr(obj, '__func__', None)
        if func is None or not hasattr(obj, '__self__'):
            return False
        if isinstance(obj.__self__, ModuleType):
            return False
        if getattr(func, '__qualname__', '').startswith('Object class.'):
            return False
        return True


class MethodType(metaclass=_MethodTypeMeta):
    """Create a bound instance method object."""

    # A bound method: ``MethodType(func, obj)`` calls ``func(obj, ...)``.
    #
    # NOT a stub, and NOT for isinstance.  Every other name in this file is a
    # stub because Grail has no public class object matching CPython's, and a
    # stub is the honest answer for a name that only ever appears in an
    # ``isinstance`` test.  This one is different: ``types.MethodType`` is CALLED,
    # to bind a function to an object after the fact --
    #
    #     self.fi.id = types.MethodType(id, self.fi)
    #     self.fi.id()                       # -> id(self.fi)
    #
    # -- and a stub answered the class itself, so the call site got an object
    # that was not callable.  The failure surfaced as a raw Smalltalk
    # MessageNotUnderstood escaping into the caller rather than as any Python
    # error, which is the worst shape available: it is uncatchable by Python code
    # and, in the conformance harness, voids the scoring of every test that
    # follows it in the module.
    #
    # Grail's own bound methods are BoundMethod, not this; nothing here claims
    # otherwise.  What this provides is the CONSTRUCTOR, which Grail had no
    # spelling for at all.
    #
    # ``__slots__`` rather than a plain body, because CPython's method type has
    # no attribute storage: setting or deleting any other name is an
    # AttributeError, and test_funcattrs checks both directions.

    __slots__ = ('__func__', '__self__')

    def __init__(self, func, obj):
        self.__func__ = func
        self.__self__ = obj

    def __call__(self, *args, **kwargs):
        return self.__func__(self.__self__, *args, **kwargs)

    def __repr__(self):
        # method_repr (Objects/classobject.c): the function's __qualname__, or
        # its __name__ when it has no __qualname__, printed only if it is a
        # str -- '?' otherwise.
        missing = object()
        name = getattr(self.__func__, '__qualname__', missing)
        if name is missing:
            name = getattr(self.__func__, '__name__', missing)
        if not isinstance(name, str):
            name = '?'
        return '<bound method %s of %r>' % (name, self.__self__)


MethodType.__name__ = MethodType.__qualname__ = 'method'
MethodType.__module__ = 'builtins'
_grail._methods_named_by_type(MethodType)


class _BuiltinFunctionTypeMeta(type):
    """isinstance support for BuiltinFunctionType: a Grail callable is one when
    its type says so.  BoundMethod >> __class__ reports this class for a callable
    Grail implements in Smalltalk -- a builtins or native-module function, a
    method bound to a builtin-typed object or class -- which is where CPython's
    line between builtin_function_or_method and a Python function or method
    falls."""

    def __instancecheck__(cls, obj):
        return type(obj) is cls


class BuiltinFunctionType(metaclass=_BuiltinFunctionTypeMeta):
    """``type(len)'', ``type([].append)'' (issue #1436).  Not constructible, as
    in CPython: Grail's builtin callables are BoundMethods that report it."""

    def __new__(cls, *args, **kwargs):
        raise TypeError("cannot create 'builtin_function_or_method' instances")

    # As FunctionType's: Callable's __subclasshook__ reads ``__call__`` off
    # ``type(len)``'s MRO, so without it ``isinstance(len, Callable)`` is False.
    # Never invoked -- every real builtin is a BoundMethod that reports this.
    def __call__(self, /, *args, **kwargs):
        raise TypeError("'builtin_function_or_method' object is not callable")


BuiltinFunctionType.__name__ = 'builtin_function_or_method'
BuiltinFunctionType.__qualname__ = 'builtin_function_or_method'
BuiltinFunctionType.__module__ = 'builtins'
_grail._methods_named_by_type(BuiltinFunctionType)

# One type in CPython, under two names.
BuiltinMethodType = BuiltinFunctionType


# The descriptor types CPython gives a built-in type's methods, as Grail
# reports them: UnboundMethod >> __class__ answers WrapperDescriptorType for a
# slot read off its type (``object.__init__'') and MethodDescriptorType for any
# other method (``str.join''), and BoundMethod >> __class__ answers
# MethodWrapperType for a slot bound to an instance (``(42).__lt__'').
# Membership is by that report, as for BuiltinFunctionType.
#
# Each keeps the base it always had: a class whose bases change is refused on
# the next import over a database that holds the old one (importlib's
# base-change refusal), which every existing install would meet.  So the
# protocol is spelled out in each rather than inherited from a shared base.
# None of the methods is ever invoked -- every real instance is a Grail
# callable reporting the type -- they are what reads them off the TYPE needs:
# Callable's __subclasshook__ wants __call__, and inspect.ismethoddescriptor()
# wants __get__.

class WrapperDescriptorType(metaclass=_BuiltinFunctionTypeMeta):
    def __call__(self, /, *args, **kwargs):
        raise TypeError("'wrapper_descriptor' object is not callable")

    def __get__(self, instance, owner=None):
        raise TypeError("'wrapper_descriptor' object is not a descriptor")


class MethodWrapperType(metaclass=_BuiltinFunctionTypeMeta):
    def __call__(self, /, *args, **kwargs):
        raise TypeError("'method-wrapper' object is not callable")


class MethodDescriptorType(metaclass=_BuiltinFunctionTypeMeta):
    def __call__(self, /, *args, **kwargs):
        raise TypeError("'method_descriptor' object is not callable")

    def __get__(self, instance, owner=None):
        raise TypeError("'method_descriptor' object is not a descriptor")


class ClassMethodDescriptorType(metaclass=_BuiltinFunctionTypeMeta):
    def __call__(self, /, *args, **kwargs):
        raise TypeError("'classmethod_descriptor' object is not callable")

    def __get__(self, instance, owner=None):
        raise TypeError("'classmethod_descriptor' object is not a descriptor")


for _cls, _name in ((WrapperDescriptorType, 'wrapper_descriptor'),
                    (MethodWrapperType, 'method-wrapper'),
                    (MethodDescriptorType, 'method_descriptor'),
                    (ClassMethodDescriptorType, 'classmethod_descriptor')):
    _cls.__name__ = _cls.__qualname__ = _name
    _cls.__module__ = 'builtins'
    _grail._methods_named_by_type(_cls)
del _cls, _name, _grail


def _derive_module_type():
    """The REAL base class every Grail module shares, taken from a real module.

    Derived rather than stubbed, for the same reason TracebackType below is:
    Grail HAS the thing, it just has no Python-visible binding for it.  A module
    is a Smalltalk class instance and each one is an instance of its OWN
    generated class -- but every one of those classes descends from Grail's
    ``module``, so that is the class ``isinstance(x, ModuleType)`` should name,
    and asking a live module for it is the only way to reach it.  (``type(sys)``
    itself answers ``module`` now, as CPython's does; the MRO walk is kept so
    this does not depend on that.)

    The stub this replaces documented the gap and accepted it ("the check
    returns False; downstream code generally has a hasattr-based fallback").
    inspect.ismodule has no such fallback -- it IS the isinstance check -- so
    every module in the system answered False to it, and pydoc, whose first act
    is to ask whether the thing it was handed is a module, could not work at all.

    ``type(sys)`` is used rather than a walk of sys.modules: it is the one module
    guaranteed to be imported here.
    """
    import sys as _sys
    t = type(_sys)
    for cls in getattr(t, '__mro__', ()):
        if getattr(cls, '__name__', None) == 'module':
            return cls
    return t


ModuleType = _derive_module_type()

if ModuleType is None:
    # Unreachable in practice -- type(sys) always has an mro -- but a name that
    # quietly became None would be worse than one that is merely inert.
    class ModuleType:
        pass

del _derive_module_type


def _derive_traceback_type():
    """The REAL traceback class, taken from a real traceback.

    Grail has a genuine traceback object -- ``e.__traceback__`` is a linked
    list of nodes with tb_frame / tb_lineno / tb_next -- so the stub this
    replaces stood in for a missing NAME, not a missing feature.  The
    cost of the name being wrong was that ``isinstance(tb, TracebackType)``
    answered False about an object that was one, which is the check every
    traceback-handling library leads with.

    Derived rather than imported because the class lives in Grail's Smalltalk
    dictionary and has no Python-visible binding of its own; raising is how you
    ask for one.  The CALL form of the raise is deliberate: it is the path that
    arms the VM's stack capture, so this works even as the session's first
    raise.
    """
    try:
        raise ValueError()
    except ValueError as e:
        tb = e.__traceback__
        if tb is not None:
            return type(tb)
    return None


TracebackType = _derive_traceback_type()

if TracebackType is None:
    # No traceback was available at import time -- keep the old inert stub so
    # ``isinstance(x, TracebackType)`` is False rather than an error.  Nothing
    # is known to reach this, and a name that quietly became NoneType would be
    # far worse than one that is merely unhelpful.
    class TracebackType:
        pass

del _derive_traceback_type


def _derive_frame_type():
    """The REAL frame class, taken from a live traceback's tb_frame.

    Same reasoning as _derive_traceback_type above: Grail has a genuine frame
    object (PyFrame -- what tb.tb_frame answers, what a generator's gi_frame
    answers while its body is unfinished), living in the Smalltalk dictionary
    with no Python-visible binding, so the way to ask for the class is to
    hold an instance.  The cost of the placeholder this replaces was that
    ``isinstance(g.ag_frame, types.FrameType)`` answered False about a real
    frame -- the exact question test_asyncgen's test_async_gen_api_01 asks.
    """
    try:
        raise ZeroDivisionError
    except ZeroDivisionError as exc:
        tb = getattr(exc, '__traceback__', None)
        frame = getattr(tb, 'tb_frame', None) if tb is not None else None
        if frame is not None:
            return type(frame)
    return None


FrameType = _derive_frame_type()

if FrameType is None:
    # No frame was available -- keep an inert stub so isinstance() is False
    # rather than an error, exactly as TracebackType does above.
    class FrameType:
        pass

del _derive_frame_type


class getset_descriptor:
    """``getset_descriptor``: the ``__dict__`` and ``__weakref__`` entries a
    class's ``__dict__`` holds when the class is the one that gives its
    instances that storage; type's own ``__dict__``, ``__doc__``,
    ``__name__``, ``__qualname__`` and ``__module__`` entries; and the
    computed attributes CPython gives its built-in types as getsets --
    ``int.real``, ``float.imag``, ``FileIO.closed`` -- which ``Cls.name``
    answers (UnboundMethod class >> ___builtinDataDescriptorRead___:selector:).
    Grail keeps an instance's attributes in its own storage and reaches a
    built-in's through the built-in's own methods, so instances never consult
    this; like MemberDescriptorType it exists so the class says what CPython's
    does.  ``__weakref__`` reads the weak reference ``weakref.ref`` shares,
    or None, as the attribute does."""

    def __init__(self, name, objclass, doc=None):
        self.__name__ = name
        self.__qualname__ = f"{objclass.__qualname__}.{name}"
        self.__objclass__ = objclass
        # The getset's own doc, where an instance would otherwise read this
        # class's docstring through its class.  Of the instance-storage pair,
        # CPython documents a class's and not type's.
        if doc is None and objclass is not type:
            doc = {'__dict__': 'dictionary for instance variables',
                   '__weakref__': 'list of weak references to the object'}.get(name)
        self.__doc__ = doc

    def __get__(self, instance, owner=None):
        if instance is None:
            return self
        if not isinstance(instance, self.__objclass__):
            raise TypeError(
                f"descriptor {self.__name__!r} for {self.__objclass__.__name__!r} "
                f"objects doesn't apply to a {type(instance).__name__!r} object")
        return object.__getattribute__(instance, self.__name__)

    def __set__(self, instance, value):
        if not isinstance(instance, self.__objclass__):
            raise TypeError(
                f"descriptor {self.__name__!r} for {self.__objclass__.__name__!r} "
                f"objects doesn't apply to a {type(instance).__name__!r} object")
        if self.__objclass__ is type:
            # type's special attributes set, and refuse, as the class's own
            # attribute store does, which knows a built-in type from one a
            # class statement made.  Its __dict__ entry has no setter: CPython
            # never replaces a class's namespace wholesale.
            if self.__name__ in ('__doc__', '__name__', '__qualname__', '__module__'):
                type.__setattr__(instance, self.__name__, value)
                return
        elif self.__name__ == '__dict__':
            # A CLASS whose metaclass has this base keeps its namespace in
            # type's storage, whose __dict__ has no setter (subtype_setdict
            # defers to it).
            if isinstance(instance, type):
                raise AttributeError(
                    "attribute '__dict__' of 'type' objects is not writable")
            object.__setattr__(instance, '__dict__', value)
            return
        raise AttributeError(
            f"attribute {self.__name__!r} of {self.__objclass__.__name__!r} "
            "objects is not writable")

    def __delete__(self, instance):
        # As __set__: the type check first, and the refusal in the same words,
        # which CPython uses for a delete too.
        if not isinstance(instance, self.__objclass__):
            raise TypeError(
                f"descriptor {self.__name__!r} for {self.__objclass__.__name__!r} "
                f"objects doesn't apply to a {type(instance).__name__!r} object")
        if self.__objclass__ is type:
            if self.__name__ in ('__doc__', '__name__', '__qualname__', '__module__'):
                type.__delattr__(instance, self.__name__)
                return
        elif self.__name__ == '__dict__':
            if isinstance(instance, type):
                raise AttributeError(
                    "attribute '__dict__' of 'type' objects is not writable")
            object.__delattr__(instance, '__dict__')
            return
        raise AttributeError(
            f"attribute {self.__name__!r} of {self.__objclass__.__name__!r} "
            "objects is not writable")

    def __repr__(self):
        return f"<attribute {self.__name__!r} of {self.__objclass__.__name__!r} objects>"


GetSetDescriptorType = getset_descriptor
del getset_descriptor


class member_descriptor:
    """``member_descriptor``: a ``__slots__`` entry, as its class's
    ``__dict__`` reports it, and what ``Cls.slotname`` answers.  Grail stores
    slots in instance variables and reaches them through compiled accessors,
    so instances never consult this; it exists so that the class says what
    CPython's does, which is what ``inspect.getattr_static``, typing's runtime
    protocols and ``getattr(cls, name)`` over ``cls.__slots__`` read.

    Also a built-in type's struct member, ``complex.real``: read-only, which
    the instance's own store already says (``readonly attribute'')."""

    def __init__(self, name, objclass, doc=None):
        self.__name__ = name
        self.__qualname__ = f"{objclass.__qualname__}.{name}"
        self.__objclass__ = objclass
        # Its own doc, None for a slot, rather than this class's docstring.
        self.__doc__ = doc

    def _check(self, instance):
        # CPython's descr_check is a TYPE check, never isinstance(): an ABC
        # that registered an unrelated class does not make the slot apply to
        # it (test_descr test_slots_descriptor).  Hence the real MRO.
        if self.__objclass__ not in type(instance).__mro__:
            raise TypeError(
                f"descriptor {self.__name__!r} for {self.__objclass__.__name__!r} "
                f"objects doesn't apply to a {type(instance).__name__!r} object")

    def __get__(self, instance, owner=None):
        if instance is None:
            return self
        self._check(instance)
        return object.__getattribute__(instance, self.__name__)

    def __set__(self, instance, value):
        self._check(instance)
        object.__setattr__(instance, self.__name__, value)

    def __delete__(self, instance):
        self._check(instance)
        object.__delattr__(instance, self.__name__)

    def __repr__(self):
        return f"<member {self.__name__!r} of {self.__objclass__.__name__!r} objects>"


# CPython's type is named member_descriptor; MemberDescriptorType is only
# the name types binds it to (#1694).
MemberDescriptorType = member_descriptor
del member_descriptor


def _derive_code_type():
    """The REAL code class, taken from a real function's __code__.

    Grail has a genuine code object -- ``f.__code__`` answers a PyCode carrying
    co_name / co_filename / co_varnames -- so the stub this replaces stood in
    for a missing NAME, not a missing feature.  The cost of the name being wrong
    was that ``isinstance(c, types.CodeType)`` answered False about an object
    that was one, and ``type(f.__code__)`` printed ``<class 'PyCode'>``
    (test_funcattrs' test___code__ compares those two directly).

    Derived rather than imported for the same reason TracebackType is: the class
    lives in Grail's Smalltalk dictionary with no Python-visible binding of its
    own, so the way to ask for it is to hold one.
    """
    def _probe():
        pass
    code = getattr(_probe, '__code__', None)
    if code is not None:
        return type(code)
    return None


CodeType = _derive_code_type()

if CodeType is None:
    class CodeType:
        pass

del _derive_code_type


def _derive_cell_type():
    """The REAL closure-cell class, taken from a real closure.

    Grail's PyCell is a genuine cell -- it reads and writes the enclosing
    binding through a reader/writer pair, which is why closures observed through
    ``cell_contents`` track later assignments.  It already reports
    ``type(c).__name__ == 'cell'``; what was missing was the NAME
    ``types.CellType`` pointing at it, so ``isinstance(c, types.CellType)`` was
    False about a cell and ``types.CellType(1)`` built an inert stub instance
    with no cell_contents at all.
    """
    def _outer():
        _captured = None

        def _inner():
            return _captured
        return _inner
    closure = getattr(_outer(), '__closure__', None)
    if closure:
        return type(closure[0])
    return None


CellType = _derive_cell_type()

if CellType is None:
    class CellType:
        pass

del _derive_cell_type


def _derive_generator_type():
    """The real generator class, taken from a live generator.

    Same reasoning as _derive_cell_type above, and the same failure it
    repairs: Grail HAS generators (PythonGenerator, forked body and all), so
    the class existed -- what was missing was the NAME ``types.GeneratorType''
    pointing at it.  A bare ``class GeneratorType: pass'' placeholder makes
    ``isinstance(g, types.GeneratorType)'' False about a real generator and
    ``type(g) is types.GeneratorType'' False as well, which is how library
    code and CPython's own tests ask the question.
    """
    def _g():
        yield None
    return type(_g())


GeneratorType = _derive_generator_type()

if GeneratorType is None:
    class GeneratorType:
        pass


def _derive_coroutine_type():
    """The real coroutine class, taken from a live coroutine.

    THE HIGHEST-LEVERAGE NAME IN THIS FILE.  CPython's test_coroutines drives
    every one of its ~99 tests through

        def run_async(coro):
            assert coro.__class__ in {types.GeneratorType, types.CoroutineType}

    so a placeholder here failed that assert before any test body ran, and the
    whole module reported a bare ``AssertionError:'' with no message -- a
    result that looks like ninety separate bugs and is one.

    The coroutine is closed rather than left to be collected: creating one and
    never awaiting it is exactly the "coroutine was never awaited" mistake, and
    a module-import-time warning would be noise nobody can act on.
    """
    async def _c():
        pass
    c = _c()
    try:
        return type(c)
    finally:
        c.close()


CoroutineType = _derive_coroutine_type()

if CoroutineType is None:
    class CoroutineType:
        pass


def _derive_async_generator_type():
    """The real async-generator class, taken from a live one.

    Was DELIBERATELY a placeholder while Grail had no async generators: an
    ``async def'' containing ``yield'' answered a plain coroutine, so deriving
    this would have made ``AsyncGeneratorType is CoroutineType'' true and every
    ``isinstance(x, types.AsyncGeneratorType)'' would then have answered yes
    about an ordinary coroutine -- turning a missing feature into a wrong
    answer, which is worse.

    PythonAsyncGenerator now exists as a distinct class, so the derivation is
    honest and the discrimination is real.

    Nothing needs closing here: constructing an async generator does not run its
    body (that is the whole contract), so there is no ``finally'' pending and
    nothing to clean up -- unlike the coroutine above, whose mere existence is
    the "never awaited" mistake.
    """
    async def _ag():
        yield None
    return type(_ag())


AsyncGeneratorType = _derive_async_generator_type()

if AsyncGeneratorType is None:
    class AsyncGeneratorType:
        pass


del _derive_generator_type
del _derive_coroutine_type
del _derive_async_generator_type


class _GeneratorWrapper:
    # CPython's own pure-Python wrapper (Lib/types.py), unchanged.
    def __init__(self, gen):
        self.__wrapped = gen
        self.__isgen = gen.__class__ is GeneratorType
        self.__name__ = getattr(gen, '__name__', None)
        self.__qualname__ = getattr(gen, '__qualname__', None)
    def send(self, val):
        return self.__wrapped.send(val)
    def throw(self, tp, *rest):
        return self.__wrapped.throw(tp, *rest)
    def close(self):
        return self.__wrapped.close()
    @property
    def gi_code(self):
        return self.__wrapped.gi_code
    @property
    def gi_frame(self):
        return self.__wrapped.gi_frame
    @property
    def gi_running(self):
        return self.__wrapped.gi_running
    @property
    def gi_yieldfrom(self):
        return self.__wrapped.gi_yieldfrom
    @property
    def gi_suspended(self):
        return self.__wrapped.gi_suspended
    cr_code = gi_code
    cr_frame = gi_frame
    cr_running = gi_running
    cr_await = gi_yieldfrom
    cr_suspended = gi_suspended
    def __next__(self):
        return next(self.__wrapped)
    def __iter__(self):
        if self.__isgen:
            return self.__wrapped
        return self
    __await__ = __iter__


# GRAIL: the defs @types.coroutine flagged, by code identity.  CPython ORs
# CO_ITERABLE_COROUTINE into ``func.__code__.co_flags`` and every generator the
# function makes shares that code object, so ``gen.gi_code.co_flags & 0x100``
# says the generator came from a decorated function.  Grail flags
# ``func.__code__`` the same way, and a generator made by a NESTED def reads
# exactly that object; but a def compiled to a METHOD (module level, a class
# body) builds a fresh code object for each generator, which cannot see the
# flag.  So the flagged code is also recorded here by what every one of those
# code objects agrees on, and _grail_is_iterable_coroutine asks both.
_ITERABLE_COROUTINE_CODES = set()


def _grail_code_key(co):
    # co_name, not co_qualname: the key predates #2329, when a method of a
    # class defined inside a function had __code__.co_qualname 'C.m' but its
    # generators' 'f.<locals>.C.m'.  File and first line already pin the def.
    return (co.co_filename, co.co_firstlineno, co.co_name)


def _grail_is_iterable_coroutine(gen):
    """Was ``gen`` made by a function @types.coroutine flagged?  What CPython
    asks as ``gen.gi_code.co_flags & CO_ITERABLE_COROUTINE`` (inspect's
    isawaitable, anext()'s awaitable, ``yield from`` a coroutine)."""
    try:
        co = gen.gi_code
    except AttributeError:
        return False
    try:
        if co.co_flags & 0x100:
            return True
        return _grail_code_key(co) in _ITERABLE_COROUTINE_CODES
    except Exception:
        return False


def coroutine(func):
    """Convert regular generator function to a coroutine."""

    if not callable(func):
        raise TypeError('types.coroutine() expects a callable')

    # GRAIL: isinstance, not ``func.__class__ is FunctionType``.  A nested def
    # and a def compiled to a method are two implementation classes that both
    # report as 'function'; isinstance (inspect.isfunction's test) answers True
    # for each and for nothing else.
    if (isinstance(func, FunctionType) and
        getattr(func, '__code__', None).__class__ is CodeType):

        co_flags = func.__code__.co_flags

        # Check if 'func' is a coroutine function.
        # (0x180 == CO_COROUTINE | CO_ITERABLE_COROUTINE)
        if co_flags & 0x180:
            return func

        # Check if 'func' is a generator function.
        # (0x20 == CO_GENERATOR)
        if co_flags & 0x20:
            co = func.__code__
            # GRAIL: by identity first -- for a def compiled to a method, and
            # for a closure, whose __code__ Grail cannot replace: its code
            # objects record no co_freevars, so the assignment's free-variable
            # check refuses them.
            _ITERABLE_COROUTINE_CODES.add(_grail_code_key(co))
            try:
                # 0x100 == CO_ITERABLE_COROUTINE
                func.__code__ = co.replace(co_flags=co.co_flags | 0x100)
            except (ValueError, TypeError, AttributeError):
                pass
            return func

    # The following code is primarily to support functions that
    # return generator-like objects (for instance generators
    # compiled with Cython).

    # Delay functools and _collections_abc import for speeding up types import.
    import functools
    import _collections_abc
    @functools.wraps(func)
    def wrapped(*args, **kwargs):
        coro = func(*args, **kwargs)
        if (coro.__class__ is CoroutineType or
            coro.__class__ is GeneratorType and _grail_is_iterable_coroutine(coro)):
            # 'coro' is a native coroutine object or an iterable coroutine
            return coro
        if (isinstance(coro, _collections_abc.Generator) and
            not isinstance(coro, _collections_abc.Coroutine)):
            # 'coro' is either a pure Python generator iterator, or it
            # implements collections.abc.Generator (and does not implement
            # collections.abc.Coroutine).
            return _GeneratorWrapper(coro)
        # 'coro' is either an instance of collections.abc.Coroutine or
        # some other object -- pass it through.
        return coro

    return wrapped


# CPython's own spelling: the class has no name of its own at module level,
# so types.py names it by asking for the type of a class's __dict__.
#
# This REPLACED a stub that answered the dict unchanged, on the grounds that
# "Grail's dispatch doesn't distinguish a read-only mapping from a regular
# one".  That stopped being true when the mappingproxy class was written --
# ``SomeClass.__dict__`` has been a real proxy for some time -- so the stub
# was handing back a WRITABLE dict under a name whose entire purpose is that
# it is read-only, and ``type('A', (), types.MappingProxyType({}))`` was
# accepted where CPython refuses it (test_builtin test_bad_args).
MappingProxyType = type(type.__dict__)


def _is_namespace(obj):
    # PyObject_TypeCheck: the real type, not a faked ``__class__``.
    return SimpleNamespace in type(obj).__mro__


def _fully_qualified_name(cls):
    if cls.__module__ == 'builtins':
        return cls.__qualname__
    return '%s.%s' % (cls.__module__, cls.__qualname__)


_namespaces_in_repr = set()


class SimpleNamespace:
    """A simple attribute-based namespace."""

    # CPython's Objects/namespaceobject.c, which Grail has no C for: a
    # namespace is its instance __dict__, filled from one optional mapping or
    # iterable of pairs and then from the keywords, both checked for string
    # keys as PyArg_ValidateKeywordArguments checks them.

    def __init__(self, /, *args, **kwargs):
        if len(args) > 1:
            raise TypeError('%s expected at most 1 argument, got %d'
                            % (type(self).__name__, len(args)))
        if args:
            arg = args[0]
            mapping = arg if type(arg) is dict else dict(arg)
            for key in mapping:
                if not isinstance(key, str):
                    raise TypeError('keywords must be strings')
            self.__dict__.update(mapping)
        for key in kwargs:
            if not isinstance(key, str):
                raise TypeError('keywords must be strings')
        self.__dict__.update(kwargs)

    def __repr__(self):
        # namespace_repr: the exact type reads ``namespace``, and a namespace
        # already being repr'd reads ``namespace(...)``, as Py_ReprEnter has it.
        name = 'namespace' if type(self) is SimpleNamespace else type(self).__name__
        if id(self) in _namespaces_in_repr:
            return '%s(...)' % name
        _namespaces_in_repr.add(id(self))
        try:
            namespace = self.__dict__
            pairs = []
            for key in list(namespace):
                if isinstance(key, str) and key and key in namespace:
                    pairs.append('%s=%r' % (key, namespace[key]))
        finally:
            _namespaces_in_repr.discard(id(self))
        return '%s(%s)' % (name, ', '.join(pairs))

    def __eq__(self, other):
        if _is_namespace(self) and _is_namespace(other):
            return self.__dict__ == other.__dict__
        return NotImplemented

    def __ne__(self, other):
        if _is_namespace(self) and _is_namespace(other):
            return self.__dict__ != other.__dict__
        return NotImplemented

    __hash__ = None

    def __reduce__(self):
        """Return state information for pickling"""
        return (type(self), (), self.__dict__)

    def __replace__(self, /, **changes):
        """Return a copy of the namespace object with new values for the specified attributes."""
        result = type(self)()
        if not _is_namespace(result):
            raise TypeError("expect %s type, but %s() returned '%s' object"
                            % (_fully_qualified_name(SimpleNamespace),
                               _fully_qualified_name(type(self)),
                               _fully_qualified_name(type(result))))
        result.__dict__.update(self.__dict__)
        result.__dict__.update(changes)
        return result


def new_class(name, bases=(), kwds=None, exec_body=None):
    """Create a class object dynamically using the appropriate metaclass."""
    # CPython's own (Lib/types.py): the class is built by CALLING the
    # metaclass prepare_class chose, with the class keywords, exactly as a
    # class statement calls it.  Grail used to build it with type() instead,
    # because calling a metaclass once answered an instance rather than a
    # class; it answers the class now, so ``new_class('C', (), dict(
    # metaclass=Meta))`` is a Meta instance, its __new__ and __init__ run, and
    # the keywords reach __init_subclass__ through whatever that __new__
    # passes on.
    resolved_bases = resolve_bases(bases)
    meta, ns, kwds = prepare_class(name, resolved_bases, kwds)
    if exec_body is not None:
        exec_body(ns)
    if resolved_bases is not bases:
        ns['__orig_bases__'] = bases
    return meta(name, resolved_bases, ns, **kwds)


def prepare_class(name, bases=(), kwds=None):
    """Answer ``(metaclass, namespace, kwds)`` for a dynamic class build.

    Note what this does NOT do: it never calls the metaclass, so an
    unacceptable class keyword is not an error here -- it becomes one only
    when ``new_class`` forwards it to the call.  ``test_subclassinit``
    asserts exactly that asymmetry, raising for ``new_class`` and not for
    ``prepare_class`` on the very same arguments.

    ``kwds`` is COPIED before ``metaclass`` is removed, so the caller's
    mapping is not mutated -- the copy is also what lets the same dict be
    handed to both functions in that test."""
    if kwds is None:
        kwds = {}
    else:
        kwds = dict(kwds)
    if 'metaclass' in kwds:
        meta = kwds.pop('metaclass')
    else:
        if bases:
            meta = type(bases[0])
        else:
            meta = type
    if isinstance(meta, type):
        meta = _calculate_meta(meta, bases)
    if hasattr(meta, '__prepare__'):
        ns = meta.__prepare__(name, bases, **kwds)
    else:
        ns = {}
    return (meta, ns, kwds)


def _calculate_meta(meta, bases):
    """The most derived metaclass among ``meta`` and the bases' types.

    CPython refuses when the winner is not a subclass of every candidate,
    because there is then no single metaclass that could construct the
    class."""
    winner = meta
    for base in bases:
        base_meta = type(base)
        if issubclass(winner, base_meta):
            continue
        if issubclass(base_meta, winner):
            winner = base_meta
            continue
        raise TypeError("metaclass conflict: "
                        "the metaclass of a derived class "
                        "must be a (non-strict) subclass "
                        "of the metaclasses of all its bases")
    return winner


def resolve_bases(bases):
    """PEP 560 base resolution: replace each non-class base that defines
    ``__mro_entries__`` by what that hook answers, spliced in at its
    position.  Answers ``bases`` ITSELF when nothing changed, which is the
    signal new_class uses to decide whether ``__orig_bases__`` is due."""
    new_bases = list(bases)
    updated = False
    shift = 0
    for i, base in enumerate(bases):
        if isinstance(base, type):
            continue
        if not hasattr(base, "__mro_entries__"):
            continue
        new_base = base.__mro_entries__(bases)
        updated = True
        if not isinstance(new_base, tuple):
            raise TypeError("__mro_entries__ must return a tuple")
        new_bases[i + shift:i + shift + 1] = new_base
        shift += len(new_base) - 1
    if not updated:
        return bases
    return tuple(new_bases)


def get_original_bases(cls, /):
    """Return the class's "original" bases prior to modification by `__mro_entries__`.

    Examples::

        from typing import TypeVar, Generic, NamedTuple, TypedDict

        T = TypeVar("T")
        class Foo(Generic[T]): ...
        class Bar(Foo[int], float): ...
        class Baz(list[str]): ...
        Eggs = NamedTuple("Eggs", [("a", int), ("b", str)])
        Spam = TypedDict("Spam", {"a": int, "b": str})

        assert get_original_bases(Bar) == (Foo[int], float)
        assert get_original_bases(Baz) == (list[str],)
        assert get_original_bases(Eggs) == (NamedTuple,)
        assert get_original_bases(Spam) == (TypedDict,)
        assert get_original_bases(int) == (object,)
    """
    try:
        return cls.__dict__.get("__orig_bases__", cls.__bases__)
    except AttributeError:
        raise TypeError(
            f"Expected an instance of type, not {type(cls).__name__!r}"
        ) from None


# type(None) — Grail's None is a real singleton whose class the type()
# builtin reports; downstream isinstance(x, NoneType) then behaves
# exactly like ``x is None``.
NoneType = type(None)


# ``types.GenericAlias is type(list[int])`` in CPython, and the same holds
# here: Grail's alias objects are PyGenericAlias, implemented in Smalltalk
# (src/smalltalk/Python/GenericAlias.gs), with __origin__/__args__/
# __parameters__, __call__, __eq__ and the PEP 560 __mro_entries__ behaviour.
# Spelled as type(list[int]) for the same reason EllipsisType below is spelled
# type(...): the class has no importable name of its own, and the public
# spelling IS the type of an instance.
#
# This used to be a stub class with no attributes, on the reasoning that Grail
# never materialises an alias.  That was true once and had stopped being true;
# what it broke is the OTHER way stdlib modules reach GenericAlias, which is to
# name it and call it:
#
#     __class_getitem__ = classmethod(GenericAlias)
#
# as asyncio.Queue does.  The stub happily accepted the call (it declared no
# __init__) and answered an attribute-less object, so ``asyncio.Queue[int]``
# was neither an alias nor an error -- it was a silent wrong answer, which
# test.test_asyncio.test_queues' test_generic_alias caught on __args__.  The
# stub also made ``isinstance(list[int], types.GenericAlias)`` False for a real
# alias, which is the check the same test makes next.
#
# Note that a class still has to OPT IN to real aliases (list and
# functools.partial have; dict and tuple still collapse ``dict[str, int]`` to
# dict) -- see tests/python/generic_alias.py, which pins that deviation.  This
# binding does not change subscription; it fixes the name.
GenericAlias = type(list[int])


# ``types.UnionType is type(int | str)'' in CPython, and as of 3.14 it is also
# ``typing.Union'' -- the special form and the ``|'' operator's result were
# unified into one class.  Spelled as type(int | str) for the same reason
# GenericAlias above is spelled type(list[int]).
#
# This was a stub class, on the same reasoning the GenericAlias stub was
# written under ("Grail never materialises one") and wrong in the same way:
# Grail DOES materialise unions, as PyUnionType, so
# ``isinstance(int | str, types.UnionType)'' answered False for a real union.
# That is the single thing callers use the name for -- it is how a library asks
# "is this annotation a union?" before reading __args__ -- and answering False
# sends them down the not-a-union branch with no error to show for it.
UnionType = type(int | str)


# ``types.EllipsisType is type(...)'' in CPython -- it is the public spelling of
# a type with no builtin name, not a separate class.  A stub class here made
# ``isinstance(..., types.EllipsisType)'' False, which is the one thing callers
# use it for.
EllipsisType = type(...)


# As with EllipsisType: ``types.NotImplementedType is type(NotImplemented)'' in
# CPython, and a stub class made ``isinstance(NotImplemented, ...)'' False.
NotImplementedType = type(NotImplemented)


# ``types.DynamicClassAttribute`` is the descriptor CPython's enum builds its
# member ``property`` on -- routing attribute access on a class to the
# metaclass __getattr__ while giving instances the computed value.  Grail's
# ``enum.property`` is exactly that descriptor (DynamicClassAttribute), and the
# enum machinery already treats it as a member-shadowing property, so alias it
# here rather than re-implementing.  Lets ``from types import
# DynamicClassAttribute`` resolve (test_enum test_subclass_duplicate_name_dynamic;
# django.db.models.enums imports it as ``enum_property``).
from enum import property as DynamicClassAttribute


# CPython takes CapsuleType from the C module _types, the only type the
# pure-Python fallback cannot derive from a live object. So ``types`` has it
# when _types imports and lacks it when _types is blocked, and test_types'
# test_names checks both. _types.py says why Grail keeps that split.
try:
    from _types import CapsuleType
except ImportError:
    pass


__all__ = [n for n in globals() if not n.startswith('_')]  # for pydoc
