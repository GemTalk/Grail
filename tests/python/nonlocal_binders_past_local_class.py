"""Fixture: every binder of a ``nonlocal`` name past a method-local class (#2332).

In a method of a class defined inside a function, ``nonlocal x`` names the
FUNCTION's x.  The method is compiled apart from that function, so x is no
temp of it: ``x = v'' and an import (#2233) wrote it through the class's
setter cell, but every other binder -- def, class, for, with, except, a match
capture, an unpack or chained target -- wrote a bare ``x := ...'', which did
not compile, and the whole method became a codegen-gap stub on both paths.
``except ... as x'' compiled on the IR arm, but bound a stray temp the parser
put back (ExceptHandlerAst), so the function's x kept its value where CPython
unbinds it -- in a plain nested function too, the ``plain_'' control rows.

Each case binds x from a method (``method_''), from a def nested in a method
(``nested_''), or from a plain nested function (``plain_'', the control), then
reads x in the function directly and through a closure made before the class.

NonlocalBindersPastLocalClassTestCase loads this file under each codegen path
and asserts every recorded value is EXPECTED, which is CPython 3.14's answer
(run this file directly).
"""
import asyncio
import contextlib

SEEN = []
r = {}


def summary(get):
    """x as a comparable string: unbound, a class's tag, a function's result."""
    try:
        v = get()
    except NameError as e:
        return 'unbound:' + type(e).__name__
    if isinstance(v, staticmethod):
        return 'staticmethod:' + v.__func__()
    if isinstance(v, type):
        return 'class:' + getattr(v, 'tag', v.__name__)
    if hasattr(v, '__code__'):
        res = v()
        if hasattr(res, 'send'):
            res = asyncio.run(res)
        return 'function:' + res
    if isinstance(v, type(contextlib)):
        return 'module:' + v.__name__
    return repr(v)


def record(key, fn):
    del SEEN[:]
    try:
        got = fn()
    except Exception as exc:
        got = '%s: %s' % (type(exc).__name__, exc)
    r[key] = repr(got) + (' seen ' + repr(SEEN) if SEEN else '')



def method_assign():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            x = 7
    C().m()
    return summary(lambda: x), summary(peek)


def method_assign_tuple():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            x, y = 7, 8
    C().m()
    return summary(lambda: x), summary(peek)


def method_assign_star():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            *x, y = 7, 8, 9
    C().m()
    return summary(lambda: x), summary(peek)


def method_assign_chain():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            x = y = 7
    C().m()
    return summary(lambda: x), summary(peek)


def nested_assign_chain():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                x = y = 7
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def method_augassign():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            x += 7
    C().m()
    return summary(lambda: x), summary(peek)


def method_walrus():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            (x := 7)
    C().m()
    return summary(lambda: x), summary(peek)


def method_def():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            def x():
                return "D"
    C().m()
    return summary(lambda: x), summary(peek)


def nested_def():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                def x():
                    return "D"
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def plain_def():
    x = 0

    def peek():
        return x

    def g():
        nonlocal x
        def x():
            return "D"
    g()
    return summary(lambda: x), summary(peek)


def method_async_def():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            async def x():
                return "AD"
    C().m()
    return summary(lambda: x), summary(peek)


def method_decorated_def():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            @staticmethod
            def x():
                return "SD"
    C().m()
    return summary(lambda: x), summary(peek)


def nested_decorated_def():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                @staticmethod
                def x():
                    return "SD"
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def method_class():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            class x:
                tag = "K"
    C().m()
    return summary(lambda: x), summary(peek)


def nested_class():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                class x:
                    tag = "K"
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def plain_class():
    x = 0

    def peek():
        return x

    def g():
        nonlocal x
        class x:
            tag = "K"
    g()
    return summary(lambda: x), summary(peek)


def method_for():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            for x in range(8):
                pass
    C().m()
    return summary(lambda: x), summary(peek)


def plain_for():
    x = 0

    def peek():
        return x

    def g():
        nonlocal x
        for x in range(8):
            pass
    g()
    return summary(lambda: x), summary(peek)


