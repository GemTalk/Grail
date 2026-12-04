"""Helper for module_nested_classes_ir.py: class statements NESTED in a
module-level compound statement -- an if, a try (body, handler, else,
finally, except*), a with, a for or while loop (body and else) and a match
case.  Each probe records into R what CPython reports.

Since P4.4c such a class is built as a top-level one is (P4.4b): its body
runs in a frame of its own, named for the class, whose f_back is ``<module>''
at the ``class'' line (#2348); its header is evaluated in __build_class__
order (#2257); a traceback through its body has an entry for it.  In a loop
every iteration builds a new class.  The text arm (GRAIL_IR_CODEGEN=0) keeps
the class body in the module frame (decision D3 of the P4.4 design), so the
importing fixture lists what it answers there.
"""
import sys
import traceback

R = {}
LOG = []


def where():
    f = sys._getframe(1)
    return (f.f_code.co_name, f.f_lineno, f.f_back.f_code.co_name, f.f_back.f_lineno)


def tb_frames(e):
    return [(fs.name, fs.lineno) for fs in traceback.extract_tb(e.__traceback__)]


# --- if / elif / else ---
if len(sys.argv) >= 0:
    class InIf:  # @in_if
        frame = where()  # @in_if_body
else:
    class InIf:
        frame = None

if not sys.argv and False:
    pass
elif len(sys.argv) >= 0:
    class InElif:  # @in_elif
        frame = where()  # @in_elif_body

R['if'] = (InIf.frame, InElif.frame, InIf.__qualname__, InIf.__module__ == __name__)
R['module_line_after'] = sys._getframe(0).f_lineno  # @module_line_after


# --- try: body, handler, else, finally, except* ---
try:
    class InTry:  # @in_try
        frame = where()  # @in_try_body
    raise ValueError('after the class')
except ValueError:
    class InExcept:  # @in_except
        frame = where()  # @in_except_body
finally:
    class InFinally:  # @in_finally
        frame = where()  # @in_finally_body

try:
    pass
except ValueError:
    pass
else:
    class InTryElse:  # @in_try_else
        frame = where()  # @in_try_else_body

try:
    raise ExceptionGroup('g', [ValueError(1)])
except* ValueError:
    class InExceptStar:  # @in_except_star
        frame = where()  # @in_except_star_body

R['try'] = (InTry.frame, InExcept.frame, InFinally.frame, InTryElse.frame)
R['except_star_frame'] = InExceptStar.frame

try:
    raise ValueError('named')
except ValueError as err:
    class ReadsHandlerName:
        seen = str(err)
R['handler_name'] = (ReadsHandlerName.seen, 'err' in globals())


# --- an error out of a nested class body, caught at module scope ---
try:
    class BodyRaises:  # @body_raises
        x = 1
        {}['missing']  # @body_raises_raise
except KeyError as e:
    R['body_raises'] = (tb_frames(e), 'BodyRaises' in globals())


def body_helper():
    raise TypeError('helper')  # @helper_raise


try:
    class CallsHelper:  # @calls_helper
        body_helper()  # @calls_helper_call
except TypeError as e:
    R['body_calls'] = tb_frames(e)

FIN = []
try:
    try:
        class FinRaises:  # @fin_raises
            raise LookupError('fin')  # @fin_raise
    finally:
        FIN.append('finally')
except LookupError as e:
    FIN.append(tb_frames(e))
R['finally_raise'] = FIN


# --- with: a class in the body, and one whose body raises into __exit__ ---
class Ctx:
    def __init__(self):
        self.exits = []

    def __enter__(self):
        return self

    def __exit__(self, t, v, tb):
        self.exits.append((t.__name__ if t else None,
                           [(fs.name, fs.lineno) for fs in traceback.extract_tb(tb)] if tb else None))
        return True


CTX = Ctx()
with CTX:
    class InWith:  # @in_with
        frame = where()  # @in_with_body
with CTX:
    class WithRaises:  # @with_raises
        raise RuntimeError('in with')  # @with_raise
with CTX as cm:
    class ReadsWithTarget:
        same = cm is CTX
