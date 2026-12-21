"""A module-level def's defaults are evaluated at the def statement.

CPython evaluates a parameter default once, when the ``def`` statement runs.
Grail evaluated a module-level def's defaults on the first call that needed
them, from the globals as they were by then, on both arms (#1451). So rebinding
or deleting a name after the def changed the default or raised NameError, a
default's side effects ran at the first call (or never), and a lambda in a
default was built inside the function and took its qualname (#2930).

The def statement already recorded a block answering the defaults, built over
the same memo the function's method reads (``___setFunctionDefaults___:keys:
block:``). It now evaluates that block.

Every value is computed once, at import, so that ``--emit``'s two calls of
``_results()`` see the same thing.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

log = []


def tag(t):
    log.append(t)
    return t


r = {}

N = 'first'


def rebound(x=N):
    return x


def rebound_kw(*, k=N):
    return k


N = 'second'
r['a_rebound_global'] = (rebound(), rebound_kw(), N)

GONE = 'kept'


def deleted(x=GONE):
    return x


del GONE
try:
    r['a_deleted_global'] = deleted()
except NameError as e:
    r['a_deleted_global'] = 'raised NameError: %s' % (e,)

log.append('before def')


def side_effects(a=tag('a'), *, k=tag('k')):
    return a, k


log.append('after def')
r['side_effects_run_at_the_def'] = list(log)

try:
    def raises_at_the_def(x=undefined_name):
        return x
    r['a_default_that_raises'] = 'no error'
except NameError as e:
    r['a_default_that_raises'] = (type(e).__name__, str(e), 'raises_at_the_def' in globals())


def accumulate(item, bucket=[]):
    bucket.append(item)
    return bucket


first = accumulate(1)
second = accumulate(2)
r['a_mutable_default_is_shared'] = (second, first is second, accumulate.__defaults__[0] is first)


def call_first(x=[]):
    return x


called = call_first()
r['defaults_match_after_a_call'] = called is call_first.__defaults__[0]


def attribute_first(x=[]):
    return x


seen = attribute_first.__defaults__[0]
r['defaults_match_before_a_call'] = seen is attribute_first()

M = 1


def redefined(x=M):
    return x


before = redefined()
M = 2


def redefined(x=M):
    return x


r['a_redefined_def_evaluates_again'] = (before, redefined())


def helper():
    return 'old helper'


def uses_helper(x=helper()):
    return x


def helper():
    return 'new helper'


r['an_earlier_function_in_the_default'] = uses_helper()


def lambda_default(x=lambda: 0):
    return x


r['a_lambda_in_the_default'] = lambda_default().__qualname__


def _results():
    return dict(r)


EXPECTED = {
    'a_rebound_global': ('first', 'first', 'second'),
    'a_deleted_global': 'kept',
    'side_effects_run_at_the_def': ['before def', 'a', 'k', 'after def'],
    'a_default_that_raises': ('NameError', "name 'undefined_name' is not defined", False),
    'a_mutable_default_is_shared': ([1, 2], True, True),
    'defaults_match_after_a_call': True,
    'defaults_match_before_a_call': True,
    'a_redefined_def_evaluates_again': (1, 2),
    'an_earlier_function_in_the_default': 'old helper',
    'a_lambda_in_the_default': '<lambda>',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
