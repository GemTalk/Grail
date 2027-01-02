"""Pure-Python stand-in for CPython's ``_typing`` C accelerator.

Grail vendors CPython 3.14's real ``typing.py`` byte-for-byte.  That file
opens with ``from _typing import ...``, and ``_typing`` is a C extension
module (``Modules/_typingmodule.c`` plus ``Objects/typevarobject.c``) that
Grail cannot load.  This module supplies the same ten names in Python.

**Why this is thin rather than a reimplementation of typing.**  The C types
are not self-contained: for every decision that needs to know what a *type*
is, they call back out to module-level functions in ``typing`` --
``_typevar_subst``, ``_paramspec_subst``, ``_paramspec_prepare_subst``,
``_typevartuple_prepare_subst``, ``_generic_class_getitem``,
``_generic_init_subclass``.  CPython does this so the type-checking rules
live in one place, in Python, where they can be read.  So the accelerator's
real job is only to hold attributes and route those six calls, and that is
what is written here.  The substitution rules are NOT re-derived; they are
whatever the vendored ``typing.py`` says they are.

Consequences worth knowing before editing:

* The callbacks are looked up LAZILY, inside the methods, never at import
  time.  ``typing`` imports ``_typing`` on its line 32, so at the moment
  this module executes there is no ``typing`` yet to import -- a top-level
  ``import typing`` here is a circular-import failure, not a style choice.
* ``TypeVar`` and friends here are ordinary classes, so unlike the C ones
  they are subclassable and their instances have a ``__dict__``.  Nothing
  in ``typing.py`` depends on either being false.
* PEP 695's ``class C[T]`` and ``type X[T] = ...`` are compiler features.
  Grail's parser rewrites each into a call of a hidden function that binds
  the type params, as CPython's annotation scope does, and that function
  calls the three ``_grail_*`` helpers at the foot of the TypeAliasType
  section to build them.  Nothing else in this module knows about the
  syntax.
* PEP 649's lazy annotations (``evaluate_bound`` and the other
  ``evaluate_*`` hooks) are likewise a compiler feature.  The versions here
  answer the value (evaluating a PEP 695 thunk first, if there is one),
  which is all the vendored ``typing.py`` asks of them.
"""

__all__ = [
    '_idfunc',
    'TypeVar',
    'ParamSpec',
    'TypeVarTuple',
    'ParamSpecArgs',
    'ParamSpecKwargs',
    'TypeAliasType',
    'Generic',
    'Union',
    'NoDefault',
]


def _idfunc(_, x):
    """The identity, used by ``typing`` as ``NewType.__call__``.

    Two arguments, not one: ``typing.NewType`` installs it as
    ``__call__ = _idfunc``, so it is invoked as a bound method and the
    first argument is the ``NewType`` instance itself.
    """
    return x


def _caller_module(depth):
    """The ``__name__`` of the module whose code is ``depth`` frames up.

    CPython's C type variables record where they were CREATED as their
    ``__module__`` -- ``T = TypeVar('T')`` in ``test.test_typing`` answers
    ``'test.test_typing'`` -- read from the calling frame's globals, and None
    when those globals have no ``__name__`` (code run by ``exec`` with a bare
    dict).  A class defined in this file would otherwise report ``'_typing'``
    for every one of them.
    """
    import sys
    try:
        return sys._getframe(depth + 1).f_globals.get('__name__')
    except (AttributeError, ValueError):
        return None


def _typing_module():
    """Answer the ``typing`` module, imported on demand.

    See the module docstring: ``typing`` is mid-import when this module is
    created, so this can only ever run later, from inside a method.
    """
    import typing
    return typing


def _make_union(parameters):
    """``Union[parameters]`` -- CPython's spelling of a type variable's ``|``.

    It used to build the union straight from the Smalltalk side, because
    ``Union[...]`` here was a Python shim whose subscript folded ``|`` and so
    recursed back into this.  Union IS the union type now, as in 3.14, and its
    subscript builds without ``|`` -- converting a string member to a
    ForwardRef on the way, which ``T | 'x'`` needs (TypeVarTests.test_or).
    """
    return Union[tuple(parameters)]


