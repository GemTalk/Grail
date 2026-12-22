"""What test_pkg asks of imports and namespaces, case by case.

Three things it found, each now answered as CPython 3.14 does:

* A directory on the path that holds both ``t4.py`` and a package ``t4/``
  imports the PACKAGE (#2735): CPython's FileFinder tries ``__init__`` before
  any module file.  A directory with no ``__init__.py`` is only a namespace
  portion, so a module file beside it still wins, in importlib.machinery's
  PathFinder too.
* Every module built from source has ``__doc__`` in its namespace, None
  when there is no docstring, so ``dir(m)`` and ``vars(m)`` list it.  Grail
  answered the read and left it out of both.  (Grail's native modules, such
  as math and sys, still list none of ``__name__``, ``__doc__``,
  ``__loader__`` and ``__package__``; that is not covered here.)
* ``exec(code, g, l)`` and ``eval(code, g, l)``: ``locals()``, ``vars()`` and a
  bare ``dir()`` at the top of the code list ``l`` alone, and ``locals() is
  l`` (#2736).  Grail listed the globals too.

Each case runs in its own function, and an exception is recorded as its type
and message.  Every expectation was measured against CPython 3.14.8 with
``--emit``.
"""

import os
import sys
import tempfile
import types
import importlib.machinery

RESULTS = {}

ROOT = tempfile.mkdtemp()


def write(rel, text=''):
    path = os.path.join(ROOT, *rel.split('/'))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)


write('pkgns_t4.py', "kind = 'module'\n")
write('pkgns_t4/__init__.py', "kind = 'package'\n")
write('pkgns_nsx.py', "kind = 'module'\n")
os.makedirs(os.path.join(ROOT, 'pkgns_nsx'))
os.makedirs(os.path.join(ROOT, 'pkgns_onlyns'))
write('pkgns_t7/__init__.py')
write('pkgns_t7/sub.py', "kind = 'module'\n")
write('pkgns_t7/sub/__init__.py', "kind = 'package'\n")
write('pkgns_plain.py', 'x = 1\n')
write('pkgns_docd.py', '"the doc"\nx = 1\n')
write('pkgns_assigns.py', "__doc__ = 'assigned'\n")
write('pkgns_pkg/__init__.py', "__all__ = ['a']\n")
sys.path.insert(0, ROOT)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def package_beats_module():
    import pkgns_t4
    return (pkgns_t4.kind, os.path.basename(pkgns_t4.__file__),
            pkgns_t4.__spec__.submodule_search_locations is not None)


def module_beats_namespace_dir():
    import pkgns_nsx
    return pkgns_nsx.kind, os.path.basename(pkgns_nsx.__file__)


def subpackage_beats_submodule():
    import pkgns_t7.sub
    return pkgns_t7.sub.kind, hasattr(pkgns_t7.sub, '__path__')


def pathfinder(name):
    spec = importlib.machinery.PathFinder.find_spec(name, [ROOT])
    if spec is None:
        return None
    locations = spec.submodule_search_locations
    return (spec.origin and os.path.basename(spec.origin),
            None if locations is None else [os.path.basename(p) for p in locations])


def doc_entry(name):
    module = __import__(name)
    return '__doc__' in vars(module), '__doc__' in dir(module), module.__doc__


def exec_listing(fn_name):
    ns = {}
    exec("x = 1\nresult = sorted(%s())\n" % fn_name, {'g': 1}, ns)
    return ns['result']


def eval_dir():
    return sorted(eval('dir()', {'g': 1}, {'self': 0}))


def exec_locals_identity():
    ns = {}
    exec('locs = locals()', {}, ns)
    return ns['locs'] is ns


def bound_listed_then_deleted():
    ns = {}
    exec('a = 1\nlocals()\ndel a\n', {}, ns)
    return sorted(ns)


def seeded_local_deleted_before_listing():
    ns = {'a': 1}
    exec('del a\nk = sorted(locals())\n', {}, ns)
    return ns['k'], sorted(ns)


