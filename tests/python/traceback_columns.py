# Fixture for TracebackColumnsTestCase: the source text that a traceback's
# columns pick out, for errors raised in places that used to have no columns or
# the wrong ones -- a generator's own frame (#3171), the target of an unpacking
# (#1583, #2359), ``del'' of a name (#2359) and star arguments.
#
# EXPECTED is CPython 3.14.8's.
import sys
import traceback


def f(*a, **k):
    return 1


class C:
    def m(self, *a, **k):
        return 1


c = C()


class PairsThenBreak:
    """Yields a pair twice, then __next__ raises."""

    def __init__(self):
        self.n = 0

    def __iter__(self):
        return self

    def __next__(self):
        self.n += 1
        if self.n > 2:
            raise ValueError('step')
        return self.n, self.n


# --- a generator's frame

def gen_yields_error():
    yield 1 / 0


def gen_body(x):
    for i in x:
        yield i.foo


def gen_after_send():
    x = yield 1
    y = x + None


def gen_deep():
    yield 1
    total = 3
    yield from gen_body([total])


async def coroutine():
    a = 1
    await a


def run_yields_error():
    list(gen_yields_error())


def run_body():
    list(gen_body([1]))


def run_after_send():
    g = gen_after_send()
    next(g)
    g.send(4)


def run_deep():
    list(gen_deep())


def run_genexp():
    list(1 / x for x in [1, 0])


def run_coroutine():
    coroutine().send(None)


# --- the target of an unpacking

def for_target():
    for k, v in [(1, 2), (3,)]:
        pass


def for_target_not_iterable():
    for k, v in [1]:
        pass


def for_target_star():
    for k, v, *w in [(1, 2), (3,)]:
        pass


def for_target_nested():
    for k, (v, w) in [(1, (2, 3)), (3, (4,))]:
        pass


def for_step():
    for k, v in PairsThenBreak():
        pass


def assign_many():
    a, b = 1, 2, 3


def assign_few():
    a, b = (1,)


def assign_nested():
    (a, b), d = (1, 2, 3), 4


def assign_second():
    z = a, b = 1, 2, 3


def assign_not_iterable():
    [a, b] = 3


def comprehension_target():
    return [k for k, v in [(1, 2, 3)]]


# --- del of a name

def del_name():
    del undefined_name


def del_second():
    a = 1
    del a, a


# --- star arguments and displays

def call_star():
    f(*3)


def call_star_after():
    f(1, *3)


def call_kwargs():
    f(**3)


def call_kwargs_after():
    f(1, x=2, **3)


def method_star():
    c.m(*3)


def method_kwargs():
    c.m(1, **3)


def call_two_stars():
    f(*[1], *3, **{})


def call_repeated_keyword():
    f(x=1, **{'x': 2})


def call_class():
    C(*3)


def call_builtin():
    print(1, *3)


def call_inside():
    x = f(*3) + 1


def call_operand():
    f(*(1 / 0,))


def call_key():
    f(**{1: 2})


def list_star():
    return [*3]


def list_star_middle():
    return [1, *[2], *3, 4]


def dict_star():
    return {**3}


def set_star():
    return {*3}


def tuple_star():
    return (1, *3)


def subscript_star():
    return LINES[*3]


def dict_key():
    return {**{}, 1: 2, []: 3}


def set_element():
    return {1, []}


CASES = [
    run_yields_error, run_body, run_after_send, run_deep, run_genexp,
    run_coroutine, for_target, for_target_not_iterable, for_target_star,
    for_target_nested, for_step, assign_many, assign_few, assign_nested,
    assign_second, assign_not_iterable, comprehension_target, del_name,
    del_second, call_star, call_star_after, call_kwargs, call_kwargs_after,
    method_star, method_kwargs, call_two_stars, call_repeated_keyword,
    call_class, call_builtin, call_inside, call_operand, call_key, list_star,
    list_star_middle, dict_star, set_star, tuple_star, subscript_star,
    dict_key, set_element,
]

with open(__file__, encoding='utf-8') as source:
    LINES = source.read().split('\n')


