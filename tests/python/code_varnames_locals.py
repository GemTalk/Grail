"""code.co_varnames lists a function's locals after its parameters.

CPython's ``co_varnames`` is the parameters, then every other local in the
order code generation first emits a fast-local operation for it -- a load,
a store or a delete -- and ``co_nlocals`` is its length.  That is compile
order, not source order: an assignment compiles its value before its
targets, a ``for`` its iterable before its target, a ``def`` its decorators
and defaults before the name is stored.  A cell variable is in
``co_cellvars`` instead, unless it is a parameter.  Grail listed only the
parameters and had no ``co_nlocals`` (#1698).

None of these functions is called: only their code objects are read.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def issue_example(a, b=1, *c, d, **e):
    x = 1
    print(y)
    y = [i for i in c]
    for k in e: pass
    def g(): return x
    return g


def value_before_targets():
    x = (y := 1)


def targets_left_to_right():
    a = b = c = 1


def iterable_before_target():
    for i in (j := [1]):
        k = 1


def defaults_before_name():
    def g(q=z): pass
    z = 1


def load_counts():
    print(m)
    m = 1


def bare_annotation():
    t: int
    u: int = 1


def cell_goes_elsewhere():
    x = 1
    def inner(): return x
    y = 2


def inlined_comprehension(c):
    return [w for w in c if (v := w)]


def imports():
    import os.path, sys as s2
    from x import a1, b1 as b2


def augmented():
    s = 0
    for v in xs:
        s += v
    xs = None

def try_clauses():
    try:
        t1 = 1
    except E as e:
        t2 = 1
    else:
        t3 = 1
    finally:
        t4 = 1
    E = None

def try_star():
    try:
        u1 = 1
    except* E as eg:
        u2 = 1
    E = None

def with_items():
    with cm() as w1, cm2(w0) as (w2, w3):
        w4 = 1
    w0 = cm2 = cm = None

def while_else():
    while (n1 := 0):
        n2 = 1
    else:
        n3 = 1


def if_chain():
    if p1:
        q1 = 1
    elif (q2 := 0):
        q3 = 1
    else:
        q4 = 1
    p1 = None

def deletes():
    dd = 1
    del dd


def declarations():
    global gx
    gx = 1
    lx = 2


def local_class():
    @deco
    class K(base, metaclass=meta):
        inside = 1
    return K
    meta = deco = base = None

def decorated_def():
    @dec1
    @dec2(darg)
    def h(p=pd, *, kw=kd) -> ann:
        hidden = 1
    return h
    pd = kd = dec2 = dec1 = darg = ann = None

def lambda_defaults():
    lam = lambda p=pv, *, k=kv: p + body_only
    return lam
    pv = kv = body_only = None

def generator_expression():
    ge = (x for x in seq if x > lim)
    return ge
    seq = lim = None

def dict_comprehension():
    return {k2: v2 for k2, v2 in items}
    items = None

def nested_comprehension():
    return [[c1 for c1 in r1] for r1 in rows]
    rows = None

def comprehension_reuses_local():
    i = 0
    return [i for i in r]
    r = None

def walrus_in_comprehension():
    return [(w2 := i) for i in r], w2
    r = None

def match_patterns():
    match subj:
        case [h, *t]:
            pass
        case {'k': kv, **rest}:
            pass
        case Point(xx, y=py) as pt:
            pass
        case (1 | 2) as alt:
            pass
        case other if other > g1:
            pass
    subj = g1 = Point = None

def assert_and_raise():
    assert at, am
    raise re1 from re2
    re2 = re1 = at = am = None

def starred_target():
    first, *others = seq
    seq = None

def attribute_and_subscript_targets():
    obj.attr = val
    arr[idx] = val2
    o.n += inc
    del dobj.x, dsub[di]
    val2 = val = obj = o = inc = idx = dsub = dobj = di = arr = None

def annotated_attribute():
    ob.at: int
    sb[si]: int
    si = sb = ob = None

def fstring():
    s = f'{fv!r:{width}}'
    width = fv = None

def calls():
    fn(pa, *sa, kw=kwv, **ka)
    rcv.meth(ma)
    sa = rcv = pa = ma = kwv = ka = fn = None

def dict_display():
    return {**d1, dk: dv}
    dv = dk = d1 = None

def conditional_expression():
    return ib if ic else ie
    ie = ic = ib = None

def boolean_and_compare():
    return (b1 and b2) or c1 < c2 < c3
    c3 = c2 = c1 = b2 = b1 = None

def slices():
    return sq[lo:hi:st]
    st = sq = lo = hi = None

def nested_targets():
    for (i2, (j2, k2)) in pairs:
        pass
    pairs = None

def with_attribute_target():
    with cm3 as wa.b:
        pass
    wa = cm3 = None

def generator_body():
    yv = yield ya
    yield from yf
    yf = ya = None

async def async_body():
    async with acm() as aw:
        pass
    async for ai in ait:
        pass
    await aaw
    ait = acm = aaw = None

def type_alias():
    type TA = int


def unreachable():
    return
    zz = 1


def dead_branch():
    if False:
        dead = 1


def underscore():
    _ = 1
    __ = 2


def cell_parameter(p, q):
    def g(): return p
    r = 1
    return g


def nonlocal_name():
    x = 1
    def g():
        nonlocal x
        x = 2
        own = 3
    return g


def comprehension_target_is_cell(r):
    return [lambda: x for x in r]


def comprehension_shadows_cell(r):
    x = 0
    g = lambda: x
    return [x for x in r]


def comprehension_shadows_global(r):
    global x
    return [x for x in r]


def comprehension_shadows_parameter(x):
    return [x for x in x]


def comprehension_target_captured_later(r):
    return [y for x in r for y in (lambda: x)()]


def generator_with_locals(a, *rest, k=1, **kw):
    x = a
    yield x


def generator_positional(a, b):
    x = a
    y = b
    yield x, y

def positional_only(a, b, /, c, *args, d, **kw):
    loc = 1


sibling_name = 'module value'


def comprehension_beside_a_lambda():
    """A lambda's inlined comprehension target is in its co_varnames, but it is
    scoped to the comprehension: a sibling lambda does not close over it."""
    return lambda: ([sibling_name for sibling_name in range(3)],
                    lambda: sibling_name)


def walrus_and_comprehension_beside_a_lambda():
    return lambda: ((y := 5), [z for z in range(2)],
                    lambda: (y, z if False else None))


class Mangler:
    def method(self, __arg):
        __priv = 1
        _single = 2
        __dunder__ = 3


def _results():
    out = {}
    cases = [issue_example, value_before_targets, targets_left_to_right,
             iterable_before_target, defaults_before_name, load_counts,
             bare_annotation, cell_goes_elsewhere, inlined_comprehension,
             imports, augmented, try_clauses, try_star, with_items,
             while_else, if_chain, deletes, declarations, local_class,
             decorated_def, lambda_defaults, generator_expression,
             dict_comprehension, nested_comprehension,
             comprehension_reuses_local, walrus_in_comprehension,
             match_patterns, assert_and_raise, starred_target,
             attribute_and_subscript_targets, annotated_attribute, fstring,
             calls, dict_display, conditional_expression,
             boolean_and_compare, slices, nested_targets,
             with_attribute_target, generator_body, async_body, type_alias,
             unreachable, dead_branch, underscore, cell_parameter,
             nonlocal_name, positional_only, Mangler.method,
             comprehension_target_is_cell, comprehension_shadows_cell,
             comprehension_shadows_global, comprehension_shadows_parameter,
             comprehension_target_captured_later, generator_with_locals]
    for f in cases:
        c = f.__code__
        out[f.__name__] = c.co_varnames
        out[f.__name__ + ' nlocals'] = c.co_nlocals == len(c.co_varnames)

    def enclosing(arg):
        before = 1
        def nested(n):
            got = arg + n
            for it in before:
                got += it
            return got
        return nested
    nested = enclosing(1)
    out['nested def'] = nested.__code__.co_varnames
    out['nested def nlocals'] = nested.__code__.co_nlocals
    out['nested def cells'] = (enclosing.__code__.co_varnames,
                               enclosing.__code__.co_cellvars)
    out['nonlocal inner'] = nonlocal_name().__code__.co_varnames
    out['nonlocal inner free'] = nonlocal_name().__code__.co_freevars
    out['cell parameter cells'] = cell_parameter.__code__.co_cellvars
    out['lambda'] = (lambda a, b=1: a + b).__code__.co_varnames
    out['lambda walrus'] = (lambda: (y := 1)).__code__.co_varnames
    out['lambda comprehension'] = (lambda r: [x for x in r]).__code__.co_varnames
    out['lambda comprehension nlocals'] = (lambda r: [x for x in r]).__code__.co_nlocals
    out['lambda walrus in comprehension'] = (
        lambda r: [z := x for x in r]).__code__.co_varnames
    out['lambda generator expression'] = (lambda r: (x for x in r)).__code__.co_varnames
    out['lambda captured walrus'] = (lambda: ((y := 1), lambda: y)).__code__.co_varnames
    outer_lambda = comprehension_beside_a_lambda()
    _, sibling = outer_lambda()
    out['comprehension beside a lambda'] = (
        outer_lambda.__code__.co_varnames, outer_lambda.__code__.co_cellvars,
        sibling(), sibling.__code__.co_freevars)
    outer_lambda = walrus_and_comprehension_beside_a_lambda()
    sibling = outer_lambda()[2]
    out['walrus and comprehension beside a lambda'] = (
        outer_lambda.__code__.co_varnames, outer_lambda.__code__.co_cellvars,
        sibling(), sibling.__code__.co_freevars)
    out['unstarted generator locals'] = sorted(
        generator_positional(1, 2).gi_frame.f_locals)
    out['module code nlocals'] = compile('v = 1', '<s>', 'exec').co_nlocals
    out['argcount slice'] = issue_example.__code__.co_varnames[:issue_example.__code__.co_argcount]
    return out


EXPECTED = {
    'issue_example': ('a', 'b', 'd', 'c', 'e', 'y', 'i', 'k', 'g'),
    'issue_example nlocals': True,
    'value_before_targets': ('y', 'x'),
    'value_before_targets nlocals': True,
    'targets_left_to_right': ('a', 'b', 'c'),
    'targets_left_to_right nlocals': True,
    'iterable_before_target': ('j', 'i', 'k'),
    'iterable_before_target nlocals': True,
    'defaults_before_name': ('z', 'g'),
    'defaults_before_name nlocals': True,
    'load_counts': ('m',),
    'load_counts nlocals': True,
    'bare_annotation': ('u',),
    'bare_annotation nlocals': True,
    'cell_goes_elsewhere': ('inner', 'y'),
    'cell_goes_elsewhere nlocals': True,
    'inlined_comprehension': ('c', 'w', 'v'),
    'inlined_comprehension nlocals': True,
    'imports': ('os', 's2', 'a1', 'b2'),
    'imports nlocals': True,
    'augmented': ('s', 'xs', 'v'),
    'augmented nlocals': True,
    'try_clauses': ('t1', 't3', 'E', 'e', 't2', 't4'),
    'try_clauses nlocals': True,
    'try_star': ('u1', 'E', 'eg', 'u2'),
    'try_star nlocals': True,
    'with_items': ('cm', 'w1', 'cm2', 'w0', 'w2', 'w3', 'w4'),
    'with_items nlocals': True,
    'while_else': ('n1', 'n2', 'n3'),
    'while_else nlocals': True,
    'if_chain': ('p1', 'q1', 'q2', 'q3', 'q4'),
    'if_chain nlocals': True,
    'deletes': ('dd',),
    'deletes nlocals': True,
    'declarations': ('lx',),
    'declarations nlocals': True,
    'local_class': ('deco', 'base', 'meta', 'K'),
    'local_class nlocals': True,
    'decorated_def': ('dec1', 'dec2', 'darg', 'pd', 'kd', 'h'),
    'decorated_def nlocals': True,
    'lambda_defaults': ('pv', 'kv', 'lam'),
    'lambda_defaults nlocals': True,
    'generator_expression': ('seq', 'ge'),
    'generator_expression nlocals': True,
    'dict_comprehension': ('items', 'k2', 'v2'),
    'dict_comprehension nlocals': True,
    'nested_comprehension': ('rows', 'r1', 'c1'),
    'nested_comprehension nlocals': True,
    'comprehension_reuses_local': ('i', 'r'),
    'comprehension_reuses_local nlocals': True,
    'walrus_in_comprehension': ('r', 'i', 'w2'),
    'walrus_in_comprehension nlocals': True,
    'match_patterns': ('subj', 'h', 't', 'kv', 'rest', 'Point', 'xx', 'py', 'pt', 'alt', 'other', 'g1'),
    'match_patterns nlocals': True,
    'assert_and_raise': ('at', 'am', 're1', 're2'),
    'assert_and_raise nlocals': True,
    'starred_target': ('seq', 'first', 'others'),
    'starred_target nlocals': True,
    'attribute_and_subscript_targets': ('val', 'obj', 'val2', 'arr', 'idx', 'o', 'inc', 'dobj', 'dsub', 'di'),
    'attribute_and_subscript_targets nlocals': True,
    'annotated_attribute': ('ob', 'sb', 'si'),
    'annotated_attribute nlocals': True,
    'fstring': ('fv', 'width', 's'),
    'fstring nlocals': True,
    'calls': ('fn', 'pa', 'sa', 'kwv', 'ka', 'rcv', 'ma'),
    'calls nlocals': True,
    'dict_display': ('d1', 'dk', 'dv'),
    'dict_display nlocals': True,
    'conditional_expression': ('ic', 'ib', 'ie'),
    'conditional_expression nlocals': True,
    'boolean_and_compare': ('b1', 'b2', 'c1', 'c2', 'c3'),
    'boolean_and_compare nlocals': True,
    'slices': ('sq', 'lo', 'hi', 'st'),
    'slices nlocals': True,
    'nested_targets': ('pairs', 'i2', 'j2', 'k2'),
    'nested_targets nlocals': True,
    'with_attribute_target': ('cm3', 'wa'),
    'with_attribute_target nlocals': True,
    'generator_body': ('ya', 'yv', 'yf'),
    'generator_body nlocals': True,
    'async_body': ('acm', 'aw', 'ait', 'ai', 'aaw'),
    'async_body nlocals': True,
    'type_alias': ('TA',),
    'type_alias nlocals': True,
    'unreachable': ('zz',),
    'unreachable nlocals': True,
    'dead_branch': ('dead',),
    'dead_branch nlocals': True,
    'underscore': ('_', '__'),
    'underscore nlocals': True,
    'cell_parameter': ('p', 'q', 'g', 'r'),
    'cell_parameter nlocals': True,
    'nonlocal_name': ('g',),
    'nonlocal_name nlocals': True,
    'positional_only': ('a', 'b', 'c', 'd', 'args', 'kw', 'loc'),
    'positional_only nlocals': True,
    'method': ('self', '_Mangler__arg', '_Mangler__priv', '_single', '__dunder__'),
    'method nlocals': True,
    'comprehension_target_is_cell': ('r', 'x'),
    'comprehension_target_is_cell nlocals': True,
    'comprehension_shadows_cell': ('r', 'g', 'x'),
    'comprehension_shadows_cell nlocals': True,
    'comprehension_shadows_global': ('r', 'x'),
    'comprehension_shadows_global nlocals': True,
    'comprehension_shadows_parameter': ('x',),
    'comprehension_shadows_parameter nlocals': True,
    'comprehension_target_captured_later': ('r', 'x', 'y'),
    'comprehension_target_captured_later nlocals': True,
    'generator_with_locals': ('a', 'k', 'rest', 'kw', 'x'),
    'generator_with_locals nlocals': True,
    'nested def': ('n', 'got', 'it'),
    'nested def nlocals': 3,
    'nested def cells': (('arg', 'nested'), ('arg', 'before')),
    'nonlocal inner': ('own',),
    'nonlocal inner free': ('x',),
    'cell parameter cells': ('p',),
    'lambda': ('a', 'b'),
    'lambda walrus': ('y',),
    'lambda comprehension': ('r', 'x'),
    'lambda comprehension nlocals': 2,
    'lambda walrus in comprehension': ('r', 'x', 'z'),
    'lambda generator expression': ('r',),
    'lambda captured walrus': (),
    'comprehension beside a lambda': (('sibling_name',), (), 'module value', ()),
    'walrus and comprehension beside a lambda': (('z',), ('y',), (5, None), ('y',)),
    'unstarted generator locals': ['a', 'b'],
    'module code nlocals': 0,
    'argcount slice': ('a', 'b'),
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