def global_name_not_listed():
    g = {}
    ns = {}
    exec('global gg\ngg = 1\nk = sorted(locals())\n', g, ns)
    return ns['k'], g.get('gg'), 'gg' in ns


def unchanged_globals_hidden():
    ns = {}
    exec('k = sorted(dir())\n', {'g1': 1, 'g2': 2}, ns)
    return ns['k']


def rebound_global_name_is_local():
    g = {'g1': 1}
    ns = {}
    exec('g1 = 5\nk = sorted(locals())\n', g, ns)
    return ns['k'], g['g1'], ns['g1']


def listing_then_rebinding():
    ns = {}
    exec('a = 1\nfirst = dict(locals())\na = 2\n', {}, ns)
    return ns['first'], ns['a']


def nested_exec():
    inner = {}
    exec("exec('y = 2\\nk = sorted(locals())\\n', {}, inner)\n", {'inner': inner}, {})
    return inner['k']


def module_globals_as_globals():
    ns = {'self': 0}
    exec('import os as _o\nk = sorted(dir())\n', globals(), ns)
    return ns['k']


CASES = {
    'package beats module': package_beats_module,
    'module beats namespace dir': module_beats_namespace_dir,
    'subpackage beats submodule': subpackage_beats_submodule,
    'PathFinder, module beats namespace dir': lambda: pathfinder('pkgns_nsx'),
    'PathFinder, package beats module': lambda: pathfinder('pkgns_t4'),
    'PathFinder, namespace dir alone': lambda: pathfinder('pkgns_onlyns'),
    'PathFinder, nothing': lambda: pathfinder('pkgns_missing'),
    'no docstring': lambda: doc_entry('pkgns_plain'),
    'docstring': lambda: doc_entry('pkgns_docd'),
    'body assigns __doc__': lambda: doc_entry('pkgns_assigns'),
    'package without docstring': lambda: doc_entry('pkgns_pkg'),
    'types.ModuleType': lambda: '__doc__' in vars(types.ModuleType('pkgns_made')),
    'exec dir()': lambda: exec_listing('dir'),
    'exec locals()': lambda: exec_listing('locals'),
    'exec vars()': lambda: exec_listing('vars'),
    'eval dir()': eval_dir,
    'exec locals() is the locals mapping': exec_locals_identity,
    'bound, listed, then deleted': bound_listed_then_deleted,
    'seeded local deleted before listing': seeded_local_deleted_before_listing,
    'global name not listed': global_name_not_listed,
    'unchanged globals hidden': unchanged_globals_hidden,
    'rebound global name is a local': rebound_global_name_is_local,
    'listing, then rebinding': listing_then_rebinding,
    'nested exec': nested_exec,
    'module globals() as globals': module_globals_as_globals,
}

ACTUAL = {name: outcome(fn) for name, fn in CASES.items()}

EXPECTED = {'package beats module': ('package', '__init__.py', True),
            'module beats namespace dir': ('module', 'pkgns_nsx.py'),
            'subpackage beats submodule': ('package', True),
            'PathFinder, module beats namespace dir': ('pkgns_nsx.py', None),
            'PathFinder, package beats module': ('__init__.py', ['pkgns_t4']),
            'PathFinder, namespace dir alone': (None, ['pkgns_onlyns']),
            'PathFinder, nothing': None,
            'no docstring': (True, True, None),
            'docstring': (True, True, 'the doc'),
            'body assigns __doc__': (True, True, 'assigned'),
            'package without docstring': (True, True, None),
            'types.ModuleType': True,
            'exec dir()': ['x'],
            'exec locals()': ['x'],
            'exec vars()': ['x'],
            'eval dir()': ['self'],
            'exec locals() is the locals mapping': True,
            'bound, listed, then deleted': [],
            'seeded local deleted before listing': ([], ['k']),
            'global name not listed': ([], 1, False),
            'unchanged globals hidden': [],
            'rebound global name is a local': (['g1'], 1, 5),
            'listing, then rebinding': ({'a': 1}, 2),
            'nested exec': ['y'],
            'module globals() as globals': ['_o', 'self']}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)
