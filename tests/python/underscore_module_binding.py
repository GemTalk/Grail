"""A module's ``_`` is stored as ``_`` (#2854).

``_`` is not a Smalltalk identifier, so Grail's parser renames every mention
of it, to ``___unused___``, or to a numbered ``___unusedN___`` after a second
``def _`` or ``class _``. A temp needs that spelling. The module stored its
``_`` under the same spelling, though, and everything that reads a module saw
it:

- ``'_' in globals()`` was False and ``globals()`` held ``___unused___``;
- another module could not ``from m import _``, and ``hasattr(m, '_')``
  was False;
- exec('_ = 3', g) bound ``g['___unused___']``;
- a read of ``_`` took the spelling of the last def the parser saw, so after
  ``if c: def _() ... else: def _() ...`` it read a name only the second def
  bound, and raised NameError whenever the first one ran. The same went for
  a function that reads the module's ``_``.

Each check below binds or reads the module's ``_`` one way: assignment, an
augmented or annotated one, ``for``, ``with``, ``except``, imports, the
walrus, ``del``, defs and classes (repeated, conditional and decorated), a
function's ``global``, ``globals()``, comprehensions, lambdas, a class body, a
nested function, exec, and another module.

A function's ``__name__`` and a class's ``__name__`` for ``_``, a class body's
own ``_`` and ``locals()`` are other parts of #2854 and are not checked here.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import contextlib
import functools
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

R = {}


def check(name, f):
    try:
        R[name] = f()
    except Exception as e:
        R[name] = (type(e).__name__, str(e))


_ = 5
check('assign', lambda: ('_' in globals(), globals()['_']))
_ += 1
check('augmented_assign', lambda: globals()['_'])
_: int = 9
check('annotated_assign', lambda: globals()['_'])
for _ in range(3):
    pass
check('for_target', lambda: globals()['_'])
with contextlib.nullcontext('cm') as _:
    pass
check('with_target', lambda: globals()['_'])
try:
    raise ValueError('v')
except ValueError as _:
    pass
check('except_target_is_unbound_after', lambda: '_' in globals())
import os as _
check('import_as', lambda: globals()['_'].__name__)
from os import sep as _
check('from_import_as', lambda: globals()['_'] == os.sep)
(_ := 'walrus')
check('walrus', lambda: globals()['_'])
del _
check('del', lambda: '_' in globals())


def _():
    return 'one'


check('def', lambda: ('_' in globals(), _()))
first = _


def _():
    return 'two'


check('def_twice', lambda: (first(), _(), first is not _))
TAKE_FIRST = True
if TAKE_FIRST:
    def _():
        return 'first branch'
else:
    def _():
        return 'second branch'
check('conditional_def', lambda: _())


def reader():
    return _()


check('function_reads_it', lambda: reader())


def setter():
    global _
    _ = 'set in a function'


setter()
check('function_global_store', lambda: globals()['_'])


def deleter():
    global _
    del _


deleter()
check('function_global_delete', lambda: '_' in globals())
globals()['_'] = 'through globals()'
check('globals_store_then_read', lambda: _)
check('comprehension_reads_it', lambda: [_ for i in range(2)])
check('comprehension_target_stays_local',
      lambda: ([_ for _ in range(3)], globals()['_']))
read_it = lambda: _
check('lambda_reads_it', lambda: read_it())


class K:
    v = _


check('class_body_reads_it', lambda: K.v)


def outer():
    def inner():
        return _
    return inner()


check('nested_function_reads_it', lambda: outer())


class _:
    pass


check('class_binds_it', lambda: ('_' in globals(), isinstance(_(), _)))


@functools.singledispatch
def fun(a):
    return 'base'


@fun.register
def _(a: int):
    return 'int'


@fun.register
def _(a: str):
    return 'str'


check('singledispatch_register', lambda: (fun(1), fun('x'), fun(1.0), _('y')))


def deco(f):
    return lambda *a: 'decorated ' + f(*a)


@deco
def _(x):
    return x


check('decorated_def', lambda: _('z'))


class P:
    def __init__(self, f):
        self.f = f

    def wrap(self, g):
        return ('wrapped', self.f('a'), g('b'))


@P
def _(x):
    return x


@_.wrap
def _(x):
    return x * 2


check('decorator_reads_the_previous_binding', lambda: _)


def exec_store():
    g = {}
    exec('_ = 3', g)
    return g.get('_'), sorted(k for k in g if k != '__builtins__')


check('exec_store', exec_store)


def exec_read():
    d = {'_': 4}
    exec('x = _ * 2', d)
    return d['x']


check('exec_read', exec_read)
check('no_renamed_keys', lambda: sorted(k for k in globals() if 'unused' in k))


def other_module():
    import underscore_module_binding_mod as m
    from underscore_module_binding_mod import _ as imported
    out = [imported('x'), m._('y'), m.alias is m._, hasattr(m, '_'),
           '_' in vars(m), sorted(k for k in vars(m) if 'unused' in k)]
    m._ = 'set from outside'
    out.append(m.reader())
    from underscore_module_binding_mod import _ as again
    out.append(again)
    del m._
    out.append((hasattr(m, '_'), m.safe_reader()))
    return out


check('other_module', other_module)


def gettext_install():
    import builtins
    import gettext
    import underscore_module_binding_gt as gt
    gettext.NullTranslations().install()
    try:
        d = {}
        exec("r = _('in exec')", d)
        return (gt.translate('in a module'), d['r'],
                sorted(k for k in vars(builtins) if 'unused' in k))
    finally:
        del builtins._


check('gettext_install', gettext_install)


def _results():
    return dict(R)


EXPECTED = {
    'assign': (True, 5),
    'augmented_assign': 6,
    'annotated_assign': 9,
    'for_target': 2,
    'with_target': 'cm',
    'except_target_is_unbound_after': False,
    'import_as': 'os',
    'from_import_as': True,
    'walrus': 'walrus',
    'del': False,
    'def': (True, 'one'),
    'def_twice': ('one', 'two', True),
    'conditional_def': 'first branch',
    'function_reads_it': 'first branch',
    'function_global_store': 'set in a function',
    'function_global_delete': False,
    'globals_store_then_read': 'through globals()',
    'comprehension_reads_it': ['through globals()', 'through globals()'],
    'comprehension_target_stays_local': ([0, 1, 2], 'through globals()'),
    'lambda_reads_it': 'through globals()',
    'class_body_reads_it': 'through globals()',
    'nested_function_reads_it': 'through globals()',
    'class_binds_it': (True, True),
    'singledispatch_register': ('int', 'str', 'base', 'str'),
    'decorated_def': 'decorated z',
    'decorator_reads_the_previous_binding': ('wrapped', 'a', 'bb'),
    'exec_store': (3, ['_']),
    'exec_read': 8,
    'no_renamed_keys': [],
    'other_module': ['T:x', 'T:y', True, True, True, [], 'set from outside', 'set from outside', (False, ('NameError', "name '_' is not defined"))],
    'gettext_install': ('in a module', 'in exec', []),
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
