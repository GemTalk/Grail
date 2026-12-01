"""Fixture: module-level try and with statements, built through IR, behave and
report frames as CPython does.

Since P4.3b the statement seam (ModuleBodySeam) builds a module-level try --
except, except*, else, finally, named handlers and their PEP 3110 cleanup --
and a with statement through IR, in a helper with the simple statements and
defs around it.  module_try_with_ir_body.py is such a body.  What has to hold:

  * the optional-import shape (``try: import X except ImportError: ...'') and
    the order of body, handler, else and finally;
  * a handler's name is bound in its body and deleted after it, and an
    except* group's too;
  * the caught exception's traceback holds the ``<module>'' frame at the
    raising line, and f_lineno reads each clause's own line;
  * the clauses of one try are alternatives (a raise in a handler leaves the
    statement), a bare raise re-raises, ``raise ... from'' chains;
  * finally runs on break and continue; with exits on them;
  * a def in a try, an except clause, a finally or a with binds when its
    statement runs, a builtin it shadows answers the builtin above it, and a
    later top-level def of its name replaces it;
  * a with statement's enter, body and exit run in order, its target is a
    module global, a suppressing manager swallows the error, and __exit__'s
    traceback holds the ``<module>'' frame;
  * an uncaught error from a try with a finally, from a handler and from a
    with body reaches the importer with its line in the module frame.

The text arm (GRAIL_IR_CODEGEN=0) compiles the same body as one text method
and must give the same answers.
"""
import os
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'module_try_with_ir_body'
BODY_FILE = os.path.join(HERE, BODY + '.py')


def marker_line(name, path=BODY_FILE):
    with open(path) as f:
        for n, text in enumerate(f, 1):
            if text.rstrip().endswith('# @' + name):
                return n
    raise LookupError(name)


def load():
    sys.modules.pop(BODY, None)
    return __import__(BODY)


def load_raising(probe):
    sys.modules.pop(BODY, None)
    sys._grail_ir_try_probe = probe
    try:
        __import__(BODY)  # @import
    except Exception as e:
        tb = traceback.extract_tb(e.__traceback__)
        # CPython drops importlib's own frames from an import's traceback;
        # Grail has none to drop.
        return (type(e).__name__, str(e),
                [(f.name, f.lineno, os.path.basename(f.filename))
                 for f in tb if not f.filename.startswith('<frozen')])
    finally:
        del sys._grail_ir_try_probe
        sys.modules.pop(BODY, None)
    return None


def raised_at(error, message, marker):
    return (error, message, [
        ('load_raising', marker_line('import', os.path.abspath(__file__)),
         os.path.basename(__file__)),
        ('<module>', marker_line(marker), BODY + '.py')])


def ml(name):
    return marker_line(name)


m = load()
r = dict(m.R)
for probe in ('try_finally', 'handler', 'with'):
    r['uncaught_' + probe] = load_raising(probe)

EXPECTED = {
    'import_fallback': (None, 'pure'),
    'import_ok': True,
    'order': ['body', 'else', 'finally', 'body2', 'handler2', 'finally2'],
    'named': (('KeyError', True, 'KeyError'), False, (None, None, None)),
    'caught_tb': ([('<module>', ml('raise_caught'))], ('<module>', ml('handler_line'), True)),
    'lines': (('<module>', ml('body_line'), True), ('<module>', ml('except_line'), True),
              ('<module>', ml('finally_line'), True)),
    'picked': [('tuple', 'TypeError'), ('tuple', 'IndexError'), ('os',), ('bare', 'RuntimeError')],
    'shield': ('outer', 'from handler', 'TypeError'),
    'loop': [0, ('f', 0), ('f', 1), 2, ('f', 2), ('f', 3)],
    'while': 3,
    'reraise': 'again',
    'raise_from': ('ZeroDivisionError', True),
    'star_value': [1, 3],
    'star_type': True,
    'star_cleanup': (True, False),
    'def_early': 'NameError',
    'def_in_except': (('fallback', 1, ('fallback_impl', ml('def_in_except') + 1, True)),
                      'fallback_impl', (1,)),
    'def_in_try': ('body', 'finally', 'in_try_body'),
    'builtin_above': 2,
    'builtin_below': 'shadow',
    'twice_try': 'in try',
    'twice_top': 'top level',
    'with_plain': ([('enter', 'a'), ('body', 'a', True), ('exit', 'a', None, None)], True),
    'with_multi': [('enter', 'outer'), ('enter', 'inner'), ('pair', 1, 2),
                   ('exit', 'inner', None, None), ('exit', 'outer', None, None)],
    'with_suppress': [('enter', 'sup'), ('exit', 'sup', 'ValueError',
                                         [('<module>', ml('with_raise'))])],
    'with_propagate': ([('enter', 'nosup'), ('exit', 'nosup', 'KeyError',
                                             [('<module>', ml('with_line') + 1)]), 'caught'],
                       ('<module>', ml('with_line'), True)),
    'with_loop': [('enter', 0), ('exit', 0, None, None), ('enter', 1), ('exit', 1, None, None),
                  ('enter', 2), ('exit', 2, None, None)],
    'def_in_with': 'with',
    'nested': [('enter', 'w1'), ('enter', 'w2'), ('exit', 'w2', 'OSError', [('<module>', ml('raise_deep'))]), ('deep', 'deep'),
               ('exit', 'w1', None, None)],
    'uncaught_try_finally': raised_at('IndexError', 'from try', 'raise_try_finally'),
    'uncaught_handler': raised_at('ValueError', 'from handler', 'raise_handler'),
    'uncaught_with': raised_at('TypeError', 'from with', 'raise_with'),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-40s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
