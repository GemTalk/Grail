"""The globals of code exec() runs are the mapping exec() was handed (#3449).

``exec(src, g)`` then ``g['f']()``: CPython's frame of f has
``f_globals is g``, the same object as ``f.__globals__`` and as ``globals()``
inside f.  Grail answered a view of the scope the exec ran in for a live
frame -- a dict with g's keys that was not g, and a store through it reached
the scope and never g -- and None for the same frame in a traceback, so
``linecache.lazycache(filename, frame.f_globals)`` had nothing to read.

Each row below is what CPython 3.14 answers (``--emit`` printed EXPECTED).

While the exec itself runs, its body's frame, ``globals()`` and ``locals()``
still answer the live view of the scope: the names the source binds are
slots of the scope, and a store into the dict reaches a slot only at the next
exec into it (#2622), so a store through ``globals()`` there has to go to the
scope.  That is pinned in KNOWN_DIVERGENCES with CPython's answers.

A method of a class exec() made reported no globals at all (#3505): it is
compiled into its class, not into the exec'd code, and a frame looked only
there.
"""

import importlib.util
import os
import shutil
import sys
import tempfile
import traceback
import types

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def _live_frame():
    g = {'sys': sys}
    exec("def f():\n    return sys._getframe().f_globals\n", g)
    return [g['f']() is g, g['f'].__globals__ is g]


def _store_through_the_frame():
    g = {'sys': sys}
    exec("def st():\n    sys._getframe().f_globals['stored'] = 1\n    return stored\n", g)
    return [g['st'](), 'stored' in g]


def _traceback_frame():
    g = {'marker': 2}
    exec("def boom():\n    raise KeyError(marker)\n", g)
    try:
        g['boom']()
    except KeyError as e:
        fr = e.__traceback__.tb_next.tb_frame
        return [fr.f_globals is g, fr.f_code.co_name]


def _the_exec_body():
    g = {'sys': sys}
    exec("top = sys._getframe().f_globals\nglb = globals()\nloc = locals()\n", g)
    return [g['top'] is g, g['glb'] is g, g['loc'] is g]


def _the_exec_body_in_a_traceback():
    g = {}
    try:
        exec("raise ValueError('x')", g)
    except ValueError as e:
        tb = e.__traceback__
        while tb.tb_next:
            tb = tb.tb_next
        return tb.tb_frame.f_globals is g


def _store_to_a_bound_name():
    g = {}
    exec("x = 1\nglobals()['x'] = 5\nafter = x\n", g)
    return g['after']


def _a_frame_taken_early():
    g = {'sys': sys}
    exec("fr = sys._getframe()\nlate = 5\nseen = fr.f_globals.get('late')\n", g)
    return g['seen']


def _a_module_dict():
    m = types.ModuleType('exec_frame_globals_m')
    m.sys = sys
    exec("def h():\n    return sys._getframe().f_globals\n", m.__dict__)
    return m.h() is m.__dict__


def _globals_inside():
    g = {}
    exec("def gg():\n    return globals()\n"
         "def same():\n    import sys\n    return globals() is sys._getframe().f_globals\n", g)
    return [g['gg']() is g, g['same']()]


def _the_caller_frame():
    g = {'sys': sys}
    exec("def caller():\n    return callee()\n", g)

    def callee():
        return sys._getframe(1).f_globals
    g['callee'] = callee
    return g['caller']() is g


def _lambda_nested_generator():
    g = {'sys': sys}
    exec("lam = lambda: sys._getframe().f_globals\n"
         "def outer():\n    def inner():\n        return sys._getframe().f_globals\n    return inner()\n"
         "def gen():\n    yield sys._getframe().f_globals\n", g)
    return [g['lam']() is g, g['outer']() is g, next(g['gen']()) is g]


def _a_code_object():
    co = compile("def cc():\n    return sys._getframe().f_globals\n", "<cc>", "exec")
    g = {'sys': sys}
    exec(co, g)
    return g['cc']() is g


def _eval():
    g = {'sys': sys}
    f = eval("lambda: sys._getframe().f_globals", g)
    return f() is g


