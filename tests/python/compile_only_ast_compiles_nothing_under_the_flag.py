"""Fixture: compile(..., PyCF_ONLY_AST) does not leak its parse mode.

Grail parses for the ast module in a mode of its own -- a generic def stays a
FunctionDef with its type_params, an f-string a JoinedStr -- and that mode is
a session flag.  It was still set while the tree was EXPORTED, which imports
the ast module and reads its node classes.  Any Python compiled in that window
was compiled in the parse mode, where an f-string is a node code generation
cannot emit.  That is exactly what happens when the ast module's deployed
build is stale: the import rebuilds it from source.  The import failed, and
``compile('a', '<s>', 'eval', 0x400)`` raised ``TypeError: compile(): cannot
build an AST for this source`` in any session that had not imported ast first.

A stale build cannot be arranged from here, so a stand-in ``ast'' in
sys.modules compiles an f-string from its module __getattr__ (PEP 562) and
hands back the real node classes.  CPython's compile() never consults
sys.modules['ast'] at all, so it is unaffected; Grail's export reads the
stand-in, and must do so with the parse mode off.

The mode was wrong too: compile() hands it on as a Symbol, which never
equalled 'eval', so ``compile(s, f, 'eval', PyCF_ONLY_AST)'' answered a
Module rather than an Expression -- and ast.parse re-rooted it by hand,
dropping the source that lets ``compile(ast.parse(s, mode='eval'), f,
'eval')'' run.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import ast as real_ast
import sys
import types

r = {}


def _getattr(name):
    ns = {}
    exec("v = f'{1 + 1}'", ns)
    if ns['v'] != '2':
        raise AssertionError(ns['v'])
    return getattr(real_ast, name)


def with_stand_in(build):
    stand_in = types.ModuleType('ast')
    stand_in.__getattr__ = _getattr
    saved = sys.modules.get('ast')
    sys.modules['ast'] = stand_in
    try:
        try:
            return real_ast.dump(build())
        except Exception as e:
            return '%s: %s' % (type(e).__name__, e)
    finally:
        sys.modules['ast'] = saved


r['an_expression'] = with_stand_in(lambda: compile('a', '<s>', 'eval', 0x400))
r['an_f_string'] = with_stand_in(lambda: compile("f'{a}'", '<s>', 'eval', 0x400))
r['a_module'] = with_stand_in(lambda: compile('x = y + 1', '<s>', 'exec', 0x400))


def f_string_after():
    ns = {}
    exec("w = f'{3}'", ns)
    return ns['w']


r['an_f_string_still_compiles_afterwards'] = f_string_after()

r['eval_mode_roots'] = [type(compile('a', '<s>', 'eval', 0x400)).__name__,
                        type(compile('a', '<s>', 'exec', 0x400)).__name__,
                        type(real_ast.parse('a', mode='eval')).__name__]
r['a_parsed_expression_round_trips'] = eval(
    compile(real_ast.parse('6 * 7', mode='eval'), '<s>', 'eval'))

EXPECTED = {
    'an_expression': "Expression(body=Name(id='a', ctx=Load()))",
    'an_f_string': ("Expression(body=JoinedStr(values=[FormattedValue("
                    "value=Name(id='a', ctx=Load()), conversion=-1)]))"),
    'a_module': ("Module(body=[Assign(targets=[Name(id='x', ctx=Store())], "
                 "value=BinOp(left=Name(id='y', ctx=Load()), op=Add(), "
                 "right=Constant(value=1)))])"),
    'an_f_string_still_compiles_afterwards': '3',
    'eval_mode_roots': ['Expression', 'Module', 'Expression'],
    'a_parsed_expression_round_trips': 42,
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-40s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
