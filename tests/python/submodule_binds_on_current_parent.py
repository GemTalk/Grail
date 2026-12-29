"""A submodule is bound on the parent sys.modules holds after its body runs (#3507).

CPython's _find_and_load_unlocked loads a submodule, then looks its parent
up in sys.modules again and sets the submodule on it; when the parent
refuses the attribute it warns with ImportWarning instead.  Grail bound the
submodule on the parent it found before the body ran, and silently: a body
that popped its parent from sys.modules and imported it again left the new
parent without the submodule, and a parent object that refuses attributes
gave no warning.

Two checks give the parent a class whose own __setattr__ refuses: an
AttributeError from it is the warning, and any other exception propagates
out of the import, as from CPython's setattr.

Each check writes its modules to a fresh directory on sys.path, imports, and
reports what is bound where.  Every EXPECTED value was produced by running
this file under CPython 3.14 (``--emit``).
"""

import os
import shutil
import sys
import tempfile
import warnings


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def in_tree(files, use):
    """Write files into a new sys.path directory and answer use().

    Warnings are recorded and answered too, by category and message; the
    tree's own modules (all named relbind_...) leave sys.modules again. Only
    those: a stdlib module a tree imports first (types) stays, because Grail
    refuses to re-import a deployed module evicted from sys.modules."""
    root = tempfile.mkdtemp()
    before = set(sys.modules)
    sys.path.insert(0, root)
    try:
        for path, text in files.items():
            full = os.path.join(root, *path.split('/'))
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, 'w') as f:
                f.write(text)
        with warnings.catch_warnings(record=True) as ws:
            warnings.simplefilter('always')
            try:
                result = use()
            except Exception as e:
                result = '%s: %s' % (type(e).__name__, e)
        return (result, [(w.category.__name__, str(w.message)) for w in ws])
    finally:
        sys.path.remove(root)
        for k in set(sys.modules) - before:
            if k.startswith('relbind_'):
                del sys.modules[k]
        shutil.rmtree(root, ignore_errors=True)


POPS_ITS_PARENT = ('import sys\n'
                   'sys.modules.pop(__package__, None)\n'
                   'from . import sub2\n')


def a_namespace_package_popped_by_its_submodule():
    def use():
        import relbind_ns.sub1
        parent = sys.modules['relbind_ns']
        return (relbind_ns.sub1.__name__, parent is relbind_ns,
                parent.sub1 is sys.modules['relbind_ns.sub1'],
                parent.sub2 is sys.modules['relbind_ns.sub2'])
    return in_tree({'relbind_ns/sub1.py': POPS_ITS_PARENT,
                    'relbind_ns/sub2.py': ''}, use)


def a_regular_package_popped_by_its_submodule():
    def use():
        import relbind_pkg.sub1
        parent = sys.modules['relbind_pkg']
        return (relbind_pkg.sub1.__name__, parent is relbind_pkg,
                sorted(n for n in ('sub1', 'sub2') if hasattr(parent, n)))
    return in_tree({'relbind_pkg/__init__.py': '',
                    'relbind_pkg/sub1.py': POPS_ITS_PARENT,
                    'relbind_pkg/sub2.py': ''}, use)


UNWRITABLE = '''import sys
class MyMod(object):
    __slots__ = ['__builtins__', '__cached__', '__doc__', '__file__', '__loader__',
                 '__name__', '__package__', '__path__', '__spec__']
    def __init__(self):
        for attr in self.__slots__:
            setattr(self, attr, globals()[attr])
sys.modules[__name__] = MyMod()
'''


def a_parent_that_refuses_the_attribute_warns():
    def use():
        import relbind_unw
        from relbind_unw import x
        return (type(relbind_unw).__name__, type(x).__name__, x.__name__,
                hasattr(relbind_unw, 'x'))
    return in_tree({'relbind_unw/__init__.py': UNWRITABLE,
                    'relbind_unw/x.py': ''}, use)


ACCEPTING = '''import sys, types
class Holder(object):
    pass
h = Holder()
for attr in ('__name__', '__path__', '__spec__', '__package__', '__file__'):
    setattr(h, attr, globals()[attr])
sys.modules[__name__] = h
'''


def a_parent_object_that_accepts_the_attribute():
    def use():
        import relbind_acc
        import relbind_acc.y
        return (type(relbind_acc).__name__,
                relbind_acc.y is sys.modules['relbind_acc.y'])
    return in_tree({'relbind_acc/__init__.py': ACCEPTING,
                    'relbind_acc/y.py': ''}, use)


