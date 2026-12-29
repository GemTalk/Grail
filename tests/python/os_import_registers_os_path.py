"""``import os`` puts os.path, posixpath and genericpath in sys.modules (#3388).

CPython's os.py imports posixpath and stores ``sys.modules['os.path']`` while
it is imported.  Grail's os is native and already in sys.modules when a session
starts, so no body ran, and the three names were registered only when something
first read ``os.path``: ``sys.modules['os.path']`` raised KeyError until then.

genericpath is imported FIRST here on purpose.  Its own ``import os`` must not
start posixpath, which reads genericpath's names at its top: run as a script,
with nothing imported before it, that order is the one that would build
posixpath against half a module.  CPython never meets it in its default mode,
because os and posixpath are loaded at startup.
"""

import genericpath
import importlib
import sys

import os


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def genericpath_imported_first_is_whole():
    return (hasattr(genericpath, '_splitext'), callable(genericpath.exists))


def import_os_registers_os_path():
    return [k in sys.modules for k in ('os', 'os.path', 'posixpath', 'genericpath')]


def os_path_is_posixpath():
    return (sys.modules['os.path'] is os.path,
            os.path is sys.modules['posixpath'])


def from_os_import_path():
    from os import path
    return path is os.path


def import_module_os():
    return (importlib.import_module('os') is os, 'os.path' in sys.modules)


def a_deleted_entry_stays_deleted():
    """os is imported once: importing it again does not run its body again."""
    saved = sys.modules.pop('os.path')
    try:
        exec('import os', {})
        return 'os.path' in sys.modules
    finally:
        sys.modules['os.path'] = saved


def a_python_binding_of_os_path_is_kept():
    sentinel = object()
    saved_attr, saved_entry = os.path, sys.modules.pop('os.path')
    os.path = sentinel
    try:
        exec('import os', {})
        return (os.path is sentinel, 'os.path' in sys.modules)
    finally:
        os.path = saved_attr
        sys.modules['os.path'] = saved_entry


def os_path_works():
    return (os.path.join('a', 'b'), os.path.splitext('x.py'))


# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {
    'genericpath_imported_first_is_whole': outcome(genericpath_imported_first_is_whole),
    'import_os_registers_os_path': outcome(import_os_registers_os_path),
    'os_path_is_posixpath': outcome(os_path_is_posixpath),
    'from_os_import_path': outcome(from_os_import_path),
    'import_module_os': outcome(import_module_os),
    'a_deleted_entry_stays_deleted': outcome(a_deleted_entry_stays_deleted),
    'a_python_binding_of_os_path_is_kept': outcome(a_python_binding_of_os_path_is_kept),
    'os_path_works': outcome(os_path_works),
}


EXPECTED = {
    'genericpath_imported_first_is_whole': (True, True),
    'import_os_registers_os_path': [True, True, True, True],
    'os_path_is_posixpath': (True, True),
    'from_os_import_path': True,
    'import_module_os': (True, True),
    'a_deleted_entry_stays_deleted': False,
    'a_python_binding_of_os_path_is_kept': (True, False),
    'os_path_works': ('a/b', ('x', '.py')),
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
