"""Fixture: deleting a top-level def unbinds its name for a CALL too (#2362,
#2390, #2411), as CPython's ``del`` does.

Grail compiles a top-level def's function to a METHOD of the module class,
and an empty module slot means "that method" to a read and to the compiled
bare call.  So a delete that emptied the slot brought the def back:

  * ``del f; f()`` ran the deleted def (#2362);
  * ``global f; del f`` in a function did nothing, and ``del globals()['f']``
    and ``globals().pop('f')`` raised KeyError (#2390);
  * ``f = ...; del f`` above ``def f`` made ``f()`` run the def before its
    statement had (#2411), the builtin of that name included.

A delete in a module built fresh now stores the marker a def whose statement
has not run holds (GrailUnboundDef, #2166), which every reader and the bare
call treat as unbound.  Every check below is CPython 3.14's answer; the
module runs them in its body, as ``__main__`` or imported, and imports
deleted_top_level_defs_mod fresh for the delete in another module's body.

Not covered here: a COMMITTED module (a deployed one, an app's ``__main__``)
keeps a session-local tombstone, and a bare call there still reaches the
method (ModuleDeletedDefTestCase, runModuleBindTest.gs).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

r = {}
ME = sys.modules[__name__]


def _try(thunk):
    try:
        return thunk()
    except BaseException as e:
        return (type(e).__name__, str(e))


# -- #2362: ``del f`` in the body, after the def ran -------------------------

def k():
    return 'k'


k_before = k()
k_handle = k
del k


def calls_k():
    return k()


r['del_then_call'] = _try(lambda: k())
r['del_then_call_in_def'] = _try(calls_k)
r['del_then_read'] = _try(lambda: k)
r['del_then_namespace'] = ('k' in globals(), 'k' in dir(), hasattr(ME, 'k'), 'k' in vars(ME))
r['del_handle_still_calls'] = (k_before, _try(k_handle))


def again():
    global k
    del k


r['del_twice'] = _try(again)


def countdown(n):
    return countdown(n - 1) if n else 'done'


countdown_handle = countdown
del countdown
r['del_recursion_through_handle'] = _try(lambda: countdown_handle(2))


def two(a, b=2, *rest, key=None):
    return (a, b, rest, key)


del two
r['del_with_parameters'] = _try(lambda: two(1, 2, 3, key=4))


def len(x):
    return 'shadow'


len_while_bound = len([1])
del len


def calls_len():
    return len([1, 2])


r['del_builtin_named'] = (len_while_bound, _try(lambda: len([1])), _try(calls_len))


# -- a later binding after the delete -----------------------------------------

def redefined():
    return 'first'


del redefined
r['del_between_two_defs'] = _try(lambda: redefined())


def redefined():
    return 'second'


r['def_after_del'] = (_try(lambda: redefined()), 'redefined' in globals())


def reassigned():
    return 'def'


del reassigned
reassigned = lambda: 'assigned'
r['assign_after_del'] = (_try(lambda: reassigned()), 'reassigned' in globals())


# -- #2390: ``global f; del f`` in a function, globals(), delattr ------------

def p():
    return 'p'


def kill_p():
    global p
    del p


kill_p()
r['global_del'] = (_try(lambda: p()), _try(lambda: p), 'p' in globals(), _try(kill_p))


def w():
    return 'w1'


def kill_w():
    global w
    del w


kill_w()
r['global_del_between_two_defs'] = _try(lambda: w())


def w():
    return 'w2'


r['global_del_then_def'] = (_try(lambda: w()), 'w' in globals())


def q():
    return 'q'


del globals()['q']
r['del_globals_item'] = (_try(lambda: q()), 'q' in globals())


def q2():
    return 'q2'


popped = globals().pop('q2')
r['globals_pop'] = (popped(), _try(lambda: q2()), 'q2' in globals(),
                    globals().pop('q2', 'default'), _try(lambda: globals().pop('q2')))


def q3():
    return 'q3'


r['globals_delitem_answers_none'] = globals().__delitem__('q3')
r['globals_delitem_unbinds'] = _try(lambda: q3())


def cached():
    return 'cached'


cached_read = cached          # a read can leave the function's handle in the slot
del globals()['cached']
r['del_globals_item_after_a_read'] = (_try(lambda: cached()), cached_read())


def s():
    return 's'


delattr(ME, 's')
r['delattr'] = (_try(lambda: s()), hasattr(ME, 's'), 's' in globals(),
                _try(lambda: delattr(ME, 's')))


def s2():
    return 'first'


delattr(ME, 's2')


def s2():
    return 'second'


r['delattr_then_def'] = (_try(lambda: s2()), hasattr(ME, 's2'))


# -- a delete in another module's body, and from outside ---------------------

sys.modules.pop('deleted_top_level_defs_mod', None)
import deleted_top_level_defs_mod as mod

r['fresh_import_body_del'] = (mod.before, mod.call_gone(), hasattr(mod, 'gone'),
                              'gone' in vars(mod))
del mod.outside
r['fresh_import_del_attribute'] = (mod.call_outside(), hasattr(mod, 'outside'))
popped_there = vars(mod).pop('popped')
r['fresh_import_vars_pop'] = (popped_there(), mod.call_popped(), 'popped' in dir(mod))


# -- #2411: assigned, deleted, and a def lower down --------------------------

foo = lambda: 'assigned'
r['assigned_before_def'] = _try(lambda: foo())
del foo


def calls_foo():
    return foo()


r['assigned_deleted_above_def'] = (_try(lambda: foo()), _try(calls_foo), 'foo' in globals())


def foo():
    return 'def'


r['assigned_deleted_then_def'] = (_try(lambda: foo()), _try(calls_foo), foo.__name__)

abs = lambda x: 'assigned'
r['builtin_named_assigned'] = _try(lambda: abs(-1))
del abs


def calls_abs():
    return abs(-2)


r['builtin_named_deleted_above_def'] = (_try(lambda: abs(-1)), _try(calls_abs))


def abs(x):
    return 'def'


r['builtin_named_def_after'] = (_try(lambda: abs(-1)), _try(calls_abs))


NAME_K = ('NameError', "name 'k' is not defined")
EXPECTED = {
    'del_then_call': NAME_K,
    'del_then_call_in_def': NAME_K,
    'del_then_read': NAME_K,
    'del_then_namespace': (False, False, False, False),
    'del_handle_still_calls': ('k', 'k'),
    'del_twice': NAME_K,
    'del_recursion_through_handle': ('NameError', "name 'countdown' is not defined"),
    'del_with_parameters': ('NameError', "name 'two' is not defined"),
    'del_builtin_named': ('shadow', 1, 2),
    'del_between_two_defs': ('NameError', "name 'redefined' is not defined"),
    'def_after_del': ('second', True),
    'assign_after_del': ('assigned', True),
    'global_del': (('NameError', "name 'p' is not defined"),
                   ('NameError', "name 'p' is not defined"), False,
                   ('NameError', "name 'p' is not defined")),
    'global_del_between_two_defs': ('NameError', "name 'w' is not defined"),
    'global_del_then_def': ('w2', True),
    'del_globals_item': (('NameError', "name 'q' is not defined"), False),
    'globals_pop': ('q2', ('NameError', "name 'q2' is not defined"), False, 'default',
                    ('KeyError', "'q2'")),
    'globals_delitem_answers_none': None,
    'globals_delitem_unbinds': ('NameError', "name 'q3' is not defined"),
    'del_globals_item_after_a_read': (('NameError', "name 'cached' is not defined"), 'cached'),
    'delattr': (('NameError', "name 's' is not defined"), False, False,
                ('AttributeError', "'module' object has no attribute 's'")),
    'delattr_then_def': ('second', True),
    'fresh_import_body_del': ('gone', ('NameError', "name 'gone' is not defined"), False, False),
    'fresh_import_del_attribute': (('NameError', "name 'outside' is not defined"), False),
    'fresh_import_vars_pop': ('popped', ('NameError', "name 'popped' is not defined"), False),
    'assigned_before_def': 'assigned',
    'assigned_deleted_above_def': (('NameError', "name 'foo' is not defined"),
                                   ('NameError', "name 'foo' is not defined"), False),
    'assigned_deleted_then_def': ('def', 'def', 'foo'),
    'builtin_named_assigned': 'assigned',
    'builtin_named_deleted_above_def': (1, 2),
    'builtin_named_def_after': ('def', 'def'),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-34s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
