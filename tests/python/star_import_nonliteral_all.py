"""A module-level ``from m import *`` binds only m.__all__'s names (#3548).

When m binds ``__all__`` to anything but a literal list or tuple of strings --
``['a'] + []``, ``tuple([...])``, another module's ``__all__`` plus its own,
or an ``__all__`` assigned inside a ``try`` -- Grail's compiler cannot read the
names, and it guessed every public top-level name of m instead.  Each guessed
name m had was bound, so ``from m import *`` in a module body bound names
``__all__`` leaves out.  CPython binds only ``__all__``'s.  exec's star import
was already right.

Each check writes its modules to a fresh directory on sys.path, imports a
module whose body does the star import, and reports which candidate names it
bound.  Every EXPECTED value was produced by running this file under CPython
3.14 (``--emit``).
"""

import os
import shutil
import sys
import tempfile


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def in_tree(files, use):
    """Write files into a new sys.path directory and answer use().

    Only the tree's own modules (all named starnl_...) leave sys.modules
    again: Grail refuses to re-import a deployed stdlib module evicted from
    sys.modules."""
    root = tempfile.mkdtemp()
    before = set(sys.modules)
    sys.path.insert(0, root)
    try:
        for path, text in files.items():
            with open(os.path.join(root, path), 'w') as f:
                f.write(text)
        return use()
    finally:
        sys.path.remove(root)
        for k in set(sys.modules) - before:
            if k.startswith('starnl_'):
                del sys.modules[k]
        shutil.rmtree(root, ignore_errors=True)


BODY = "a = 1\nb = 2\ndef f(): pass\nclass C: pass\n_p = 3\n"
CANDIDATES = ('C', '_p', 'a', 'b', 'f')


def bound_by_module_star_import(source, user, candidates=CANDIDATES, extra=None):
    """The names among candidates that ``from <source> import *`` binds in a
    module body, the source module being given as its text."""
    files = {'starnl_src_%s.py' % user: source,
             'starnl_%s.py' % user: (
                 'from starnl_src_%s import *\n'
                 'bound = sorted(n for n in %r if n in globals())\n' % (user, candidates))}
    if extra:
        files.update(extra)
    return in_tree(files, lambda: __import__('starnl_%s' % user).bound)


def a_list_expression_all():
    return bound_by_module_star_import(BODY + "__all__ = ['a'] + []\n", 'listexpr')


def a_tuple_call_all():
    return bound_by_module_star_import(BODY + "__all__ = tuple(['a'])\n", 'tuplecall')


def an_all_assigned_inside_a_try():
    return bound_by_module_star_import(
        BODY + "try:\n    __all__ = ['a']\nexcept Exception:\n    pass\n", 'intry')


def a_computed_all_naming_a_name_bound_through_globals():
    return bound_by_module_star_import(
        BODY + "globals()['d'] = 4\n__all__ = ['a'] + ['d']\n", 'dynamic',
        candidates=('a', 'b', 'd'))


def an_all_built_from_another_modules_all():
    base = {'starnl_base.py': "p = 1\nq = 2\n__all__ = ['p']\n"}
    source = ("from starnl_base import *\n"
              "import starnl_base\n"
              "y = 1\n"
              "z = 2\n"
              "__all__ = ['y'] + starnl_base.__all__\n")
    return bound_by_module_star_import(
        source, 'combined', candidates=('p', 'q', 'starnl_base', 'y', 'z'), extra=base)


def an_all_under_a_false_if_binds_every_public_name():
    return bound_by_module_star_import(
        BODY + "if False:\n    __all__ = ['a']\n", 'falseif')


def no_all_binds_every_public_name():
    return bound_by_module_star_import(BODY, 'noall')


def a_function_reads_a_name_from_a_computed_all():
    files = {'starnl_src_fn.py': BODY + "__all__ = ['a'] + []\n",
             'starnl_fn.py': ('from starnl_src_fn import *\n'
                              'def g():\n'
                              '    return a\n'
                              'result = g()\n')}
    return in_tree(files, lambda: __import__('starnl_fn').result)


def exec_of_a_list_expression_all():
    files = {'starnl_src_exec.py': BODY + "__all__ = ['a'] + []\n"}

    def use():
        g = {}
        exec('from starnl_src_exec import *', g)
        return sorted(n for n in CANDIDATES if n in g)
    return in_tree(files, use)


# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {
    'a_list_expression_all': outcome(a_list_expression_all),
    'a_tuple_call_all': outcome(a_tuple_call_all),
    'an_all_assigned_inside_a_try': outcome(an_all_assigned_inside_a_try),
    'a_computed_all_naming_a_name_bound_through_globals': outcome(a_computed_all_naming_a_name_bound_through_globals),
    'an_all_built_from_another_modules_all': outcome(an_all_built_from_another_modules_all),
    'an_all_under_a_false_if_binds_every_public_name': outcome(an_all_under_a_false_if_binds_every_public_name),
    'no_all_binds_every_public_name': outcome(no_all_binds_every_public_name),
    'a_function_reads_a_name_from_a_computed_all': outcome(a_function_reads_a_name_from_a_computed_all),
    'exec_of_a_list_expression_all': outcome(exec_of_a_list_expression_all),
}

EXPECTED = {
    'a_list_expression_all': ['a'],
    'a_tuple_call_all': ['a'],
    'an_all_assigned_inside_a_try': ['a'],
    'a_computed_all_naming_a_name_bound_through_globals': ['a', 'd'],
    'an_all_built_from_another_modules_all': ['p', 'y'],
    'an_all_under_a_false_if_binds_every_public_name': ['C', 'a', 'b', 'f'],
    'no_all_binds_every_public_name': ['C', 'a', 'b', 'f'],
    'a_function_reads_a_name_from_a_computed_all': 1,
    'exec_of_a_list_expression_all': ['a'],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
