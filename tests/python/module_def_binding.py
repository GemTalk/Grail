"""Fixture: a top-level ``def'' binds its name when its statement runs, as
CPython's does (#2166).

Grail compiles a top-level def's FUNCTION to a method of the module class
before the body runs, and an absent module slot means "that method"; so the
name used to exist from the first line of the body.  The body's first act
now marks every top-level def name unbound (GrailUnboundDef), and each def
statement removes its mark.  What has to hold, on the IR arm and the text arm
(GRAIL_IR_CODEGEN=0) alike:

  * above its def a name is unbound -- a call, a read, globals(), hasattr,
    dir(), vars(), __dict__, eval, a function or a class body reading it,
    and ``del``;
  * a later def that shadows a builtin leaves the builtin's meaning above it;
  * an assignment or a ``global'' store above the def binds the name until
    the def rebinds it;
  * of two defs of one name, code between them sees the first, and the
    second replaces it; ``@overload'' is handed each stub;
  * a circular import reading the module mid-body finds the defs above the
    import and not those below it (getattr, hasattr, ``from ... import'',
    a star import, vars, dir).

Not covered: ``del f'' of a top-level def followed by a bare call (#2362).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'module_def_binding_body'
BODY_FILE = os.path.join(HERE, BODY + '.py')


def marker_line(name, path=BODY_FILE):
    with open(path) as f:
        for n, text in enumerate(f, 1):
            if text.rstrip().endswith('# @' + name):
                return n
    raise LookupError(name)


for _name in (BODY, 'module_def_binding_cycle'):
    sys.modules.pop(_name, None)
r = dict(__import__(BODY).R)

UNBOUND = ('NameError', "name 'later' is not defined")
EXPECTED = {
    'early_call': UNBOUND,
    'early_load': UNBOUND,
    'early_namespace': (False, False, False, False, False, False,
                        False, False, False, False, 'absent', 'absent'),
    'early_eval': UNBOUND,
    'early_getattr': 'AttributeError',
    'early_from_function': (UNBOUND, UNBOUND),
    'early_class_body': "NameError name 'later' is not defined",
    'early_del': UNBOUND,
    'early_del_statement': "name 'gone_later' is not defined",
    'early_augassign': "name 'gone_later' is not defined",
    'gone_later_after': 'gone_later',
    'after_def': ('later', 'later', 'later', True, True, True),
    'builtin_above': (2, 'len', 'int', ('value', 'id')),
    'builtin_below': ('shadow', 'shadow type'),
    'assigned_above': 'assigned',
    'assigned_below': 'def',
    'global_store_above': 'stored',
    'global_store_below': 'def',
    'dup_between': ('first', 'first', True, 'dup', 'dup'),
    'dup_after': ('second', 'first', False, 'dup', 'dup'),
    'dup_arity': ('two', 'TypeError'),
    'dup_decorated': (['stub'], 'real'),
    'overload': (3, 's', 2, [False, False], [marker_line('area_int'), marker_line('area_str')]),
    'cycle': {
        'above': (True, 'later'),
        'below_hasattr': False,
        'below_getattr': 'AttributeError',
        'below_from_import': 'ImportError',
        'below_listed': (False, False, False),
        'star_import': (True, False),
    },
    'cycle_after': ('after', 'after'),
    'early_async': ('NameError', "name 'coro_later' is not defined"),
    'async_after': 'coro_later',
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-40s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
