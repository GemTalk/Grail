"""Where a del statement's error lands when its targets stop parsing.

CPython reads a del statement twice.  The first pass reads ``del_targets``:
primaries separated by commas, then the token after them, where a comma or
the end of the statement is due.  When that fails, ``_PyPegen_run_parser``
keeps the furthest token it read, and the second pass tries
``invalid_del_stmt: 'del' a=star_expressions``, which takes the longest
prefix that parses as star_expressions:

- a target in that prefix that cannot be deleted is named: ``del a + b +`` is
  "cannot delete expression" over the ``a + b``;
- otherwise the rule raises nothing, and the error is the generic one at the
  first pass's furthest token, the token after the targets: ``del a +`` is
  "invalid syntax" at the ``+``.

Grail parsed the targets as star_expressions only, so its generic error
landed where that parse failed, one token or more later, and a longer
prefix that cannot be deleted was not named (#3226).

An error inside a target's brackets or trailers was already placed where the
first pass reads it, and stays so: ``del (a +)`` at the ``)``, ``del a.`` at
the end of the line.  An error with a message of its own still comes first:
``del a + not b`` is the ``not`` after an operator, ``del print a +`` the
legacy print hint, and ``del a if b +`` the conditional's missing ``else``
(#3225).

Not covered: an error on the first line of a statement that a backslash
continues onto a second line, such as ``del a +`` continued by `` b +``.  Its
position matches, but CPython's ``text`` drops the first line's newline
(#3175).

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
    # The prefix holds nothing that cannot be deleted: invalid syntax at the
    # token after the targets.
    'an operator after a name': 'del a +\n',
    'an operator after the second of two names': 'del a, b +\n',
    'an operator after the third of three names': 'del a, b, c +\n',
    'an operator after the fifth of five names': 'del a, b, c, d, e +\n',
    'an operator and a not': 'del a + not\n',
    'a minus': 'del a -\n',
    'a star': 'del a *\n',
    'a power': 'del a **\n',
    'a matrix multiply': 'del a @\n',
    'a bitwise or': 'del a |\n',
    'an equality': 'del a ==\n',
    'a less than': 'del a <\n',
    'an and': 'del a and\n',
    'an or': 'del a or\n',
    'an if': 'del a if\n',
    'an in': 'del a in\n',
    'an is': 'del a is\n',
    'a not in': 'del a not in\n',
    'an is not': 'del a is not\n',
    'a not in after two names': 'del a, b not in\n',
    'an if after two names': 'del a, b if\n',
    'an operator after an attribute': 'del a.b +\n',
    'an operator after two attributes': 'del a.b.c +\n',
    'an operator after a subscript': 'del a[1] +\n',
    'an operator after a slice': 'del a[1:2] +\n',
    'an operator after a slice with two colons': 'del a[1:2:] +\n',
    'an operator after a tuple subscript': 'del a[1, 2] +\n',
    'an operator after mixed trailers': 'del a.b[c].d +\n',
    'an operator after a parenthesized name': 'del (a) +\n',
    'an operator after a parenthesized tuple': 'del (a, b) +\n',
    'an operator after a list of one': 'del [a] +\n',
    'an operator after a list of two': 'del [a, b] +\n',
    'an operator after a trailing comma': 'del a, +\n',
    'an operator after two names and a comma': 'del a, b, +\n',
    'a minus then an operator after a comma': 'del a, - +\n',
    'a tilde then an operator after a comma': 'del a, ~ +\n',
    'a not after a comma': 'del a, not\n',
    'an operator then a parenthesized sum': 'del a + (b +)\n',
    'an operator then a lambda': 'del a + lambda: 1\n',
    'an operator then a yield': 'del a + yield\n',
    'an operator then a star': 'del a + *b\n',
    'two operators after a subscript': 'del a[b] + +\n',
    'an operator then a comma': 'del a, b +, c\n',
    'an operator then a comma after one name': 'del a +, b\n',
    'an operator then a comment': 'del a +  # c\n',
    'an operator then a semicolon': 'del a +;\n',
    'an operator after a form feed': 'del a\x0c+\n',
    'an operator alone': 'del +\n',
    'nothing at all': 'del\n',
    'a comma first': 'del , a\n',
    # A longer prefix that cannot be deleted is named.
    'a sum then an operator': 'del a + b +\n',
    'a sum then a name': 'del a + b b\n',
    'a sum then a number': 'del a + 1 2\n',
    'a sum then an if': 'del a + b if\n',
    'a sum then an as': 'del a + b as c\n',
    'a sum then a not': 'del a + b not\n',
    'a sum then a dot': 'del a + b. \n',
    'a sum then a broken subscript': 'del a + b[1 +]\n',
    'a sum then a subscript with a bare not': 'del a + b[c not]\n',
    'a sum of attributes then a dot': 'del a.b + c.\n',
    'a sum of attributes then an operator': 'del a.b + c.d +\n',
    'a sum of subscripts then a broken one': 'del a[b] + c[d +]\n',
    'a longer sum then an operator': 'del a + b * c -\n',
    'a power then a power': 'del a ** b **\n',
    'a bitwise or then a bitwise or': 'del a | b |\n',
    'a sum and a name then an operator': 'del a + b, c +\n',
    'a name and a sum then an operator': 'del a, b + c +\n',
    'a name, a sum and a name then an operator': 'del a, b + c, d +\n',
    'a comparison then an operator': 'del a < b +\n',
    'a comparison then a less than': 'del a < b <\n',
    'a call then an operator': 'del a() +\n',
    'a method call then an operator': 'del a.b() +\n',
    'a call and a name then an operator': 'del a(), b +\n',
    'a negation then an operator': 'del -a +\n',
    'an inversion then an operator': 'del ~a +\n',
    'a not then an operator': 'del not a +\n',
    'a number then an operator': 'del 1 +\n',
    'a string then an operator': "del 's' +\n",
    'None then an operator': 'del None +\n',
    'an ellipsis then an operator': 'del ... +\n',
    'a name and an ellipsis then an operator': 'del a, ... +\n',
    'a set then an operator': 'del {a} +\n',
    'a name and a set then an operator': 'del a, {b} +\n',
    'an f-string then an operator': "del f'{a}' +\n",
    'a list comprehension then an operator': 'del [x for x in y] +\n',
    'a parenthesized sum then an operator': 'del (a + b) +\n',
    'a listed sum then an operator': 'del [a + b] +\n',
    'a conditional then an operator': 'del a if b else c +\n',
    'a conditional after a sum then an operator': 'del a + b if c else d +\n',
    'a conditional and a name then an operator': 'del a if b else c, d +\n',
    'a conditional with no else then an operator': 'del a if b +\n',
    'a lambda then an operator': 'del lambda: 1 +\n',
    'a starred name then an operator': 'del *a +\n',
    'a name and a starred name then an operator': 'del a, *b +\n',
    'a starred name and a name then an operator': 'del *a, b +\n',
    'a sum and a legacy print': 'del a + print b\n',
    # An error inside a target's brackets or trailers, already placed.
    'a dot then the end': 'del a.\n',
    'an empty subscript': 'del a[]\n',
    'a second dot then an operator': 'del a.b. +\n',
    'a dot then a number': 'del a.0\n',
    'an operator inside parentheses': 'del (a +)\n',
    'an operator inside a call': 'del f(a +)\n',
    'an operator inside call arguments': 'del a(1 +)\n',
    'an operator inside a list': 'del [a, b +]\n',
    'an operator inside a tuple': 'del (a, b +)\n',
    'an operator inside a tuple then a comma': 'del (a, b +),\n',
    'an operator inside a subscript': 'del a[b +]\n',
    'an operator inside the second target': 'del a, (b +)\n',
    'an operator inside a second list': 'del a, [b +]\n',
    'a bare not inside parentheses': 'del (a not)\n',
    'a bare not inside a subscript': 'del a[b not]\n',
    'a bare not inside a second subscript': 'del a, b[c not] +\n',
    'a broken comprehension then an operator': 'del [x for x in] +\n',
    'an operator inside parentheses on a second line': 'del (a,\n b +)\n',
    'an operator inside a list on a second line': 'del [a,\n b] +\n',
    'an operator after a continuation line': 'del a,\\\n b +\n',
    # An error with a message of its own still comes first.
    'a not after an operator': 'del a + not b\n',
    'a not after an operator then an operator': 'del a + not b +\n',
    'a legacy print as a target': 'del print a +\n',
    'a legacy print after a name': 'del a, print b\n',
    'an operator inside an f-string field': "del f'{a +}'\n",
    'an unmatched parenthesis after a name': 'del a)\n',
    'an unmatched bracket after a name': 'del a]\n',
    # Contexts.
    'in a function': 'def f():\n  del a +\n',
    'in a function, a yield then an operator': 'def f():\n  del (yield) +\n',
    'in a for body': 'for x in y: del a +\n',
    'in an if block, a sum then an operator': 'if x:\n  del a + b +\n',
    'in an if block before another line': 'if x:\n  del a +\n  y\n',
    'before another statement': 'del a +\nx = 1\n',
    'after a semicolon': 'x = 1; del a +\n',
    'after another del': 'del a; del b +\n',
    'after a del, an expression statement': 'del a; b +\n',
    'in a class': 'class C:\n  del a, b +\n',
    'in an async function, an await then an operator': 'async def f():\n  del await a +\n',
    'in an async function, a sum with an await': 'async def f():\n  del a + await b +\n',
    # Controls: the targets parse, and what follows them is refused, or the
    # statement compiles.
    'a name then a name': 'del a b\n',
    'a name then a name then an operator': 'del a b +\n',
    'a name then an equals': 'del a = 1\n',
    'a name then an equals then an operator': 'del a = b +\n',
    'a subscript then an equals': 'del a[0] = 1 +\n',
    'a name then a colon': 'del a :\n',
    'a name then an augmented assignment': 'del a += 1\n',
    'a name then a walrus': 'del a :=\n',
    'a name then an as': 'del a as b\n',
    'a name then a for': 'del a for\n',
    'a comprehension with no brackets': 'del x for x in y +\n',
    'a name then a number': 'del a 1\n',
    'a name then a string': "del a 's'\n",
    'a name then a bare not': 'del a not\n',
    'a name then a not and a name': 'del a not b\n',
    'a name then a not and an operator': 'del a not +\n',
    'a parenthesized name then a bare not': 'del (a) not\n',
    'two commas': 'del a,, b\n',
    'a sum alone': 'del a + b\n',
    'a call alone': 'del f()\n',
    'a name and a sum': 'del a, b + c\n',
    'a name': 'del a\n',
    'two names': 'del a, b\n',
    'an attribute and a subscript': 'del a.b, c[1]\n',
    'a parenthesized name and a list': 'del (a), [b, c]\n',
    'a trailing comma': 'del a, b,\n',
    'targets on two lines': 'del (a,\n b)\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

RESULTS['an operator after a name, rendered'] = rendered('del a +\n')
RESULTS['a sum then an operator, rendered'] = rendered('del a + b +\n')

EXPECTED = {
    'an operator after a name': ('SyntaxError', 'invalid syntax', 1, 7, 'del a +\n', 1, 8),
    'an operator after the second of two names': ('SyntaxError', 'invalid syntax', 1, 10, 'del a, b +\n', 1, 11),
    'an operator after the third of three names': ('SyntaxError', 'invalid syntax', 1, 13, 'del a, b, c +\n', 1, 14),
    'an operator after the fifth of five names': ('SyntaxError', 'invalid syntax', 1, 19, 'del a, b, c, d, e +\n', 1, 20),
    'an operator and a not': ('SyntaxError', 'invalid syntax', 1, 7, 'del a + not\n', 1, 8),
    'a minus': ('SyntaxError', 'invalid syntax', 1, 7, 'del a -\n', 1, 8),
    'a star': ('SyntaxError', 'invalid syntax', 1, 7, 'del a *\n', 1, 8),
    'a power': ('SyntaxError', 'invalid syntax', 1, 7, 'del a **\n', 1, 9),
    'a matrix multiply': ('SyntaxError', 'invalid syntax', 1, 7, 'del a @\n', 1, 8),
    'a bitwise or': ('SyntaxError', 'invalid syntax', 1, 7, 'del a |\n', 1, 8),
    'an equality': ('SyntaxError', 'invalid syntax', 1, 7, 'del a ==\n', 1, 9),
    'a less than': ('SyntaxError', 'invalid syntax', 1, 7, 'del a <\n', 1, 8),
    'an and': ('SyntaxError', 'invalid syntax', 1, 7, 'del a and\n', 1, 10),
    'an or': ('SyntaxError', 'invalid syntax', 1, 7, 'del a or\n', 1, 9),
    'an if': ('SyntaxError', 'invalid syntax', 1, 7, 'del a if\n', 1, 9),
    'an in': ('SyntaxError', 'invalid syntax', 1, 7, 'del a in\n', 1, 9),
    'an is': ('SyntaxError', 'invalid syntax', 1, 7, 'del a is\n', 1, 9),
    'a not in': ('SyntaxError', 'invalid syntax', 1, 7, 'del a not in\n', 1, 10),
    'an is not': ('SyntaxError', 'invalid syntax', 1, 7, 'del a is not\n', 1, 9),
    'a not in after two names': ('SyntaxError', 'invalid syntax', 1, 10, 'del a, b not in\n', 1, 13),
    'an if after two names': ('SyntaxError', 'invalid syntax', 1, 10, 'del a, b if\n', 1, 12),
    'an operator after an attribute': ('SyntaxError', 'invalid syntax', 1, 9, 'del a.b +\n', 1, 10),
    'an operator after two attributes': ('SyntaxError', 'invalid syntax', 1, 11, 'del a.b.c +\n', 1, 12),
    'an operator after a subscript': ('SyntaxError', 'invalid syntax', 1, 10, 'del a[1] +\n', 1, 11),
    'an operator after a slice': ('SyntaxError', 'invalid syntax', 1, 12, 'del a[1:2] +\n', 1, 13),
    'an operator after a slice with two colons': ('SyntaxError', 'invalid syntax', 1, 13, 'del a[1:2:] +\n', 1, 14),
    'an operator after a tuple subscript': ('SyntaxError', 'invalid syntax', 1, 13, 'del a[1, 2] +\n', 1, 14),
    'an operator after mixed trailers': ('SyntaxError', 'invalid syntax', 1, 14, 'del a.b[c].d +\n', 1, 15),
    'an operator after a parenthesized name': ('SyntaxError', 'invalid syntax', 1, 9, 'del (a) +\n', 1, 10),
    'an operator after a parenthesized tuple': ('SyntaxError', 'invalid syntax', 1, 12, 'del (a, b) +\n', 1, 13),
    'an operator after a list of one': ('SyntaxError', 'invalid syntax', 1, 9, 'del [a] +\n', 1, 10),
    'an operator after a list of two': ('SyntaxError', 'invalid syntax', 1, 12, 'del [a, b] +\n', 1, 13),
    'an operator after a trailing comma': ('SyntaxError', 'invalid syntax', 1, 8, 'del a, +\n', 1, 9),
    'an operator after two names and a comma': ('SyntaxError', 'invalid syntax', 1, 11, 'del a, b, +\n', 1, 12),
    'a minus then an operator after a comma': ('SyntaxError', 'invalid syntax', 1, 8, 'del a, - +\n', 1, 9),
    'a tilde then an operator after a comma': ('SyntaxError', 'invalid syntax', 1, 8, 'del a, ~ +\n', 1, 9),
    'a not after a comma': ('SyntaxError', 'invalid syntax', 1, 8, 'del a, not\n', 1, 11),
    'an operator then a parenthesized sum': ('SyntaxError', 'invalid syntax', 1, 7, 'del a + (b +)\n', 1, 8),
    'an operator then a lambda': ('SyntaxError', 'invalid syntax', 1, 7, 'del a + lambda: 1\n', 1, 8),
    'an operator then a yield': ('SyntaxError', 'invalid syntax', 1, 7, 'del a + yield\n', 1, 8),
    'an operator then a star': ('SyntaxError', 'invalid syntax', 1, 7, 'del a + *b\n', 1, 8),
    'two operators after a subscript': ('SyntaxError', 'invalid syntax', 1, 10, 'del a[b] + +\n', 1, 11),
    'an operator then a comma': ('SyntaxError', 'invalid syntax', 1, 10, 'del a, b +, c\n', 1, 11),
    'an operator then a comma after one name': ('SyntaxError', 'invalid syntax', 1, 7, 'del a +, b\n', 1, 8),
    'an operator then a comment': ('SyntaxError', 'invalid syntax', 1, 7, 'del a +  # c\n', 1, 8),
    'an operator then a semicolon': ('SyntaxError', 'invalid syntax', 1, 7, 'del a +;\n', 1, 8),
    'an operator after a form feed': ('SyntaxError', 'invalid syntax', 1, 7, 'del a\x0c+\n', 1, 8),
    'an operator alone': ('SyntaxError', 'invalid syntax', 1, 5, 'del +\n', 1, 6),
    'nothing at all': ('SyntaxError', 'invalid syntax', 1, 4, 'del\n', 1, 5),
    'a comma first': ('SyntaxError', 'invalid syntax', 1, 5, 'del , a\n', 1, 6),
    'a sum then an operator': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b +\n', 1, 10),
    'a sum then a name': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b b\n', 1, 10),
    'a sum then a number': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + 1 2\n', 1, 10),
    'a sum then an if': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b if\n', 1, 10),
    'a sum then an as': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b as c\n', 1, 10),
    'a sum then a not': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b not\n', 1, 10),
    'a sum then a dot': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b. \n', 1, 10),
    'a sum then a broken subscript': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b[1 +]\n', 1, 10),
    'a sum then a subscript with a bare not': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b[c not]\n', 1, 10),
    'a sum of attributes then a dot': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a.b + c.\n', 1, 12),
    'a sum of attributes then an operator': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a.b + c.d +\n', 1, 14),
    'a sum of subscripts then a broken one': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a[b] + c[d +]\n', 1, 13),
    'a longer sum then an operator': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b * c -\n', 1, 14),
    'a power then a power': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a ** b **\n', 1, 11),
    'a bitwise or then a bitwise or': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a | b |\n', 1, 10),
    'a sum and a name then an operator': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b, c +\n', 1, 10),
    'a name and a sum then an operator': ('SyntaxError', 'cannot delete expression', 1, 8, 'del a, b + c +\n', 1, 13),
    'a name, a sum and a name then an operator': ('SyntaxError', 'cannot delete expression', 1, 8, 'del a, b + c, d +\n', 1, 13),
    'a comparison then an operator': ('SyntaxError', 'cannot delete comparison', 1, 5, 'del a < b +\n', 1, 10),
    'a comparison then a less than': ('SyntaxError', 'cannot delete comparison', 1, 5, 'del a < b <\n', 1, 10),
    'a call then an operator': ('SyntaxError', 'cannot delete function call', 1, 5, 'del a() +\n', 1, 8),
    'a method call then an operator': ('SyntaxError', 'cannot delete function call', 1, 5, 'del a.b() +\n', 1, 10),
    'a call and a name then an operator': ('SyntaxError', 'cannot delete function call', 1, 5, 'del a(), b +\n', 1, 8),
    'a negation then an operator': ('SyntaxError', 'cannot delete expression', 1, 5, 'del -a +\n', 1, 7),
    'an inversion then an operator': ('SyntaxError', 'cannot delete expression', 1, 5, 'del ~a +\n', 1, 7),
    'a not then an operator': ('SyntaxError', 'cannot delete expression', 1, 5, 'del not a +\n', 1, 10),
    'a number then an operator': ('SyntaxError', 'cannot delete literal', 1, 5, 'del 1 +\n', 1, 6),
    'a string then an operator': ('SyntaxError', 'cannot delete literal', 1, 5, "del 's' +\n", 1, 8),
    'None then an operator': ('SyntaxError', 'cannot delete None', 1, 5, 'del None +\n', 1, 9),
    'an ellipsis then an operator': ('SyntaxError', 'cannot delete ellipsis', 1, 5, 'del ... +\n', 1, 8),
    'a name and an ellipsis then an operator': ('SyntaxError', 'cannot delete ellipsis', 1, 8, 'del a, ... +\n', 1, 11),
    'a set then an operator': ('SyntaxError', 'cannot delete set display', 1, 5, 'del {a} +\n', 1, 8),
    'a name and a set then an operator': ('SyntaxError', 'cannot delete set display', 1, 8, 'del a, {b} +\n', 1, 11),
    'an f-string then an operator': ('SyntaxError', 'cannot delete f-string expression', 1, 5, "del f'{a}' +\n", 1, 11),
    'a list comprehension then an operator': ('SyntaxError', 'cannot delete list comprehension', 1, 5, 'del [x for x in y] +\n', 1, 19),
    'a parenthesized sum then an operator': ('SyntaxError', 'cannot delete expression', 1, 6, 'del (a + b) +\n', 1, 11),
    'a listed sum then an operator': ('SyntaxError', 'cannot delete expression', 1, 6, 'del [a + b] +\n', 1, 11),
    'a conditional then an operator': ('SyntaxError', 'cannot delete conditional expression', 1, 5, 'del a if b else c +\n', 1, 18),
    'a conditional after a sum then an operator': ('SyntaxError', 'cannot delete conditional expression', 1, 5, 'del a + b if c else d +\n', 1, 22),
    'a conditional and a name then an operator': ('SyntaxError', 'cannot delete conditional expression', 1, 5, 'del a if b else c, d +\n', 1, 18),
    'a conditional with no else then an operator': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'del a if b +\n', 1, 11),
    'a lambda then an operator': ('SyntaxError', 'cannot delete lambda', 1, 5, 'del lambda: 1 +\n', 1, 14),
    'a starred name then an operator': ('SyntaxError', 'cannot delete starred', 1, 5, 'del *a +\n', 1, 7),
    'a name and a starred name then an operator': ('SyntaxError', 'cannot delete starred', 1, 8, 'del a, *b +\n', 1, 10),
    'a starred name and a name then an operator': ('SyntaxError', 'cannot delete starred', 1, 5, 'del *a, b +\n', 1, 7),
    'a sum and a legacy print': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + print b\n', 1, 14),
    'a dot then the end': ('SyntaxError', 'invalid syntax', 1, 7, 'del a.\n', 1, 8),
    'an empty subscript': ('SyntaxError', 'invalid syntax', 1, 7, 'del a[]\n', 1, 8),
    'a second dot then an operator': ('SyntaxError', 'invalid syntax', 1, 10, 'del a.b. +\n', 1, 11),
    'a dot then a number': ('SyntaxError', 'invalid syntax', 1, 6, 'del a.0\n', 1, 8),
    'an operator inside parentheses': ('SyntaxError', 'invalid syntax', 1, 9, 'del (a +)\n', 1, 10),
    'an operator inside a call': ('SyntaxError', 'invalid syntax', 1, 10, 'del f(a +)\n', 1, 11),
    'an operator inside call arguments': ('SyntaxError', 'invalid syntax', 1, 10, 'del a(1 +)\n', 1, 11),
    'an operator inside a list': ('SyntaxError', 'invalid syntax', 1, 12, 'del [a, b +]\n', 1, 13),
    'an operator inside a tuple': ('SyntaxError', 'invalid syntax', 1, 12, 'del (a, b +)\n', 1, 13),
    'an operator inside a tuple then a comma': ('SyntaxError', 'invalid syntax', 1, 12, 'del (a, b +),\n', 1, 13),
    'an operator inside a subscript': ('SyntaxError', 'invalid syntax', 1, 10, 'del a[b +]\n', 1, 11),
    'an operator inside the second target': ('SyntaxError', 'invalid syntax', 1, 12, 'del a, (b +)\n', 1, 13),
    'an operator inside a second list': ('SyntaxError', 'invalid syntax', 1, 12, 'del a, [b +]\n', 1, 13),
    'a bare not inside parentheses': ('SyntaxError', 'invalid syntax', 1, 11, 'del (a not)\n', 1, 12),
    'a bare not inside a subscript': ('SyntaxError', 'invalid syntax', 1, 12, 'del a[b not]\n', 1, 13),
    'a bare not inside a second subscript': ('SyntaxError', 'invalid syntax', 1, 15, 'del a, b[c not] +\n', 1, 16),
    'a broken comprehension then an operator': ('SyntaxError', 'invalid syntax', 1, 16, 'del [x for x in] +\n', 1, 17),
    'an operator inside parentheses on a second line': ('SyntaxError', 'invalid syntax', 2, 5, ' b +)\n', 2, 6),
    'an operator inside a list on a second line': ('SyntaxError', 'invalid syntax', 2, 5, ' b] +\n', 2, 6),
    'an operator after a continuation line': ('SyntaxError', 'invalid syntax', 2, 4, ' b +\n', 2, 5),
    'a not after an operator': ('SyntaxError', "'not' after an operator must be parenthesized", 1, 9, 'del a + not b\n', 1, 14),
    'a not after an operator then an operator': ('SyntaxError', "'not' after an operator must be parenthesized", 1, 9, 'del a + not b +\n', 1, 14),
    'a legacy print as a target': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 'del print a +\n', 1, 12),
    'a legacy print after a name': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 8, 'del a, print b\n', 1, 15),
    'an operator inside an f-string field': ('SyntaxError', "f-string: expecting '=', or '!', or ':', or '}'", 1, 10, "del f'{a +}'\n", 1, 11),
    'an unmatched parenthesis after a name': ('SyntaxError', "unmatched ')'", 1, 6, 'del a)', 1, 6),
    'an unmatched bracket after a name': ('SyntaxError', "unmatched ']'", 1, 6, 'del a]', 1, 6),
    'in a function': ('SyntaxError', 'invalid syntax', 2, 9, '  del a +\n', 2, 10),
    'in a function, a yield then an operator': ('SyntaxError', 'cannot delete yield expression', 2, 8, '  del (yield) +\n', 2, 13),
    'in a for body': ('SyntaxError', 'invalid syntax', 1, 19, 'for x in y: del a +\n', 1, 20),
    'in an if block, a sum then an operator': ('SyntaxError', 'cannot delete expression', 2, 7, '  del a + b +\n', 2, 12),
    'in an if block before another line': ('SyntaxError', 'invalid syntax', 2, 9, '  del a +\n', 2, 10),
    'before another statement': ('SyntaxError', 'invalid syntax', 1, 7, 'del a +\n', 1, 8),
    'after a semicolon': ('SyntaxError', 'invalid syntax', 1, 14, 'x = 1; del a +\n', 1, 15),
    'after another del': ('SyntaxError', 'invalid syntax', 1, 14, 'del a; del b +\n', 1, 15),
    'after a del, an expression statement': ('SyntaxError', 'invalid syntax', 1, 11, 'del a; b +\n', 1, 12),
    'in a class': ('SyntaxError', 'invalid syntax', 2, 12, '  del a, b +\n', 2, 13),
    'in an async function, an await then an operator': ('SyntaxError', 'cannot delete await expression', 2, 7, '  del await a +\n', 2, 14),
    'in an async function, a sum with an await': ('SyntaxError', 'cannot delete expression', 2, 7, '  del a + await b +\n', 2, 18),
    'a name then a name': ('SyntaxError', 'invalid syntax', 1, 7, 'del a b\n', 1, 8),
    'a name then a name then an operator': ('SyntaxError', 'invalid syntax', 1, 7, 'del a b +\n', 1, 8),
    'a name then an equals': ('SyntaxError', 'invalid syntax', 1, 7, 'del a = 1\n', 1, 8),
    'a name then an equals then an operator': ('SyntaxError', 'invalid syntax', 1, 7, 'del a = b +\n', 1, 8),
    'a subscript then an equals': ('SyntaxError', 'invalid syntax', 1, 10, 'del a[0] = 1 +\n', 1, 11),
    'a name then a colon': ('SyntaxError', 'invalid syntax', 1, 7, 'del a :\n', 1, 8),
    'a name then an augmented assignment': ('SyntaxError', 'invalid syntax', 1, 7, 'del a += 1\n', 1, 9),
    'a name then a walrus': ('SyntaxError', 'invalid syntax', 1, 7, 'del a :=\n', 1, 9),
    'a name then an as': ('SyntaxError', 'invalid syntax', 1, 7, 'del a as b\n', 1, 9),
    'a name then a for': ('SyntaxError', 'invalid syntax', 1, 7, 'del a for\n', 1, 10),
    'a comprehension with no brackets': ('SyntaxError', 'invalid syntax', 1, 7, 'del x for x in y +\n', 1, 10),
    'a name then a number': ('SyntaxError', 'invalid syntax', 1, 7, 'del a 1\n', 1, 8),
    'a name then a string': ('SyntaxError', 'invalid syntax', 1, 7, "del a 's'\n", 1, 10),
    'a name then a bare not': ('SyntaxError', 'invalid syntax', 1, 7, 'del a not\n', 1, 10),
    'a name then a not and a name': ('SyntaxError', 'invalid syntax', 1, 7, 'del a not b\n', 1, 10),
    'a name then a not and an operator': ('SyntaxError', 'invalid syntax', 1, 7, 'del a not +\n', 1, 10),
    'a parenthesized name then a bare not': ('SyntaxError', 'invalid syntax', 1, 9, 'del (a) not\n', 1, 12),
    'two commas': ('SyntaxError', 'invalid syntax', 1, 7, 'del a,, b\n', 1, 8),
    'a sum alone': ('SyntaxError', 'cannot delete expression', 1, 5, 'del a + b\n', 1, 10),
    'a call alone': ('SyntaxError', 'cannot delete function call', 1, 5, 'del f()\n', 1, 8),
    'a name and a sum': ('SyntaxError', 'cannot delete expression', 1, 8, 'del a, b + c\n', 1, 13),
    'a name': 'compiled',
    'two names': 'compiled',
    'an attribute and a subscript': 'compiled',
    'a parenthesized name and a list': 'compiled',
    'a trailing comma': 'compiled',
    'targets on two lines': 'compiled',
    'an operator after a name, rendered': ['    del a +\n', '          ^\n'],
    'a sum then an operator, rendered': ['    del a + b +\n', '        ^^^^^\n'],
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
