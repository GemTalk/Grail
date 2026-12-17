"""Helper for module_class_frames_ir.py: MODULE-LEVEL class statements whose
frames and evaluation order plan step P4.4b changes on the IR arm.  Each probe
records into R what CPython reports.

Since P4.4b a module-level class body runs in a frame of its own, named for
the class, as CPython's does (#2348): its f_back is ``<module>'' at the
``class'' line, it reads its own line, a traceback through it has an entry
for it, and a try in it catches in it.  Its header is evaluated in CPython's
__build_class__ order (#2257): the decorators, the bases, the keywords, then
the body.  The text arm (GRAIL_IR_CODEGEN=0) keeps the class body in the
module frame and evaluates the header as before (decision D3), so the
importing fixture is checked on the IR arm.
"""
import builtins
import sys
import traceback

R = {}
LOG = []


def where():
    f = sys._getframe(1)
    return (f.f_code.co_name, f.f_lineno, f.f_back.f_code.co_name, f.f_back.f_lineno)


class Framed:  # @framed
    first = where()  # @framed_first
    x = 1
    second = where()  # @framed_second
    try:
        raise ValueError
    except ValueError:
        pass
    after_try = where()  # @framed_after_try
    if x:
        in_if = where()  # @framed_in_if
    for _ in [0]:
        in_for = where()  # @framed_in_for


R['body_frame'] = (Framed.first, Framed.second, Framed.after_try, Framed.in_if, Framed.in_for)
R['module_line_after'] = sys._getframe(0).f_lineno  # @module_line_after


def tag(t):
    LOG.append(t)
    return lambda c: c


def base(t):
    LOG.append(t)
    return object


class OrderMeta(type):
    def __new__(m, n, b, ns, **kw):
        LOG.append(('meta', n))
        return super().__new__(m, n, b, ns)


def kw(t):
    LOG.append(t)
    return OrderMeta


@tag('d1')
@tag('d2')
class Ordered(base('b1'), metaclass=kw('k1')):
    LOG.append('body')


R['header_order'] = list(LOG)


class Catches:
    caught = None
    try:
        {}['missing']
    except KeyError as e:
        caught = [fs.name for fs in traceback.extract_tb(e.__traceback__)]
    with_caught = None
    try:
        with open(__file__):
            raise OSError('in with')
    except OSError as e:
        with_caught = [fs.name for fs in traceback.extract_tb(e.__traceback__)]


R['body_caught'] = (Catches.caught, Catches.with_caught)


class Comprehends:
    names = [sys._getframe(0).f_code.co_name for _ in [0]]


R['comprehension_frame'] = Comprehends.names


def deco_first_line(c):
    c.first_line = c.code.co_firstlineno
    return c


@deco_first_line  # @deco_first
class FirstLine:
    code = sys._getframe(0).f_code


R['decorated_first_line'] = FirstLine.first_line


class Outer:
    class Inner:
        frame = (sys._getframe(0).f_code.co_name, sys._getframe(0).f_back.f_code.co_name)


R['nested_frame'] = Outer.Inner.frame


class Plain:  # @plain_first
    code = sys._getframe(0).f_code


R['plain_first_line'] = Plain.code.co_firstlineno


def first_lines():
    def d(c):
        return c

    @d  # @local_deco_first
    class A:
        code = sys._getframe(0).f_code

    class B:  # @local_plain_first
        code = sys._getframe(0).f_code
    return (A.code.co_firstlineno, B.code.co_firstlineno, A.code.co_name)


R['local_first_lines'] = first_lines()


def public(names):
    return sorted(k for k in names if not k.startswith('_'))


class Namespace:
    a = 1

    def m(self):
        pass
    by_locals = public(builtins.locals())
    by_vars = public(builtins.vars())
    by_dir = [k for k in builtins.dir() if not k.startswith('_')]
    frame = sys._getframe(0)
    by_frame = public(frame.f_locals)
    values = (builtins.locals().get('a'), frame.f_locals.get('by_locals'))
    b = 2
    later = public(frame.f_locals)


R['class_body_locals'] = (Namespace.by_locals, Namespace.by_vars, Namespace.by_dir,
                          Namespace.by_frame, Namespace.values, Namespace.later)


def raises_in_body():
    class K:
        z = 0
        raise ValueError


try:
    raises_in_body()
except ValueError:
    pass


def recursive_namespace(n):
    class K:
        c = n
        inner = recursive_namespace(n - 1) if n else None
        seen = (public(builtins.locals()), c)
    return K.seen


R['recursive_class_body_locals'] = recursive_namespace(2)


def local_namespace():
    x = 5

    class K:
        b = 2

        def m(self):
            return x
        by_locals = public(builtins.locals())
        by_vars = public(builtins.vars())
        by_dir = [k for k in builtins.dir() if not k.startswith('_')]
        by_frame = public(sys._getframe(0).f_locals)
    return (K.by_locals, K.by_vars, K.by_dir, K.by_frame)


R['local_class_body_locals'] = local_namespace()


class Written:
    builtins.locals()['w'] = 3


R['class_body_locals_write'] = getattr(Written, 'w', None)
