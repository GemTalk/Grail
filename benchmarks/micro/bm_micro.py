"""Single Python operations, timed one by one: where Grail spends its time.

pyperformance says how far Grail is from CPython; this says why.  Each
``op_*`` function times ``loops`` passes of a body that repeats one operation
ten times (inner_loops=10), so a result is the time per operation plus a tenth
of one loop iteration.  ``op_loop`` is that loop alone, per iteration, for
anyone who wants to subtract it.  Compound statements (try, with, a
comprehension) are not repeated (inner_loops=1); they cost far more than
the loop does.

Every operand is a local, as in a hot loop, except where the operation is
the point (a global read, an attribute).  Run it like any benchmark here:

    python3.14 benchmarks/micro/bm_micro.py [--fast] [op_name ...]
    ./grail benchmarks/micro/bm_micro.py
"""

import collections
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                '..', 'pyperformance'))
import pyperf  # noqa: E402  (the stand-in beside the pyperformance files)

perf_counter = pyperf.perf_counter

G = 7


class Obj:
    def __init__(self):
        self.x = 1

    def m(self, a):
        return a

    def __bool__(self):
        return True


class Base:
    def m(self):
        return 1


class Sub(Base):
    def m(self):
        return super().m()


class DictSub(dict):
    pass


class Ctx:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


def f1(a):
    return a


def fk(a=0, b=0):
    return a


def counter():
    n = 0
    while True:
        yield n
        n += 1


def op_loop(loops):
    r = range(loops)
    t0 = perf_counter()
    for _ in r:
        pass
    return perf_counter() - t0


def op_local_add(loops):
    r = range(loops)
    a = 1
    b = 2
    t0 = perf_counter()
    for _ in r:
        x = a + b; x = a + b; x = a + b; x = a + b; x = a + b
        x = a + b; x = a + b; x = a + b; x = a + b; x = a + b
    return perf_counter() - t0


def op_int_iadd(loops):
    r = range(loops)
    x = 0
    t0 = perf_counter()
    for _ in r:
        x += 1; x += 1; x += 1; x += 1; x += 1
        x += 1; x += 1; x += 1; x += 1; x += 1
    return perf_counter() - t0


def op_float_mul(loops):
    r = range(loops)
    f = 1.0001
    t0 = perf_counter()
    for _ in r:
        y = f * f; y = f * f; y = f * f; y = f * f; y = f * f
        y = f * f; y = f * f; y = f * f; y = f * f; y = f * f
    return perf_counter() - t0


def op_global_read(loops):
    r = range(loops)
    t0 = perf_counter()
    for _ in r:
        y = G; y = G; y = G; y = G; y = G
        y = G; y = G; y = G; y = G; y = G
    return perf_counter() - t0


def op_builtin_len(loops):
    r = range(loops)
    s = [1, 2, 3]
    t0 = perf_counter()
    for _ in r:
        y = len(s); y = len(s); y = len(s); y = len(s); y = len(s)
        y = len(s); y = len(s); y = len(s); y = len(s); y = len(s)
    return perf_counter() - t0


def op_call_function(loops):
    r = range(loops)
    t0 = perf_counter()
    for _ in r:
        y = f1(1); y = f1(1); y = f1(1); y = f1(1); y = f1(1)
        y = f1(1); y = f1(1); y = f1(1); y = f1(1); y = f1(1)
    return perf_counter() - t0


def op_call_kwargs(loops):
    r = range(loops)
    t0 = perf_counter()
    for _ in r:
        y = fk(a=1, b=2); y = fk(a=1, b=2); y = fk(a=1, b=2)
        y = fk(a=1, b=2); y = fk(a=1, b=2); y = fk(a=1, b=2)
        y = fk(a=1, b=2); y = fk(a=1, b=2); y = fk(a=1, b=2)
        y = fk(a=1, b=2)
    return perf_counter() - t0


def op_call_closure(loops):
    r = range(loops)
    k = 1

    def clo(a):
        return a + k
    t0 = perf_counter()
    for _ in r:
        y = clo(1); y = clo(1); y = clo(1); y = clo(1); y = clo(1)
        y = clo(1); y = clo(1); y = clo(1); y = clo(1); y = clo(1)
    return perf_counter() - t0


def op_call_method(loops):
    r = range(loops)
    o = Obj()
    t0 = perf_counter()
    for _ in r:
        y = o.m(1); y = o.m(1); y = o.m(1); y = o.m(1); y = o.m(1)
        y = o.m(1); y = o.m(1); y = o.m(1); y = o.m(1); y = o.m(1)
    return perf_counter() - t0


