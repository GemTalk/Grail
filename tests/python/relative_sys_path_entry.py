"""A relative sys.path or __path__ entry is searched as CPython's FileFinder
searches it (#1254).

FileFinder makes its directory absolute: '' and '.' are the current directory,
and any other relative entry is joined to it, less one leading './'.  So a
module's __file__, __spec__.origin and __cached__, a package's __path__ and a
namespace package's portions are absolute whatever the entry's spelling.
Grail used each entry as spelled and did not search '' at all.

Each check runs in a fresh directory that is also the current one, written <d>
in the answers.  Every EXPECTED value was produced by running this file under
CPython 3.14 (``--emit``).
"""

import importlib
import importlib.machinery
import importlib.util
import os
import shutil
import sys
import tempfile
import zipfile


FILES = {
    'relentry_top.py': 'x = 1\n',
    'app/relentry_mod.py': 'x = 2\n',
    'app/relentry_pkg/__init__.py': '',
    'app/relentry_pkg/sub.py': 'x = 3\n',
    'app/relentry_ns/part.py': 'x = 4\n',
    'more/relentry_ns/other.py': 'x = 5\n',
    'more/relentry_extra.py': 'x = 6\n',
}


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def forget():
    for k in list(sys.modules):
        if k.startswith('relentry_'):
            del sys.modules[k]
    importlib.invalidate_caches()


def in_tree(use):
    """Answer use(), run in a new directory holding FILES."""
    root = os.path.realpath(tempfile.mkdtemp())
    before = os.getcwd()
    path = list(sys.path)
    forget()
    try:
        for name, text in FILES.items():
            name = os.path.join(root, name)
            os.makedirs(os.path.dirname(name), exist_ok=True)
            with open(name, 'w') as f:
                f.write(text)
        os.chdir(root)
        return clean(outcome(use), root)
    finally:
        os.chdir(before)
        sys.path[:] = path
        forget()
        shutil.rmtree(root, ignore_errors=True)


def clean(value, root):
    if isinstance(value, str):
        return value.replace(root, '<d>')
    if isinstance(value, (tuple, list)):
        return tuple(clean(v, root) for v in value)
    return value


def imported(name, *entries):
    """Import name with entries at the head of sys.path; answer its module."""
    sys.path[:0] = entries
    try:
        return importlib.import_module(name)
    finally:
        del sys.path[:len(entries)]


def paths_of(module):
    """The three paths, the cache one without its interpreter's own tag."""
    return (module.__file__, module.__spec__.origin,
            os.path.dirname(module.__cached__))


def a_named_directory():
    return in_tree(lambda: paths_of(imported('relentry_mod', 'app')))


def the_empty_entry():
    return in_tree(lambda: paths_of(imported('relentry_top', '')))


def a_dot():
    return in_tree(lambda: paths_of(imported('relentry_top', '.')))


SPELLINGS = ('./app', '././app', 'app/', './', 'app/../app')


def other_spellings():
    def use():
        found = []
        for entry in SPELLINGS:
            forget()
            name = 'relentry_top' if entry == './' else 'relentry_mod'
            found.append(outcome(lambda: imported(name, entry).__file__))
        return found
    return in_tree(use)


def an_absolute_entry_with_a_slash():
    return in_tree(lambda: paths_of(
        imported('relentry_mod', os.path.join(os.getcwd(), 'app') + '/')))


def a_package():
    def use():
        sub = imported('relentry_pkg.sub', 'app')
        package = sys.modules['relentry_pkg']
        return (package.__file__, list(package.__path__),
                package.__spec__.submodule_search_locations, sub.__file__)
    return in_tree(use)


def a_namespace_package():
    def use():
        part = imported('relentry_ns.part', 'app', 'more')
        return (list(sys.modules['relentry_ns'].__path__), part.__file__)
    return in_tree(use)


def a_namespace_package_in_the_empty_entry():
    def use():
        os.chdir('app')
        return list(imported('relentry_ns', '').__path__)
    return in_tree(use)


def a_relative_entry_of_a_package_path():
    def use():
        imported('relentry_pkg', 'app').__path__.append('more')
        return importlib.import_module('relentry_pkg.relentry_extra').__file__
    return in_tree(use)


def the_directory_changes_after_the_import():
    # An entry is read against the directory of each import, and what was
    # imported before the change keeps a path that still names its file.
    def use():
        sys.path[:0] = ['']
        top = importlib.import_module('relentry_top')
        os.chdir('more')
        importlib.invalidate_caches()
        extra = importlib.import_module('relentry_extra')
        return (top.__file__, os.path.exists(top.__file__), extra.__file__)
    return in_tree(use)