def method_for_tuple():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            for x, y in [(1, 2), (7, 8)]:
                pass
    C().m()
    return summary(lambda: x), summary(peek)


def nested_for_tuple():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                for x, y in [(1, 2), (7, 8)]:
                    pass
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def method_for_star():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            for *x, y in [(1, 2), (7, 8)]:
                pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_for_else():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            for x in range(8):
                pass
            else:
                x = x
    C().m()
    return summary(lambda: x), summary(peek)


def method_with():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            with contextlib.nullcontext(7) as x:
                pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_with_tuple():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            with contextlib.nullcontext((7, 8)) as (x, y):
                pass
    C().m()
    return summary(lambda: x), summary(peek)


def nested_with_tuple():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                with contextlib.nullcontext((7, 8)) as (x, y):
                    pass
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def method_with_two():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            with contextlib.nullcontext(1) as y, contextlib.nullcontext(7) as x:
                pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_except_as():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            try:
                raise KeyError(7)
            except KeyError as x:
                SEEN.append(repr(x))
    C().m()
    return summary(lambda: x), summary(peek)


def nested_except_as():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                try:
                    raise KeyError(7)
                except KeyError as x:
                    SEEN.append(repr(x))
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def plain_except_as():
    x = 0

    def peek():
        return x

    def g():
        nonlocal x
        try:
            raise KeyError(7)
        except KeyError as x:
            SEEN.append(repr(x))
    g()
    return summary(lambda: x), summary(peek)


def method_except_star():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            try:
                raise ExceptionGroup("g", [KeyError(7)])
            except* KeyError as x:
                SEEN.append(type(x).__name__)
    C().m()
    return summary(lambda: x), summary(peek)


def plain_except_star():
    x = 0

    def peek():
        return x

    def g():
        nonlocal x
        try:
            raise ExceptionGroup("g", [KeyError(7)])
        except* KeyError as x:
            SEEN.append(type(x).__name__)
    g()
    return summary(lambda: x), summary(peek)


def method_import_as():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            import os as x
    C().m()
    return summary(lambda: x), summary(peek)


def nested_import_as():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                import os as x
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def method_from_import():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            from os import sep as x
    C().m()
    return summary(lambda: x), summary(peek)


def method_del():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            del x
    C().m()
    return summary(lambda: x), summary(peek)


def method_match_capture():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            match 7:
                case x:
                    pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_match_seq():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            match [7, 8]:
                case [x, y]:
                    pass
    C().m()
    return summary(lambda: x), summary(peek)


def nested_match_seq():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            def g():
                nonlocal x
                match [7, 8]:
                    case [x, y]:
                        pass
            g()
    C().m()
    return summary(lambda: x), summary(peek)


def method_match_as():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            match 7:
                case int() as x:
                    pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_match_star():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            match [7, 8]:
                case [*x]:
                    pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_match_map():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            match {"k": 7}:
                case {"k": x}:
                    pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_match_rest():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            match {"k": 7}:
                case {**x}:
                    pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_match_or():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            match [7]:
                case [x] | (x, 0):
                    pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_match_class():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            match 7:
                case int(x):
                    pass
    C().m()
    return summary(lambda: x), summary(peek)


def method_type_alias():
    x = 0

    def peek():
        return x

    class C:
        def m(self):
            nonlocal x
            type x = int
    C().m()
    return summary(lambda: x), summary(peek)

# -- Beyond the table -------------------------------------------------------

# A decorator that is the def's own name applies the OLD binding.
def bare_decorator_is_own_name():
    def h(fn):
        return 'wrapped:' + fn.__name__

    class C:
        def m(self):
            nonlocal h

            @h
            def h():
                pass
    C().m()
    return h


# ``@p.setter'' reads the property still bound to the name.
def setter_reads_own_name():
    p = property(lambda self: 1)

    class C:
        def m(self):
            nonlocal p

            @p.setter
            def p(self, v):
                pass
    C().m()
    return type(p).__name__, p.fset.__name__


# A decorated class is bound once, decorated.
def decorated_class():
    K = None

    def deco(c):
        c.decorated = True
        return c

    class C:
        def m(self):
            nonlocal K

            @deco
            class K:
                pass
            return K.decorated
    return C().m(), K.decorated, K.__qualname__


