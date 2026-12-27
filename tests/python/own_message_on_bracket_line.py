"""An error with a message of its own on the line of a bracket never closed.

CPython reports a bracket the source never closes in two places
(Parser/pegen_errors.c): when a parse asks for the token at the end of the
input, and after a parse error, when the last token the parser read is on a
LATER line than the bracket (``_PyPegen_tokenize_full_source_to_check_for_errors``).
So an error raised on the bracket's own line stands, unless reading the source
reached its end first.

For an error with a message of its own, a rule of CPython's error pass raised
it.  Most such rules read nothing past the token their parse stopped at:
``try:\\n  pass\\nx = (`` is the missing handler, ``f(a=1, b) (`` the
positional argument, ``x = a if b f(`` the missing else.  Grail reported the
bracket for every one of them (#3341, #3330).

Some rules do read on, and then the bracket wins:

- after the token the parse stopped at, the rules that read on for plain
  invalid syntax: a ``{`` right after a primary opens a comprehension
  (``x = a if b {``), and a pass, break or continue where an expression was
  due is read past (``f(pass if b else``);
- invalid_arguments, after a generator expression that is a call's first
  argument and a comma, parses the arguments that follow
  (``f(x for x in y, (``);
- invalid_comprehension and invalid_dict_comprehension parse the clauses
  (``[*b for``, ``{**a for x in y``);
- invalid_legacy_expression parses its operand and the expression beside it
  (``print x f(``);
- invalid_lambda_parameters parses the names in the parentheses through the
  ``)`` (``lambda (a,``);
- invalid_except_stmt parses the name's place as an expression, then a block
  (``except E as x.y: (``);
- invalid_try_stmt parses the expression of an ``except`` that mixes the two
  forms before it raises at the keyword (``except* F (``);
- invalid_class_argument_pattern parses every positional pattern after the
  keyword ones (``case e(k=v, v, (``).

An error CPython raises only after the whole source has parsed, in its
compiler, never stands against a bracket: ``class C[T=int, U]: (``.

Not covered, because Grail gets them wrong apart from the bracket:

- a message Grail raises before the rest of its rule has parsed, where
  CPython's rule fails and reports invalid syntax: ``lambda (a (``,
  ``{**a for: (``, ``(*b for: (`` (#3345);
- an error Grail places a column off or under another message even when
  every bracket is closed: ``lambda *: (``, ``f(*pass x``, ``{a: *b for``,
  ``f(a=1, b\\ny = (`` (#3346);
- an argument that juxtaposes two expressions after a generator
  expression's comma, which CPython reports as a missing comma
  (``f(x for x in y, a b {``);
- plain invalid syntax that no rule reads past (#3342), and
  ``with (a, b) c (`` (#3343);
- a positional pattern after a comma that CPython reads short of the end
  (``case e(k=v, v, w) (``): Grail parses only the first positional pattern
  (#3354), and its literal patterns read further than CPython's (#3352).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


def error_of(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text, e.end_lineno, e.end_offset)


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    # The error stands: its rule reads nothing past where it stopped.
    'a try with no handler, then a bracket': 'try:\n  pass\nx = (\n',
    'a try with no handler, then a bracket alone': 'try:\n  pass\n(\n',
    'a nested try with no handler': 'if a:\n  try:\n    pass\n  x = (\n',
    'a try with no handler, then an else': 'try:\n  pass\nelse: (\n',
    'an if with no indented block': 'if x:\npass (\n',
    'a def with no indented block': 'def f():\nreturn (\n',
    'an unexpected indent': 'x = 1\n  y = (\n',
    'an unexpected indent after a body': 'def f():\n  pass\n    x = (\n',
    'a literal as a for target': 'for 1 in x: (\n',
    'a literal as a with target': 'with a as 1: (\n',
    'a literal in a chain of assignments': 'a = b = 1 = (\n',
    'a yield assigned to': 'x = yield = (\n',
    'a yield statement assigned to': 'yield x = 1 (\n',
    'a yield statement assigned to, then a list': 'yield x = 1 [\n',
    'a positional argument after a keyword': 'f(a=1, b) (\n',
    'unpacking after keyword unpacking': 'f(**a, *b) (\n',
    'a generator expression and another argument': 'f(x for x in y, 1) (\n',
    'a generator expression and a keyword argument': 'f(x for x in y, k=1) (\n',
    'a generator expression, a comma and a colon': 'f(x for x in y,: (\n',
    'a generator expression, an argument and a colon': 'f(x for x in y, 1: (\n',
    'a generator expression after an argument': 'f(a, b for x in y z\n',
    'a generator expression after an argument, then a bracket': 'f(a, x for x in y, (\n',
    'an assignment to a starred argument': 'f(*a=1) (\n',
    'an assignment to a second starred argument': 'f(a, *b=1) (\n',
    'an assignment to a double-starred argument': 'f(**a=1) (\n',
    'a second slash': 'def f(a, /, /): (\n',
    'a bare star, then a double star': 'def f(*, **k): (\n',
    'a bare star alone': 'def f(*): (\n',
    'a parameter after a double star': 'def f(**k, a): (\n',
    'a dict key with no value': '{1: 2, 3} (\n',
    'an except star with no type': 'try:\n  pass\nexcept* : (\n',
    'a positional pattern after a keyword pattern': 'match x:\n  case a.b(c=1, 2): (\n',
    'a conditional with no else, then a number': 'x = 1 if 2 3 (\n',
    'a conditional with no else, then a call': 'x = a if b f(\n',
    'a conditional with no else, then a name called': 'x = a if b a(\n',
    'an attribute assigned in a condition, then a call': 'if x.a = 1 f(\n',
    'an attribute assigned in a condition, then a dict': 'if x.a = 1 {b: c\n',
    'an attribute assigned in a condition, then a set comprehension': 'if x.a = 1 {b for\n',
    'a literal assigned in a condition': 'if 2 = 1 f(\n',
    'a call assigned in a condition': 'if f() = 1 f(\n',
    'an await assigned to': 'await x = 1 f(\n',
    'a for with no in': '[a for b for\n',
    'a for with no in, then async': '[a for b async\n',
    'a for with two targets and no in': '[a for b, c for\n',
    'a statement after an else, then a name': '(a if b else pass x\n',
    'parenthesized lambda parameters, then a bracket': 'lambda (a, b) (\n',
    'a parenthesized lambda parameter, then a body': 'lambda (a): (\n',
    'a parenthesized def parameter': 'def f((a): (\n',
    'an annotated parenthesized def parameter': 'def f((a: int) (\n',
    'dict unpacking in a closed comprehension': '{**a for x in y} (\n',
    'unpacking in a closed comprehension': '(*b for x in y) (\n',
    'two targets in a closed comprehension': '[b, c for x in y] (\n',
    'a positional pattern after keywords, then a colon': 'match x:\n case e(e=v,v: (\n',
    'a positional pattern after keywords, the pattern closed': 'match x:\n case e(e=v,v) (\n',
    'except* after except, then a block': 'try:\n  pass\nexcept E:\n  pass\nexcept* F: (\n',
    'an unexpected indent, the bracket on a later line': 'x = 1\n  y = 2\nz = (\n',
    # A rule reads on to the end of the input: the bracket.
    'a conditional with no else, then a brace': 'x = a if b {\n',
    'a conditional with no else, then a set of two': 'x = 1 if a {b, c\n',
    'a generator expression, a comma and a bracket': 'f(x for x in y, (\n',
    'a generator expression, a comma and a list': 'f(x for x in y, [\n',
    'a generator expression, a comma and a call': 'f(x for x in y, f(\n',
    'a generator expression, a comma and a name': 'f(a for a in b, c\n',
    'a generator expression, a comma and a bracket on the next line': 'f(x for x in y,\n(\n',
    'a generator expression, a comma and a starred bracket': 'f(x for x in y, *(\n',
    'a generator expression, a comma and a keyword': 'f(x for x in y, k=(\n',
    'a generator expression, two arguments and a bracket': 'f(x for x in y, 1, (\n',
    'unpacking in a comprehension': '(*b for\n',
    'unpacking in a list comprehension': '[*b for\n',
    'unpacking in a set comprehension': '{*b for\n',
    'unpacking in a comprehension in a lambda': 'lambda x: (*b for\n',
    'unpacking in a comprehension after with': 'with (*b for\n',
    'unpacking in a comprehension after yield': 'yield (*b for\n',
    'unpacking in a list comprehension, then a brace': '[*b for x in y {\n',
    'two targets in a list comprehension': '[b, c for\n',
    'two targets in a set comprehension': '{b, c for\n',
    'dict unpacking in a comprehension': '{**a for\n',
    'dict unpacking in a comprehension with an iterable': '{**a for x in y\n',
    'dict unpacking in a comprehension, then a brace': '{**a for x in y {\n',
    'a legacy print, then a call': 'print x f(\n',
    'a legacy print, then a name called': 'print x a(\n',
    'a legacy print of a string, then a call': "print 'a' f(\n",
    'a legacy print, then a brace': 'print x {\n',
    'a legacy exec, then a call': "exec 'a' f(\n",
    'a legacy print, then a number called': "print 'x' 1 (\n",
    'a legacy print of two items': 'print x, f(\n',
    'a parenthesized lambda parameter, open': 'lambda (\n',
    'a parenthesized lambda parameter and a comma': 'lambda (a,\n',
    'an except target that is an attribute, then a block': 'try:\n  pass\nexcept E as x.y: (\n',
    'an except target that is an attribute, then a call': 'try:\n  pass\nexcept E as x.y: f(\n',
    'an except target that is an attribute, called': 'try:\n  pass\nexcept E as x.y (\n',
    'an except target that is a subscript': 'try:\n  pass\nexcept E as x[0]: (\n',
    'an except target that is a literal': 'try:\n  pass\nexcept E as 1: (\n',
    'a statement before an if, in a call': 'f(pass if b else\n',
    'a statement after an else': '(a if b else pass\n',
    'a positional argument after a keyword, then a brace': 'f(a=1, b {\n',
    'a positional argument after a keyword, then a call': 'f(a=1, b f(\n',
    'unpacking after keyword unpacking, then a call': 'f(**a, *b f(\n',
    'an attribute assigned in a condition, then a brace': 'if x.a = 1 {\n',
    'an attribute assigned in a condition, then a set of two': 'if x.a = 1 {b, c\n',
    'a literal assigned in a condition, then a brace': 'if 2 = 1 {\n',
    'an await assigned to, then a brace': 'await x = 1 {\n',
    'a starred statement keyword in a call': 'f(*pass\n',
    'a positional pattern after keywords, and a comma': 'match x:\n case e(e=v,v,\n',
    'a positional pattern after keywords, a comma and a bracket': 'match x:\n case e(e=v,v, (\n',
    'except* after except, its type called': 'try:\n  pass\nexcept E:\n  pass\nexcept* F (\n',
    'except after except*, its type subscripted': 'try:\n  pass\nexcept* E:\n  pass\nexcept F [\n',
    # Raised only after the parse, in CPython's compiler: the bracket.
    'a type parameter without a default after one with': 'class C[T=int, U]: (\n',
    # Controls, already right.
    'a try with no handler, the bracket on a later line': 'try:\n  pass\nx = 1\ny = (\n',
    'a try with no handler, the brackets closed': 'try:\n  pass\nx = ()\n',
    'an error, then a bracket on a later line': 'x = = 1\ny = (\n',
    'plain invalid syntax, then a bracket': 'x = = (\n',
    'a missing comma, then a bracket': 'f(a b (\n',
    'a conditional with no else, the bracket read to the end': 'x = a if b + (\n',
    'compiles': 'x = (1,\n2)\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

RESULTS['a try with no handler, then a bracket, rendered'] = rendered('try:\n  pass\nx = (\n')
RESULTS['a generator expression, a comma and a bracket, rendered'] = rendered('f(x for x in y, (\n')

EXPECTED = {
    'a try with no handler, then a bracket': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = (\n', 3, 2),
    'a try with no handler, then a bracket alone': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, '(\n', 3, 2),
    'a nested try with no handler': ('SyntaxError', "expected 'except' or 'finally' block", 4, 3, '  x = (\n', 4, 4),
    'a try with no handler, then an else': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'else: (\n', 3, 5),
    'an if with no indented block': ('IndentationError', "expected an indented block after 'if' statement on line 1", 2, 1, 'pass (\n', 2, 5),
    'a def with no indented block': ('IndentationError', 'expected an indented block after function definition on line 1', 2, 1, 'return (\n', 2, 7),
    'an unexpected indent': ('IndentationError', 'unexpected indent', 2, 2, '  y = (\n', 2, -1),
    'an unexpected indent after a body': ('IndentationError', 'unexpected indent', 3, 4, '    x = (\n', 3, -1),
    'a literal as a for target': ('SyntaxError', 'cannot assign to literal', 1, 5, 'for 1 in x: (\n', 1, 6),
    'a literal as a with target': ('SyntaxError', 'cannot assign to literal', 1, 11, 'with a as 1: (\n', 1, 12),
    'a literal in a chain of assignments': ('SyntaxError', 'cannot assign to literal', 1, 9, 'a = b = 1 = (\n', 1, 10),
    'a yield assigned to': ('SyntaxError', 'assignment to yield expression not possible', 1, 5, 'x = yield = (\n', 1, 10),
    'a yield statement assigned to': ('SyntaxError', 'assignment to yield expression not possible', 1, 1, 'yield x = 1 (\n', 1, 8),
    'a yield statement assigned to, then a list': ('SyntaxError', 'assignment to yield expression not possible', 1, 1, 'yield x = 1 [\n', 1, 8),
    'a positional argument after a keyword': ('SyntaxError', 'positional argument follows keyword argument', 1, 9, 'f(a=1, b) (\n', 1, 10),
    'unpacking after keyword unpacking': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 6, 'f(**a, *b) (\n', 1, 10),
    'a generator expression and another argument': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 'f(x for x in y, 1) (\n', 1, 15),
    'a generator expression and a keyword argument': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 'f(x for x in y, k=1) (\n', 1, 15),
    'a generator expression, a comma and a colon': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 'f(x for x in y,: (\n', 1, 15),
    'a generator expression, an argument and a colon': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 'f(x for x in y, 1: (\n', 1, 15),
    'a generator expression after an argument': ('SyntaxError', 'Generator expression must be parenthesized', 1, 6, 'f(a, b for x in y z\n', 1, 18),
    'a generator expression after an argument, then a bracket': ('SyntaxError', 'Generator expression must be parenthesized', 1, 6, 'f(a, x for x in y, (\n', 1, 18),
    'an assignment to a starred argument': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 3, 'f(*a=1) (\n', 1, 7),
    'an assignment to a second starred argument': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 6, 'f(a, *b=1) (\n', 1, 10),
    'an assignment to a double-starred argument': ('SyntaxError', 'cannot assign to keyword argument unpacking', 1, 3, 'f(**a=1) (\n', 1, 8),
    'a second slash': ('SyntaxError', '/ may appear only once', 1, 13, 'def f(a, /, /): (\n', 1, 14),
    'a bare star, then a double star': ('SyntaxError', 'named arguments must follow bare *', 1, 7, 'def f(*, **k): (\n', 1, 8),
    'a bare star alone': ('SyntaxError', 'named arguments must follow bare *', 1, 7, 'def f(*): (\n', 1, 8),
    'a parameter after a double star': ('SyntaxError', 'arguments cannot follow var-keyword argument', 1, 12, 'def f(**k, a): (\n', 1, 13),
    'a dict key with no value': ('SyntaxError', "':' expected after dictionary key", 1, 8, '{1: 2, 3} (\n', 1, 0),
    'an except star with no type': ('SyntaxError', 'expected one or more exception types', 3, 9, 'except* : (\n', 3, 10),
    'a positional pattern after a keyword pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 17, '  case a.b(c=1, 2): (\n', 2, 18),
    'a conditional with no else, then a number': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'x = 1 if 2 3 (\n', 1, 11),
    'a conditional with no else, then a call': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'x = a if b f(\n', 1, 11),
    'a conditional with no else, then a name called': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'x = a if b a(\n', 1, 11),
    'an attribute assigned in a condition, then a call': ('SyntaxError', "cannot assign to attribute here. Maybe you meant '==' instead of '='?", 1, 4, 'if x.a = 1 f(\n', 1, 7),
    'an attribute assigned in a condition, then a dict': ('SyntaxError', "cannot assign to attribute here. Maybe you meant '==' instead of '='?", 1, 4, 'if x.a = 1 {b: c\n', 1, 7),
    'an attribute assigned in a condition, then a set comprehension': ('SyntaxError', "cannot assign to attribute here. Maybe you meant '==' instead of '='?", 1, 4, 'if x.a = 1 {b for\n', 1, 7),
    'a literal assigned in a condition': ('SyntaxError', "cannot assign to literal here. Maybe you meant '==' instead of '='?", 1, 4, 'if 2 = 1 f(\n', 1, 5),
    'a call assigned in a condition': ('SyntaxError', "cannot assign to function call here. Maybe you meant '==' instead of '='?", 1, 4, 'if f() = 1 f(\n', 1, 7),
    'an await assigned to': ('SyntaxError', "cannot assign to await expression here. Maybe you meant '==' instead of '='?", 1, 1, 'await x = 1 f(\n', 1, 8),
    'a for with no in': ('SyntaxError', "'in' expected after for-loop variables", 1, 10, '[a for b for\n', 1, 13),
    'a for with no in, then async': ('SyntaxError', "'in' expected after for-loop variables", 1, 10, '[a for b async\n', 1, 15),
    'a for with two targets and no in': ('SyntaxError', "'in' expected after for-loop variables", 1, 13, '[a for b, c for\n', 1, 16),
    'a statement after an else, then a name': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 14, '(a if b else pass x\n', 1, 18),
    'parenthesized lambda parameters, then a bracket': ('SyntaxError', 'Lambda expression parameters cannot be parenthesized', 1, 8, 'lambda (a, b) (\n', 1, 14),
    'a parenthesized lambda parameter, then a body': ('SyntaxError', 'Lambda expression parameters cannot be parenthesized', 1, 8, 'lambda (a): (\n', 1, 11),
    'a parenthesized def parameter': ('SyntaxError', 'Function parameters cannot be parenthesized', 1, 7, 'def f((a): (\n', 1, 10),
    'an annotated parenthesized def parameter': ('SyntaxError', 'Function parameters cannot be parenthesized', 1, 7, 'def f((a: int) (\n', 1, 15),
    'dict unpacking in a closed comprehension': ('SyntaxError', 'dict unpacking cannot be used in dict comprehension', 1, 2, '{**a for x in y} (\n', 1, 4),
    'unpacking in a closed comprehension': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 2, '(*b for x in y) (\n', 1, 4),
    'two targets in a closed comprehension': ('SyntaxError', 'did you forget parentheses around the comprehension target?', 1, 2, '[b, c for x in y] (\n', 1, 6),
    'a positional pattern after keywords, then a colon': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 13, ' case e(e=v,v: (\n', 2, 14),
    'a positional pattern after keywords, the pattern closed': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 13, ' case e(e=v,v) (\n', 2, 14),
    'except* after except, then a block': ('SyntaxError', "cannot have both 'except' and 'except*' on the same 'try'", 5, 1, 'except* F: (\n', 5, 8),
    'an unexpected indent, the bracket on a later line': ('IndentationError', 'unexpected indent', 2, 2, '  y = 2\n', 2, -1),
    'a conditional with no else, then a brace': ('SyntaxError', "'{' was never closed", 1, 12, 'x = a if b {\n', 1, 0),
    'a conditional with no else, then a set of two': ('SyntaxError', "'{' was never closed", 1, 12, 'x = 1 if a {b, c\n', 1, 0),
    'a generator expression, a comma and a bracket': ('SyntaxError', "'(' was never closed", 1, 17, 'f(x for x in y, (\n', 1, 0),
    'a generator expression, a comma and a list': ('SyntaxError', "'[' was never closed", 1, 17, 'f(x for x in y, [\n', 1, 0),
    'a generator expression, a comma and a call': ('SyntaxError', "'(' was never closed", 1, 18, 'f(x for x in y, f(\n', 1, 0),
    'a generator expression, a comma and a name': ('SyntaxError', "'(' was never closed", 1, 2, 'f(a for a in b, c\n', 1, 0),
    'a generator expression, a comma and a bracket on the next line': ('SyntaxError', "'(' was never closed", 2, 1, '(\n', 2, 0),
    'a generator expression, a comma and a starred bracket': ('SyntaxError', "'(' was never closed", 1, 18, 'f(x for x in y, *(\n', 1, 0),
    'a generator expression, a comma and a keyword': ('SyntaxError', "'(' was never closed", 1, 19, 'f(x for x in y, k=(\n', 1, 0),
    'a generator expression, two arguments and a bracket': ('SyntaxError', "'(' was never closed", 1, 20, 'f(x for x in y, 1, (\n', 1, 0),
    'unpacking in a comprehension': ('SyntaxError', "'(' was never closed", 1, 1, '(*b for\n', 1, 0),
    'unpacking in a list comprehension': ('SyntaxError', "'[' was never closed", 1, 1, '[*b for\n', 1, 0),
    'unpacking in a set comprehension': ('SyntaxError', "'{' was never closed", 1, 1, '{*b for\n', 1, 0),
    'unpacking in a comprehension in a lambda': ('SyntaxError', "'(' was never closed", 1, 11, 'lambda x: (*b for\n', 1, 0),
    'unpacking in a comprehension after with': ('SyntaxError', "'(' was never closed", 1, 6, 'with (*b for\n', 1, 0),
    'unpacking in a comprehension after yield': ('SyntaxError', "'(' was never closed", 1, 7, 'yield (*b for\n', 1, 0),
    'unpacking in a list comprehension, then a brace': ('SyntaxError', "'{' was never closed", 1, 16, '[*b for x in y {\n', 1, 0),
    'two targets in a list comprehension': ('SyntaxError', "'[' was never closed", 1, 1, '[b, c for\n', 1, 0),
    'two targets in a set comprehension': ('SyntaxError', "'{' was never closed", 1, 1, '{b, c for\n', 1, 0),
    'dict unpacking in a comprehension': ('SyntaxError', "'{' was never closed", 1, 1, '{**a for\n', 1, 0),
    'dict unpacking in a comprehension with an iterable': ('SyntaxError', "'{' was never closed", 1, 1, '{**a for x in y\n', 1, 0),
    'dict unpacking in a comprehension, then a brace': ('SyntaxError', "'{' was never closed", 1, 17, '{**a for x in y {\n', 1, 0),
    'a legacy print, then a call': ('SyntaxError', "'(' was never closed", 1, 10, 'print x f(\n', 1, 0),
    'a legacy print, then a name called': ('SyntaxError', "'(' was never closed", 1, 10, 'print x a(\n', 1, 0),
    'a legacy print of a string, then a call': ('SyntaxError', "'(' was never closed", 1, 12, "print 'a' f(\n", 1, 0),
    'a legacy print, then a brace': ('SyntaxError', "'{' was never closed", 1, 9, 'print x {\n', 1, 0),
    'a legacy exec, then a call': ('SyntaxError', "'(' was never closed", 1, 11, "exec 'a' f(\n", 1, 0),
    'a legacy print, then a number called': ('SyntaxError', "'(' was never closed", 1, 13, "print 'x' 1 (\n", 1, 0),
    'a legacy print of two items': ('SyntaxError', "'(' was never closed", 1, 11, 'print x, f(\n', 1, 0),
    'a parenthesized lambda parameter, open': ('SyntaxError', "'(' was never closed", 1, 8, 'lambda (\n', 1, 0),
    'a parenthesized lambda parameter and a comma': ('SyntaxError', "'(' was never closed", 1, 8, 'lambda (a,\n', 1, 0),
    'an except target that is an attribute, then a block': ('SyntaxError', "'(' was never closed", 3, 18, 'except E as x.y: (\n', 3, 0),
    'an except target that is an attribute, then a call': ('SyntaxError', "'(' was never closed", 3, 19, 'except E as x.y: f(\n', 3, 0),
    'an except target that is an attribute, called': ('SyntaxError', "'(' was never closed", 3, 17, 'except E as x.y (\n', 3, 0),
    'an except target that is a subscript': ('SyntaxError', "'(' was never closed", 3, 19, 'except E as x[0]: (\n', 3, 0),
    'an except target that is a literal': ('SyntaxError', "'(' was never closed", 3, 16, 'except E as 1: (\n', 3, 0),
    'a statement before an if, in a call': ('SyntaxError', "'(' was never closed", 1, 2, 'f(pass if b else\n', 1, 0),
    'a statement after an else': ('SyntaxError', "'(' was never closed", 1, 1, '(a if b else pass\n', 1, 0),
    'a positional argument after a keyword, then a brace': ('SyntaxError', "'{' was never closed", 1, 10, 'f(a=1, b {\n', 1, 0),
    'a positional argument after a keyword, then a call': ('SyntaxError', "'(' was never closed", 1, 11, 'f(a=1, b f(\n', 1, 0),
    'unpacking after keyword unpacking, then a call': ('SyntaxError', "'(' was never closed", 1, 12, 'f(**a, *b f(\n', 1, 0),
    'an attribute assigned in a condition, then a brace': ('SyntaxError', "'{' was never closed", 1, 12, 'if x.a = 1 {\n', 1, 0),
    'an attribute assigned in a condition, then a set of two': ('SyntaxError', "'{' was never closed", 1, 12, 'if x.a = 1 {b, c\n', 1, 0),
    'a literal assigned in a condition, then a brace': ('SyntaxError', "'{' was never closed", 1, 10, 'if 2 = 1 {\n', 1, 0),
    'an await assigned to, then a brace': ('SyntaxError', "'{' was never closed", 1, 13, 'await x = 1 {\n', 1, 0),
    'a starred statement keyword in a call': ('SyntaxError', "'(' was never closed", 1, 2, 'f(*pass\n', 1, 0),
    'a positional pattern after keywords, and a comma': ('SyntaxError', "'(' was never closed", 2, 8, ' case e(e=v,v,\n', 2, 0),
    'a positional pattern after keywords, a comma and a bracket': ('SyntaxError', "'(' was never closed", 2, 16, ' case e(e=v,v, (\n', 2, 0),
    'except* after except, its type called': ('SyntaxError', "'(' was never closed", 5, 11, 'except* F (\n', 5, 0),
    'except after except*, its type subscripted': ('SyntaxError', "'[' was never closed", 5, 10, 'except F [\n', 5, 0),
    'a type parameter without a default after one with': ('SyntaxError', "'(' was never closed", 1, 20, 'class C[T=int, U]: (\n', 1, 0),
    'a try with no handler, the bracket on a later line': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = 1\n', 3, 2),
    'a try with no handler, the brackets closed': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = ()\n', 3, 2),
    'an error, then a bracket on a later line': ('SyntaxError', 'invalid syntax', 1, 5, 'x = = 1\n', 1, 6),
    'plain invalid syntax, then a bracket': ('SyntaxError', 'invalid syntax', 1, 5, 'x = = (\n', 1, 6),
    'a missing comma, then a bracket': ('SyntaxError', "'(' was never closed", 1, 7, 'f(a b (\n', 1, 0),
    'a conditional with no else, the bracket read to the end': ('SyntaxError', "'(' was never closed", 1, 14, 'x = a if b + (\n', 1, 0),
    'compiles': 'compiled',
    'a try with no handler, then a bracket, rendered': ['    x = (\n', '    ^\n'],
    'a generator expression, a comma and a bracket, rendered': ['    f(x for x in y, (\n', '                    ^\n'],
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
