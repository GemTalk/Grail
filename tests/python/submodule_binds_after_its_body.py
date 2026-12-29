"""A submodule becomes an attribute of its package only after its body (#3507).

CPython's _find_and_load_unlocked loads the submodule and then runs
``setattr(parent, child, module)``.  Until then the package has no such
attribute, and reading it says "cannot access submodule 'child' of module
'pkg' (most likely due to a circular import)".  Grail bound the submodule when
it registered it in sys.modules, before the body ran: a cycle CPython refuses
went through, ``hasattr`` was True too early, and a name the package had
already bound was hidden from the submodule's own body.

Each check writes its packages to a fresh directory on sys.path.  Every
EXPECTED value was produced by running this file under CPython 3.14
(``--emit``).
"""

import importlib.abc
import importlib.util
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
    """Write files into a new sys.path directory and answer use()."""
    root = tempfile.mkdtemp()
    before = set(sys.modules)
    sys.path.insert(0, root)
    try:
        for path, text in files.items():
            path = os.path.join(root, path)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w') as f:
                f.write(text)
        return use()
    finally:
        sys.path.remove(root)
        for k in set(sys.modules) - before:
            if k.startswith('bindaft_'):
                del sys.modules[k]
        shutil.rmtree(root, ignore_errors=True)


def a_child_that_reads_its_package_off_the_grandparent():
    return in_tree({
        'bindaft_a/__init__.py': '',
        'bindaft_a/parent/__init__.py': 'from . import child\n',
        'bindaft_a/parent/child.py': 'import bindaft_a.parent\nbindaft_a.parent\n',
    }, lambda: __import__('bindaft_a.parent'))


def the_attribute_during_and_after_the_body():
    def use():
        import bindaft_b.sub
        return (bindaft_b.sub.has, bindaft_b.sub.registered, hasattr(bindaft_b, 'sub'))
    return in_tree({
        'bindaft_b/__init__.py': '',
        'bindaft_b/sub.py': ('import bindaft_b, sys\n'
                             'has = hasattr(bindaft_b, "sub")\n'
                             'registered = "bindaft_b.sub" in sys.modules\n'),
    }, use)


def a_cycle_through_import_as_and_from():
    def use():
        import bindaft_c.a
        return (bindaft_c.b.same, bindaft_c.a.x)
    return in_tree({
        'bindaft_c/__init__.py': '',
        'bindaft_c/a.py': 'import bindaft_c.b as b\nx = 1\n',
        'bindaft_c/b.py': ('import bindaft_c.a as a\n'
                           'from bindaft_c import a as a2\n'
                           'same = a is a2\n'),
    }, use)


def a_cycle_through_a_deeper_import_as():
    def use():
        import bindaft_i.a
        return sys.modules['bindaft_i.b'].name
    return in_tree({
        'bindaft_i/__init__.py': '',
        'bindaft_i/a/__init__.py': 'import bindaft_i.b\n',
        'bindaft_i/a/q.py': '',
        'bindaft_i/b.py': 'import bindaft_i.a.q as z\nname = z.__name__\n',
    }, use)


def a_body_that_fails_leaves_no_attribute():
    def use():
        import bindaft_d
        raised = outcome(lambda: __import__('bindaft_d.bad'))
        return (raised, hasattr(bindaft_d, 'bad'), 'bindaft_d.bad' in sys.modules)
    return in_tree({'bindaft_d/__init__.py': '', 'bindaft_d/bad.py': '1/0\n'}, use)


def a_function_named_as_its_module():
    def use():
        import bindaft_e
        return bindaft_e.thing()
    return in_tree({
        'bindaft_e/__init__.py': 'from .thing import thing\n',
        'bindaft_e/thing.py': 'def thing(): return 5\n',
    }, use)


def a_name_the_package_already_bound():
    def use():
        import bindaft_f.sub
        return (bindaft_f.sub.seen, type(bindaft_f.sub).__name__)
    return in_tree({
        'bindaft_f/__init__.py': 'sub = "mine"\n',
        'bindaft_f/sub.py': 'import bindaft_f\nseen = bindaft_f.sub\n',
    }, use)


def a_package_object_gets_one_setattr():
    def use():
        import bindaft_g.sub
        return bindaft_g.calls
    return in_tree({
        'bindaft_g/__init__.py': (
            'import sys\n'
            'class P:\n'
            '    calls = []\n'
            '    def __init__(self):\n'
            '        self.__dict__.update(sys.modules[__name__].__dict__)\n'
            '        sys.modules[__name__] = self\n'
            '    def __setattr__(self, name, value):\n'
            '        self.calls.append(name)\n'
            '        object.__setattr__(self, name, value)\n'
            'P()\n'),
        'bindaft_g/sub.py': '',
    }, use)


class Finder(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    """Loads bindaft_h.sub by running a Python function as its body."""

    def __init__(self, body):
        self.body = body

    def find_spec(self, name, path=None, target=None):
        if name == 'bindaft_h.sub':
            return importlib.util.spec_from_loader(name, self)

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        self.body(module)


def with_finder(body, use):
    finder = Finder(body)
    sys.meta_path.insert(0, finder)
    try:
        return in_tree({'bindaft_h/__init__.py': ''}, use)
    finally:
        sys.meta_path.remove(finder)


def a_custom_loader_reading_the_attribute():
    def body(module):
        import bindaft_h
        module.seen = outcome(lambda: bindaft_h.sub)

    def use():
        import bindaft_h.sub
        return (bindaft_h.sub.seen, hasattr(bindaft_h, 'sub'))
    return with_finder(body, use)


def a_custom_loader_that_fails():
    def body(module):
        raise ValueError('no')

    def use():
        import bindaft_h
        raised = outcome(lambda: __import__('bindaft_h.sub'))
        return (raised, hasattr(bindaft_h, 'sub'), outcome(lambda: bindaft_h.sub))
    return with_finder(body, use)


CASES = [
    a_child_that_reads_its_package_off_the_grandparent,
    the_attribute_during_and_after_the_body,
    a_cycle_through_import_as_and_from,
    a_cycle_through_a_deeper_import_as,
    a_body_that_fails_leaves_no_attribute,
    a_function_named_as_its_module,
    a_name_the_package_already_bound,
    a_package_object_gets_one_setattr,
    a_custom_loader_reading_the_attribute,
    a_custom_loader_that_fails,
]

# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {f.__name__: outcome(f) for f in CASES}

EXPECTED = {
    'a_child_that_reads_its_package_off_the_grandparent': "AttributeError: cannot access submodule 'parent' of module 'bindaft_a' (most likely due to a circular import)",
    'the_attribute_during_and_after_the_body': (False, True, True),
    'a_cycle_through_import_as_and_from': (True, 1),
    'a_cycle_through_a_deeper_import_as': 'bindaft_i.a.q',
    'a_body_that_fails_leaves_no_attribute': ('ZeroDivisionError: division by zero', False, False),
    'a_function_named_as_its_module': 5,
    'a_name_the_package_already_bound': ('mine', 'module'),
    'a_package_object_gets_one_setattr': ['sub'],
    'a_custom_loader_reading_the_attribute': ("AttributeError: cannot access submodule 'sub' of module 'bindaft_h' (most likely due to a circular import)", True),
    'a_custom_loader_that_fails': ('ValueError: no', False, "AttributeError: module 'bindaft_h' has no attribute 'sub'"),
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
