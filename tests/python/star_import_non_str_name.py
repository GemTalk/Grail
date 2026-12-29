"""``from m import *`` with a name that is not a str raises TypeError (#3509).

CPython's import-all checks every name it is about to bind.  A non-str item
in ``m.__all__`` is "Item in m.__all__ must be str, not bytes"; with no
``__all__``, a non-str key in m's namespace is "Key in m.__dict__ must be
str, not bytes".  The names before the bad one are already bound.  A module
whose ``__name__`` is not a str gets "module __name__ must be a string" in
place of either message, and only when it has a bad name; with an
``__all__``, the namespace's keys are not looked at at all.  Grail
turned the name into its Smalltalk printString and raised AttributeError
("module 'm' has no attribute 'aByteArray'") from exec, and a module-level
star import skipped the item without a word.

Each check writes its modules to a fresh directory on sys.path and reports
what the star import raised or bound.  Every EXPECTED value was produced by
running this file under CPython 3.14 (``--emit``).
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

    Only the tree's own modules (all named starns_...) leave sys.modules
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
            if k.startswith('starns_'):
                del sys.modules[k]
        shutil.rmtree(root, ignore_errors=True)


def exec_star(name):
    """exec a star import of name into a fresh dict: (what it raised, the dict)."""
    g = {}
    try:
        exec('from %s import *' % name, g)
        raised = None
    except Exception as e:
        raised = '%s: %s' % (type(e).__name__, e)
    g.pop('__builtins__', None)
    return raised, g


def import_module_raising(name):
    try:
        __import__(name)
        return 'imported'
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


ALL_BYTES = {'starns_all.py': "__all__ = [b'invalid_type']\n"}
DICT_BYTES = {'starns_dict.py': "globals()[b'invalid_type'] = object()\n"}
# b is bound through globals(), not by an assignment, so no parse-time guess
# of the module's names binds it before the import reaches the bad item.
MIXED = {'starns_mixed.py': "a = 1\nglobals()['b'] = 2\n__all__ = ['a', 7, 'b']\n"}


def exec_an_all_item_that_is_bytes():
    def use():
        raised, g = exec_star('starns_all')
        return (raised, b'invalid_type' in g, 'invalid_type' in g)
    return in_tree(ALL_BYTES, use)


def exec_a_namespace_key_that_is_bytes():
    def use():
        raised, g = exec_star('starns_dict')
        return (raised, b'invalid_type' in g, 'invalid_type' in g)
    return in_tree(DICT_BYTES, use)


def exec_binds_the_names_before_the_bad_item():
    def use():
        raised, g = exec_star('starns_mixed')
        return (raised, sorted(k for k in g if isinstance(k, str)))
    return in_tree(MIXED, use)


def a_module_star_import_of_a_bytes_all_item():
    files = dict(ALL_BYTES)
    files['starns_imp1.py'] = 'from starns_all import *\n'
    return in_tree(files, lambda: import_module_raising('starns_imp1'))


def a_module_star_import_of_a_bytes_namespace_key():
    files = dict(DICT_BYTES)
    files['starns_imp2.py'] = 'from starns_dict import *\n'
    return in_tree(files, lambda: import_module_raising('starns_imp2'))


def a_module_star_import_binds_the_names_before_the_bad_item():
    files = dict(MIXED)
    files['starns_imp3.py'] = ('try:\n'
                               '    from starns_mixed import *\n'
                               'except TypeError as e:\n'
                               '    err = str(e)\n')

    def use():
        m = __import__('starns_imp3')
        return (m.err, hasattr(m, 'a'), hasattr(m, 'b'))
    return in_tree(files, use)


def a_str_subclass_item_is_a_name():
    files = {'starns_sub.py': ('class S(str):\n'
                               '    pass\n'
                               'x = 1\n'
                               '__all__ = [S("x")]\n')}

    def use():
        raised, g = exec_star('starns_sub')
        return (raised, g.get('x'))
    return in_tree(files, use)


def an_ordinary_star_import_still_binds_the_public_names():
    files = {'starns_ok.py': 'x = 1\n_y = 2\n'}

    def use():
        raised, g = exec_star('starns_ok')
        return (raised, g.get('x'), '_y' in g)
    return in_tree(files, use)


def a_module_name_that_is_not_a_str():
    """A non-str __name__ is only looked at to name a bad item."""
    files = {'starns_name.py': "__all__ = [b'x']\n__name__ = 7\n",
             'starns_name_ok.py': "a = 1\n__all__ = ['a']\n__name__ = 7\n"}

    def use():
        bad, _ = exec_star('starns_name')
        ok, g = exec_star('starns_name_ok')
        return (bad, ok, g.get('a'))
    return in_tree(files, use)


def an_all_beside_a_bytes_namespace_key():
    """With an __all__, the namespace's keys are not looked at."""
    files = {'starns_beside.py': "a = 1\nglobals()[b'k'] = 2\n__all__ = ['a']\n",
             'starns_imp4.py': 'from starns_beside import *\nresult = a\n'}

    def use():
        raised, g = exec_star('starns_beside')
        m = __import__('starns_imp4')
        return (raised, g.get('a'), b'k' in g, m.result)
    return in_tree(files, use)


# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {
    'exec_an_all_item_that_is_bytes': outcome(exec_an_all_item_that_is_bytes),
    'exec_a_namespace_key_that_is_bytes': outcome(exec_a_namespace_key_that_is_bytes),
    'exec_binds_the_names_before_the_bad_item': outcome(exec_binds_the_names_before_the_bad_item),
    'a_module_star_import_of_a_bytes_all_item': outcome(a_module_star_import_of_a_bytes_all_item),
    'a_module_star_import_of_a_bytes_namespace_key': outcome(a_module_star_import_of_a_bytes_namespace_key),
    'a_module_star_import_binds_the_names_before_the_bad_item': outcome(a_module_star_import_binds_the_names_before_the_bad_item),
    'a_str_subclass_item_is_a_name': outcome(a_str_subclass_item_is_a_name),
    'an_ordinary_star_import_still_binds_the_public_names': outcome(an_ordinary_star_import_still_binds_the_public_names),
    'a_module_name_that_is_not_a_str': outcome(a_module_name_that_is_not_a_str),
    'an_all_beside_a_bytes_namespace_key': outcome(an_all_beside_a_bytes_namespace_key),
}

EXPECTED = {
    'exec_an_all_item_that_is_bytes': ('TypeError: Item in starns_all.__all__ must be str, not bytes', False, False),
    'exec_a_namespace_key_that_is_bytes': ('TypeError: Key in starns_dict.__dict__ must be str, not bytes', False, False),
    'exec_binds_the_names_before_the_bad_item': ('TypeError: Item in starns_mixed.__all__ must be str, not int', ['a']),
    'a_module_star_import_of_a_bytes_all_item': 'TypeError: Item in starns_all.__all__ must be str, not bytes',
    'a_module_star_import_of_a_bytes_namespace_key': 'TypeError: Key in starns_dict.__dict__ must be str, not bytes',
    'a_module_star_import_binds_the_names_before_the_bad_item': ('Item in starns_mixed.__all__ must be str, not int', True, False),
    'a_str_subclass_item_is_a_name': (None, 1),
    'an_ordinary_star_import_still_binds_the_public_names': (None, 1, False),
    'a_module_name_that_is_not_a_str': ('TypeError: module __name__ must be a string, not int', None, 1),
    'an_all_beside_a_bytes_namespace_key': (None, 1, False, 1),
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