def op_call_super(loops):
    r = range(loops)
    o = Sub()
    t0 = perf_counter()
    for _ in r:
        y = o.m(); y = o.m(); y = o.m(); y = o.m(); y = o.m()
        y = o.m(); y = o.m(); y = o.m(); y = o.m(); y = o.m()
    return perf_counter() - t0


def op_attr_load(loops):
    r = range(loops)
    o = Obj()
    t0 = perf_counter()
    for _ in r:
        y = o.x; y = o.x; y = o.x; y = o.x; y = o.x
        y = o.x; y = o.x; y = o.x; y = o.x; y = o.x
    return perf_counter() - t0


def op_attr_store(loops):
    r = range(loops)
    o = Obj()
    t0 = perf_counter()
    for _ in r:
        o.x = 2; o.x = 2; o.x = 2; o.x = 2; o.x = 2
        o.x = 2; o.x = 2; o.x = 2; o.x = 2; o.x = 2
    return perf_counter() - t0


def op_getattr_missing(loops):
    r = range(loops)
    o = Obj()
    t0 = perf_counter()
    for _ in r:
        y = getattr(o, 'nope', None); y = getattr(o, 'nope', None)
        y = getattr(o, 'nope', None); y = getattr(o, 'nope', None)
        y = getattr(o, 'nope', None); y = getattr(o, 'nope', None)
        y = getattr(o, 'nope', None); y = getattr(o, 'nope', None)
        y = getattr(o, 'nope', None); y = getattr(o, 'nope', None)
    return perf_counter() - t0


def op_isinstance(loops):
    r = range(loops)
    o = Obj()
    t0 = perf_counter()
    for _ in r:
        y = isinstance(o, Obj); y = isinstance(o, Obj)
        y = isinstance(o, Obj); y = isinstance(o, Obj)
        y = isinstance(o, Obj); y = isinstance(o, Obj)
        y = isinstance(o, Obj); y = isinstance(o, Obj)
        y = isinstance(o, Obj); y = isinstance(o, Obj)
    return perf_counter() - t0


def op_instance_truth(loops):
    r = range(loops)
    o = Obj()
    t0 = perf_counter()
    for _ in r:
        y = not o; y = not o; y = not o; y = not o; y = not o
        y = not o; y = not o; y = not o; y = not o; y = not o
    return perf_counter() - t0


def op_new_instance(loops):
    r = range(loops)
    C = Obj
    t0 = perf_counter()
    for _ in r:
        y = C(); y = C(); y = C(); y = C(); y = C()
        y = C(); y = C(); y = C(); y = C(); y = C()
    return perf_counter() - t0


def op_list_index(loops):
    r = range(loops)
    s = [1, 2, 3, 4, 5]
    t0 = perf_counter()
    for _ in r:
        y = s[3]; y = s[3]; y = s[3]; y = s[3]; y = s[3]
        y = s[3]; y = s[3]; y = s[3]; y = s[3]; y = s[3]
    return perf_counter() - t0


def op_list_append_pop(loops):
    r = range(loops)
    s = []
    t0 = perf_counter()
    for _ in r:
        s.append(1); s.pop(); s.append(1); s.pop(); s.append(1); s.pop()
        s.append(1); s.pop(); s.append(1); s.pop(); s.append(1); s.pop()
        s.append(1); s.pop(); s.append(1); s.pop(); s.append(1); s.pop()
        s.append(1); s.pop()
    return perf_counter() - t0


def op_dict_get(loops):
    r = range(loops)
    d = {'k': 1, 'j': 2}
    t0 = perf_counter()
    for _ in r:
        y = d['k']; y = d['k']; y = d['k']; y = d['k']; y = d['k']
        y = d['k']; y = d['k']; y = d['k']; y = d['k']; y = d['k']
    return perf_counter() - t0


def op_dict_set(loops):
    r = range(loops)
    d = {'k': 1, 'j': 2}
    t0 = perf_counter()
    for _ in r:
        d['k'] = 2; d['k'] = 2; d['k'] = 2; d['k'] = 2; d['k'] = 2
        d['k'] = 2; d['k'] = 2; d['k'] = 2; d['k'] = 2; d['k'] = 2
    return perf_counter() - t0


def op_dict_subclass_get(loops):
    r = range(loops)
    d = DictSub(k=1, j=2)
    t0 = perf_counter()
    for _ in r:
        y = d['k']; y = d['k']; y = d['k']; y = d['k']; y = d['k']
        y = d['k']; y = d['k']; y = d['k']; y = d['k']; y = d['k']
    return perf_counter() - t0