def _not_a_base(name):
    """``__init_subclass__`` for a type CPython implements in C without
    Py_TPFLAGS_BASETYPE -- ``class V(TypeVar)'' is refused there with
    ``type 'typing.TypeVar' is not an acceptable base type''.  Grail's
    stand-ins are ordinary Python classes, so the refusal is spelled out;
    PEP 487 runs it on the parent as the subclass is created."""
    def __init_subclass__(cls, *args, **kwargs):
        raise TypeError(f"type '{name}' is not an acceptable base type")
    return classmethod(__init_subclass__)


def _cannot_subclass_instance(obj):
    """``class W(T)'' for a type variable is CPython's ``Cannot subclass an
    instance of TypeVar'', raised from the variable's ``__mro_entries__''."""
    return f"Cannot subclass an instance of {type(obj).__name__}"


class _ImmutableType(type):
    """A C-level type's immutability (Py_TPFLAGS_IMMUTABLETYPE): setting an
    attribute on the TYPE is a TypeError, as it is on NoneType.  CPython's
    typevarobject.c gives the flag to TypeVar, ParamSpec, TypeVarTuple, their
    args and kwargs, and TypeAliasType -- not to Generic.

    The message names the type by its tp_name, which for a C type outside
    builtins carries the module: ``'_typing._ConstEvaluator'``."""

    def __setattr__(cls, name, value):
        tp_name = (cls.__qualname__ if cls.__module__ == 'builtins'
                   else f'{cls.__module__}.{cls.__qualname__}')
        raise TypeError(
            f"cannot set {name!r} attribute of immutable type {tp_name!r}")


_no_default_instance = []


class _NoDefaultType(metaclass=_ImmutableType):
    """The type of the ``NoDefault`` sentinel."""

    __slots__ = ()
    __init_subclass__ = _not_a_base('NoDefaultType')

    # The singleton lives outside the class: the type refuses attribute stores.
    def __new__(cls):
        if not _no_default_instance:
            _no_default_instance.append(object.__new__(cls))
        return _no_default_instance[0]

    def __repr__(self):
        return 'typing.NoDefault'

    def __reduce__(self):
        return 'NoDefault'


NoDefault = _NoDefaultType()


class _Common:
    """Attribute-holding behaviour shared by the three type-variable kinds.

    PEP 696 gives every one of them a default, and ``typing.py`` asks about
    it through exactly two names -- ``has_default()`` and ``__default__`` --
    so both live here rather than three times over.
    """

    def has_default(self):
        # typevar_has_default (Objects/typevarobject.c:843): a declared lazy
        # default counts without being evaluated, so ``class C[T = Undefined]``
        # defines -- typing asks while building the class's Generic base.
        lazy = self.__dict__.get('_lazy')
        if lazy is not None and '__default__' in lazy:
            return True
        return self.__default__ is not NoDefault

    def __getattr__(self, name):
        """Evaluate a PEP 695 bound, constraint tuple or default on first read.

        ``class C[T: Undefined]`` is legal: CPython evaluates the bound lazily,
        in the scope the class was written in, only when ``T.__bound__`` is
        asked for.  _grail_type_param stores the unevaluated form as a thunk
        under ``_lazy`` and leaves the attribute itself unset, so the first
        read arrives here, runs the thunk, and keeps the answer.

        Only an answer is kept (typevar_bound, Objects/typevarobject.c:542):
        the evaluate function stays, so a read that raised -- ``T:
        Undefined`` before ``Undefined`` exists -- raises again next time
        rather than finding the attribute gone, and ``evaluate_bound`` still
        answers the function after the value is cached.
        """
        lazy = self.__dict__.get('_lazy')
        if lazy is not None and name in lazy:
            value = lazy[name]()
            if name == '__constraints__':
                value = tuple(value)
            self.__dict__[name] = value
            return value
        raise AttributeError(
            f"{type(self).__name__!r} object has no attribute {name!r}")

    @property
    def evaluate_default(self):
        """PEP 649's evaluate function for the default, as an attribute
        (typevar_evaluate_default, Objects/typevarobject.c:613)."""
        return self._evaluator('__default__', lambda value: True)

    def _evaluator(self, name, is_given):
        """The evaluate function behind attribute ``name``: a PEP 695
        parameter's lazy one -- or None, when it declared no such value --
        and, for one made by calling the class, a _ConstEvaluator over the
        value given, when is_given says it was given at all.  ``TypeVar('T')``
        has a default to answer, NoDefault, but no bound; ``def f[T]()`` has
        neither, because the compiler supplied no evaluate function."""
        lazy = self.__dict__.get('_lazy')
        if lazy is not None:
            return lazy.get(name)
        value = getattr(self, name)
        return _ConstEvaluator._on(value) if is_given(value) else None

    def __or__(self, right):
        """``T | None``, PEP 604.

        CPython's ``Union[self, right]`` (see ``_make_union``).  Defining it at
        all is what makes a type variable usable on the LEFT of ``|``: Grail
        dispatches ``x | y`` on the left operand's own ``__or__``, and a type
        variable is a plain object with no builtin one.
        """
        return _make_union((self, right))

    def __ror__(self, left):
        return _make_union((left, self))

    def __copy__(self):
        return self

    def __deepcopy__(self, memo):
        return self

    def __reduce__(self):
        return self.__name__