def blamed(frame):
    """'name: the source text the frame's columns pick out'."""
    if frame.colno is None or frame.lineno != frame.end_lineno:
        return '%s: no columns' % frame.name
    line = LINES[frame.lineno - 1]
    return '%s: %s' % (frame.name, line[frame.colno:frame.end_colno])


r = {}
for case in CASES:
    try:
        case()
    except Exception as e:
        frames = traceback.extract_tb(e.__traceback__)[1:]
        r[case.__name__] = [type(e).__name__] + [
            blamed(x) for x in frames if x.name != '__next__']
    else:
        r[case.__name__] = 'no error'

EXPECTED = {
    'run_yields_error': ['ZeroDivisionError', 'run_yields_error: list(gen_yields_error())', 'gen_yields_error: 1 / 0'],
    'run_body': ['AttributeError', 'run_body: list(gen_body([1]))', 'gen_body: i.foo'],
    'run_after_send': ['TypeError', 'run_after_send: g.send(4)', 'gen_after_send: x + None'],
    'run_deep': ['AttributeError', 'run_deep: list(gen_deep())', 'gen_deep: yield from gen_body([total])', 'gen_body: i.foo'],
    'run_genexp': ['ZeroDivisionError', 'run_genexp: list(1 / x for x in [1, 0])', '<genexpr>: 1 / x'],
    'run_coroutine': ['TypeError', 'run_coroutine: coroutine().send(None)', 'coroutine: await a'],
    'for_target': ['ValueError', 'for_target: k, v'],
    'for_target_not_iterable': ['TypeError', 'for_target_not_iterable: k, v'],
    'for_target_star': ['ValueError', 'for_target_star: k, v, *w'],
    'for_target_nested': ['ValueError', 'for_target_nested: (v, w)'],
    'for_step': ['ValueError', 'for_step: PairsThenBreak()'],
    'assign_many': ['ValueError', 'assign_many: a, b'],
    'assign_few': ['ValueError', 'assign_few: a, b'],
    'assign_nested': ['ValueError', 'assign_nested: (a, b)'],
    'assign_second': ['ValueError', 'assign_second: a, b'],
    'assign_not_iterable': ['TypeError', 'assign_not_iterable: [a, b]'],
    'comprehension_target': ['ValueError', 'comprehension_target: k, v'],
    'del_name': ['UnboundLocalError', 'del_name: undefined_name'],
    'del_second': ['UnboundLocalError', 'del_second: a'],
    'call_star': ['TypeError', 'call_star: f(*3)'],
    'call_star_after': ['TypeError', 'call_star_after: f(1, *3)'],
    'call_kwargs': ['TypeError', 'call_kwargs: f(**3)'],
    'call_kwargs_after': ['TypeError', 'call_kwargs_after: f(1, x=2, **3)'],
    'method_star': ['TypeError', 'method_star: c.m(*3)'],
    'method_kwargs': ['TypeError', 'method_kwargs: c.m(1, **3)'],
    'call_two_stars': ['TypeError', 'call_two_stars: f(*[1], *3, **{})'],
    'call_repeated_keyword': ['TypeError', "call_repeated_keyword: f(x=1, **{'x': 2})"],
    'call_class': ['TypeError', 'call_class: C(*3)'],
    'call_builtin': ['TypeError', 'call_builtin: print(1, *3)'],
    'call_inside': ['TypeError', 'call_inside: f(*3)'],
    'call_operand': ['ZeroDivisionError', 'call_operand: 1 / 0'],
    'call_key': ['TypeError', 'call_key: f(**{1: 2})'],
    'list_star': ['TypeError', 'list_star: [*3]'],
    'list_star_middle': ['TypeError', 'list_star_middle: [1, *[2], *3, 4]'],
    'dict_star': ['TypeError', 'dict_star: {**3}'],
    'set_star': ['TypeError', 'set_star: {*3}'],
    'tuple_star': ['TypeError', 'tuple_star: (1, *3)'],
    'subscript_star': ['TypeError', 'subscript_star: *3'],
    'dict_key': ['TypeError', 'dict_key: {**{}, 1: 2, []: 3}'],
    'set_element': ['TypeError', 'set_element: {1, []}'],
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))
