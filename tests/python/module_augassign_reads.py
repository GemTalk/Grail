"""An augmented assignment to a module name reads it as a plain read does.

``x += v`` at module scope (or under ``global x``) reads x with CPython's
LOAD_NAME / LOAD_GLOBAL: the module dictionary first, then builtins.  Grail
read the module's stored value and raised NameError when there was none, so:

* ``__doc__ += ...`` failed, because a module's __doc__ is answered on demand
  rather than stored.  numpy.typing does exactly this, so ``import pandas``
  failed (#2682).
* a top-level def and a builtin raised NameError, where CPython reads the
  function or the builtin and then fails in the operator with TypeError.

A name bound nowhere still raises NameError, carrying its ``name``, and a stored
value still augments in place.

Every expectation was measured against CPython 3.14.
"""

RESULTS = {}


def check(name, got, want):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


_docstrings = ' Appended at module scope.'
_original_doc = __doc__

# numpy/typing/__init__.py, word for word.
try:
    if __doc__ is not None:
        __doc__ += _docstrings
    _got = __doc__ == _original_doc + _docstrings
except Exception as e:
    _got = type(e).__name__
check('__doc__ += at module scope extends the docstring', _got, True)

try:
    abs += 1
    _got = 'no error'
except Exception as e:
    _got = type(e).__name__
check('a builtin += at module scope reads the builtin', _got, 'TypeError')
check('the builtin is untouched after the failed +=', outcome(lambda: abs(-3)), 3)


def a_def():
    return 'a_def'


try:
    a_def += 1
    _got = 'no error'
except Exception as e:
    _got = type(e).__name__
check('a top-level def += at module scope reads the def', _got, 'TypeError')
check('the def still answers after the failed +=', outcome(a_def), 'a_def')

try:
    never_bound_at_module_scope += 1
    _got = 'no error'
except NameError as e:
    _got = (str(e), e.name)
check('a name bound nowhere is still a NameError, with its name', _got,
      ("name 'never_bound_at_module_scope' is not defined",
       'never_bound_at_module_scope'))

items = [1]
_alias = items
items += [2]
check('a stored list still augments in place', (_alias is items, _alias),
      (True, [1, 2]))


def other_def():
    return 'other_def'


def augment_a_def_under_global():
    global other_def
    other_def += 1


check('a def += under global in a function reads the def',
      outcome(augment_a_def_under_global), 'TypeError')


def augment_a_builtin_under_global():
    global max
    max += 1


check('a builtin += under global in a function reads the builtin',
      outcome(augment_a_builtin_under_global), 'TypeError')


class Holder:
    def augment_a_builtin_under_global(self):
        global min
        min += 1

    def augment_an_unbound_global(self):
        global never_bound_from_a_method
        never_bound_from_a_method += 1


check('a builtin += under global in a method reads the builtin',
      outcome(Holder().augment_a_builtin_under_global), 'TypeError')
check('an unbound global += in a method is still a NameError',
      outcome(Holder().augment_an_unbound_global), 'NameError')


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