# The class's own method reads the name it was bound to.
def class_reads_own_name():
    K = None

    class C:
        def m(self):
            nonlocal K

            class K:
                def me(self):
                    return K
            return K().me() is K
    return C().m(), K().me() is K


# ``global'' wins over an enclosing function's local of the same name.
def global_beats_enclosing_local():
    gx = 'local'

    class C:
        def m(self):
            global gx
            for gx in range(2):
                pass
    C().m()
    return gx, globals().get('gx')


# A class BODY's loop binds a class attribute, not the function's name.
def class_body_loop_binds_attribute():
    i = 'fn'

    class C:
        for i in range(2):
            pass
    return i, C.i


# A comprehension target is the comprehension's own.
def comprehension_target_is_its_own():
    x = 'fn'

    class C:
        def m(self):
            return [x for x in range(3)]
    return C().m(), x


# Read back in the method, and from a closure made there.
def read_back_in_method():
    x = 0

    class C:
        def m(self):
            nonlocal x
            for x in range(3):
                pass

            def inner():
                return x
            return x, inner()
    return C().m(), x


def generator_method():
    x = 0

    class C:
        def m(self):
            nonlocal x
            for x in range(3):
                yield x
    return list(C().m()), x


def async_method():
    x = y = 0

    class Count:
        def __init__(self):
            self.n = 0

        def __aiter__(self):
            return self

        async def __anext__(self):
            self.n += 1
            if self.n > 3:
                raise StopAsyncIteration
            return self.n

    class C:
        async def m(self):
            nonlocal x, y
            async for x in Count():
                pass
            async with contextlib.nullcontext(9) as y:
                pass
    asyncio.run(C().m())
    return x, y


def static_and_class_methods():
    x = 0

    class C:
        @staticmethod
        def m():
            nonlocal x
            for x in range(3):
                pass

        @classmethod
        def k(cls):
            nonlocal x
            with contextlib.nullcontext(5) as x:
                pass
    C.m()
    first = x
    C.k()
    return first, x


# One method binds, another reads: they share the function's variable.
def two_methods_share_it():
    x = 0

    class C:
        def a(self):
            nonlocal x

            def x():
                return 'A'

        def b(self):
            return x()
    c = C()
    c.a()
    return c.b()


# Past two classes.
def past_two_classes():
    x = 0

    class C:
        def m(self):
            class D:
                def n(self):
                    nonlocal x
                    for x in range(4):
                        pass
            D().n()
    C().m()
    return x


# A re-raise leaves the handler too, and still unbinds; the function then reads
# its own x directly, which must raise rather than answer nil.
def except_reraise_then_direct_read():
    x = 0
    seen = []

    class C:
        def m(self):
            nonlocal x
            try:
                try:
                    raise KeyError(1)
                except KeyError as x:
                    seen.append(type(x).__name__)
                    raise
            except KeyError:
                pass
    C().m()
    try:
        return seen, x
    except NameError as e:
        return seen, type(e).__name__


EXTRA_CASES = [
    bare_decorator_is_own_name, setter_reads_own_name, decorated_class,
    class_reads_own_name, global_beats_enclosing_local,
    class_body_loop_binds_attribute, comprehension_target_is_its_own,
    read_back_in_method, generator_method, async_method,
    static_and_class_methods, two_methods_share_it, past_two_classes,
    except_reraise_then_direct_read,
]


for fn in [
    method_assign,
    method_assign_tuple,
    method_assign_star,
    method_assign_chain,
    nested_assign_chain,
    method_augassign,
    method_walrus,
    method_def,
    nested_def,
    plain_def,
    method_async_def,
    method_decorated_def,
    nested_decorated_def,
    method_class,
    nested_class,
    plain_class,
    method_for,
    plain_for,
    method_for_tuple,
    nested_for_tuple,
    method_for_star,
    method_for_else,
    method_with,
    method_with_tuple,
    nested_with_tuple,
    method_with_two,
    method_except_as,
    nested_except_as,
    plain_except_as,
    method_except_star,
    plain_except_star,
    method_import_as,
    nested_import_as,
    method_from_import,
    method_del,
    method_match_capture,
    method_match_seq,
    nested_match_seq,
    method_match_as,
    method_match_star,
    method_match_map,
    method_match_rest,
    method_match_or,
    method_match_class,
    method_type_alias,
] + EXTRA_CASES:
    record(fn.__name__, fn)


