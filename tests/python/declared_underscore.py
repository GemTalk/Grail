"""``_`` declared ``global`` or ``nonlocal``, and ``_`` read from a nested scope.

``_`` is not a Smalltalk identifier, so the parser renames every mention of it.
A ``global _`` or ``nonlocal _`` statement kept the raw ``_``, which matched
none of the renamed mentions. So ``global _; _ = 9`` bound a local and left
the module's ``_`` alone, ``global _; del _`` raised UnboundLocalError, and
``nonlocal _`` was a SyntaxError ("no binding for nonlocal '_' found").

The parser also kept ONE current spelling of ``_`` for the whole file, so a
``def _`` inside a function renamed ``_`` for everything parsed after it: a
later ``global _`` declared the wrong spelling, and the module's own ``_`` read
as a name nothing had bound. The spelling is now per scope.

On the IR arm, a nested def or lambda could not read an enclosing function's
``_`` at all (NameError). The renamed spelling starts with ``___``, which the
IR builder keeps from nested scopes because its own helper temps look like
that.

A declaration CPython refuses (``_`` assigned before ``global _``, ``nonlocal
_`` with nothing to bind it, ...) is still refused once the declaration names
the renamed ``_``, and the message still quotes ``_``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

_ = 'module'


def outcome(fn):
    # A message naming the renamed spelling is #2811, not this file's.
    try:
        return ('ok', fn())
    except Exception as e:
        return (type(e).__name__, str(e).replace('___unused___', '_'))


def global_write():
    def g():
        global _
        _ = 'written'
    g()
    seen = _
    _restore()
    return seen


def global_read():
    def g():
        global _
        return _
    return g()


def global_augmented():
    global _
    _ = 1

    def g():
        global _
        _ += 10
    g()
    seen = _
    _restore()
    return seen


def global_delete():
    def g():
        global _
        del _
    g()
    seen = outcome(lambda: _)
    _restore()
    return seen


def global_def_and_class():
    def g():
        global _
        def _():
            return 'from def'
    g()
    first = _()

    def h():
        global _
        class _:
            tag = 'from class'
    h()
    second = _.tag
    _restore()
    return first, second


def global_for_and_import():
    def g():
        global _
        for _ in range(3):
            pass
    g()
    first = _

    def h():
        global _
        import os as _
    h()
    second = _.__name__
    _restore()
    return first, second


def nonlocal_write():
    _ = 1

    def inner():
        nonlocal _
        _ = 2
    inner()
    return _


def nonlocal_read_and_augment():
    _ = 1

    def inner():
        nonlocal _
        _ += 5
        return _
    return inner(), _


def nonlocal_delete():
    _ = 1

    def inner():
        nonlocal _
        del _
    inner()
    try:
        return _
    except NameError as e:
        return type(e).__name__


def nonlocal_two_levels():
    _ = 'a'

    def middle():
        def inner():
            nonlocal _
            _ = 'b'
        inner()
        return _
    return middle(), _


def nonlocal_past_a_class():
    _ = 1

    class C:
        def m(self):
            nonlocal _
            _ = 3
    C().m()
    return _


def closure_reads():
    _ = 4

    def inner():
        return _
    lam = lambda: _
    return inner(), lam(), [_ for i in range(1)], list(_ + i for i in range(2))


def closure_two_levels():
    _ = 'deep'

    def middle():
        def inner():
            return _
        return inner()
    return middle()


def closure_of_a_parameter():
    def make(_):
        return lambda: _
    return make(7)()


def class_body_reads_enclosing():
    _ = 'outer'

    class C:
        x = _
    return C.x


def closure_after_a_local_def():
    def _():
        return 'local def'
    return (lambda: _())()


def local_defs_stay_local():
    def make():
        def _():
            return 1

        def _():
            return 2
        return _()
    return make(), _


def a_parameter_named_underscore():
    def p(_):
        return _
    return p(5), (lambda _: _)(6)


def class_body_defs_stay_in_the_class():
    class K:
        def _(self):
            return 'k1'

        def _(self):
            return 'k2'

    def reads():
        return _
    # K()._ itself is #2613: a class-body ``def _`` leaves no attribute ``_``.
    return _, reads()


DECLARATION_ERRORS = (
    'def f():\n    _ = 1\n    global _\n',
    'def f():\n    print(_)\n    global _\n',
    'def f(_):\n    global _\n',
    'def f():\n    global _\n    _: int\n',
    'class C:\n    _ = 1\n    global _\n',
    'def g():\n    _ = 0\n    def f():\n        _ = 1\n        nonlocal _\n',
    'def g():\n    _ = 0\n    def f():\n        nonlocal _\n        _: int\n',
    'def f():\n    nonlocal _\n',
    'def f():\n    global _\n    nonlocal _\n',
    'def g():\n    _ = 0\n    def f():\n        global _\n        nonlocal _\n',
    'def f[_]():\n    def g():\n        nonlocal _\n',
    'def g():\n    _ = 0\n    def f():\n        nonlocal _\n        _ = 1\n',
)


def declaration_errors():
    # The message as compile() raises it: no renamed spelling replaced here.
    out = []
    for source in DECLARATION_ERRORS:
        try:
            compile(source, '<declared>', 'exec')
            out.append('ok')
        except SyntaxError as e:
            out.append((e.msg, e.lineno))
    return out


def _restore():
    global _
    _ = 'module'


def _results():
    out = {}
    for f in (global_write, global_read, global_augmented, global_delete,
              global_def_and_class, global_for_and_import, nonlocal_write,
              nonlocal_read_and_augment, nonlocal_delete, nonlocal_two_levels,
              nonlocal_past_a_class, closure_reads, closure_two_levels,
              closure_of_a_parameter, class_body_reads_enclosing,
              closure_after_a_local_def, local_defs_stay_local,
              a_parameter_named_underscore,
              class_body_defs_stay_in_the_class, declaration_errors):
        try:
            out[f.__name__] = f()
        except Exception as e:
            out[f.__name__] = 'raised %s: %s' % (type(e).__name__, e)
    out['module_binding_is_unchanged'] = _
    return out


EXPECTED = {
    'global_write': 'written',
    'global_read': 'module',
    'global_augmented': 11,
    'global_delete': ('NameError', "name '_' is not defined"),
    'global_def_and_class': ('from def', 'from class'),
    'global_for_and_import': (2, 'os'),
    'nonlocal_write': 2,
    'nonlocal_read_and_augment': (6, 6),
    'nonlocal_delete': 'UnboundLocalError',
    'nonlocal_two_levels': ('b', 'b'),
    'nonlocal_past_a_class': 3,
    'closure_reads': (4, 4, [4], [4, 5]),
    'closure_two_levels': 'deep',
    'closure_of_a_parameter': 7,
    'class_body_reads_enclosing': 'outer',
    'closure_after_a_local_def': 'local def',
    'local_defs_stay_local': (2, 'module'),
    'a_parameter_named_underscore': (5, 6),
    'class_body_defs_stay_in_the_class': ('module', 'module'),
    'declaration_errors': [("name '_' is assigned to before global declaration", 3), ("name '_' is used prior to global declaration", 3), ("name '_' is parameter and global", 2), ("annotated name '_' can't be global", 3), ("name '_' is assigned to before global declaration", 3), ("name '_' is assigned to before nonlocal declaration", 5), ("annotated name '_' can't be nonlocal", 5), ("no binding for nonlocal '_' found", 2), ("name '_' is nonlocal and global", 2), ("name '_' is nonlocal and global", 4), ("nonlocal binding not allowed for type parameter '_'", 3), 'ok'],
    'module_binding_is_unchanged': 'module',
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