class TypeVar(_Common, metaclass=_ImmutableType):
    """Type variable.

    Constructed either the old way, ``T = TypeVar('T')``, or by the PEP 695
    ``class C[T]`` syntax, through _grail_type_param.
    """

    __init_subclass__ = _not_a_base('typing.TypeVar')

    def __mro_entries__(self, bases):
        raise TypeError(_cannot_subclass_instance(self))

    def __init__(self, name, *constraints, bound=None, covariant=False,
                 contravariant=False, default=NoDefault, infer_variance=False):
        self.__name__ = name
        if covariant and contravariant:
            raise ValueError("Bivariant types are not supported.")
        if infer_variance and (covariant or contravariant):
            raise ValueError("Variance cannot be specified with infer_variance.")
        self.__covariant__ = bool(covariant)
        self.__contravariant__ = bool(contravariant)
        self.__infer_variance__ = bool(infer_variance)
        self.__default__ = default
        # typevarobject.c type-checks the bound and each constraint through
        # typing._type_check, which is what refuses ``bound=Optional``.
        if bound is not None:
            bound = _typing_module()._type_check(bound, "Bound must be a type.")
        if constraints and bound is not None:
            raise TypeError("Constraints cannot be combined with bound=...")
        if constraints and len(constraints) == 1:
            raise TypeError("A single constraint is not allowed")
        _tc = _typing_module()._type_check
        self.__constraints__ = tuple(
            _tc(c, "TypeVar(name, constraint, ...): constraints must be types.")
            for c in constraints)
        self.__bound__ = bound
        self.__module__ = _caller_module(1)

    def __typing_subst__(self, arg):
        return _typing_module()._typevar_subst(self, arg)

    def __typing_prepare_subst__(self, alias, args):
        # typevarobject.c's typevar_typing_prepare_subst: a TypeVar with no
        # argument of its own takes its default, when it has one.
        params = alias.__parameters__
        i = params.index(self)
        if i < len(args):
            return args
        if i == len(args) and self.has_default():
            return (*args, self.__default__)
        raise TypeError(
            f"Too few arguments for {alias!r}; actual {len(args)}, "
            f"expected at least {i + 1}")

    @property
    def evaluate_bound(self):
        """typevar_evaluate_bound (Objects/typevarobject.c:587)."""
        return self._evaluator('__bound__', lambda bound: bound is not None)

    @property
    def evaluate_constraints(self):
        """typevar_evaluate_constraints (Objects/typevarobject.c:600)."""
        return self._evaluator('__constraints__', bool)

    def __repr__(self):
        if self.__covariant__:
            prefix = '+'
        elif self.__contravariant__:
            prefix = '-'
        elif self.__infer_variance__:
            prefix = ''
        else:
            prefix = '~'
        return prefix + self.__name__



