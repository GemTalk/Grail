"""A relative import with no package to resolve against raises ImportError (#3508).

``from . import x`` in a module imported from a sys.path directory, not from
a package, has no parent package, and ``from .. import x`` in ``pkg.mod``
climbs past the top-level package.  CPython raises ImportError for both:
"attempted relative import with no known parent package" and "attempted
relative import beyond top-level package".  Grail resolved the name when it
compiled the module, so the first became the empty name (ValueError: Empty
module name) and the second was cut short to an ABSOLUTE import, which
quietly imported a top-level module of that name if there was one.

Each check writes its modules to a fresh directory on sys.path, imports one,
and reports what the import raised or bound.  Every EXPECTED value was
produced by running this file under CPython 3.14 (``--emit``).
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


def import_from_tree(files, name, use=None):
    """Write files into a new sys.path directory, import name, then clean up.

    Answers use(module), or 'imported' when there is no use, or the error the
    import raised.  The modules it imported leave sys.modules again."""
    root = tempfile.mkdtemp()
    before = set(sys.modules)
    sys.path.insert(0, root)
    try:
        for path, text in files.items():
            full = os.path.join(root, *path.split('/'))
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, 'w') as f:
                f.write(text)
        try:
            m = __import__(name, fromlist=['*'])
        except Exception as e:
            return '%s: %s' % (type(e).__name__, e)
        return 'imported' if use is None else use(m)
    finally:
        sys.path.remove(root)
        for k in set(sys.modules) - before:
            del sys.modules[k]
        shutil.rmtree(root, ignore_errors=True)


SIBLING = {'relimp_fx_sib.py': 'value = "the top-level sibling"\n'}


def from_dot_import_in_a_top_level_module():
    return import_from_tree(
        {'relimp_fx_a.py': 'from . import relimp_fx_sib\n', **SIBLING},
        'relimp_fx_a')


def from_dot_name_import_in_a_top_level_module():
    # A top-level module of that name exists, and must not be what it finds.
    return import_from_tree(
        {'relimp_fx_b.py': 'from .relimp_fx_sib import value\n', **SIBLING},
        'relimp_fx_b', lambda m: m.value)


def from_dot_star_import_in_a_top_level_module():
    return import_from_tree(
        {'relimp_fx_c.py': 'from .relimp_fx_sib import *\n', **SIBLING},
        'relimp_fx_c', lambda m: m.value)


def from_dot_dot_import_past_the_top_level_package():
    return import_from_tree(
        {'relimp_fx_pkg/__init__.py': '',
         'relimp_fx_pkg/mod.py': 'from .. import relimp_fx_sib\n', **SIBLING},
        'relimp_fx_pkg.mod')


def from_dot_dot_name_import_past_the_top_level_package():
    return import_from_tree(
        {'relimp_fx_pkg/__init__.py': '',
         'relimp_fx_pkg/mod.py': 'from ..relimp_fx_sib import value\n', **SIBLING},
        'relimp_fx_pkg.mod', lambda m: m.value)


def three_dots_in_a_package_init():
    return import_from_tree(
        {'relimp_fx_pkg/__init__.py': '',
         'relimp_fx_pkg/sub/__init__.py': 'from ... import relimp_fx_sib\n',
         **SIBLING},
        'relimp_fx_pkg.sub')


def the_error_is_raised_when_a_def_runs():
    def use(m):
        return (m.before, outcome(m.f))
    return import_from_tree(
        {'relimp_fx_d.py': 'before = "module ran"\n'
                           'def f():\n'
                           '    from . import relimp_fx_sib\n'
                           '    return relimp_fx_sib\n', **SIBLING},
        'relimp_fx_d', use)


def the_error_is_raised_in_a_class_body():
    return import_from_tree(
        {'relimp_fx_e.py': 'class C:\n'
                           '    from .relimp_fx_sib import value\n', **SIBLING},
        'relimp_fx_e', lambda m: m.C.value)


def the_error_is_raised_in_a_class_body_try():
    return import_from_tree(
        {'relimp_fx_g.py': 'class C:\n'
                           '    try:\n'
                           '        from . import relimp_fx_sib\n'
                           '    except ImportError as e:\n'
                           '        caught = type(e).__name__\n', **SIBLING},
        'relimp_fx_g', lambda m: m.C.caught)


def the_error_is_raised_when_a_method_runs():
    def use(m):
        return outcome(m.C().m)
    return import_from_tree(
        {'relimp_fx_h.py': 'class C:\n'
                           '    def m(self):\n'
                           '        from .relimp_fx_sib import value\n'
                           '        return value\n', **SIBLING},
        'relimp_fx_h', use)


def an_except_import_error_catches_it():
    return import_from_tree(
        {'relimp_fx_f.py': 'try:\n'
                           '    from . import relimp_fx_sib\n'
                           'except ImportError as e:\n'
                           '    caught = type(e).__name__\n', **SIBLING},
        'relimp_fx_f', lambda m: m.caught)


def imports_that_do_resolve_still_bind():
    def use(m):
        return (m.a, m.b, m.c, m.d)
    return import_from_tree(
        {'relimp_fx_pkg/__init__.py': 'from . import one\n'
                                      'from .one import a\n',
         'relimp_fx_pkg/one.py': 'a = 1\n',
         'relimp_fx_pkg/two.py': 'from .one import a\n'
                                 'from . import one as b\n',
         'relimp_fx_pkg/sub/__init__.py': '',
         'relimp_fx_pkg/sub/three.py': 'from .. import two\n'
                                       'from ..one import a\n'
                                       'b = two.a\n'
                                       'c = two.b.a\n'
                                       'from ..sub import three as me\n'
                                       'd = me.__name__\n'},
        'relimp_fx_pkg.sub.three', use)


# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {
    'from_dot_import_in_a_top_level_module': outcome(from_dot_import_in_a_top_level_module),
    'from_dot_name_import_in_a_top_level_module': outcome(from_dot_name_import_in_a_top_level_module),
    'from_dot_star_import_in_a_top_level_module': outcome(from_dot_star_import_in_a_top_level_module),
    'from_dot_dot_import_past_the_top_level_package': outcome(from_dot_dot_import_past_the_top_level_package),
    'from_dot_dot_name_import_past_the_top_level_package': outcome(from_dot_dot_name_import_past_the_top_level_package),
    'three_dots_in_a_package_init': outcome(three_dots_in_a_package_init),
    'the_error_is_raised_when_a_def_runs': outcome(the_error_is_raised_when_a_def_runs),
    'the_error_is_raised_in_a_class_body': outcome(the_error_is_raised_in_a_class_body),
    'the_error_is_raised_in_a_class_body_try': outcome(the_error_is_raised_in_a_class_body_try),
    'the_error_is_raised_when_a_method_runs': outcome(the_error_is_raised_when_a_method_runs),
    'an_except_import_error_catches_it': outcome(an_except_import_error_catches_it),
    'imports_that_do_resolve_still_bind': outcome(imports_that_do_resolve_still_bind),
}


EXPECTED = {
    'from_dot_import_in_a_top_level_module': 'ImportError: attempted relative import with no known parent package',
    'from_dot_name_import_in_a_top_level_module': 'ImportError: attempted relative import with no known parent package',
    'from_dot_star_import_in_a_top_level_module': 'ImportError: attempted relative import with no known parent package',
    'from_dot_dot_import_past_the_top_level_package': 'ImportError: attempted relative import beyond top-level package',
    'from_dot_dot_name_import_past_the_top_level_package': 'ImportError: attempted relative import beyond top-level package',
    'three_dots_in_a_package_init': 'ImportError: attempted relative import beyond top-level package',
    'the_error_is_raised_when_a_def_runs': ('module ran', 'ImportError: attempted relative import with no known parent package'),
    'the_error_is_raised_in_a_class_body': 'ImportError: attempted relative import with no known parent package',
    'the_error_is_raised_in_a_class_body_try': 'ImportError',
    'the_error_is_raised_when_a_method_runs': 'ImportError: attempted relative import with no known parent package',
    'an_except_import_error_catches_it': 'ImportError',
    'imports_that_do_resolve_still_bind': (1, 1, 1, 'relimp_fx_pkg.sub.three'),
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
