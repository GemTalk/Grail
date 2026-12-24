"""An attribute that spans lines is blamed from its name, as in CPython.

When an attribute expression starts on one line and its name is on a later
one -- ``(None\\n    .method)`` -- CPython moves the start of the position it
reports to the attribute's name, on the name's line
(update_start_location_to_match_attr in Python/codegen.c): the caret goes
under ``method``, not under everything from ``(None`` on.  Grail reported the
whole expression, so its traceback printed the receiver's line too and
underlined both.

The functions below are compiled with this file; the ``*_exec`` cases run
their source under a made-up file name that linecache knows.  Each answers
the frames' (name, lineno, end_lineno, colno, end_colno) and the rendered
lines without the ``File`` lines, so nothing depends on where this file is.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import linecache
import sys
import traceback


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def report(fn, skip, only=None):
    """The frames from fn's down, and their rendering, for the exception fn
    raises; ``skip`` drops the frames above it, and ``only`` keeps just the
    frames of that file (a callee in the stdlib is not what is compared)."""
    try:
        fn()
    except Exception as e:
        tb = e.__traceback__
        for _ in range(skip):
            tb = tb.tb_next
        summary = traceback.extract_tb(tb)
        if only is not None:
            summary = traceback.StackSummary.from_list(
                [f for f in summary if f.filename == only])
        spans = [(f.name, f.lineno, f.end_lineno, f.colno, f.end_colno)
                 for f in summary]
        text = ''.join(summary.format()) + ''.join(
            traceback.format_exception_only(e))
        lines = [each for each in text.splitlines()
                 if not each.startswith('  File ')]
        return spans, lines
    return 'no exception'


def report_exec(source):
    name = '<attribute>'
    linecache.cache[name] = (len(source), None, source.splitlines(True), name)
    try:
        code = compile(source, name, 'exec')
        return report(lambda: exec(code, {}), 2, name)
    finally:
        linecache.cache.pop(name, None)


class Holder:
    __slots__ = ('present',)

    def meth(self):
        return 1 / 0


def method_name_on_the_next_line():
    (None
        .method
    )()


def name_after_a_trailing_dot():
    (None.
        method)


def space_after_the_dot():
    (None
        . method
    )()


def a_load_that_is_not_called():
    x = (None
         .missing)
    return x


def the_middle_link_of_a_chain():
    h = Holder()
    return (h
            .nope
            .further)


def the_last_link_of_a_chain():
    return (Holder
            .meth
            .nope)


def a_one_line_attribute_is_unchanged():
    return None.method


def a_call_that_raises_inside():
    h = Holder()
    return (h
            .meth())


CASES = [
    method_name_on_the_next_line,
    name_after_a_trailing_dot,
    space_after_the_dot,
    a_load_that_is_not_called,
    the_middle_link_of_a_chain,
    the_last_link_of_a_chain,
    a_one_line_attribute_is_unchanged,
    a_call_that_raises_inside,
]


def load_exec():
    return report_exec("x = (None\n     .method)\n")


def call_exec():
    return report_exec("(None\n    .method\n)()\n")


def a_receiver_imported_at_module_scope_exec():
    # Not compiled as a method call by CPython, so the call keeps its span.
    # An expression statement, so no renderer suppresses the carets of a
    # call spanning a whole assignment: what is compared is the span.
    return report_exec("import json\n(json\n .loads('{'))\n")


def an_import_inside_an_if_is_module_scope_exec():
    return report_exec(
        "if True:\n    import json\n(json\n .loads('{'))\n")


def an_import_inside_a_function_exec():
    return report_exec(
        "def g():\n    import json\n    return (json\n"
        "            .loads('{'))\ng()\n")


def a_starred_argument_exec():
    # Not a method call to CPython either.
    return report_exec(
        "class C:\n    @staticmethod\n    def m(*a):\n        return 1 / 0\n"
        "args = ()\n(C\n .m(*args))\n")


EXEC_CASES = [
    load_exec,
    call_exec,
    a_receiver_imported_at_module_scope_exec,
    an_import_inside_an_if_is_module_scope_exec,
    an_import_inside_a_function_exec,
    a_starred_argument_exec,
]

RESULTS = {f.__name__: observe(lambda f=f: report(f, 1)) for f in CASES}
for f in EXEC_CASES:
    RESULTS[f.__name__] = observe(f)


EXPECTED = {
    'method_name_on_the_next_line': ([('method_name_on_the_next_line', 75, 75, 9, 15)], ['    .method', '     ^^^^^^', "AttributeError: 'NoneType' object has no attribute 'method'"]),
    'name_after_a_trailing_dot': ([('name_after_a_trailing_dot', 81, 81, 8, 14)], ['    method)', '    ^^^^^^', "AttributeError: 'NoneType' object has no attribute 'method'"]),
    'space_after_the_dot': ([('space_after_the_dot', 86, 86, 10, 16)], ['    . method', '      ^^^^^^', "AttributeError: 'NoneType' object has no attribute 'method'"]),
    'a_load_that_is_not_called': ([('a_load_that_is_not_called', 92, 92, 10, 17)], ['    .missing)', '     ^^^^^^^', "AttributeError: 'NoneType' object has no attribute 'missing'"]),
    'the_middle_link_of_a_chain': ([('the_middle_link_of_a_chain', 99, 99, 13, 17)], ['    .nope', '     ^^^^', "AttributeError: 'Holder' object has no attribute 'nope'"]),
    'the_last_link_of_a_chain': ([('the_last_link_of_a_chain', 106, 106, 13, 17)], ['    .nope)', '     ^^^^', "AttributeError: 'function' object has no attribute 'nope'"]),
    'a_one_line_attribute_is_unchanged': ([('a_one_line_attribute_is_unchanged', 110, 110, 11, 22)], ['    return None.method', '           ^^^^^^^^^^^', "AttributeError: 'NoneType' object has no attribute 'method'"]),
    'a_call_that_raises_inside': ([('a_call_that_raises_inside', 116, 116, 13, 19), ('meth', 70, 70, 15, 20)], ['    .meth())', '     ~~~~^^', '    return 1 / 0', '           ~~^~~', 'ZeroDivisionError: division by zero']),
    'load_exec': ([('<module>', 2, 2, 6, 12)], ['    .method)', '     ^^^^^^', "AttributeError: 'NoneType' object has no attribute 'method'"]),
    'call_exec': ([('<module>', 2, 2, 5, 11)], ['    .method', '     ^^^^^^', "AttributeError: 'NoneType' object has no attribute 'method'"]),
    'a_receiver_imported_at_module_scope_exec': ([('<module>', 2, 3, 1, 12)], ['    (json', '     ~~~~', "     .loads('{'))", '     ~~~~~~^^^^^', 'json.decoder.JSONDecodeError: Expecting property name enclosed in double quotes: line 1 column 2 (char 1)']),
    'an_import_inside_an_if_is_module_scope_exec': ([('<module>', 3, 4, 1, 12)], ['    (json', '     ~~~~', "     .loads('{'))", '     ~~~~~~^^^^^', 'json.decoder.JSONDecodeError: Expecting property name enclosed in double quotes: line 1 column 2 (char 1)']),
    'an_import_inside_a_function_exec': ([('<module>', 5, 5, 0, 3), ('g', 4, 4, 13, 23)], ['    g()', '    ~^^', "    .loads('{'))", '     ~~~~~^^^^^', 'json.decoder.JSONDecodeError: Expecting property name enclosed in double quotes: line 1 column 2 (char 1)']),
    'a_starred_argument_exec': ([('<module>', 6, 7, 1, 10), ('m', 4, 4, 15, 20)], ['    (C', '     ~', '     .m(*args))', '     ~~^^^^^^^', '    return 1 / 0', '           ~~^~~', 'ZeroDivisionError: division by zero']),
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