class ParamSpecArgs(metaclass=_ImmutableType):
    """The args for a ParamSpec object -- ``P.args``."""

    __init_subclass__ = _not_a_base('typing.ParamSpecArgs')

    def __mro_entries__(self, bases):
        raise TypeError(_cannot_subclass_instance(self))

    def __init__(self, origin):
        self.__origin__ = origin

    def __repr__(self):
        return f"{self.__origin__.__name__}.args"

    def __eq__(self, other):
        if not isinstance(other, ParamSpecArgs):
            return NotImplemented
        return self.__origin__ == other.__origin__

    def __hash__(self):
        return hash(('args', id(self.__origin__)))


class ParamSpecKwargs(metaclass=_ImmutableType):
    """The kwargs for a ParamSpec object -- ``P.kwargs``."""

    __init_subclass__ = _not_a_base('typing.ParamSpecKwargs')

    def __mro_entries__(self, bases):
        raise TypeError(_cannot_subclass_instance(self))

    def __init__(self, origin):
        self.__origin__ = origin

    def __repr__(self):
        return f"{self.__origin__.__name__}.kwargs"

    def __eq__(self, other):
        if not isinstance(other, ParamSpecKwargs):
            return NotImplemented
        return self.__origin__ == other.__origin__

    def __hash__(self):
        return hash(('kwargs', id(self.__origin__)))


class ParamSpec(_Common, metaclass=_ImmutableType):
    """Parameter specification variable (PEP 612)."""

    __init_subclass__ = _not_a_base('typing.ParamSpec')

    def __mro_entries__(self, bases):
        raise TypeError(_cannot_subclass_instance(self))

    def __init__(self, name, *, bound=None, covariant=False,
                 contravariant=False, default=NoDefault, infer_variance=False):
        self.__name__ = name
        self.__covariant__ = bool(covariant)
        self.__contravariant__ = bool(contravariant)
        self.__infer_variance__ = bool(infer_variance)
        self.__default__ = default
        # gh-151955 (3.14.8): ParamSpec stores its bound as given -- a list, a
        # tuple, a string or any object -- with no _type_check.  TypeVar's
        # bound is still checked.
        self.__bound__ = bound
        self.__module__ = _caller_module(1)

    @property
    def args(self):
        return ParamSpecArgs(self)

    @property
    def kwargs(self):
        return ParamSpecKwargs(self)

    def __typing_subst__(self, arg):
        return _typing_module()._paramspec_subst(self, arg)

    def __typing_prepare_subst__(self, alias, args):
        return _typing_module()._paramspec_prepare_subst(self, alias, args)

    def __repr__(self):
        # infer_variance drops the prefix, as for TypeVar: it is how every PEP
        # 695 ``**P'' is minted, and CPython prints it as a bare ``P''.
        if self.__covariant__:
            prefix = '+'
        elif self.__contravariant__:
            prefix = '-'
        elif self.__infer_variance__:
            prefix = ''
        else:
            prefix = '~'
        return prefix + self.__name__



class TypeVarTuple(_Common, metaclass=_ImmutableType):
    """Type variable tuple (PEP 646)."""

    __init_subclass__ = _not_a_base('typing.TypeVarTuple')

    def __mro_entries__(self, bases):
        raise TypeError(_cannot_subclass_instance(self))

    def __init__(self, name, *, default=NoDefault):
        self.__name__ = name
        self.__default__ = default
        self.__module__ = _caller_module(1)

    def __iter__(self):
        yield _typing_module().Unpack[self]

    def __typing_subst__(self, arg):
        raise TypeError("Substitution of bare TypeVarTuple is not supported")

    def __typing_prepare_subst__(self, alias, args):
        return _typing_module()._typevartuple_prepare_subst(self, alias, args)

    def __repr__(self):
        return self.__name__


