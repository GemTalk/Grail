# Regression fixture: a bare eval() or exec() in a function runs its source in
# two namespaces, the function's locals and the module's globals (#3584).
#
# Grail merged them into one copy, so locals(), vars() and dir() in the source
# listed every module global, globals() listed the function's locals, and
# globals()[...] = in the source was lost.
#
# What a def in the source sees of the locals is #3617, and a bare eval() at the
# top level of the source is #3616.
#
#     python3.14 tests/python/bare_eval_two_namespaces.py

G = 'global'
SHADOW = 'module'


def f_locals(b=3):
    return eval('sorted(locals())')


def f_locals3(b=3):
    return eval('sorted(locals())', globals(), locals())


def f_read(b=3):
    return eval('b, G, len("ab")')


def f_shadow(SHADOW='local'):
    return eval('SHADOW, globals()["SHADOW"]')


def f_globals(b=3):
    return eval('"b" in globals(), "G" in globals(), globals() is globals()')


def f_vars(b=3):
    return eval('sorted(vars())')


def f_dir(b=3):
    return eval('dir()')


def f_comp(b=3):
    return eval('[b for _ in range(2)]')


def f_lambda(b=3):
    return eval('(lambda: G)()')


def f_missing():
    return eval('nope')


def f_exec_locals(b=3):
    out = []
    exec('c = 1\nout.append(sorted(locals()))')
    return out[0]


def f_exec_write(b=3):
    exec('b = 4')
    return b


def f_exec_global(b=3):
    exec('global MADE\nMADE = b')
    return MADE


def f_exec_globals_store():
    exec('globals()["MADE2"] = 5')
    return globals().get('MADE2')


def f_exec_def(b=3):
    out = []
    exec('def g(): return G\nout.append(g())')
    return out


def f_exec_import():
    out = []
    exec('import os\nout.append("os" in locals())\nout.append("os" in globals())')
    return out


def f_two_execs():
    exec('zz = 1')
    exec('zz')
    return eval('zz')


class C:
    def m(self, b=3):
        return eval('sorted(locals())')

    def g(self, b=3):
        return eval('"b" in globals(), type(self).__name__')


lam = lambda b=3: eval('sorted(locals())')
comp = [eval('"i" in locals()') for i in range(1)]


def f_incomp(b=3):
    return [eval('sorted(locals())') for i in range(1)]


def f_unbound():
    r = eval('sorted(locals())')
    later = 1
    return r


def f_walrus(b=3):
    return eval('[(y := 1), sorted(locals())]')


def f_id(b=3):
    return eval('locals() is locals()')


CHECKS = {
    'f_locals': f_locals,
    'f_locals3': f_locals3,
    'f_read': f_read,
    'f_shadow': f_shadow,
    'f_globals': f_globals,
    'f_vars': f_vars,
    'f_dir': f_dir,
    'f_comp': f_comp,
    'f_lambda': f_lambda,
    'f_missing': f_missing,
    'f_exec_locals': f_exec_locals,
    'f_exec_write': f_exec_write,
    'f_exec_global': f_exec_global,
    'f_exec_globals_store': f_exec_globals_store,
    'f_exec_def': f_exec_def,
    'f_exec_import': f_exec_import,
    'f_two_execs': f_two_execs,
    'f_incomp': f_incomp,
    'f_unbound': f_unbound,
    'f_walrus': f_walrus,
    'f_id': f_id,
    'C.m': C().m,
    'C.g': C().g,
    'lam': lam,
    'a comprehension at module scope': lambda: comp,
    'what reached the module': lambda: [
        n for n in ('MADE', 'MADE2', 'b', 'c', 'zz') if n in globals()],
}

EXPECTED = {
    'f_locals': ['b'],
    'f_locals3': ['b'],
    'f_read': (3, 'global', 2),
    'f_shadow': ('local', 'module'),
    'f_globals': (False, True, True),
    'f_vars': ['b'],
    'f_dir': ['b'],
    'f_comp': [3, 3],
    'f_lambda': 'global',
    'f_missing': "NameError: name 'nope' is not defined",
    'f_exec_locals': ['b', 'c', 'out'],
    'f_exec_write': 3,
    'f_exec_global': 3,
    'f_exec_globals_store': 5,
    'f_exec_def': ['global'],
    'f_exec_import': [True, False],
    'f_two_execs': "NameError: name 'zz' is not defined",
    'f_incomp': [['b', 'i']],
    'f_unbound': [],
    'f_walrus': [1, ['b', 'y']],
    'f_id': True,
    'C.m': ['b', 'self'],
    'C.g': (False, 'C'),
    'lam': ['b'],
    'a comprehension at module scope': [True],
    'what reached the module': ['MADE', 'MADE2'],
}


def _value(check):
    try:
        return check()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


RESULTS = {}
for _name, _check in CHECKS.items():
    _got, _want = _value(_check), EXPECTED[_name]
    RESULTS[_name] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)
