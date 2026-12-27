"""exec() of source that opens with a docstring binds it as ``__doc__``.

CPython's compiler stores a module's docstring as ``__doc__`` before the
first statement runs, so exec() leaves it in the namespace the code ran in,
whether the source is a str or a compile() result.  Grail's importlib gives a
module imported from a file its ``__doc__`` itself, and exec() did nothing,
so the namespace had none, and a module a loader built with exec() read None
(#3407).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import contextlib
import io
import sys
import types

_SRC = '"""The doc."""\nx = 1\n'


def check_exec_of_a_str_binds_doc():
    ns = {}
    exec(_SRC, ns)
    return [ns.get('__doc__', '<missing>'), ns['x']]


def check_exec_of_a_code_object_binds_doc():
    ns = {}
    exec(compile(_SRC, 'm.py', 'exec'), ns)
    return ns.get('__doc__', '<missing>')


def check_replaces_a_doc_already_there():
    ns = {'__doc__': 'old'}
    exec(_SRC, ns)
    return ns['__doc__']


def check_a_module_dict():
    m = types.ModuleType('made', 'given')
    exec(compile(_SRC, 'm.py', 'exec'), m.__dict__)
    return [m.__doc__, m.x]


def check_three_arguments_bind_in_locals():
    g, l = {}, {}
    exec(_SRC, g, l)
    return [l.get('__doc__', '<missing>'), '__doc__' in g]


def check_the_body_reads_it():
    ns = {}
    exec('"""Read me."""\nseen = __doc__\n', ns)
    return ns['seen']


def check_optimize_2_drops_it():
    out = []
    for level in (0, 1, 2):
        ns = {}
        exec(compile(_SRC, 'm.py', 'exec', optimize=level), ns)
        out.append(ns.get('__doc__', '<missing>'))
    return out


def check_the_text_is_cleaned():
    ns = {}
    exec('"""First line.\n\n    Indented.\n        More.\n    """\n', ns)
    return ns['__doc__']


def check_only_a_leading_str_literal_is_one():
    out = []
    for src in ['x = 1\n"later"\n', 'b"bytes"\n', 'f"fmt"\n', '("a" "b")\n',
                '# comment\n\n"after a comment"\n', '"one"; y = 2\n', '']:
        ns = {}
        exec(src, ns)
        out.append(ns.get('__doc__', '<missing>'))
    return out


def check_single_mode_binds_none():
    ns = {}
    out = io.StringIO()
    saved = sys.displayhook
    sys.displayhook = sys.__displayhook__
    try:
        with contextlib.redirect_stdout(out):
            exec(compile('"shown"\n', '<s>', 'single'), ns)
    finally:
        sys.displayhook = saved
    return [ns.get('__doc__', '<missing>'), out.getvalue()]


def check_exec_answers_none():
    return [exec(_SRC, {}), exec('"""Only a doc."""', {})]


def _results():
    checks = {
        'exec_of_a_str_binds_doc': check_exec_of_a_str_binds_doc,
        'exec_of_a_code_object_binds_doc':
            check_exec_of_a_code_object_binds_doc,
        'replaces_a_doc_already_there': check_replaces_a_doc_already_there,
        'a_module_dict': check_a_module_dict,
        'three_arguments_bind_in_locals': check_three_arguments_bind_in_locals,
        'the_body_reads_it': check_the_body_reads_it,
        'optimize_2_drops_it': check_optimize_2_drops_it,
        'the_text_is_cleaned': check_the_text_is_cleaned,
        'only_a_leading_str_literal_is_one':
            check_only_a_leading_str_literal_is_one,
        'single_mode_binds_none': check_single_mode_binds_none,
        'exec_answers_none': check_exec_answers_none,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'exec_of_a_str_binds_doc': ['The doc.', 1],
    'exec_of_a_code_object_binds_doc': 'The doc.',
    'replaces_a_doc_already_there': 'The doc.',
    'a_module_dict': ['The doc.', 1],
    'three_arguments_bind_in_locals': ['The doc.', False],
    'the_body_reads_it': 'Read me.',
    'optimize_2_drops_it': ['The doc.', 'The doc.', '<missing>'],
    'the_text_is_cleaned': 'First line.\n\nIndented.\n    More.\n',
    'only_a_leading_str_literal_is_one': ['<missing>', '<missing>', '<missing>', 'ab', 'after a comment', 'one', '<missing>'],
    'single_mode_binds_none': ['<missing>', "'shown'\n"],
    'exec_answers_none': [None, None],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