class TypeAliasType(metaclass=_ImmutableType):
    """Type alias (PEP 695).

    Built either by an explicit call -- which is what ``typing_extensions``
    does -- or by the ``type X[T] = ...`` statement, which the parser rewrites
    into a call of ``_grail_type_alias`` (see PythonParser >>
    ___rewriteTypeParamStatement___).  The statement's value is LAZY: it is
    evaluated on the first read of ``__value__``, which is what lets an alias
    name something defined later, or itself.  An explicit call passes the
    value itself, so there is nothing left to evaluate.
    """

    def __init__(self, name, value, *, type_params=()):
        if not isinstance(name, str):
            raise TypeError("TypeAliasType.__new__() argument 'name' must be "
                            f"str, not {type(name).__name__}")
        if not isinstance(type_params, tuple):
            raise TypeError("type_params must be a tuple")
        default_seen = False
        for p in type_params:
            if not isinstance(p, (TypeVar, ParamSpec, TypeVarTuple)):
                raise TypeError(f"Expected a type param, got {p!r}")
            # typealias_check_type_params (Objects/typevarobject.c:1957).
            if p.has_default():
                default_seen = True
            elif default_seen:
                raise TypeError(f"non-default type parameter '{p!r}' "
                                "follows default type parameter")
        self.__name__ = name
        self.__value__ = value
        self.__type_params__ = type_params
        self.__module__ = _caller_module(1)

    def __getattr__(self, name):
        # The lazy value of a ``type`` statement: see _grail_type_alias.
        # The function stays, as compute_value does (typealias_get_value,
        # Objects/typevarobject.c:1870): a read that raised retries, and
        # evaluate_value answers it.
        if name == '__value__':
            thunk = self.__dict__.get('_value_thunk')
            if thunk is not None:
                value = thunk()
                self.__dict__['__value__'] = value
                return value
        raise AttributeError(
            f"'typing.TypeAliasType' object has no attribute {name!r}")

    @property
    def __parameters__(self):
        # The type params with each TypeVarTuple unpacked, as CPython's
        # typealias_parameters builds it -- ``type A[*Ts] = ...`` has
        # __parameters__ ``(*Ts,)``, not ``(Ts,)``.
        return tuple(_typing_module().Unpack[p] if isinstance(p, TypeVarTuple)
                     else p for p in self.__type_params__)

    @property
    def evaluate_value(self):
        """typealias_evaluate_value (Objects/typevarobject.c:1903): the
        ``type`` statement's lazy function, or one answering the value an
        explicit call gave."""
        thunk = self.__dict__.get('_value_thunk')
        return thunk if thunk is not None else _ConstEvaluator._on(self.__value__)

    def __repr__(self):
        return self.__name__

    def __reduce__(self):
        return self.__name__

    def __iter__(self):
        # unpack_iter, the alias's tp_iter (Objects/typevarobject.c:2164):
        # ``*Alias`` is Unpack[Alias].
        yield _typing_module().Unpack[self]

    def __getitem__(self, args):
        if not self.__type_params__:
            raise TypeError("Only generic type aliases are subscriptable")
        import types
        return types.GenericAlias(self, args if isinstance(args, tuple)
                                  else (args,))

    def __init_subclass__(cls, *args, **kwargs):
        raise TypeError(
            "type 'typing.TypeAliasType' is not an acceptable base type")

    def __or__(self, right):
        return _make_union((self, right))

    def __ror__(self, left):
        return _make_union((left, self))


def _evaluate_function(name, thunk, module):
    """A PEP 695 lazy value as CPython's compiler makes it: a function named
    after what declared it, in the declaring module, of one positional-only
    ``format`` defaulting to VALUE, that answers the two VALUE formats and
    raises NotImplementedError for any other (Python/codegen.c:676), leaving
    those to annotationlib.  thunk is the zero-argument callable over the
    declaring scope -- the parser's lambda, or the block a plain ``type``
    statement compiles to.

    CPython's evaluate function is the frame a lazy value raises from, named
    for the parameter or alias: after ``class Z[T: boom()]``, reading
    ``Z.__type_params__[0].__bound__`` reports ``T`` and ``boom`` below the
    reader (#2442).  Grail's is three Python functions -- the ``__getattr__``
    hook, this wrapper and the thunk -- so the first two are frames Grail
    hides (_hide_lazy_frames) and the thunk's code is renamed for its frame
    (_name_frame): one frame per value, as in CPython."""
    def evaluate(format=1, /):
        if format > 2:
            raise NotImplementedError
        return thunk()
    evaluate.__name__ = evaluate.__qualname__ = name
    evaluate.__module__ = module
    _hide_lazy_frames(evaluate)
    _name_frame(thunk, name)
    return evaluate


