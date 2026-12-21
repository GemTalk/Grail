"""A method decorator reads names in the scope around the def (#2890).

Python evaluates a def's decorators where the def statement stands, before
the function exists, so the function's own locals do not bind a name in
them.  Grail let them: a method decorator that named a module global, on a
method that rebinds the same name, read the method's local instead -- a
temp that does not exist where the decorator runs.  The class body did not
compile, and that took the whole module with it, an "undefined symbol" for
every global that no ``except`` could catch.  CPython 3.14's
test_pathlib.py is that shape (``@unittest.skipUnless(hasattr(pwd, ...))``
on a method that does ``import pwd``).

The classes below are in this file's own source, as in that module, so
under the defect this file does not load at all.  The method rebinds the
name in each way Python can bind one.  The in-function cases cover the
other walks that shared the gap: a ``global`` declaration in a def, which
reaches neither its decorators nor its defaults, and an enclosing local
that is still unbound.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

EXPECTED = {
    'assignment': "'global'",
    'method_still_reads_its_local': "'local'",
    'import_in_method': "'not the module'",
    'for_target': "'global for'",
    'with_target': "'global with'",
    'except_target': "'global except'",
    'parameter': "'global parameter'",
    'attribute_call': "'global'",
    'decorator_stack': "['global', 'global for']",
    'lambda_in_decorator': "'global'",
    'comprehension_in_decorator': "['global']",
    'module_function': "'global'",
    'in_function': "('enclosing', 'method')",
    'nested_def': "('outer', 'inner')",
    'global_in_method': "'enclosing'",
    'global_in_def_with_default': "'enclosing'",
    'unbound_enclosing': "raised NameError: cannot access free variable 'later' where it is not associated with a value in enclosing scope",
    'through_exec': "('global', 'local')",
}

_seen = []


def _record(value):
    _seen.append(value)
    def wrap(func):
        return func
    return wrap


class _Namespace:
    record = staticmethod(_record)


shadowed = 'global'
string = 'not the module'
loop = 'global for'
ctx = 'global with'
err = 'global except'
arg = 'global parameter'


class _Context:
    def __enter__(self):
        return 'local'

    def __exit__(self, *exc):
        return False


class _Rebinds:
    @_record(shadowed)
    def assigns(self):
        shadowed = 'local'
        return shadowed

    @_record(string)
    def imports(self):
        import string
        return string

    @_record(loop)
    def loops(self):
        for loop in ('local',):
            pass
        return loop

    @_record(ctx)
    def withs(self):
        with _Context() as ctx:
            return ctx

    @_record(err)
    def excepts(self):
        try:
            raise ValueError
        except ValueError as err:
            return 'local'

    @_record(arg)
    def takes(self, arg):
        return arg

    @_Namespace.record(shadowed)
    def through_an_attribute(self):
        shadowed = 'local'
        return shadowed

    @_record(shadowed)
    @_record(loop)
    def stacked(self):
        shadowed = loop = 'local'
        return shadowed, loop

    @_record((lambda: shadowed)())
    def through_a_lambda(self):
        shadowed = 'local'
        return shadowed

    @_record([shadowed for _ in (1,)])
    def through_a_comprehension(self):
        shadowed = 'local'
        return shadowed


_class_seen = list(_seen)
del _seen[:]


@_record(shadowed)
def _module_function():
    shadowed = 'local'
    return shadowed


_module_function_seen = list(_seen)
del _seen[:]


def _in_function():
    del _seen[:]
    value = 'enclosing'

    class C:
        @_record(value)
        def m(self):
            value = 'method'
            return value
    return _seen[0], C().m()


def _nested_def():
    del _seen[:]
    name = 'outer'

    @_record(name)
    def inner():
        name = 'inner'
        return name
    return _seen[0], inner()


g_name = 'module'


def _global_in_method():
    del _seen[:]
    g_name = 'enclosing'

    class C:
        @_record(g_name)
        def m(self):
            global g_name
            g_name = 'set by m'
    return _seen[0]


def _global_in_def_with_default():
    g_name = 'enclosing'

    def m(given=g_name):
        global g_name
        return given
    return m()


def _unbound_enclosing():
    class C:
        @_record(later)
        def m(self):
            later = 'method'
    later = 'too late'
    return 'no error'


_EXEC_SOURCE = '''
seen = []
def record(value):
    seen.append(value)
    return lambda func: func
shadowed = 'global'
class C:
    @record(shadowed)
    def m(self):
        shadowed = 'local'
        return shadowed
result = (seen[0], C().m())
'''


def _through_exec():
    namespace = {}
    exec(_EXEC_SOURCE, namespace)
    return namespace['result']


CHECKS = [
    ('assignment', lambda: _class_seen[0]),
    ('method_still_reads_its_local', lambda: _Rebinds().assigns()),
    ('import_in_method', lambda: _class_seen[1]),
    ('for_target', lambda: _class_seen[2]),
    ('with_target', lambda: _class_seen[3]),
    ('except_target', lambda: _class_seen[4]),
    ('parameter', lambda: _class_seen[5]),
    ('attribute_call', lambda: _class_seen[6]),
    ('decorator_stack', lambda: _class_seen[7:9]),
    ('lambda_in_decorator', lambda: _class_seen[9]),
    ('comprehension_in_decorator', lambda: _class_seen[10]),
    ('module_function', lambda: _module_function_seen[0]),
    ('in_function', _in_function),
    ('nested_def', _nested_def),
    ('global_in_method', _global_in_method),
    ('global_in_def_with_default', _global_in_def_with_default),
    ('unbound_enclosing', _unbound_enclosing),
    ('through_exec', _through_exec),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = repr(check())
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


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
