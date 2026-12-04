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