def _hide_lazy_frames(evaluate):
    """Leave the frames of ``evaluate`` and of the ``__getattr__`` hooks out
    of tracebacks and of the live frame chain, as CPython has none for the C
    they stand in for (grail._hide_frame).  Registered per session, so it is
    done here, where every lazy value is made, and not once in the module
    body: a session can bind this module without running it."""
    import grail
    grail._hide_frame(evaluate.__code__)
    grail._hide_frame(_Common.__getattr__.__code__)
    grail._hide_frame(TypeAliasType.__getattr__.__code__)


def _name_frame(thunk, name):
    """Name the frames of ``thunk`` -- the parser's ``lambda:`` over a lazy
    PEP 695 value, a code object of its own for each value written -- for the
    parameter or alias it computes (BaseException class >>
    ___codeNamingFrameOfBlock___:).  A thunk with no code of its own is left
    as it is."""
    try:
        code = thunk.__code__
    except AttributeError:
        return
    if getattr(code, '___grailNamesFrame___', None) is True:
        return
    code.co_name = name
    code.co_qualname = name
    code.___grailNamesFrame___ = True



def _type_repr(value):
    """typevarobject.c's _Py_typing_type_repr: how a _ConstEvaluator spells
    a value for the STRING format."""
    if value is ...:
        return '...'
    if value is type(None):
        return 'None'
    if hasattr(value, '__origin__') and hasattr(value, '__args__'):
        return repr(value)
    qualname = getattr(value, '__qualname__', None)
    module = getattr(value, '__module__', None) if qualname is not None else None
    if module is None:
        return repr(value)
    if module == 'builtins':
        return str(qualname)
    return f'{module}.{qualname}'


class _ConstEvaluator(metaclass=_ImmutableType):
    """The evaluate function of a value given outright -- typevarobject.c's
    constevaluator, ``TypeVar('T', bound=int).evaluate_bound``.  Python
    cannot create one; _on is how this module does."""

    __slots__ = ('_value',)
    __init_subclass__ = _not_a_base('_typing._ConstEvaluator')

    def __new__(cls, *args, **kwargs):
        raise TypeError("cannot create '_typing._ConstEvaluator' instances")

    @classmethod
    def _on(cls, value):
        evaluator = object.__new__(cls)
        evaluator._value = value
        return evaluator

    def __call__(self, *args, **kwargs):
        """constevaluator_call (Objects/typevarobject.c:171): the value for
        every format but STRING, which spells it -- a tuple element by
        element."""
        if kwargs:
            raise TypeError("constevaluator.__call__() takes no keyword arguments")
        if len(args) != 1:
            raise TypeError("constevaluator.__call__() takes exactly one "
                            f"argument ({len(args)} given)")
        import operator
        format = operator.index(args[0])
        if format != 4:
            return self._value
        if isinstance(self._value, tuple):
            return '(' + ', '.join(_type_repr(item) for item in self._value) + ')'
        return _type_repr(self._value)

    def __repr__(self):
        return f'<constevaluator {self._value!r}>'


def _grail_type_alias(name, value_thunk, type_params):
    """``type name[type_params] = value``, with the value left unevaluated.

    The parser rewrites the statement into a call of this function from a
    hidden ``___generic_parameters_of_<name>___`` function that binds the type
    params (see PythonParser >> ___rewriteTypeParamStatement___).  value_thunk
    is a lambda over that function's scope, so the value sees every type
    param and is not evaluated until ``__value__`` is read.
    """
    alias = TypeAliasType.__new__(TypeAliasType)
    alias.__name__ = name
    alias.__type_params__ = tuple(type_params)
    alias.__module__ = _caller_module(1)
    alias._value_thunk = _evaluate_function(name, value_thunk, alias.__module__)
    return alias