def the_directory_is_gone():
    # No relative entry can be read; an absolute one after them still is.
    def use():
        app = os.path.abspath('app')
        os.mkdir('gone')
        os.chdir('gone')
        os.rmdir(os.path.join('..', 'gone'))
        found = imported('relentry_mod', '', 'app', app).__file__
        return (found, outcome(lambda: imported('relentry_top', '', 'app')))
    return in_tree(use)


def find_spec_finds_the_same_files():
    def use():
        found = []
        for name, entry in (('relentry_mod', 'app'), ('relentry_top', ''),
                            ('relentry_top', '.'), ('relentry_mod', './app'),
                            ('relentry_mod', 'app/')):
            sys.path.insert(0, entry)
            importlib.invalidate_caches()
            spec = importlib.util.find_spec(name)
            found.append(spec and spec.origin)
            del sys.path[0]
        sys.path.insert(0, 'app')
        spec = importlib.util.find_spec('relentry_ns')
        found.append(list(spec.submodule_search_locations))
        return found
    return in_tree(use)


def the_finders():
    def use():
        finder = importlib.machinery.FileFinder
        spec = importlib.machinery.PathFinder.find_spec('relentry_mod', ['app/../app'])
        return ([finder(p).path for p in ('', '.', 'app', './app', 'app/../app')],
                spec.origin)
    return in_tree(use)


def an_archive():
    # Not a directory, so not FileFinder's: zipimport keeps the spelling.
    def use():
        with zipfile.ZipFile('relentry.zip', 'w') as z:
            z.writestr('relentry_zipped.py', 'x = 7\n')
            z.writestr('relentry_ns/zipped.py', 'x = 8\n')
        one = imported('relentry_zipped', 'relentry.zip').__file__
        many = list(imported('relentry_ns', 'more', 'relentry.zip', 'app').__path__)
        return (one, many)
    return in_tree(use)


def entries_that_are_not_str():
    return in_tree(lambda: outcome(
        lambda: imported('relentry_mod', b'app', 0, None).__file__))


CASES = [
    a_named_directory,
    the_empty_entry,
    a_dot,
    other_spellings,
    an_absolute_entry_with_a_slash,
    a_package,
    a_namespace_package,
    a_namespace_package_in_the_empty_entry,
    a_relative_entry_of_a_package_path,
    the_directory_changes_after_the_import,
    the_directory_is_gone,
    find_spec_finds_the_same_files,
    the_finders,
    an_archive,
    entries_that_are_not_str,
]

# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {f.__name__: outcome(f) for f in CASES}

EXPECTED = {
    'a_named_directory': ('<d>/app/relentry_mod.py', '<d>/app/relentry_mod.py', '<d>/app/__pycache__'),
    'the_empty_entry': ('<d>/relentry_top.py', '<d>/relentry_top.py', '<d>/__pycache__'),
    'a_dot': ('<d>/relentry_top.py', '<d>/relentry_top.py', '<d>/__pycache__'),
    'other_spellings': ('<d>/app/relentry_mod.py', '<d>/./app/relentry_mod.py', '<d>/app/relentry_mod.py', '<d>/relentry_top.py', '<d>/app/../app/relentry_mod.py'),
    'an_absolute_entry_with_a_slash': ('<d>/app/relentry_mod.py', '<d>/app/relentry_mod.py', '<d>/app/__pycache__'),
    'a_package': ('<d>/app/relentry_pkg/__init__.py', ('<d>/app/relentry_pkg',), ('<d>/app/relentry_pkg',), '<d>/app/relentry_pkg/sub.py'),
    'a_namespace_package': (('<d>/app/relentry_ns', '<d>/more/relentry_ns'), '<d>/app/relentry_ns/part.py'),
    'a_namespace_package_in_the_empty_entry': ('<d>/app/relentry_ns',),
    'a_relative_entry_of_a_package_path': '<d>/more/relentry_extra.py',
    'the_directory_changes_after_the_import': ('<d>/relentry_top.py', True, '<d>/more/relentry_extra.py'),
    'the_directory_is_gone': ('<d>/app/relentry_mod.py', "ModuleNotFoundError: No module named 'relentry_top'"),
    'find_spec_finds_the_same_files': ('<d>/app/relentry_mod.py', '<d>/relentry_top.py', '<d>/relentry_top.py', '<d>/app/relentry_mod.py', '<d>/app/relentry_mod.py', ('<d>/app/relentry_ns',)),
    'the_finders': (('<d>', '<d>', '<d>/app', '<d>/app', '<d>/app/../app'), '<d>/app/../app/relentry_mod.py'),
    'an_archive': ('relentry.zip/relentry_zipped.py', ('<d>/more/relentry_ns', 'relentry.zip/relentry_ns', '<d>/app/relentry_ns')),
    'entries_that_are_not_str': "ModuleNotFoundError: No module named 'relentry_mod'",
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
