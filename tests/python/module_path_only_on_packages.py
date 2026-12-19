"""Only a package has a ``__path__``, and a package's is a list (#2709).

* A module that is not a package has no ``__path__`` at all: reading it is
  CPython's AttributeError, or the module's own ``__getattr__``.  Grail answered
  None, so ``hasattr(m, '__path__')``, CPython's test for a package, was true of
  every module, and a reader handed the None searched sys.path:
  ``pkgutil.iter_modules(None)`` lists every top-level module there is.
* json and html are packages in CPython and Smalltalk-implemented modules in
  Grail.  They had no ``__path__`` either; now each has a list of the
  directories in Grail's tree it imports submodules from -- html's holds the
  ported html/parser.py, and json's is empty.
* A package's ``__path__`` is its spec's ``submodule_search_locations``, the
  same list object, and that is a ``list`` (it was a GemStone Array).

Every expectation was measured against CPython 3.14.
"""

import email
import email.utils
import html
import importlib.util
import json
import json.decoder
import os
import pkgutil
import sys
from types import ModuleType

RESULTS = {}


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


# -- modules that are not packages -------------------------------------------

check('a submodule of a package has no __path__',
      lambda: hasattr(json.decoder, '__path__'), False)
check('a module loaded from a file has no __path__',
      lambda: hasattr(email.utils, '__path__'), False)
check('sys and os have no __path__',
      lambda: (hasattr(sys, '__path__'), hasattr(os, '__path__')), (False, False))


def read_missing_path():
    try:
        json.decoder.__path__
    except AttributeError as e:
        return str(e)
    return 'no error'


check("reading it is CPython's AttributeError", read_missing_path,
      "module 'json.decoder' has no attribute '__path__'")


def fresh_module_path():
    m = ModuleType('fresh')
    before = hasattr(m, '__path__')
    m.__path__ = []
    return before, m.__path__


check('a new module has none until one is assigned', fresh_module_path,
      (False, []))


def module_getattr_hook():
    m = ModuleType('hooked')
    m.__getattr__ = lambda name: 'hook:' + name
    return m.__path__


check("a module's __getattr__ answers a missing __path__", module_getattr_hook,
      'hook:__path__')

# -- packages ----------------------------------------------------------------

check('json is a package with a list __path__',
      lambda: (type(json.__path__).__name__, '__path__' in vars(json)),
      ('list', True))
check("json's __path__ is its spec's submodule_search_locations",
      lambda: json.__spec__.submodule_search_locations is json.__path__, True)
check('iter_modules over json.__path__ does not search sys.path',
      lambda: [m.name for m in pkgutil.iter_modules(json.__path__)
               if m.name in ('os', 'sys', 'email', 'html')], [])
check("html's __path__ holds html/parser.py",
      lambda: [os.path.isfile(os.path.join(d, 'parser.py')) for d in html.__path__],
      [True])
check('iter_modules over html.__path__ finds parser',
      lambda: 'parser' in [m.name for m in pkgutil.iter_modules(html.__path__)],
      True)


def from_html_import_parser():
    from html import parser
    return parser.__name__, hasattr(parser, '__path__')


check('a submodule still imports from the package', from_html_import_parser,
      ('html.parser', False))
check("a package loaded from files: __path__ is the spec's list",
      lambda: (type(email.__spec__.submodule_search_locations).__name__,
               email.__spec__.submodule_search_locations is email.__path__),
      ('list', True))
check('find_spec answers a list for a package and None for a module',
      lambda: (type(importlib.util.find_spec('json').submodule_search_locations).__name__,
               importlib.util.find_spec('json.decoder').submodule_search_locations),
      ('list', None))


def from_json_import_missing():
    from json import nosuchthing_at_all
    return 'no error'


check('a missing name from a package is still ImportError',
      from_json_import_missing, 'ImportError')


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
