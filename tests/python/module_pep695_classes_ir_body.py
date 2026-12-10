"""Body for module_pep695_classes_ir.py: PEP 695 generic CLASS statements, and
generic type aliases, at the top of a module body.  The parser rewrites each
into a scope function, an assignment and a del (PythonParser >>
___rewriteTypeParamStatement___); plan step P4.4e builds all three through
IR.  Each check records what the class statement made, for the driver to
compare with CPython 3.14's answer."""
import sys
import typing
from dataclasses import dataclass

R = {}
EVALS = []


def note(tag, value):
    EVALS.append(tag)
    return value


def attempt(fn):
    try:
        return fn()
    except Exception as e:
        return (type(e).__name__, str(e))


class Base:
    def f(self):
        return 'Base'


# --- the class, its parameters and its generic base --------------------------
class Plain[T]:
    def get(self, x: T) -> T:
        return x


R['plain'] = (Plain.__name__, Plain.__qualname__, Plain.__module__,
              [t.__name__ for t in Plain.__type_params__],
              [repr(b) for b in Plain.__orig_bases__], [b.__name__ for b in Plain.__bases__],
              Plain[int].__origin__ is Plain, Plain().get(3),
              Plain.get.__qualname__, Plain.get.__module__)


class Sub(Plain[int]):
    pass


R['subclass'] = ([repr(b) for b in Sub.__orig_bases__], Sub.__type_params__,
                 type('Z', (Plain,), {}).__type_params__)
# The scope function and the parameters are not module globals.
R['names_after'] = (sorted(k for k in globals() if 'generic' in k), 'T' in globals())


# --- kinds of parameter: bound, constraints, defaults, *Ts, **P ---------------
class Many[T: int, U: (str, bytes) = str, *Ts = *tuple[int]]:
    pass


class Spec[**P = [int]]:
    pass


class Dflt[T, U = list[T]]:
    pass


_tp = Many.__type_params__
R['kinds'] = ([type(t).__name__ for t in _tp], _tp[0].__bound__ is int, _tp[1].__constraints__,
              _tp[1].__default__ is str, _tp[0].has_default(),
              type(Spec.__type_params__[0]).__name__, Spec.__type_params__[0].__default__,
              repr(Dflt.__type_params__[1].__default__))


# --- bounds are evaluated lazily, on first read --------------------------------
class Lazy[T: note('bound', int)]:
    pass


R['lazy'] = (list(EVALS), Lazy.__type_params__[0].__bound__ is int, list(EVALS))


class Forward[T: LaterDefined]:
    pass


class LaterDefined:
    pass


R['lazy_forward'] = Forward.__type_params__[0].__bound__ is LaterDefined


# --- names: the body and its methods see T; globals are the module's -----------
gx = 'module_gx'


class Res[T]:
    ATTR = T
    GX = gx

    def m(self):
        return T

    def n(self):
        return (lambda: T)()

    def me(self):
        return Res


R['resolution'] = (Res.ATTR is Res.__type_params__[0], Res().m() is Res.__type_params__[0],
                   Res().n() is Res.__type_params__[0], Res.GX, Res().me() is Res,
                   Res.n.__qualname__)


class Stores[T]:
    global gstored
    gstored = 'stored'


R['global_store'] = globals().get('gstored')


class Private[__T]:
    def m(self):
        return __T


R['mangled'] = (Private.__type_params__[0].__name__, Private().m() is Private.__type_params__[0])


class Annotated[T]:
    x: T
    y: list[T]


R['annotations'] = [(k, repr(v)) for k, v in Annotated.__annotations__.items()]


class Outer[T]:
    class Inner:
        def q(self):
            return T


R['nested'] = (Outer.Inner.__qualname__, Outer.Inner().q() is Outer.__type_params__[0])


class WithGenericMethod[T]:
    def m[U](self, u: U) -> T:
        return u