def replaced_by_a_parent_whose_setattr_raises(error):
    """A submodule that replaces its parent in sys.modules with an object
    whose class's __setattr__ raises error: what the import raises, and
    whether the submodule stayed in sys.modules."""
    name = 'relbind_sa' + error.lower()
    def use():
        try:
            __import__(name + '.sub')
            raised = None
        except Exception as e:
            raised = '%s: %s' % (type(e).__name__, e)
        return (raised, type(sys.modules[name]).__name__,
                (name + '.sub') in sys.modules)
    return in_tree({name + '/__init__.py': '',
                    name + '/sub.py': 'import sys\n'
                                      'class Refuses:\n'
                                      '    def __setattr__(self, attr, value):\n'
                                      '        raise %s("no " + attr)\n'
                                      'sys.modules[__package__] = Refuses()\n' % error},
                   use)


def a_parent_setattr_that_raises_attributeerror_warns():
    return replaced_by_a_parent_whose_setattr_raises('AttributeError')


def a_parent_setattr_that_raises_typeerror_propagates():
    return replaced_by_a_parent_whose_setattr_raises('TypeError')


def a_package_that_replaces_itself_with_a_refusing_object():
    """The parent's own body puts the refusing object in sys.modules, so it is
    the parent when the submodule is registered, before the submodule's body."""
    def use():
        import relbind_self.sub
        parent = sys.modules['relbind_self']
        return (type(parent).__name__, 'sub' in vars(parent),
                hasattr(parent, 'sub'), 'relbind_self.sub' in sys.modules)
    return in_tree({'relbind_self/__init__.py':
                        'import sys\n'
                        'class Refuses:\n'
                        '    __path__ = __path__\n'
                        '    __spec__ = __spec__\n'
                        '    def __setattr__(self, attr, value):\n'
                        '        raise AttributeError("no " + attr)\n'
                        'sys.modules[__name__] = Refuses()\n',
                    'relbind_self/sub.py': ''}, use)


def a_submodule_that_replaces_itself_is_bound_as_the_replacement():
    def use():
        import relbind_rep.m
        return (relbind_rep.m.tag, sys.modules['relbind_rep'].m is sys.modules['relbind_rep.m'])
    return in_tree({'relbind_rep/__init__.py': '',
                    'relbind_rep/m.py': 'import sys, types\n'
                                        'sys.modules[__name__] = types.SimpleNamespace(tag="replacement")\n'},
                   use)


def an_ordinary_submodule_is_bound_without_warnings():
    def use():
        import relbind_ord.a.b
        return (relbind_ord.a.b.v, relbind_ord.a.__name__)
    return in_tree({'relbind_ord/__init__.py': '',
                    'relbind_ord/a/__init__.py': '',
                    'relbind_ord/a/b.py': 'v = 1\n'}, use)


# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {
    'a_namespace_package_popped_by_its_submodule': outcome(a_namespace_package_popped_by_its_submodule),
    'a_regular_package_popped_by_its_submodule': outcome(a_regular_package_popped_by_its_submodule),
    'a_parent_that_refuses_the_attribute_warns': outcome(a_parent_that_refuses_the_attribute_warns),
    'a_parent_object_that_accepts_the_attribute': outcome(a_parent_object_that_accepts_the_attribute),
    'a_parent_setattr_that_raises_attributeerror_warns': outcome(a_parent_setattr_that_raises_attributeerror_warns),
    'a_parent_setattr_that_raises_typeerror_propagates': outcome(a_parent_setattr_that_raises_typeerror_propagates),
    'a_package_that_replaces_itself_with_a_refusing_object': outcome(a_package_that_replaces_itself_with_a_refusing_object),
    'a_submodule_that_replaces_itself_is_bound_as_the_replacement': outcome(a_submodule_that_replaces_itself_is_bound_as_the_replacement),
    'an_ordinary_submodule_is_bound_without_warnings': outcome(an_ordinary_submodule_is_bound_without_warnings),
}


EXPECTED = {
    'a_namespace_package_popped_by_its_submodule': (('relbind_ns.sub1', True, True, True), []),
    'a_regular_package_popped_by_its_submodule': (('relbind_pkg.sub1', True, ['sub1', 'sub2']), []),
    'a_parent_that_refuses_the_attribute_warns': (('MyMod', 'module', 'relbind_unw.x', False), [('ImportWarning', "Cannot set an attribute on 'relbind_unw' for child module 'x'")]),
    'a_parent_object_that_accepts_the_attribute': (('Holder', True), []),
    'a_parent_setattr_that_raises_attributeerror_warns': ((None, 'Refuses', True), [('ImportWarning', "Cannot set an attribute on 'relbind_saattributeerror' for child module 'sub'")]),
    'a_parent_setattr_that_raises_typeerror_propagates': (('TypeError: no sub', 'Refuses', True), []),
    'a_package_that_replaces_itself_with_a_refusing_object': (('Refuses', False, False, True), [('ImportWarning', "Cannot set an attribute on 'relbind_self' for child module 'sub'")]),
    'a_submodule_that_replaces_itself_is_bound_as_the_replacement': (('replacement', True), []),
    'an_ordinary_submodule_is_bound_without_warnings': ((1, 'relbind_ord.a'), []),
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
