"""Fixture: code compiled with GRAIL_DIRECT_CALLS on, run in a session with it off.

With the flag on, ``recv.m(args)`` compiles to a direct send, and the runtime
makes that send mean what the Python call means: a miss is recovered by
loading the attribute and calling it, a synthesized setter that receives a
call diverts to the call, and a class-body store or a monkeypatch that
shadows a compiled method gets a dispatcher.  Each of those used to run only
in a session with the flag on, so code compiled with it on (the deployed
stdlib, after a default install) answered wrongly in a session started with
``GRAIL_DIRECT_CALLS=0``.

Every check runs inside ``run()``, so the classes, the stores and the patches
all happen when it is called, not when the module is compiled.
DirectCallsTestCase compiles the module with the flag on, turns the flag off,
then calls ``summary()``.  Every check holds under CPython 3.14, which is
what makes it evidence.
"""

import functools
import sys


def target(x):
    return ('orig', x)


def via(m, x):
    return m.target(x)


def run():
    r = {}

    def t(label, thunk):
        try:
            r[label] = repr(thunk())
        except Exception as e:
            r[label] = type(e).__name__ + ': ' + str(e)

    # A miss on a Python instance: a callable stored on it.
    class A:
        pass

    a = A()
    a.h = lambda x: x * 2
    t('stored_callable_on_instance', lambda: a.h(21))

    # A miss on a kernel-backed receiver: a callable stored on a function.
    def f():
        pass

    f.cb = lambda x: x + 1
    t('stored_callable_on_function', lambda: f.cb(1))

    # A miss on an int subclass instance: a classmethod of int through it.
    class MyInt(int):
        pass

    t('int_subclass_classmethod', lambda: MyInt(5).from_bytes(b'\x02', 'big'))

    # A call that lands on a synthesized setter: a class attribute holding a
    # callable, and a read-only property answering one.
    class K:
        attr = len

    def call_attr(c, x):
        return c.attr(x)

    t('class_attr_callable', lambda: (call_attr(K, [1, 2, 3]), K.attr is len))

    class P:
        @property
        def prop(self):
            return lambda x: x + 100

    def call_prop(o, x):
        return o.prop(x)

    t('property_returning_callable', lambda: call_prop(P(), 1))

    # A class-body store that shadows a method: a stored function over an
    # inherited def, and a decorator's wrapper over the def it wraps.
    class Base:
        def m(self):
            return 'base'

    class C(Base):
        m = lambda self: 'stored'

    def call_m(o):
        return o.m()

    t('class_body_store_shadows', lambda: call_m(C()))

    seen = []

    def counting(fn):
        @functools.wraps(fn)
        def w(*a, **k):
            seen.append(fn.__name__)
            return fn(*a, **k)
        return w

    class W:
        @counting
        def m(self, x):
            return x

    def call_wm(o, x):
        return o.m(x)

    t('decorated_method_wrapper_runs', lambda: (call_wm(W(), 7), list(seen)))

    # A monkeypatch that shadows a method: a list method patched on a list
    # subclass, and a module function patched on its module.
    class L(list):
        pass

    L.append = lambda self, x: ('patched', x)

    def ap(o, x):
        return o.append(x)

    t('patched_kernel_method', lambda: ap(L(), 1))

    me = sys.modules[__name__]
    saved = me.target
    me.target = lambda x: ('patched', x)
    try:
        t('patched_module_function', lambda: via(me, 1))
    finally:
        me.target = saved
    t('module_function_restored', lambda: via(me, 2))

    return r


EXPECTED = {
    'class_attr_callable': '(3, True)',
    'class_body_store_shadows': "'stored'",
    'decorated_method_wrapper_runs': "(7, ['m'])",
    'int_subclass_classmethod': '2',
    'module_function_restored': "('orig', 2)",
    'patched_kernel_method': "('patched', 1)",
    'patched_module_function': "('patched', 1)",
    'property_returning_callable': '101',
    'stored_callable_on_function': '2',
    'stored_callable_on_instance': '42',
}


def mismatches(r):
    return sorted(k for k in EXPECTED if r.get(k) != EXPECTED[k])


def summary():
    r = run()
    return '%d checks, %d disagreeing %r' % (len(EXPECTED), len(mismatches(r)), mismatches(r))


if __name__ == '__main__':
    r = run()
    if '--emit' in sys.argv:
        for name in sorted(r):
            print('    %r: %r,' % (name, r[name]))
    else:
        for name in sorted(EXPECTED):
            print('%-4s %s %s' % ('OK' if r.get(name) == EXPECTED[name] else 'FAIL', name, r.get(name)))
