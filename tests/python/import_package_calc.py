"""Fixture: how __import__ finds the package of a relative import.

CPython's _calc___package__ (Lib/importlib/_bootstrap.py) reads the
importer's globals: ``__package__'' first, warning with a DeprecationWarning
when ``__spec__.parent'' disagrees with it; then ``__spec__.parent''; and only
then ``globals['__name__']'', with an ImportWarning, which is a KeyError when
there is none; with no globals at all the KeyError comes first.  _sanity_check
then refuses a package that is not a str (TypeError) or is empty
(ImportError).  Grail said nothing when the two disagreed, went on to an
ImportError with no globals, and read ``__package__ = 42'' as a package named
42 (test_importlib's Using__package__ and RelativeImports).

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import os
import sys
import tempfile
import warnings


class Spec:
    def __init__(self, parent):
        self.parent = parent


def attempt(globals_, name='mod', level=1, fromlist=('VALUE',)):
    """What a relative import from those globals does, and the warnings it
    gives, by category name."""
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        try:
            module = __import__(name, globals_, {}, list(fromlist), level)
            outcome = module.__name__
        except Exception as exc:
            outcome = type(exc).__name__
    return [outcome, sorted({w.category.__name__ for w in caught})]


R = {}
root = tempfile.mkdtemp()
pkg = os.path.join(root, 'zzcp_pkg')
os.mkdir(pkg)
with open(os.path.join(pkg, '__init__.py'), 'w') as f:
    f.write('')
with open(os.path.join(pkg, 'mod.py'), 'w') as f:
    f.write('VALUE = 1\n')
sys.path.insert(0, root)
try:
    R['package_names_the_package'] = attempt({'__package__': 'zzcp_pkg'})
    R['spec_parent_when_no_package'] = attempt({'__spec__': Spec('zzcp_pkg')})
    R['package_and_spec_agree'] = attempt(
        {'__package__': 'zzcp_pkg', '__spec__': Spec('zzcp_pkg')})
    R['package_wins_when_they_disagree'] = attempt(
        {'__package__': 'zzcp_pkg', '__spec__': Spec('zzcp_other')})
    R['name_and_path_as_a_last_resort'] = attempt(
        {'__name__': 'zzcp_pkg', '__path__': []})
    R['name_of_a_module_as_a_last_resort'] = attempt(
        {'__name__': 'zzcp_pkg.other'})
    R['package_that_is_not_a_str'] = attempt({'__package__': 42})
    R['empty_package'] = attempt({'__package__': ''})
    R['no_name_in_globals'] = attempt({})
    # No globals at all: a KeyError before any warning.
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        try:
            __import__('mod', level=1)
            outcome = 'imported'
        except Exception as exc:
            outcome = type(exc).__name__
    R['no_globals_at_all'] = [outcome, sorted({w.category.__name__ for w in caught})]
    R['top_level_name'] = attempt({'__name__': 'zzcp_top'})
finally:
    sys.path.remove(root)
    for name in ('zzcp_pkg', 'zzcp_pkg.mod'):
        sys.modules.pop(name, None)

EXPECTED = {
    'package_names_the_package': ['zzcp_pkg.mod', []],
    'spec_parent_when_no_package': ['zzcp_pkg.mod', []],
    'package_and_spec_agree': ['zzcp_pkg.mod', []],
    'package_wins_when_they_disagree': ['zzcp_pkg.mod', ['DeprecationWarning']],
    'name_and_path_as_a_last_resort': ['zzcp_pkg.mod', ['ImportWarning']],
    'name_of_a_module_as_a_last_resort': ['zzcp_pkg.mod', ['ImportWarning']],
    'package_that_is_not_a_str': ['TypeError', []],
    'empty_package': ['ImportError', []],
    'no_name_in_globals': ['KeyError', ['ImportWarning']],
    'no_globals_at_all': ['KeyError', []],
    'top_level_name': ['ImportError', ['ImportWarning']],
}

RESULTS = {k: (R.get(k, '<missing>') == v) or 'got: %r' % (R.get(k, '<missing>'),)
           for k, v in EXPECTED.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print(('OK   ' if v is True else 'FAIL ') + k + ('' if v is True else ' ' + v))
    print('%d checks, %d failing' % (len(RESULTS), len(mismatches())))
