"""A parameter named ``_`` is what ``_`` means in its function's body.

Grail renames every ``_`` (it is no Smalltalk identifier): a parameter to
``___unused___``, and a read to the spelling of the last binding, which is
numbered after a second ``def _`` or ``class _``.  Declaring the parameters
did not reset that spelling, so after a module-level ``def _`` and
``class _`` a body read the module's ``_`` instead of its own argument
(#2973).

The module binds ``_`` three times first, so that every function below opens
with a numbered spelling.  A keyword-only ``_`` is left out: a keyword
argument spelled ``_`` is #2806.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import asyncio
import sys


def _(): return 'module def'


class _:
    pass


def _(): return 'second module def'


def describe(v):
    return v if isinstance(v, (int, str, tuple)) else type(v).__name__


def p_positional(_): return _
def p_posonly(_, /): return _
def p_star(*_): return _
def p_starstar(**_): return _
def p_annotated(_: int) -> int: return _
def p_generic[T](_: T) -> T: return _
def p_default(x=1, _=2): return _
def p_closure(_):
    def inner(): return _
    return inner()
def p_lambda_inside(_):
    return (lambda: _)()
def p_comprehension(_):
    return [describe(_) for i in range(2)]


async def p_async(_): return _


def p_nested_after_local_def():
    def _(): return 'local def'
    def _(): return 'second local def'

    def g(_): return _
    return g(5), _()


def p_default_reads_enclosing(_=_):
    return _


class Holder:
    def _(self): return 'class-body def'
    def _(self): return 'second class-body def'

    def method(self, _): return _

    @staticmethod
    def static(_): return _


RESULTS = {
    'positional': describe(p_positional(1)),
    'positional-only': p_posonly(2),
    '*_': p_star(4, 5),
    '**_': p_starstar(a=6),
    'annotated': p_annotated(7),
    'generic def': p_generic(8),
    'after a defaulted parameter': (p_default(), p_default(1, 9)),
    'read by a closure': p_closure(10),
    'read by a lambda inside': p_lambda_inside(11),
    'read in a comprehension': p_comprehension(12),
    'lambda parameter': (lambda _: _)(13),
    'async def': asyncio.run(p_async(15)),
    'after local defs of _': p_nested_after_local_def(),
    'a default reads the enclosing _': (describe(p_default_reads_enclosing()),
                                        p_default_reads_enclosing(16)),
    'method': Holder().method(17),
    'staticmethod': Holder.static(18),
    'the module _ afterwards': _(),
}


EXPECTED = {
    'positional': 1,
    'positional-only': 2,
    '*_': (4, 5),
    '**_': {'a': 6},
    'annotated': 7,
    'generic def': 8,
    'after a defaulted parameter': (2, 9),
    'read by a closure': 10,
    'read by a lambda inside': 11,
    'read in a comprehension': [12, 12],
    'lambda parameter': 13,
    'async def': 15,
    'after local defs of _': (5, 'second local def'),
    'a default reads the enclosing _': ('function', 16),
    'method': 17,
    'staticmethod': 18,
    'the module _ afterwards': 'second module def',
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
