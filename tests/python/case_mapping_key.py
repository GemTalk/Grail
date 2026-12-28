"""A mapping pattern's key is a literal or a dotted name, never a bare name.

CPython's grammar (Grammar/python.gram, 3.14):

    key_value_pattern: (literal_expr | attr) ':' pattern
    attr:              name_or_attr '.' NAME

``attr`` needs at least one dot, so a key that is a single name matches
neither alternative: the parse reads the name, looks for the dot, and fails
at the token after it.  Grail took any dotted name as a key, a bare one
too, and its compiler then refused ``case {y: 1}:`` with "mapping pattern
keys may only match literals and attribute lookups", placed over the whole
pattern (#3384).  Because the parse went on, a key left open reported the
bracket, ``case {y:`` was "'{' was never closed", and a missing colon was
"expected ':'" at the end of the pattern.

CPython's compiler keeps that message for a key the grammar lets through
but the compiler cannot look up, an f-string; one control keeps it.  The
other controls keep what already agreed: dotted keys, literal keys, a name
as a value, a name followed by something other than a colon, and a dotted
key left open, which is the bracket in CPython too.

A mapping pattern left open inside a list left open too, ``case [{y:
[1]:``, is the same error at the colon, not the brace.  That needed the
bracket rule to leave case patterns alone too (#3342), so a literal key
there is checked beside it.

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


def case(pattern, tail=':\n  pass\n'):
    return 'match x:\n case ' + pattern + tail


GUARD = ' if g:\n  pass\n'

CASES = {
    # A bare name as a key: invalid syntax at the token after it.
    'a name key': case('{y: 1}'),
    'a wildcard key': case('{_: 1}'),
    'a soft keyword key': case('{match: 1}'),
    'a type key': case('{type: 1}'),
    'a name key after a literal key': case('{1: 2, y: 1}'),
    'a name key before a literal key': case('{y: 1, 1: 2}'),
    'a name key before a rest': case('{y: 1, **r}'),
    'a name key with a guard': case('{y: 1}', GUARD),
    'a name key in a list': case('[{y: 1}]'),
    'a name key in a class pattern': case('e(a={y: 1})'),
    'a name key in an open sequence': case('1, {y: 1}'),
    'a name key with no colon after the pattern': case('{y: 1}', '\n'),
    'a name key with no value': case('{y: }'),
    'a name key with no value or space': case('{y:}'),
    'a name key with two colons': case('{y::'),
    'a name key with an unfinished guard': case('{y: if g'),
    'a name key left open': case('{y:', '\n'),
    'a name key with its value left open': case('{y: 1', '\n'),
    'a name key after a literal key left open': case('{1: 2, y:', '\n'),
    'a name key with a list value left open': case('{y: [1', '\n'),
    'a name key in a list, both left open': case('[{y: [1]'),
    'a literal key in a list, both left open': case('[{1: [1]'),

    # Controls.
    'a dotted key': case('{y.z: 1}'),
    'a longer dotted key': case('{y.z.w: 1}'),
    'a dotted key on the wildcard name': case('{_.z: 1}'),
    'a dotted key before a rest': case('{y.z: 1, **r}'),
    'a None key': case('{None: 1}'),
    'a number key': case('{1: 1}'),
    'a negative number key': case('{-1: 1}'),
    'a complex key': case('{1+2j: 1}'),
    'a string key': case("{'a': 1}"),
    'a bytes key': case("{b'a': 1}"),
    'an f-string key': case("{f'a': 1}"),
    'a name as a value': case('{1: y}'),
    'a name then a call': case('{y(): 1}'),
    'a name then a subscript': case('{y[0]: 1}'),
    'a name then another name': case('{y z: 1}'),
    'a name then an alternative': case('{y | z: 1}'),
    'a name then a dot and no name': case('{y.: 1}'),
    'a dotted key left open': case('{y.z:', '\n'),
    'a dotted key with its value left open': case('{y.z: 1', '\n'),
    'a name in a mapping with no colon': case('{y}'),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


class K:
    A = 'a'


def lookup(value):
    match value:
        case {K.A: v}:
            return ('attr', v)
        case {None: v, 1: w}:
            return ('literals', v, w)
        case {'s': {K.A: v}}:
            return ('nested', v)
    return 'other'


RESULTS['mapping keys match at run time'] = [
    lookup({'a': 1}), lookup({None: 2, 1: 3}), lookup({'s': {'a': 4}}), lookup({'b': 5}),
]


EXPECTED = {
    'a name key': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a wildcard key': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a soft keyword key': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a type key': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a name key after a literal key': ('SyntaxError', 'invalid syntax', 2, 15, 2, 16),
    'a name key before a literal key': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key before a rest': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key with a guard': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key in a list': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a name key in a class pattern': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a name key in an open sequence': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a name key with no colon after the pattern': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key with no value': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key with no value or space': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key with two colons': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key with an unfinished guard': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key left open': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key with its value left open': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key after a literal key left open': ('SyntaxError', 'invalid syntax', 2, 15, 2, 16),
    'a name key with a list value left open': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name key in a list, both left open': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a literal key in a list, both left open': ('SyntaxError', 'invalid syntax', 2, 15, 2, 16),
    'a dotted key': 'compiled',
    'a longer dotted key': 'compiled',
    'a dotted key on the wildcard name': 'compiled',
    'a dotted key before a rest': 'compiled',
    'a None key': 'compiled',
    'a number key': 'compiled',
    'a negative number key': 'compiled',
    'a complex key': 'compiled',
    'a string key': 'compiled',
    'a bytes key': 'compiled',
    'an f-string key': ('SyntaxError', 'mapping pattern keys may only match literals and attribute lookups', 2, 7, 2, 16),
    'a name as a value': 'compiled',
    'a name then a call': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name then a subscript': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a name then another name': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a name then an alternative': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a name then a dot and no name': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a dotted key left open': ('SyntaxError', "'{' was never closed", 2, 7, 2, 0),
    'a dotted key with its value left open': ('SyntaxError', "'{' was never closed", 2, 7, 2, 0),
    'a name in a mapping with no colon': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'mapping keys match at run time': [('attr', 1), ('literals', 2, 3), ('nested', 4), 'other'],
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