R['with'] = (InWith.frame, CTX.exits, 'WithRaises' in globals(), ReadsWithTarget.same)


# --- for: a new class every iteration, with a fresh namespace ---
MADE = []
for k in range(3):
    class InFor:  # @in_for
        index = k
        items = []
        frame = where()  # @in_for_body
    InFor.items.append(k)
    MADE.append(InFor)
R['for'] = ([c.index for c in MADE], [c.items for c in MADE], len({id(c) for c in MADE}),
            InFor is MADE[-1], MADE[0].frame, [c.__qualname__ for c in MADE])

SEEN = []
for k in range(5):
    if k == 1:
        continue
    class Loop2:
        v = k
    SEEN.append(Loop2.v)
    if k == 3:
        break
else:
    class NotReached:
        pass

for k in range(1):
    pass
else:
    class ForElse:  # @for_else
        frame = where()  # @for_else_body
R['for_break'] = (SEEN, Loop2.v, 'NotReached' in globals(), ForElse.frame)


# --- while, and its else ---
W = []
n = 0
while n < 3:
    class InWhile:  # @in_while
        count = n
        frame = where()  # @in_while_body
    W.append(InWhile)
    n += 1
else:
    class WhileElse:
        done = n
R['while'] = ([c.count for c in W], len({id(c) for c in W}), W[0].frame, WhileElse.done)


# --- match: a class in each case ---
MATCHES = []
for subject in (1, 'two', [3], None):
    match subject:
        case 1:
            class Matched:  # @match_one
                which = 'one'
                frame = where()  # @match_one_body
        case str() as s if s == 'two':
            class Matched:
                which = s
        case [x]:
            class Matched:
                which = x
        case _:
            class Matched:
                which = 'default'
    MATCHES.append((Matched.which, Matched.__qualname__))
R['match'] = (MATCHES, Matched.which)
R['match_frame'] = None
for subject in (1,):
    match subject:
        case 1:
            class MatchFrame:  # @match_frame
                frame = where()  # @match_frame_body
R['match_frame'] = MatchFrame.frame


# --- the header: decorators, bases, keywords, body, metaclass, applications ---
def tag(t):
    LOG.append(t)

    def deco(c):
        caller = sys._getframe(1)
        LOG.append(('apply', t, c.__name__, caller.f_code.co_name, caller.f_lineno))
        return c
    return deco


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


if len(sys.argv) >= 0:
    @tag('d1')  # @deco_d1
    @tag('d2')  # @deco_d2
    class Ordered(base('b1'), metaclass=kw('k1')):
        LOG.append('body')
R['header_order'] = list(LOG)

STAMPS = []


def stamp(c):
    STAMPS.append(c.__name__)
    c.stamp = len(STAMPS)
    return c


for k in range(2):
    @stamp
    class Stamped:
        pass
    STAMPS.append(Stamped.stamp)
R['decorated_in_loop'] = STAMPS


def boom(c):
    raise ValueError('boom')  # @boom_raise


try:
    if len(sys.argv) >= 0:
        @boom  # @deco_boom
        class Boomed:
            pass
except ValueError as e:
    R['decorator_raises'] = (tb_frames(e), 'Boomed' in globals())


# --- what a nested class body's frame holds ---
if len(sys.argv) >= 0:
    class Catches:
        caught = None
        try:
            {}['missing']
        except KeyError as e:
            caught = [fs.name for fs in traceback.extract_tb(e.__traceback__)]

    class Comprehends:
        names = [sys._getframe(0).f_code.co_name for _ in [0]]

    class Outer:
        class Inner:
            frame = (sys._getframe(0).f_code.co_name, sys._getframe(0).f_back.f_code.co_name)
R['body_frame_holds'] = (Catches.caught, Comprehends.names, Outer.Inner.frame,
                         Outer.Inner.__qualname__)


# --- deep: a class in an if in a for in a try ---
DEEP = []
try:
    for k in range(2):
        if k:
            class Deep:  # @deep
                frame = where()  # @deep_body
                val = k
            DEEP.append((Deep.val, Deep.frame))
finally:
    DEEP.append('done')
R['deep'] = DEEP
