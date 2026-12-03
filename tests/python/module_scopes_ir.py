"""Fixture: module-level lambdas, comprehensions, scope-reading calls,
``type X = ...'' and ``match'', built through IR, behave and report frames as
CPython does.

Since P4.3c the statement seam (ModuleBodySeam) builds a module statement
holding a lambda, a comprehension, a no-argument globals() / locals() /
vars() / dir(), eval, exec or super, and a ``type X = ...'' or ``match''
statement, through IR, in a helper with the statements around it.
module_scopes_ir_body.py is such a body.  What has to hold:

  * a lambda at module scope reads module GLOBALS, late; its defaults are
    evaluated once, in the module; its name, qualname, first line, frame and
    traceback are CPython's; generator, nested and walrus lambdas;
  * a comprehension's targets are its own (they do not leak into the module),
    its first iterable is evaluated in the module scope and eagerly for a
    generator expression, a walrus in it binds a module global, and its
    frames are CPython's (a list comprehension is inlined, a generator
    expression has a ``<genexpr>'' frame);
  * globals(), locals(), vars() and dir() at module scope are the module
    namespace, and none of them shows a def above its statement (#2166's
    markers); eval and exec with no namespace use the module's globals;
    super() at module scope is CPython's RuntimeError;
  * ``type X = ...'' makes a lazily evaluated TypeAliasType;
  * ``match'' captures bind module globals, only when the case matches;
  * an uncaught error from a lambda, a comprehension, a generator expression
    and a match case reaches the importer with its line in the module frame.

The text arm (GRAIL_IR_CODEGEN=0) compiles the same body as one text method
and must give the same answers.
"""
import os
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'module_scopes_ir_body'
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
    sys._grail_ir_scope_probe = probe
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
        del sys._grail_ir_scope_probe
        sys.modules.pop(BODY, None)
    return None


def raised_at(error, message, *frames):
    return (error, message, [
        ('load_raising', marker_line('import', os.path.abspath(__file__)),
         os.path.basename(__file__))] + [
        (name, marker_line(marker), BODY + '.py') for name, marker in frames])


def ml(name):
    return marker_line(name)


m = load()
r = dict(m.R)
for probe in ('lambda', 'comp', 'genexp', 'match'):
    r['uncaught_' + probe] = load_raising(probe)

EXPECTED = {
    'globals_is_dict': True,
    'locals_is_globals': True,
    'vars_is_globals': True,
    'later_def_above': (False, False, False, None, False),
    'dir_sorted': True,
    'dir_has': (True, True, True),
    'eval_later_def': "name 'later_def' is not defined",
    'eval_global': 42,
    'exec_binds': 80,
    'exec_rebinds': 41,
    'eval_in_globals': 41,
    'super': 'super(): no arguments',
    'lambda_super': 'super(): no arguments',
    'lambda_late_global': 2,
    'lambda_defaults': ((9, 20, (), 3, []), (4, 1, (9,), 4, ['q'])),
    'lambda_meta': ('<lambda>', '<lambda>', ml('square'), True, (20,)),
    'lambda_sorted': ['ccc', 'bb', 'a'],
    'lambda_nested': (5, '<lambda>.<locals>.<lambda>'),
    'lambda_generator': [1],
    'lambda_walrus': (9, False),
    'lambda_frame': ('<lambda>', '<module>', ml('lambda_frame')),
    'lambda_tb': [('<module>', ml('boom_call')), ('<lambda>', ml('boom'))],
    'lambda_globals': True,
    'lambda_locals': [('p', 1), ('q', 2)],
    'lambda_eval': 42,
    'lambda_in_if': 'in if',
    'lambda_in_try': 'in try',
    'def_header_lambda': (False, True),
    'comp_list': [41, 82, 123],
    'comp_set': {0, 1},
    'comp_dict': {2: '2', 3: '3'},
    'comp_nested': [(2, 1)],
    'comp_target_leak': (False, False, False),
    'comp_shadow': (['a', 'b'], 'module x'),
    'comp_walrus': [2, 4, 6],
    'comp_walrus_global': 6,
    'genexp_late_global': [1001, 1002, 1003],
    'genexp_first_iter_eager': ("name 'undefined_name' is not defined",
                                [('<module>', ml('genexp_eager'))]),
    'comp_eval': [7],
    'comp_eval_global': [42],
    'comp_exec': ([None], False),
    'comp_frame': ['<module>'],
    'comp_tb': [('<module>', ml('comp_raise'))],
    'comp_of_lambdas': [10, 11, 12],
    'genexp_sum': 10,
    'comp_in_if': ['X', 'Y'],
    'comp_in_for_0': [0, 0],
    'comp_in_for_1': [0, 1],
    'alias': ('Alias', 'TypeAliasType', True),
    'alias_value': True,
    'alias_lazy': "name 'undefined_for_ever' is not defined",
    'alias_in_try': True,
    'match': ('below', 3, 4),
    'match_globals': (3, 4),
    'match_mapping': (1, {'extra': 2}),
    'match_or': ('big', 5),
    'match_star': (1, [2, 3]),
    'match_partial': False,
    'match_def': 'def in case',
    'match_capture_all': 7,
    'later_def_below': (True, True, 'later'),
    'uncaught_lambda': raised_at('KeyError', "'lambda key'",
                                 ('<module>', 'call_lambda'), ('<lambda>', 'raise_lambda')),
    'uncaught_comp': raised_at('KeyError', "'comp key'", ('<module>', 'raise_comp')),
    'uncaught_match': raised_at('LookupError', 'from match', ('<module>', 'raise_match')),
}

# KNOWN GAPS, held apart from EXPECTED: CPython's answers, which Grail does not
# give yet on EITHER arm (each was so before P4.3c, with the statement on text),
# so they are printed as checks of their own and kept out of DISAGREEMENTS.
#   lambda_kwdefaults  a lambda's __kwdefaults__ is None;
#   comp_locals, comp_dir  locals() / dir() in a module-level comprehension list
#                      the module's globals beside the comprehension's targets;
#   genexp_frame, genexp_tb, uncaught_genexp  a module-level generator
#                      expression has no ``<genexpr>'' frame of its own;
#   lambda_frame_multiline  f_lineno on a lambda's second line: the IR arm reads
#                      it, the text arm reads the lambda's first line (as P4.2's
#                      MULTILINE).
KNOWN = {
    'lambda_kwdefaults': {'z': 3},
    'comp_locals': [['p']],
    'comp_dir': [['p']],
    'genexp_frame': '<genexpr>',
    'genexp_tb': [('<module>', ml('genexp_raise')), ('<genexpr>', ml('genexp_raise'))],
    'uncaught_genexp': raised_at('KeyError', "'genexp key'",
                                 ('<module>', 'raise_genexp'), ('<genexpr>', 'raise_genexp')),
    'lambda_frame_multiline': ('<lambda>', ml('lambda_frame_multiline')),
}
KNOWN_ACTUAL = {k: r.pop(k, '<missing>') for k in KNOWN}
KNOWN_DISAGREEING = sorted(k for k in KNOWN if KNOWN_ACTUAL[k] != KNOWN[k])

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-40s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    for key in KNOWN:
        print('%-5s %-40s -> %r' % ('OK' if KNOWN_ACTUAL[key] == KNOWN[key] else 'FAIL',
                                    key, KNOWN_ACTUAL[key]))
    print(SUMMARY)