def _three_arguments():
    g, l = {'sys': sys}, {}
    exec("v = 7\nfg = sys._getframe().f_globals\nglb = globals()\n"
         "names = sorted(k for k in sys._getframe().f_locals if not k.startswith('__'))\n", g, l)
    return [l['fg'] is g, l['glb'] is g, 'v' in l['names']]


def _a_name_stamped_from_the_globals():
    g = {'__name__': 'named'}
    exec("T = type('T', (), {})\ndef f():\n    return f.__module__\n", g)
    return [g['T'].__module__, g['f']()]


def _a_module_a_loader_built():
    """linecache.lazycache needs the frame's globals to find the loader."""
    d = tempfile.mkdtemp()
    p = os.path.join(d, 'exec_frame_globals_lc.py')
    with open(p, 'w') as fh:
        fh.write("def boom():\n    raise KeyError('k')\n")
    try:
        spec = importlib.util.spec_from_file_location('exec_frame_globals_lc', p)
        m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(m)
        try:
            m.boom()
        except KeyError as e:
            fr = e.__traceback__.tb_next.tb_frame
            return [fr.f_globals is m.__dict__,
                    traceback.extract_tb(e.__traceback__)[-1].line]
    finally:
        shutil.rmtree(d, ignore_errors=True)


METHODS = """
class C:
    def m(self):
        return sys._getframe().f_globals
    @classmethod
    def c(cls):
        return sys._getframe().f_globals
    @staticmethod
    def s():
        return sys._getframe().f_globals
    @property
    def p(self):
        return sys._getframe().f_globals
    def nested(self):
        def inner():
            return sys._getframe().f_globals
        return inner()
    def lam(self):
        return (lambda: sys._getframe().f_globals)()
    def gen(self):
        yield sys._getframe().f_globals
    def up(self):
        return caller()
    def boom(self):
        raise KeyError(marker)
    def store(self):
        sys._getframe().f_globals['stored'] = 1
        return stored
    class Inner:
        def m(self):
            return sys._getframe().f_globals


def caller():
    return sys._getframe(1).f_globals


def make():
    class Local:
        def m(self):
            return sys._getframe().f_globals
    return Local
"""


def _methods():
    g = {'sys': sys, 'marker': 2}
    exec(METHODS, g)
    o = g['C']()
    return [o.m() is g, o.c() is g, o.s() is g, o.p is g, o.nested() is g,
            o.lam() is g, next(o.gen()) is g, o.up() is g,
            o.Inner().m() is g, g['make']()().m() is g]


def _a_method_in_a_traceback():
    g = {'sys': sys, 'marker': 2}
    exec(METHODS, g)
    try:
        g['C']().boom()
    except KeyError as e:
        fr = e.__traceback__.tb_next.tb_frame
        return [fr.f_globals is g, fr.f_code.co_name]


def _a_store_through_a_method():
    g = {'sys': sys}
    exec(METHODS, g)
    return [g['C']().store(), 'stored' in g]


def _an_inherited_method():
    """Each method has the globals of the class that defines it."""
    g = {'sys': sys}
    exec(METHODS, g)
    h = {'sys': sys, 'C': g['C']}
    exec("class D(C):\n    def d(self):\n        return sys._getframe().f_globals\n", h)

    class Here(g['C']):
        def here(self):
            return sys._getframe().f_globals
    return [h['D']().m() is g, h['D']().d() is h,
            Here().m() is g, Here().here() is globals()]


def _a_method_of_other_execs():
    src = "class E:\n    def m(self):\n        return sys._getframe().f_globals\n"
    g, l = {'sys': sys}, {}
    exec(src, g, l)
    m = types.ModuleType('exec_frame_globals_m2')
    m.sys = sys
    exec(src, m.__dict__)
    return [l['E']().m() is g, m.E().m() is m.__dict__]