R['generic_method'] = ([t.__name__ for t in WithGenericMethod.m.__type_params__],
                       WithGenericMethod().m(4), WithGenericMethod.m.__qualname__)


# --- the __class__ cell and super() --------------------------------------------
class Sup[T](Base):
    def f(self):
        return 'Sup>' + super().f()

    def cls(self):
        return __class__


class Stranger:
    pass


R['super'] = (Sup().f(), Sup().cls() is Sup, attempt(lambda: Sup.f(Stranger())))


class Later[T](Base):
    def f(self):
        return 'Later>' + super().f()

    def cls(self):
        return __class__


LaterSaved = Later
Later = 42
R['rebound_later'] = (LaterSaved().f(), LaterSaved().cls() is LaterSaved)


# --- decorators: made first, applied bottom-up, from <module> at their line ----
ORDER = []


def deco(tag):
    ORDER.append('make ' + tag)

    def d(cls):
        ORDER.append('apply ' + tag)
        cls.tag = getattr(cls, 'tag', '') + tag
        return cls
    return d


@deco('outer')
@deco('inner')
class Decorated[T](note('base', Base)):
    ORDER.append('body')


R['decorated'] = (ORDER, Decorated.tag, Decorated.__type_params__[0].__name__)


def wrap(cls):
    class W:
        wrapped = cls
    return W


@wrap
class Wrapped[T](Base):
    def f(self):
        return 'Wrapped>' + super().f()

    def cls(self):
        return __class__


R['decorated_wrapper'] = (Wrapped.__name__, Wrapped.wrapped.__name__, Wrapped.wrapped().f(),
                          Wrapped.wrapped().cls() is Wrapped.wrapped)


def where(cls):
    cls.where = (sys._getframe(1).f_code.co_name, sys._getframe(1).f_lineno)
    return cls


@where  # @where_deco
class Where[T]:
    pass


R['decorator_frame'] = Where.where


# --- the class body's frame ------------------------------------------------------
class FrameProbe[T]:  # @frame_probe
    BACK = [(sys._getframe(i).f_code.co_name, sys._getframe(i).f_lineno) for i in range(3)]  # @frame_probe_body


R['body_frames'] = FrameProbe.BACK

if True:
    class InIf[T]:
        BACK = [sys._getframe(i).f_code.co_name for i in range(3)]


def local_frames():
    class Local[T]:
        BACK = [sys._getframe(i).f_code.co_name for i in range(3)]
    return Local.BACK, Local.__qualname__


R['in_if_frames'] = (InIf.BACK, InIf.__qualname__)
R['method_local_frames'] = local_frames()


# --- NamedTuple, Protocol, a metaclass with keywords, a dataclass -------------
class NT[T](typing.NamedTuple):
    x: T


R['namedtuple'] = (NT(1).x, [getattr(b, '__name__', repr(b)) for b in NT.__orig_bases__])


class Proto[T](typing.Protocol):
    def m(self) -> T: ...


R['protocol'] = ([repr(b) for b in Proto.__orig_bases__], Proto._is_protocol)


class Meta(type):
    def __new__(m, name, bases, ns, **kw):
        ns['meta_kw'] = kw
        return super().__new__(m, name, bases, ns)


class WithMeta[T](metaclass=Meta, flag=1):
    pass


R['metaclass'] = (type(WithMeta).__name__, WithMeta.meta_kw,
                  [repr(b) for b in WithMeta.__orig_bases__])


@dataclass
class DC[T]:
    x: T

    def cls(self):
        return __class__


R['dataclass'] = (repr(DC(1)), DC(1).cls() is DC)


# --- generic type aliases (the same three statements) ---------------------------
type Alias[T] = list[T]
type Pair[K, V: int] = dict[K, V]


R['alias'] = (type(Alias).__name__, Alias.__name__, [t.__name__ for t in Alias.__type_params__],
              repr(Alias.__value__), repr(Pair[str, int]), Pair.__type_params__[1].__bound__ is int,
              Alias.__module__)
