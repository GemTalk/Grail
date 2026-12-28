"""Positional patterns after a class pattern's keyword patterns.

CPython's grammar (Grammar/python.gram, 3.14):

    invalid_class_pattern:
        | name_or_attr '(' a=invalid_class_argument_pattern
              -> "positional patterns follow keyword patterns", over a
    invalid_class_argument_pattern:
        | [positional_patterns ','] keyword_patterns ',' a=positional_patterns
    positional_patterns: ','.pattern+

So the error covers every positional pattern after the keyword ones, from
the first to the last that parses.  After each comma the rule parses a
pattern, and the list ends before a comma that no pattern follows: a
keyword pattern (``x=1``), a ``)``, or anything else no pattern starts.  The
range runs from node to node, and a group pattern is the pattern inside it,
so ``(v)`` is covered from the ``v``.

Each pattern is the longest run that parses as one, as PEG rules take it:
``w |`` and ``w as`` are the pattern ``w``.  CPython's negative lookaheads
shorten that run: a number refuses a following ``+`` or ``-``, so ``1 - a``
is no pattern at all, and a capture or value pattern refuses a following
``.``, ``(`` or ``=``, so ``w.z=1`` is none and ``a | x=1`` is the pattern
``a``.  The wildcard has no lookahead, so ``_=1`` is the pattern ``_``.  An
error that a pattern raises with a message of its own stands.

How far the rule read decides whether a bracket the source never closes is
reported instead.  After a comma it parses the next pattern, and with an
unclosed bracket that usually reads to the end of the input (``case e(k=v,
v, (``), so the bracket is the error.  Where the list ends short of that,
the error stands (``case e(k=v, v, w) (``).

Grail parsed only the first positional pattern, so the error covered that
one, and on a line with a bracket never closed it reported the bracket
whenever a comma followed it (#3354).

The controls keep what already agreed: a single positional pattern, a list
that ends at its first pattern, lines that read to the end of the input,
and class patterns that compile.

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


def case(pattern):
    return 'match x:\n case %s:\n  pass\n' % pattern


CASES = {
    # The error covers the list.
    'two positional patterns': case('e(e=v, v, w)'),
    'two, then a trailing comma': case('e(e=v, v, w,)'),
    'two, then a keyword pattern': case('e(e=v, v, w, x=1)'),
    'two, then a name side by side': case('e(e=v, v, w x)'),
    'three': case('e(e=v, v, w, z)'),
    'a sequence and an or-pattern': case('e(e=v, v, [a, b], c | d)'),
    'an as-pattern': case('e(e=v, v, w as z)'),
    'a value pattern': case('e(e=v, v, w.z)'),
    'a number': case('e(e=v, v, 1)'),
    'a complex number': case('e(e=v, v, 1+2j)'),
    'a class pattern': case('e(e=v, v, f(a))'),
    'a mapping pattern': case('e(e=v, v, {a.b: c})'),
    'a group pattern last': case('e(e=v, v, (a))'),
    'a group pattern first': case('e(e=v, (v), w)'),
    'after a positional and a keyword pattern': case('e(a, e=v, v, w)'),
    'in a dotted class pattern': case('C.D(e=v, f=w, v, w)'),
    'with a guard': 'match x:\n case e(e=v, v, w) if g:\n  pass\n',
    # The longest run that parses, as CPython's lookaheads let it end.
    'an or-pattern with nothing after the bar': case('e(e=v, v, w |)'),
    'an as-pattern with no target': case('e(e=v, v, w as)'),
    'an or-pattern whose last name has an equals': case('e(e=v, v, a | x=1)'),
    'an or-pattern whose last attribute is cut short': case('e(e=v, v, w | x.)'),
    'an or-pattern whose last number has a plus': case('e(e=v, v, w | 1 +)'),
    'a wildcard before an equals': case('e(e=v, v, _=1)'),
    # An error of its own stands.
    'a sum of two numbers': case('e(e=v, v, 1 + 1)'),
    'an as-pattern binding the wildcard': case('e(e=v, v, w as _)'),
    'an as-pattern binding an attribute': case('e(e=v, v, w as z.y)'),
    'an as-pattern binding a number': case('e(e=v, v, w as 1)'),
    # With a bracket never closed, the list ends short of the end, so the error stands.
    'two, closed, then a bracket': 'match x:\n case e(e=v, v, w) (\n',
    'two, then a colon and a bracket': 'match x:\n case e(e=v, v, w: (\n',
    'two, then a bracket after a value pattern': 'match x:\n case e(e=v, v, w.z [\n',
    'two, then a call after an as-pattern': 'match x:\n case e(e=v, v, w as z f(\n',
    'one and a comma, then a colon and a bracket': 'match x:\n case e(e=v, v,: (\n',
    'two, then a bracket after a number': 'match x:\n case e(e=v, v, 1 (\n',
    'two, then a brace': 'match x:\n case e(e=v, v, w {\n',
    'a sum of two numbers, then a bracket': 'match x:\n case e(e=v, v, 1 + 1 (\n',
    'an as-pattern binding the wildcard, then a bracket': 'match x:\n case e(e=v, v, w as _ (\n',
    # Controls: one positional pattern, or a list that ends at its first.
    'one positional pattern': case('e(e=v, v)'),
    'one, then a trailing comma': case('e(e=v, v,)'),
    'one, then a keyword pattern': case('e(e=v, v, x=1)'),
    'one, then an attribute with an equals': case('e(e=v, v, w.z=1)'),
    'one, then a number with a minus': case('e(e=v, v, 1 - a)'),
    'one, then a parenthesized keyword': case('e(e=v, v, (x=1))'),
    'one, then two commas': case('e(e=v, v,, w)'),
    'one, closed, then a bracket': 'match x:\n case e(e=v, v) (\n',
    # Controls: the pattern after a comma reads to the end, so the bracket is the error.
    'one and a comma, then a bracket': 'match x:\n case e(e=v, v, (\n',
    'one and a comma, then the end': 'match x:\n case e(e=v, v,\n',
    'two and a comma, then a bracket': 'match x:\n case e(e=v, v, w, [\n',
    'two, then a bar and a bracket': 'match x:\n case e(e=v, v, w | (\n',
    # Controls: class patterns that compile.
    'keyword patterns only': case('e(e=v, f=w)'),
    'positional patterns, then keyword ones': case('e(v, w, e=x)'),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


class Point:
    __match_args__ = ('x', 'y')

    def __init__(self, x, y, z):
        self.x, self.y, self.z = x, y, z


def classify(p):
    match p:
        case Point(0, y, z=0):
            return ['origin row', y]
        case Point(x, (1 | 2) as y, z=z):
            return ['small', x, y, z]
        case Point(z=z):
            return ['other', z]


RESULTS['positional then keyword patterns match at run time'] = [
    classify(Point(0, 5, 0)), classify(Point(3, 2, 7)), classify(Point(3, 9, 7))]


EXPECTED = {
    'two positional patterns': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'two, then a trailing comma': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'two, then a keyword pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'two, then a name side by side': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'three': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 21),
    'a sequence and an or-pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 30),
    'an as-pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 23),
    'a value pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 20),
    'a number': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'a complex number': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 21),
    'a class pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 21),
    'a mapping pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 25),
    'a group pattern last': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 19),
    'a group pattern first': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 15, 2, 20),
    'after a positional and a keyword pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 17, 2, 21),
    'in a dotted class pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 21, 2, 25),
    'with a guard': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'an or-pattern with nothing after the bar': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'an as-pattern with no target': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'an or-pattern whose last name has an equals': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'an or-pattern whose last attribute is cut short': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'an or-pattern whose last number has a plus': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'a wildcard before an equals': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'a sum of two numbers': ('SyntaxError', 'imaginary number required in complex literal', 2, 21, 2, 22),
    'an as-pattern binding the wildcard': ('SyntaxError', "cannot use '_' as a target", 2, 22, 2, 23),
    'an as-pattern binding an attribute': ('SyntaxError', 'cannot use attribute as pattern target', 2, 22, 2, 25),
    'an as-pattern binding a number': ('SyntaxError', 'cannot use literal as pattern target', 2, 22, 2, 23),
    'two, closed, then a bracket': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'two, then a colon and a bracket': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'two, then a bracket after a value pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 20),
    'two, then a call after an as-pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 23),
    'one and a comma, then a colon and a bracket': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'two, then a bracket after a number': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'two, then a brace': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 18),
    'a sum of two numbers, then a bracket': ('SyntaxError', 'imaginary number required in complex literal', 2, 21, 2, 22),
    'an as-pattern binding the wildcard, then a bracket': ('SyntaxError', "cannot use '_' as a target", 2, 22, 2, 23),
    'one positional pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'one, then a trailing comma': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'one, then a keyword pattern': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'one, then an attribute with an equals': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'one, then a number with a minus': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'one, then a parenthesized keyword': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'one, then two commas': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'one, closed, then a bracket': ('SyntaxError', 'positional patterns follow keyword patterns', 2, 14, 2, 15),
    'one and a comma, then a bracket': ('SyntaxError', "'(' was never closed", 2, 17, 2, 0),
    'one and a comma, then the end': ('SyntaxError', "'(' was never closed", 2, 8, 2, 0),
    'two and a comma, then a bracket': ('SyntaxError', "'[' was never closed", 2, 20, 2, 0),
    'two, then a bar and a bracket': ('SyntaxError', "'(' was never closed", 2, 21, 2, 0),
    'keyword patterns only': 'compiled',
    'positional patterns, then keyword ones': 'compiled',
    'positional then keyword patterns match at run time': [['origin row', 5], ['small', 3, 2, 7], ['other', 7]],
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