def op_counter_incr(loops):
    r = range(loops)
    c = collections.Counter(k=0)
    t0 = perf_counter()
    for _ in r:
        c['k'] += 1; c['k'] += 1; c['k'] += 1; c['k'] += 1; c['k'] += 1
        c['k'] += 1; c['k'] += 1; c['k'] += 1; c['k'] += 1; c['k'] += 1
    return perf_counter() - t0


def op_tuple_eq(loops):
    r = range(loops)
    a = (b'a', b'b')
    b = (b'a', b'c')
    t0 = perf_counter()
    for _ in r:
        y = a == b; y = a == b; y = a == b; y = a == b; y = a == b
        y = a == b; y = a == b; y = a == b; y = a == b; y = a == b
    return perf_counter() - t0


def op_bytes_of_list(loops):
    r = range(loops)
    s = [65]
    t0 = perf_counter()
    for _ in r:
        y = bytes(s); y = bytes(s); y = bytes(s); y = bytes(s); y = bytes(s)
        y = bytes(s); y = bytes(s); y = bytes(s); y = bytes(s); y = bytes(s)
    return perf_counter() - t0


def op_str_concat(loops):
    r = range(loops)
    s = 'abc'
    t0 = perf_counter()
    for _ in r:
        y = s + s; y = s + s; y = s + s; y = s + s; y = s + s
        y = s + s; y = s + s; y = s + s; y = s + s; y = s + s
    return perf_counter() - t0


def op_str_method(loops):
    r = range(loops)
    s = 'abc'
    t0 = perf_counter()
    for _ in r:
        y = s.upper(); y = s.upper(); y = s.upper(); y = s.upper()
        y = s.upper(); y = s.upper(); y = s.upper(); y = s.upper()
        y = s.upper(); y = s.upper()
    return perf_counter() - t0


def op_fstring(loops):
    r = range(loops)
    s = 'abc'
    i = 42
    t0 = perf_counter()
    for _ in r:
        y = f'{i}-{s}'; y = f'{i}-{s}'; y = f'{i}-{s}'; y = f'{i}-{s}'
        y = f'{i}-{s}'; y = f'{i}-{s}'; y = f'{i}-{s}'; y = f'{i}-{s}'
        y = f'{i}-{s}'; y = f'{i}-{s}'
    return perf_counter() - t0


def op_tuple_swap(loops):
    r = range(loops)
    a = 1
    b = 2
    t0 = perf_counter()
    for _ in r:
        a, b = b, a; a, b = b, a; a, b = b, a; a, b = b, a; a, b = b, a
        a, b = b, a; a, b = b, a; a, b = b, a; a, b = b, a; a, b = b, a
    return perf_counter() - t0


def op_generator_next(loops):
    r = range(loops)
    g = counter()
    t0 = perf_counter()
    for _ in r:
        y = next(g); y = next(g); y = next(g); y = next(g); y = next(g)
        y = next(g); y = next(g); y = next(g); y = next(g); y = next(g)
    return perf_counter() - t0


def op_try_no_raise(loops):
    r = range(loops)
    t0 = perf_counter()
    for _ in r:
        try:
            y = 1
        except ValueError:
            y = 2
    return perf_counter() - t0


def op_raise_catch(loops):
    r = range(loops)
    t0 = perf_counter()
    for _ in r:
        try:
            raise ValueError
        except ValueError:
            pass
    return perf_counter() - t0


def op_with(loops):
    r = range(loops)
    c = Ctx()
    t0 = perf_counter()
    for _ in r:
        with c:
            pass
    return perf_counter() - t0


def op_listcomp_10(loops):
    r = range(loops)
    ten = list(range(10))
    t0 = perf_counter()
    for _ in r:
        y = [i for i in ten]
    return perf_counter() - t0


SINGLE = {'op_loop', 'op_try_no_raise', 'op_raise_catch', 'op_with',
          'op_listcomp_10'}
OPS = {name: fn for name, fn in globals().items() if name.startswith('op_')}


if __name__ == '__main__':
    runner = pyperf.Runner()
    runner.argparser.add_argument('ops', nargs='*', help='op_ names (default all)')
    args = runner.parse_args()
    for name in args.ops or list(OPS):
        runner.bench_time_func(name, OPS[name],
                               inner_loops=1 if name in SINGLE else 10)
