"""The dict exec() was given is the namespace its code runs in (#3023, #3530, #3784, #2767).

Grail compiles the code against a scope of its own.  The dict used to be copied into
that scope when the exec began and the bindings copied back when it ended, so a store
on one side was seen from the other only at those points.  Now the dict is a live view
of the scope, for as long as either lasts.
"""
import collections
import copy
import json
import pickle
import sys

r = {}


def attempt(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


def names(d):
    return sorted(k for k in d if k != '__builtins__')


def ran(src='x = 1\ndef f(): return x\n', **g):
    exec(src, g)
    return g


def row(f):
    """f's answer, under its name with spaces for underscores."""
    r[f.__name__.replace('_', ' ')] = attempt(f)


@row
def a_store_after_the_exec():
    g = ran()
    g['x'] = 2
    seen = [g['f']()]
    g.update(x=3)
    seen.append(g['f']())
    g |= {'x': 4}
    seen.append(g['f']())
    return seen


@row
def a_delete_after_the_exec():
    g = ran()
    del g['x']
    seen = [attempt(g['f'])]
    seen.append(g.setdefault('x', 5))
    seen.append(g['f']())
    seen.append(g.pop('x'))
    seen.append(attempt(g['f']))
    g['x'] = 6
    seen.append(g['f']())
    f = g['f']
    g.clear()
    return seen + [attempt(f), names(g)]


@row
def popitem():
    g = ran('def f(): return x\n')
    exec('x = 1', g)
    return g.popitem(), attempt(g['f']), names(g)


@row
def patched_while_the_exec_runs():
    g = {'x': 1}

    def bump():
        g['x'] = 9
    g['bump'] = bump
    exec('bump()\nr = x', g)
    return g['x'], g['r']


@row
def read_while_the_exec_runs():
    g = {}
    g['d'] = g
    exec("x = 1\nseen = ['x' in d, d.get('x'), 'x' in list(d)]\n"
         "del x\nseen += ['x' in d, 'x' in list(d), d.get('x')]\n"
         "x = 2\nseen += [d['x'], len(d) == len(list(d))]", g)
    return g['seen']


@row
def globals_is_the_dict():
    g = {}
    g['d'] = g
    exec("import sys\nr = [globals() is d, locals() is d, vars() is d, sys._getframe().f_globals is d,\n"
         "     dir() == sorted(d), eval('globals()') is d]\n"
         "def f(): return globals()\n"
         "class C:\n    def m(self): return globals()\n", g)
    return g['r'] + [g['f']() is g, g['f'].__globals__ is g, g['C']().m() is g]


@row
def exec_in_exec():
    g = {'x': 1}
    exec("exec('x = 2; y = 3', globals())\nr = x, y\ndel x\nexec('q = \"x\" in globals()')", g)
    return g['r'], g['q'], 'x' in g


@row
def global_statement():
    g = {'n': 0}
    exec("def inc():\n    global n\n    n += 1\n    return n\n"
         "def drop():\n    global n\n    del n\n"
         "def new():\n    global made\n    made = 'new'\n", g)
    g['inc']()
    g['n'] += 10
    seen = [g['inc'](), g['n'], g.setdefault('n', 5)]
    g['drop']()
    g['new']()
    return seen + ['n' in g, g['made'], names(g), attempt(g['drop'])]


@row
def nested_scopes():
    g = {'x': 1}
    exec("def f(): return [x for _ in range(2)], (lambda: x)(), [y for y in (x,)]\n"
         "def gen():\n    yield x\n    yield x\n"
         "class K:\n    z = x\n    def m(self): return x\n", g)
    it = g['gen']()
    first = next(it)
    g['x'] = 2
    return g['f'](), first, next(it), g['K'].z, g['K']().m()


@row
def eval_of_the_dict():
    g = {'x': 1}
    seen = [eval('globals()', g) is g, eval('(w := 3)', g), g.get('w'), eval('x + 1', g)]
    f = eval('lambda: x', g)
    g['x'] = 8
    return seen + [f(), names(g)]


@row
def an_exec_that_raises():
    g = {}
    try:
        exec("a = 1\nraise ValueError('q')", g)
    except ValueError as e:
        frame = e.__traceback__.tb_next.tb_frame
        return frame.f_globals is g, g['a']


@row
def walking_while_the_code_binds():
    g = {}
    first = attempt(exec, "for k in globals(): pass\n", g)
    second = attempt(exec, "for k in globals(): globals()['zz' + k] = 1\n", {'k': 0})
    return first, second


@row
def walking_after():
    g = ran('def f(): return x\n')
    exec('x = 1', g)
    it = iter(g)
    first = next(it)
    g['f']()
    return first, next(it), len(list(g)), len(g.items()), len(list(g.values()))


@row
def walked_and_stored():
    g = ran()
    it = iter(g)
    next(it)
    g['new'] = 1
    return attempt(next, it)


@row
def merged_before_anything_else():
    into = {}
    into.update(ran())
    return names({**ran()}), names({} | ran()), names(dict(**ran())), names(into)


@row
def still_a_dict():
    g = ran('x = 1')
    del g['__builtins__']
    return [type(g) is dict, g.__class__ is dict, isinstance(g, dict), repr(g), str(g), g == {'x': 1},
            {'x': 1} == g, g != {'x': 1}, bool(g), json.dumps(g), json.dumps(g, sort_keys=True),
            pickle.loads(pickle.dumps(g)), g | {'y': 2}, {'x': 0} | g, {**g}, dict(g),
            type(g | {}) is dict, list(reversed(g)), dict.fromkeys(g, 0),
            collections.ChainMap(g)['x'], collections.OrderedDict(g)['x'], '%(x)d' % g]


@row
def refusals():
    g = ran()

    def attribute(name):
        return getattr(g, name)

    def unpack():
        a, = g
    return [attempt(attribute, 'zork'), attempt(setattr, g, 'zork', 1), attempt(hash, g),
            attempt(attribute, '__dict__'), attempt(g.__getitem__, 'nope'), attempt(g.pop, 'nope'),
            attempt(unpack)]


@row
def copies():
    g = ran()
    made = [g.copy(), copy.copy(g), dict(g), {**g}]
    for c in made:
        c['x'] = 5
    exec('x = 6', made[0])
    return [type(c) is dict for c in made], g['f'](), g['x'], made[0]['x'], made[1]['x']


@row
def match_statement():
    match ran():
        case {'x': v, **rest}:
            return v, names(rest)


@row
def as_keywords():
    g = ran("def f(**k): return sorted(k)\ndef h(): return f(**globals())\nx = 1\n")
    return g['h'](), sorted((lambda **k: k)(**g)) == sorted(g)


@row
def keys_that_are_no_names():
    g = ran('x = 1')
    g[3] = 'three'
    g['a b'] = 'spaced'
    g[1, 2] = 'tuple'
    g['\xe9'] = 'e acute'
    g[None] = 'none'
    exec("r = globals()[3], globals()['a b'], \xe9, globals()[1, 2], globals()[None]\ny = 5", g)
    return g['r'], g['y'], g[3], 3 in g, g.pop(3), 3 in g, g.pop('nope', 7), g.pop('a b'), 'a b' in g


@row
def a_name_smalltalk_reserves():
    g = {'self': 1, 'nil': 2}
    exec("def f(): return self, nil\nsuper_ = self\ntrue = 3", g)
    seen = [g['f'](), g['true']]
    g['self'] = 4
    g['nil'] = 5
    return seen + [g['f'](), names(g)]


@row
def underscore():
    g = {}
    exec("_ = 5\ndef f(): return _\n", g)
    seen = [g['_'], g['f']()]
    g['_'] = 6
    seen += [g['f'](), g['_'], '_' in g]
    exec('_ = 7', g)
    seen.append(g['_'])
    del g['_']
    return seen + [attempt(g['f']), '_' in g]


class Text(str):
    pass


@row
def a_str_subclass_for_a_key():
    g = ran()
    seen = [g[Text('x')], Text('x') in g]
    g[Text('x')] = 9
    seen += [g['f'](), g['x']]
    del g[Text('x')]
    return seen + ['x' in g, attempt(g['f'])]


class Equal:
    def __hash__(self):
        return hash('x')

    def __eq__(self, other):
        return other == 'x'


@row
def a_key_equal_to_a_name():
    g = ran()
    g[Equal()] = 9
    seen = [g['f'](), g['x'], names(g)]
    del g[Equal()]
    return seen + ['x' in g, attempt(g['f'])]


@row
def many_names():
    g = {'n%d' % i: i for i in range(1000)}
    exec('def f(): return n0 + n999\nlast = n999', g)
    g['n0'] = 5
    before = g['f']()
    for i in range(1000):
        g['n%d' % i] = -i
    return before, g['f'](), len(g), sum(1 for k in g)


@row
def the_same_dict_from_its_own_method():
    """An exec that a method of the dict leads to, through a key's __eq__."""
    g = {}

    class Runs:
        def __hash__(self):
            return hash('k')

        def __eq__(self, other):
            exec('x = 1\ndef f(): return x', g)
            return False
    g['k'] = 0
    found = Runs() in g
    g['x'] = 2
    return found, g['f'](), names(g)


EXPECTED = {
    'a store after the exec': [2, 3, 4],
    'a delete after the exec': [('NameError', "name 'x' is not defined"), 5, 5, 5, ('NameError', "name 'x' is not defined"), 6, ('NameError', "name 'x' is not defined"), []],
    'popitem': (('x', 1), ('NameError', "name 'x' is not defined"), ['f']),
    'patched while the exec runs': (9, 9),
    'read while the exec runs': [True, 1, True, False, False, None, 2, True],
    'globals is the dict': [True, True, True, True, True, True, True, True, True],
    'exec in exec': ((2, 3), False, False),
    'global statement': [12, 12, 12, False, 'new', ['drop', 'inc', 'made', 'new'], ('NameError', "name 'n' is not defined")],
    'nested scopes': (([2, 2], 2, [2]), 1, 2, 1, 2),
    'eval of the dict': [True, 3, 3, 2, 8, ['w', 'x']],
    'an exec that raises': (True, 1),
    'walking while the code binds': (('RuntimeError', 'dictionary changed size during iteration'), ('RuntimeError', 'dictionary changed size during iteration')),
    'walking after': ('__builtins__', 'f', 3, 3, 3),
    'walked and stored': ('RuntimeError', 'dictionary changed size during iteration'),
    'merged before anything else': (['f', 'x'], ['f', 'x'], ['f', 'x'], ['f', 'x']),
    'still a dict': [True, True, True, "{'x': 1}", "{'x': 1}", True, True, False, True, '{"x": 1}', '{"x": 1}', {'x': 1}, {'x': 1, 'y': 2}, {'x': 1}, {'x': 1}, {'x': 1}, True, ['x'], {'x': 0}, 1, 1, '1'],
    'refusals': [('AttributeError', "'dict' object has no attribute 'zork'"), ('AttributeError', "'dict' object has no attribute 'zork' and no __dict__ for setting new attributes"), ('TypeError', "unhashable type: 'dict'"), ('AttributeError', "'dict' object has no attribute '__dict__'"), ('KeyError', "'nope'"), ('KeyError', "'nope'"), ('ValueError', 'too many values to unpack (expected 1, got 3)')],
    'copies': ([True, True, True, True], 1, 1, 6, 5),
    'match statement': (1, ['f']),
    'as keywords': (['__builtins__', 'f', 'h', 'x'], True),
    'keys that are no names': (('three', 'spaced', 'e acute', 'tuple', 'none'), 5, 'three', True, 'three', False, 7, 'spaced', False),
    'a name smalltalk reserves': [(1, 2), 3, (4, 5), ['f', 'nil', 'self', 'super_', 'true']],
    'underscore': [5, 5, 6, 6, True, 7, ('NameError', "name '_' is not defined"), False],
    'a str subclass for a key': [1, True, 9, 9, False, ('NameError', "name 'x' is not defined")],
    'a key equal to a name': [9, 9, ['f', 'x'], False, ('NameError', "name 'x' is not defined")],
    'many names': (1004, -999, 1003, 1003),
    'the same dict from its own method': (False, 2, ['f', 'k', 'x']),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
