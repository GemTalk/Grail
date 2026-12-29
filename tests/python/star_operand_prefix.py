"""Where a ``*`` whose operand stops partway is ``Invalid star expression``.

CPython's starred_expression (Grammar/python.gram:1074-1077) is
``invalid_starred_expression_unpacking | '*' expression |
invalid_starred_expression``, and the last is a bare ``'*'`` that raises
``Invalid star expression``.  A PEG rule takes the longest prefix that
parses, so ``'*' expression`` matches whenever any prefix of the operand is
an expression: in ``f(*b +)`` it takes ``*b``, and the parse fails later at
the call's level, as plain ``invalid syntax`` at the ``)``.  Only where no
prefix parses (``f(*)``, ``f(*not)``, ``f(*(b:c))``) does the bare ``'*'``
fire.

After a ``**``, the matched ``*b`` gives invalid_arguments' first
alternative its starred list, so ``f(**k, *b +)`` is ``iterable argument
unpacking follows keyword argument unpacking``, from the comma to where the
tokenizer stands (RAISE_SYNTAX_ERROR_STARTING_FROM): the token that stopped
the operand.

Grail raised ``Invalid star expression`` whenever the operand failed as a
whole (#3511).

Not here, each its own issue: ``f(*pass)`` is at the token after the keyword
(#3346); ``f(*b[])`` and ``f(*"s" t)`` are the missing comma (#3513, and the
display case of #3259); ``f(**k, *b lambda)`` ends at the star's operand
(#3497).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def error_of(src):
    try:
        compile(src, '<test>', 'exec')
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)
    return 'compiled'


CASES = {
    # Stars that compile.
    'a star argument': 'f(*b)',
    'a star argument with an operator': 'f(*b + c)',
    'a star before a double star': 'f(*b, **k)',
    'a star in a subscript': 'A[*b]',
    'a star in a display': '[*b, c]',
    # A prefix of the operand parses: the star has matched it, and the error
    # is the enclosing rule's, where the parse stopped.
    'an operator with no operand': 'f(*b +)',
    'an attribute with no name': 'f(*b.)',
    'inside a call of the operand': 'f(*b(c +))',
    'inside a subscript of the operand': 'f(*b[c +])',
    'after another argument': 'f(a, *b +)',
    'after a keyword': 'f(k=a, *b +)',
    'before another argument': 'f(*b +, c)',
    'a chained comparison with no operand': 'f(*b < c <)',
    'an or with no operand': 'f(*b or)',
    'an is not with no operand': 'f(*b is not)',
    'a power with no operand': 'f(*b **)',
    'after a lambda': 'f(*lambda: b +)',
    'after a conditional': 'f(*b if c else d +)',
    'after a not': 'f(*not b +)',
    'after a negation': 'f(*- b +)',
    'a walrus': 'f(*b := c)',
    'a call of print': 'print(*b +)',
    'in class bases': 'class C(*b +): pass',
    'in a decorator': '@f(*b +)\ndef g(): pass',
    'across lines': 'f(\n    *b +\n)',
    'in a subscript': 'A[*b +]',
    'in a subscript, before another element': 'A[*b +, c]',
    'in a subscript, after another element': 'A[c, *b +]',
    'in a subscript, before a colon': 'A[*b +:]',
    'first in a list': '[*b +]',
    'first in a tuple': '(*b +, c)',
    'first in a set': '{*b +}',
    'later in a list': '[c, *b +]',
    # After a double star, the starred list of invalid_arguments' first
    # alternative: from the comma to the token that stopped the operand.
    'after a double star': 'f(**k, *b +)',
    'after a double star, an attribute with no name': 'f(**k, *b.)',
    'after a double star, inside a call': 'f(**k, *b(c +))',
    'after a double star, before another argument': 'f(**k, *b +, c)',
    'after a double star and a keyword': 'f(**k, k=a, *b +)',
    'after an argument and a double star': 'f(a, **k, *b +)',
    'after a double star, a walrus': 'f(**k, *b := c)',
    'after a double star, across lines': 'f(**k,\n  *b +)',
    # After a positional argument that follows a keyword, that error, where
    # the parse stopped.
    'after a positional argument after a keyword': 'f(k=a, b, *c +)',
    'after a positional argument after a double star': 'f(**k, b, *c +)',
    # No prefix of the operand parses: Invalid star expression.
    'a star alone': 'f(*)',
    'a star before a comma': 'f(*, c)',
    'a not alone': 'f(*not)',
    'a minus alone': 'f(*-)',
    'a lambda alone': 'f(*lambda)',
    'a lambda with no body': 'f(*lambda:)',
    'a slice in parentheses': 'f(*(b:c))',
    'a parenthesized operator with no operand': 'f(*(b +))',
    'a list with an operator with no operand': 'f(*[b +])',
    'a yield': 'f(*yield)',
    'a keyword': 'f(*if)',
    'after a double star, a star alone': 'f(**k, *)',
    'after a double star, a not alone': 'f(**k, *not)',
    'after a positional argument after a keyword, a not alone': 'f(k=a, b, *not)',
    'a star alone in a subscript': 'A[*]',
    'a star before a colon in a subscript': 'A[*:]',
    'a star alone in a list': '[*]',
    'a slice in a list': '[*(1:2)]',
    'a star alone in a tuple': '(*, 1)',
    'a star alone as a dict key': '{*: 1}',
    # The operand's own errors come first.
    'a conditional with no else': 'f(*b if c)',
    'a missing comma': 'f(*b c)',
    'an else with nothing after it': 'f(*b if c else)',
    'a conditional with no else, after a double star': 'f(**k, *b if c)',
    'assigned to': 'f(*b = 1)',
    'a bracket never closed': 'f(*b +',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'a star argument': 'compiled',
    'a star argument with an operator': 'compiled',
    'a star before a double star': 'compiled',
    'a star in a subscript': 'compiled',
    'a star in a display': 'compiled',
    'an operator with no operand': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'an attribute with no name': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'inside a call of the operand': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'inside a subscript of the operand': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'after another argument': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'after a keyword': ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    'before another argument': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a chained comparison with no operand': ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    'an or with no operand': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'an is not with no operand': ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    'a power with no operand': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'after a lambda': ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    'after a conditional': ('SyntaxError', 'invalid syntax', 1, 19, 1, 20),
    'after a not': ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    'after a negation': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'a walrus': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'a call of print': ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    'in class bases': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'in a decorator': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'across lines': ('SyntaxError', 'invalid syntax', 3, 1, 3, 2),
    'in a subscript': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'in a subscript, before another element': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'in a subscript, after another element': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'in a subscript, before a colon': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'first in a list': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'first in a tuple': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'first in a set': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'later in a list': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'after a double star': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 6, 1, 12),
    'after a double star, an attribute with no name': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 6, 1, 11),
    'after a double star, inside a call': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 6, 1, 14),
    'after a double star, before another argument': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 6, 1, 12),
    'after a double star and a keyword': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 11, 1, 17),
    'after an argument and a double star': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 9, 1, 15),
    'after a double star, a walrus': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 6, 1, 12),
    'after a double star, across lines': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 6, 2, 7),
    'after a positional argument after a keyword': ('SyntaxError', 'positional argument follows keyword argument', 1, 15, 1, 16),
    'after a positional argument after a double star': ('SyntaxError', 'positional argument follows keyword argument unpacking', 1, 15, 1, 16),
    'a star alone': ('SyntaxError', 'Invalid star expression', 1, 4, 1, 5),
    'a star before a comma': ('SyntaxError', 'Invalid star expression', 1, 4, 1, 5),
    'a not alone': ('SyntaxError', 'Invalid star expression', 1, 7, 1, 8),
    'a minus alone': ('SyntaxError', 'Invalid star expression', 1, 5, 1, 6),
    'a lambda alone': ('SyntaxError', 'Invalid star expression', 1, 10, 1, 11),
    'a lambda with no body': ('SyntaxError', 'Invalid star expression', 1, 11, 1, 12),
    'a slice in parentheses': ('SyntaxError', 'Invalid star expression', 1, 6, 1, 7),
    'a parenthesized operator with no operand': ('SyntaxError', 'Invalid star expression', 1, 8, 1, 9),
    'a list with an operator with no operand': ('SyntaxError', 'Invalid star expression', 1, 8, 1, 9),
    'a yield': ('SyntaxError', 'Invalid star expression', 1, 4, 1, 9),
    'a keyword': ('SyntaxError', 'Invalid star expression', 1, 4, 1, 6),
    'after a double star, a star alone': ('SyntaxError', 'Invalid star expression', 1, 9, 1, 10),
    'after a double star, a not alone': ('SyntaxError', 'Invalid star expression', 1, 12, 1, 13),
    'after a positional argument after a keyword, a not alone': ('SyntaxError', 'Invalid star expression', 1, 15, 1, 16),
    'a star alone in a subscript': ('SyntaxError', 'Invalid star expression', 1, 4, 1, 5),
    'a star before a colon in a subscript': ('SyntaxError', 'Invalid star expression', 1, 4, 1, 5),
    'a star alone in a list': ('SyntaxError', 'Invalid star expression', 1, 3, 1, 4),
    'a slice in a list': ('SyntaxError', 'Invalid star expression', 1, 5, 1, 6),
    'a star alone in a tuple': ('SyntaxError', 'Invalid star expression', 1, 3, 1, 4),
    'a star alone as a dict key': ('SyntaxError', 'Invalid star expression', 1, 3, 1, 4),
    'a conditional with no else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, 1, 10),
    'a missing comma': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 7),
    'an else with nothing after it': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 15, 1, 16),
    'a conditional with no else, after a double star': ('SyntaxError', "expected 'else' after 'if' expression", 1, 9, 1, 15),
    'assigned to': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 3, 1, 9),
    'a bracket never closed': ('SyntaxError', "'(' was never closed", 1, 2, 1, 0),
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
