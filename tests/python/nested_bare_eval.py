# Regression fixture: a bare eval() or exec() in source that eval() or exec() is
# running uses that source's own namespaces (#3616).
#
# Grail found neither, so eval('eval("b")', {'b': 3}) was a NameError.  Where
# the outer call has separate locals, what the inner source binds or deletes
# there is seen by the outer source too.
#
# eval(src, None) and an aliased eval inside a block of such source are #3625.
#
#     python3.14 tests/python/nested_bare_eval.py

import types


def ns(src, *namespaces):
    exec(src, *namespaces)
    return [{k: v for k, v in sorted(d.items()) if k not in ('__builtins__', 'L')}
            for d in namespaces]


class M(dict):
    def __getitem__(self, k):
        return 'live ' + k if k.startswith('v') else dict.__getitem__(self, k)


def stale():
    # L is the inner exec's locals and the outer's: b in it is out of date in
    # Grail when the inner exec returns, and must not undo b = 4.
    L = {'b': 3}
    return ns('b = 4\nexec("c = 1", {}, L)\nd = b', {'L': L}, L)


def module_dict():
    m = types.ModuleType('nested_bare_eval_m')
    exec('b = 3\nexec("c = b")\nd = c', m.__dict__)
    return m.d


CHECKS = {
    'exec in exec, one dict': (
        lambda: ns('b = 3\nexec("c = b")\nd = c', {}),
        [{'b': 3, 'c': 3, 'd': 3}]),
    'exec in exec, two dicts': (
        lambda: ns('b = 3\nexec("c = b")\nd = c', {}, {}),
        [{}, {'b': 3, 'c': 3, 'd': 3}]),
    'delete in inner': (
        lambda: ns('b = 3\nexec("del b")\nd = "b" in globals()', {}),
        [{'d': False}]),
    'rebind': (
        lambda: ns('b = 3\nexec("b = 4")\nd = b', {}),
        [{'b': 4, 'd': 4}]),
    'rebind two': (
        lambda: ns('b = 3\nexec("b = 4")\nd = b', {}, {}),
        [{}, {'b': 4, 'd': 4}]),
    'global in inner': (
        lambda: ns('exec("global z\\nz = 1")\nd = z', {}, {}),
        [{'z': 1}, {'d': 1}]),
    'three deep': (
        lambda: ns('exec("exec(\'q = 1\')\\nr = q")\ns = r', {}),
        [{'q': 1, 'r': 1, 's': 1}]),
    'three deep two': (
        lambda: ns('exec("exec(\'q = 1\')\\nr = q")\ns = r', {}, {}),
        [{}, {'q': 1, 'r': 1, 's': 1}]),
    'eval walrus': (
        lambda: ns('a = eval("(w := 5)")\nd = w', {}),
        [{'a': 5, 'd': 5, 'w': 5}]),
    'eval walrus two': (
        lambda: ns('a = eval("(w := 5)")\nd = w', {}, {}),
        [{}, {'a': 5, 'd': 5, 'w': 5}]),
    'same mappings': (
        lambda: ns('d = eval("(globals() is locals(), locals() is locals())")', {}),
        [{'d': (True, True)}]),
    'separate': (
        lambda: ns('d = eval("globals() is locals()")', {}, {}),
        [{}, {'d': False}]),
    'locals keys': (
        lambda: ns('a = 1\nd = eval("sorted(k for k in locals() if k[0] != chr(95))")', {'g': 0}, {}),
        [{'g': 0}, {'a': 1, 'd': ['a']}]),
    'in if/try': (
        lambda: ns('try:\n    exec("c = 1")\n    d = eval("c")\nfinally:\n    e = eval("c + 1")', {}),
        [{'c': 1, 'd': 1, 'e': 2}]),
    'None': (
        lambda: ns('b = 1\nd = eval("b", None)', {}),
        [{'b': 1, 'd': 1}]),
    'None two': (
        lambda: ns('b = 1\nd = eval("b", None, None)', {}, {}),
        [{}, {'b': 1, 'd': 1}]),
    'exec None': (
        lambda: ns('b = 1\nexec("c = b", None)\nd = c', {}),
        [{'b': 1, 'c': 1, 'd': 1}]),
    'alias': (
        lambda: ns('ev = eval\nb = 1\nd = ev("b")\ndel ev', {}),
        [{'b': 1, 'd': 1}]),
    'class body': (
        lambda: ns('class K:\n    x = 1\n    y = eval("x")\nd = K.y\ndel K', {}),
        [{'d': 1}]),
    'def in inner': (
        lambda: ns('exec("def f(): return b")\nb = 2\nd = f()\ndel f', {}),
        [{'b': 2, 'd': 2}]),
    'import in inner': (
        lambda: ns('exec("import os")\nd = os.sep\ndel os', {}),
        [{'d': '/'}]),
    'error': (
        lambda: ns('d = eval("nope")', {}),
        "NameError: name 'nope' is not defined"),
    'exec raise keeps': (
        lambda: ns('try:\n    exec("a = 1\\nraise ValueError")\nexcept ValueError:\n    d = a', {}),
        [{'a': 1, 'd': 1}]),
    'shadowed eval': (
        lambda: ns('eval = lambda s: s\nd = eval("b")\ndel eval', {}),
        [{'d': 'b'}]),
    'module dict': (
        lambda: module_dict(),
        3),
    'live locals': (
        lambda: eval('eval("v1")', {}, M()),
        'live v1'),
    'inner namespaces': (
        lambda: ns('d = eval("a", {"a": 7})', {}),
        [{'d': 7}]),
    'compile': (
        lambda: ns('b = 3\nd = eval(compile("b", "f", "eval"))\nexec(compile("e = b", "f", "exec"))', {}),
        [{'b': 3, 'd': 3, 'e': 3}]),
    'stale mapping': (
        lambda: stale(),
        [{}, {'b': 4, 'c': 1, 'd': 4}]),
    'delete in inner, two': (
        lambda: ns('b = 3\nexec("del b")\ntry:\n    b\nexcept NameError:\n    d = 1', {}, {}),
        [{}, {'d': 1}]),
    'rebind after': (
        lambda: ns('exec("c = 1")\nc = 2\nexec("d = c")\ne = d', {}, {}),
        [{}, {'c': 2, 'd': 2, 'e': 2}]),
    'bind then delete outer': (
        lambda: ns('exec("c = 1")\ndel c\nd = "c" in locals()', {}, {}),
        [{}, {'d': False}]),
    'self': (
        lambda: ns('self = 1\nexec("self = 2")\nd = self', {}, {}),
        [{}, {'d': 2, 'self': 2}]),
    'nil': (
        lambda: ns('nil = 1\nexec("nil = 2")\nd = nil', {}, {}),
        [{}, {'d': 2, 'nil': 2}]),
    'explicit': (
        lambda: ns('exec("c = 1", globals(), locals())\nd = c', {}, {}),
        [{}, {'c': 1, 'd': 1}]),
    'None in try': (
        lambda: ns('b = 1\ntry:\n    d = eval("b", None)\nfinally:\n    e = eval("b", None)', {}),
        [{'b': 1, 'd': 1, 'e': 1}]),
    'walrus in eval': (
        lambda: eval('[(a := 1), eval("a"), eval("(q := 2)"), q]', {}, {}),
        [1, 1, 2, 2]),
    'nested in function': (
        lambda: (lambda b: eval('eval("b")'))(3),
        3),
}


def _value(check):
    try:
        return check()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


RESULTS = {}
for _name, (_check, _want) in CHECKS.items():
    _got = _value(_check)
    RESULTS[_name] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)