def _grail_type_param(kind, name, bound=None, constraints=None, default=None):
    """One PEP 695 type parameter: ``T``, ``T: bound``, ``T: (A, B)``,
    ``*Ts``, ``**P``, each optionally ``= default``.

    kind is 0 for a TypeVar, 1 for a TypeVarTuple, 2 for a ParamSpec.  bound,
    constraints and default are zero-argument lambdas, or None when absent:
    CPython evaluates all three lazily, in the scope that declared the
    parameter (see _Common.__getattr__).  A parameter made this way infers its
    variance, as CPython's does.
    """
    # CPython's typevarobject.c makes these with ``__module__`` 'typing', not
    # the declaring module: the intrinsic runs with no Python caller of its own.
    module = 'typing'
    declaring_module = _caller_module(1)
    if kind == 1:
        param = TypeVarTuple(name)
    elif kind == 2:
        param = ParamSpec(name, infer_variance=True)
    else:
        param = TypeVar(name, infer_variance=True)
    # Always set, even empty: it is what marks a parameter the compiler made,
    # whose evaluate_* is None for a value it did not declare.
    lazy = {}
    if bound is not None:
        lazy['__bound__'] = _evaluate_function(name, bound, declaring_module)
        del param.__bound__
    if constraints is not None:
        lazy['__constraints__'] = _evaluate_function(name, constraints, declaring_module)
        del param.__constraints__
    if default is not None:
        lazy['__default__'] = _evaluate_function(name, default, declaring_module)
        del param.__default__
    param._lazy = lazy
    param.__module__ = module
    return param


def _grail_generic_base(type_params):
    """The ``Generic[...]`` base CPython's compiler appends to ``class C[T]``.

    ``_Py_subscript_generic`` builds it as ``typing._GenericAlias(Generic,
    params)`` directly -- not through ``Generic.__class_getitem__``, which
    would refuse a bare TypeVarTuple -- after unpacking each TypeVarTuple.
    """
    typing = _typing_module()
    params = tuple(typing.Unpack[p] if isinstance(p, TypeVarTuple) else p
                   for p in type_params)
    return typing._GenericAlias(Generic, params)



class Generic:
    """Abstract base class for generic types.

    Both hooks are one line each: the parameterisation and subclass rules
    live in ``typing``, and this only routes to them.  See the module
    docstring.

    ``__slots__ = ()``, as CPython's C type has, so a slotted subclass is
    strict: ``class C(Generic[T]): __slots__ = ('potato',)`` refuses
    ``c.tomato``.  It once went without, because Grail's slot strictness then
    stripped ``__dict__`` from a subclass that declared no slots of its own
    (urllib3's ``RecentlyUsedContainer(Generic[K, V], MutableMapping[K, V])``,
    which sets ``self._d`` in ``__init__``); that is no longer so -- a class
    without ``__slots__`` keeps its ``__dict__`` whatever its bases declare.
    """

    __slots__ = ()
    _is_protocol = False

    def __class_getitem__(cls, args):
        return _typing_module()._generic_class_getitem(cls, args)

    def __init_subclass__(cls, *args, **kwargs):
        return _typing_module()._generic_init_subclass(cls, *args, **kwargs)


# ``typing.Union`` IS the union type in 3.14 -- ``int | str`` and
# ``Union[int, str]`` build one kind of object, and ``isinstance(t, Union)`` is
# how typing.py asks whether it has one.  Grail's union type is the Smalltalk
# PyUnionType, which reports itself as ``typing.Union``; this used to be a
# Python class faking that identity with a metaclass's instance and subclass
# checks, and pickling a union found it out ("typing.Union is a different
# object").
Union = type(int | str)


# The C types report themselves as typing's -- ``typing.Generic[~T]'',
# ``<class 'typing.TypeVar'>'' -- because that is where they are published.
# Classes defined in this file would otherwise print as ``_typing.Generic``.
for _cls in (TypeVar, ParamSpec, TypeVarTuple, ParamSpecArgs, ParamSpecKwargs,
             TypeAliasType, Generic, _NoDefaultType):
    type.__setattr__(_cls, '__module__', 'typing')  # _ImmutableType refuses a plain store
del _cls