def _a_method_called_while_the_exec_runs():
    g = {'sys': sys}
    exec("class R:\n"
         "    def m(self):\n"
         "        sys._getframe().f_globals['late'] = 5\n"
         "        return sys._getframe().f_globals == globals()\n"
         "same = R().m()\n"
         "seen = late\n", g)
    return [g['same'], g['seen'], g['late']]


r['a live frame of a function exec defined'] = outcome(_live_frame)
r['a store through that frame is in the dict'] = outcome(_store_through_the_frame)
r['the same frame in a traceback'] = outcome(_traceback_frame)
r['a store through globals() reaches a name the source binds'] = outcome(_store_to_a_bound_name)
r['a frame taken early sees a later binding'] = outcome(_a_frame_taken_early)
r["a module's __dict__"] = outcome(_a_module_dict)
r['globals() inside a function exec defined'] = outcome(_globals_inside)
r["a caller's frame"] = outcome(_the_caller_frame)
r['a lambda, a nested def and a generator'] = outcome(_lambda_nested_generator)
r['a compiled code object'] = outcome(_a_code_object)
r['a lambda eval made'] = outcome(_eval)
r['three arguments: the globals, and the locals in f_locals'] = outcome(_three_arguments)
r["a __name__ stamped from the globals"] = outcome(_a_name_stamped_from_the_globals)
r['a module a loader built and exec ran'] = outcome(_a_module_a_loader_built)
r['the methods of a class exec made'] = outcome(_methods)
r['a method in a traceback'] = outcome(_a_method_in_a_traceback)
r['a store through a method is in the dict'] = outcome(_a_store_through_a_method)
r['an inherited method has its own class\'s globals'] = outcome(_an_inherited_method)
r['a method of three arguments, and of a module\'s __dict__'] = outcome(_a_method_of_other_execs)
r['a method called while the exec runs'] = outcome(_a_method_called_while_the_exec_runs)


EXPECTED = {
    'a live frame of a function exec defined': [True, True],
    'a store through that frame is in the dict': [1, True],
    'the same frame in a traceback': [True, 'boom'],
    'a store through globals() reaches a name the source binds': 5,
    'a frame taken early sees a later binding': 5,
    "a module's __dict__": True,
    'globals() inside a function exec defined': [True, True],
    "a caller's frame": True,
    'a lambda, a nested def and a generator': [True, True, True],
    'a compiled code object': True,
    'a lambda eval made': True,
    'three arguments: the globals, and the locals in f_locals': [True, True, True],
    'a __name__ stamped from the globals': ['named', 'named'],
    'a module a loader built and exec ran': [True, "raise KeyError('k')"],
    'the methods of a class exec made': [True, True, True, True, True, True, True, True, True, True],
    'a method in a traceback': [True, 'boom'],
    'a store through a method is in the dict': [1, True],
    "an inherited method has its own class's globals": [True, True, True, True],
    "a method of three arguments, and of a module's __dict__": [True, True],
    'a method called while the exec runs': [True, 5, 5],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


# -- pinned: what Grail still answers differently ---------------------------

pinned = {
    'the exec body: f_globals, globals() and locals()': outcome(_the_exec_body),
    'the exec body in a traceback': outcome(_the_exec_body_in_a_traceback),
}

KNOWN_DIVERGENCES = {
    # CPython: [True, True, True] -- the dict IS the namespace.  While the exec runs, Grail
    # answers a live view of its scope, where a store reaches the names the source binds; a
    # store into the dict reaches them only at the next exec into it (#2622).
    'the exec body: f_globals, globals() and locals()': [False, False, False],
    # CPython: True.  The frame is built while the exec runs, so it has the same view.
    'the exec body in a traceback': False,
}


def stale_pins():
    """The pinned rows Grail no longer answers as pinned: fixed, so move them to EXPECTED."""
    return ['%s: got %r, pinned %r' % (k, pinned[k], v)
            for k, v in KNOWN_DIVERGENCES.items() if pinned[k] != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)
        for k, grail in KNOWN_DIVERGENCES.items():
            print('%-5s %s: %r' % ('OK' if pinned[k] == grail else 'XFAIL', k, pinned[k]))