EXPECTED = {
    'method_assign': "('7', '7')",
    'method_assign_tuple': "('7', '7')",
    'method_assign_star': "('[7, 8]', '[7, 8]')",
    'method_assign_chain': "('7', '7')",
    'nested_assign_chain': "('7', '7')",
    'method_augassign': "('7', '7')",
    'method_walrus': "('7', '7')",
    'method_def': "('function:D', 'function:D')",
    'nested_def': "('function:D', 'function:D')",
    'plain_def': "('function:D', 'function:D')",
    'method_async_def': "('function:AD', 'function:AD')",
    'method_decorated_def': "('staticmethod:SD', 'staticmethod:SD')",
    'nested_decorated_def': "('staticmethod:SD', 'staticmethod:SD')",
    'method_class': "('class:K', 'class:K')",
    'nested_class': "('class:K', 'class:K')",
    'plain_class': "('class:K', 'class:K')",
    'method_for': "('7', '7')",
    'plain_for': "('7', '7')",
    'method_for_tuple': "('7', '7')",
    'nested_for_tuple': "('7', '7')",
    'method_for_star': "('[7]', '[7]')",
    'method_for_else': "('7', '7')",
    'method_with': "('7', '7')",
    'method_with_tuple': "('7', '7')",
    'nested_with_tuple': "('7', '7')",
    'method_with_two': "('7', '7')",
    'method_except_as': "('unbound:NameError', 'unbound:NameError') seen ['KeyError(7)']",
    'nested_except_as': "('unbound:NameError', 'unbound:NameError') seen ['KeyError(7)']",
    'plain_except_as': "('unbound:NameError', 'unbound:NameError') seen ['KeyError(7)']",
    'method_except_star': "('unbound:NameError', 'unbound:NameError') seen ['ExceptionGroup']",
    'plain_except_star': "('unbound:NameError', 'unbound:NameError') seen ['ExceptionGroup']",
    'method_import_as': "('module:os', 'module:os')",
    'nested_import_as': "('module:os', 'module:os')",
    'method_from_import': '("\'/\'", "\'/\'")',
    'method_del': "('unbound:NameError', 'unbound:NameError')",
    'method_match_capture': "('7', '7')",
    'method_match_seq': "('7', '7')",
    'nested_match_seq': "('7', '7')",
    'method_match_as': "('7', '7')",
    'method_match_star': "('[7, 8]', '[7, 8]')",
    'method_match_map': "('7', '7')",
    'method_match_rest': '("{\'k\': 7}", "{\'k\': 7}")',
    'method_match_or': "('7', '7')",
    'method_match_class': "('7', '7')",
    'method_type_alias': "('x', 'x')",
    'bare_decorator_is_own_name': "'wrapped:h'",
    'setter_reads_own_name': "('property', 'p')",
    'decorated_class': "(True, True, 'decorated_class.<locals>.C.m.<locals>.K')",
    'class_reads_own_name': '(True, True)',
    'global_beats_enclosing_local': "('local', 1)",
    'class_body_loop_binds_attribute': "('fn', 1)",
    'comprehension_target_is_its_own': "([0, 1, 2], 'fn')",
    'read_back_in_method': '((2, 2), 2)',
    'generator_method': '([0, 1, 2], 2)',
    'async_method': '(3, 9)',
    'static_and_class_methods': '(2, 5)',
    'two_methods_share_it': "'A'",
    'past_two_classes': '3',
    'except_reraise_then_direct_read': "(['KeyError'], 'UnboundLocalError')",
}


def mismatches():
    """The rows that differ from CPython's, as 'key: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        print('%-4s %-40s %s' % ('OK' if r[k] == EXPECTED[k] else 'DIFF', k, r[k]))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('DIFF %s is not in EXPECTED' % extra)
