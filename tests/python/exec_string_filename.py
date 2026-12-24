"""Code that exec() or eval() compiles from a string is named '<string>'.

CPython names a code object made from a plain string ``'<string>'``: that is
its ``co_filename``, the filename of its traceback frames, and the name a
SyntaxError in it reports.  A string that went through ``compile()`` keeps
the name compile() was given.  Grail named plain-string code ``'<grail>'``,
its own marker for code with no file at all, so ``inspect.getsourcefile``
and every traceback reported a name CPython never uses (#3163).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys
import traceback
import types


def exec_def():
    ns = {}
    exec("def x(): pass", ns)
    return ns['x'].__code__.co_filename


def eval_lambda():
    return eval("lambda: 0").__code__.co_filename


def exec_traceback():
    try:
        exec("1/0")
    except ZeroDivisionError as e:
        return [f.filename for f in traceback.extract_tb(e.__traceback__)][1:]


def eval_traceback():
    try:
        eval("1/0")
    except ZeroDivisionError as e:
        return [f.filename for f in traceback.extract_tb(e.__traceback__)][1:]


def exec_nested_def_and_class():
    ns = {}
    exec("class K:\n    def m(self):\n        def inner(): pass\n        return inner\n", ns)
    k = ns['K']
    return [k.m.__code__.co_filename, k().m().__code__.co_filename]


def compile_name_wins():
    ns = {}
    exec(compile("def y(): pass", "sums.py", "exec"), ns)
    return [ns['y'].__code__.co_filename,
            eval(compile("lambda: 1", "<expr>", "eval")).__code__.co_filename]


def syntax_error_filename():
    out = []
    for run in (exec, eval):
        try:
            run("1 +")
        except SyntaxError as e:
            out.append(e.filename)
    return out


def getsourcefile_of_exec_code():
    # test_inspect's test_getmodule_recursion, without the recursion.
    name = '_grail_exec_string_filename_mod'
    mod = types.ModuleType(name)
    mod.__file__ = '<string>'
    mod.__loader__ = 'dummy'   # a loader that understands the name, as there
    sys.modules[name] = mod
    try:
        exec("def x(): pass", mod.__dict__)
        return [inspect.getsourcefile(mod.x.__code__),
                inspect.getmodule(mod.x.__code__) is mod]
    finally:
        del sys.modules[name]


_AT_IMPORT = {}
exec("def made_at_import(): pass", _AT_IMPORT)


def exec_at_module_level():
    # An exec run while this module's body runs takes no name from the module.
    return _AT_IMPORT['made_at_import'].__code__.co_filename


def _results():
    out = {}
    checks = {
        'exec_def': exec_def,
        'eval_lambda': eval_lambda,
        'exec_traceback': exec_traceback,
        'eval_traceback': eval_traceback,
        'exec_nested_def_and_class': exec_nested_def_and_class,
        'compile_name_wins': compile_name_wins,
        'syntax_error_filename': syntax_error_filename,
        'getsourcefile_of_exec_code': getsourcefile_of_exec_code,
        'exec_at_module_level': exec_at_module_level,
    }
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'exec_def': '<string>',
    'eval_lambda': '<string>',
    'exec_traceback': ['<string>'],
    'eval_traceback': ['<string>'],
    'exec_nested_def_and_class': ['<string>', '<string>'],
    'compile_name_wins': ['sums.py', '<expr>'],
    'syntax_error_filename': ['<string>', '<string>'],
    'getsourcefile_of_exec_code': ['<string>', True],
    'exec_at_module_level': '<string>',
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
