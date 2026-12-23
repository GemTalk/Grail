"""A traceback's caret anchors are CPython's: found by parsing the segment, not by scanning it.

Under a span that holds a binary operator, a call or a subscript, CPython's
renderer marks the operator or the brackets with ``^`` and the rest with
``~`` (traceback._extract_caret_anchors_from_line_segment).  It finds them by
parsing the segment with ast and reading the edges off the tree, so a segment
that is no such expression -- a comparison, ``and``/``or``, ``not``, a
statement -- has no anchors at all.  Grail scanned the text instead: bracket
depth, string literals, the loosest depth-0 operator.  That agreed on a single
line, but drew anchors under comparisons, boolean and unary operators and
statements, and in an operator spanning lines it found none after a backslash
continuation and the wrong one in a chain with comments (#3069).

CPython also leaves out the carets when a call is the whole of ``x = f(...)``
or ``return f(...)`` (_should_show_carets), which the scanner did not know.

Every case renders a FrameSummary built here with the byte columns CPython's
co_positions would give it, so what is tested is the renderer alone, not how
the columns were computed.  Each answers the rendered lines without the
``File`` line.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def byte_col(line, index):
    return len(line[:index].encode('utf-8'))


def render(lines, start, stop, first_index=0, last_index=None):
    """Render a frame whose span runs from ``start`` (a substring of line
    ``first_index``) to the end of ``stop`` (a substring of line
    ``last_index``)."""
    if last_index is None:
        last_index = first_index
    first = lines[first_index]
    last = lines[last_index]
    colno = byte_col(first, first.index(start))
    end_colno = byte_col(last, last.rindex(stop) + len(stop))
    summary = traceback.FrameSummary(
        '<anchors>', 1 + first_index, 'f', lookup_line=False,
        line='\n'.join(lines[first_index:last_index + 1]),
        end_lineno=1 + last_index, colno=colno, end_colno=end_colno)
    text = ''.join(traceback.StackSummary.from_list([summary]).format())
    return [each for each in text.splitlines() if not each.startswith('  File ')]


# --- anchors the scanner already found, which must not move

def a_binary_operator():
    return render(['    x = total // count + 1'], 'total', 'count')


def a_call():
    return render(['    y = compute(a, b) + 1'], 'compute', '(a, b)')


def subscripts():
    return render(['    v = table["key"][0] + 1'], 'table', '[0]')


# --- no anchors where CPython parses no binary operator, call or subscript

def a_comparison():
    return render(['    if left < right:'], 'left', 'right')


def a_comparison_holding_an_operator():
    return render(['    if left < right * 2:'], 'left', '* 2')


def and_and_or():
    return render(['    ok = a and b or c'], 'a and', 'or c')


def a_boolean_operator_holding_a_call():
    return render(['    ok = ready or check(item)'], 'ready', '(item)')


def not_over_a_call():
    return render(['    flag = not any(items)'], 'not', '(items)')


def unary_minus():
    return render(['    y = -value + 0'], '-value', '-value')


def a_statement_spanning_lines():
    lines = ['    buf[a:b] = \\', '        data[c:d]']
    return render(lines, 'buf', 'data[c:d]', 0, 1)


# --- anchors in an operator or subscript spanning lines

def an_operator_with_a_comment_before_it():
    lines = ['    x = (first  # the first', '         + second)']
    return render(lines, 'first', 'second', 0, 1)


def an_operator_after_a_continuation():
    lines = ['    s = "%d items" \\', '        % count']
    return render(lines, '"%d', 'count', 0, 1)


def a_subscript_with_a_comment_inside():
    lines = ['    v = table[  # the key', '        key]']
    return render(lines, 'table', 'key]', 0, 1)


def the_outer_operator_of_a_chain_over_three_lines():
    lines = ['    total = (alpha +', '             beta +', '             gamma)']
    return render(lines, 'alpha', 'gamma', 0, 2)


def a_chain_with_comments():
    lines = ['    word = (table[c >> 30] +  # bits 1 - 10',
             '            table[c >> 20] +  # bits 11 - 20',
             '            table[c >> 10])']
    return render(lines, 'table', 'table[c >> 10]', 0, 2)


# --- no carets when the call is the whole statement

def an_assignment_of_a_call_spanning_lines():
    lines = ['    result = compute(', '        a, b)']
    return render(lines, 'compute', 'b)', 0, 1)


def a_return_of_a_call_spanning_lines():
    lines = ['    return compute(', '        a, b)']
    return render(lines, 'compute', 'b)', 0, 1)


def an_attribute_call_keeps_its_carets():
    # Only a bare name's call counts as the whole of a ``return``.
    lines = ['    return self.compute(', '        a, b)']
    return render(lines, 'self', 'b)', 0, 1)


CASES = [
    a_binary_operator,
    a_call,
    subscripts,
    a_comparison,
    a_comparison_holding_an_operator,
    and_and_or,
    a_boolean_operator_holding_a_call,
    not_over_a_call,
    unary_minus,
    a_statement_spanning_lines,
    an_operator_with_a_comment_before_it,
    an_operator_after_a_continuation,
    a_subscript_with_a_comment_inside,
    the_outer_operator_of_a_chain_over_three_lines,
    a_chain_with_comments,
    an_assignment_of_a_call_spanning_lines,
    a_return_of_a_call_spanning_lines,
    an_attribute_call_keeps_its_carets,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'a_binary_operator': ['    x = total // count + 1', '        ~~~~~~^^~~~~~~'],
    'a_call': ['    y = compute(a, b) + 1', '        ~~~~~~~^^^^^^'],
    'subscripts': ['    v = table["key"][0] + 1', '        ~~~~~~~~~~~~^^^'],
    'a_comparison': ['    if left < right:', '       ^^^^^^^^^^^^'],
    'a_comparison_holding_an_operator': ['    if left < right * 2:', '       ^^^^^^^^^^^^^^^^'],
    'and_and_or': ['    ok = a and b or c', '         ^^^^^^^^^^^^'],
    'a_boolean_operator_holding_a_call': ['    ok = ready or check(item)', '         ^^^^^^^^^^^^^^^^^^^^'],
    'not_over_a_call': ['    flag = not any(items)', '           ^^^^^^^^^^^^^^'],
    'unary_minus': ['    y = -value + 0', '        ^^^^^^'],
    'a_statement_spanning_lines': ['    buf[a:b] = \\', '        data[c:d]'],
    'an_operator_with_a_comment_before_it': ['    x = (first  # the first', '         ~~~~~~~~~~~~~~~~~~', '         + second)', '         ^~~~~~~~'],
    'an_operator_after_a_continuation': ['    s = "%d items" \\', '        ~~~~~~~~~~~~', '        % count', '        ^~~~~~~'],
    'a_subscript_with_a_comment_inside': ['    v = table[  # the key', '        ~~~~~^^^^^^^^^^^^', '        key]', '        ^^^^'],
    'the_outer_operator_of_a_chain_over_three_lines': ['    total = (alpha +', '             ~~~~~~~', '             beta +', '             ~~~~~^', '             gamma)', '             ~~~~~'],
    'a_chain_with_comments': ['    word = (table[c >> 30] +  # bits 1 - 10', '            ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~', '            table[c >> 20] +  # bits 11 - 20', '            ~~~~~~~~~~~~~~~^~~~~~~~~~~~~~~~~', '            table[c >> 10])', '            ~~~~~~~~~~~~~~'],
    'an_assignment_of_a_call_spanning_lines': ['    result = compute(', '        a, b)'],
    'a_return_of_a_call_spanning_lines': ['    return compute(', '        a, b)'],
    'an_attribute_call_keeps_its_carets': ['    return self.compute(', '           ~~~~~~~~~~~~^', '        a, b)', '        ^^^^^'],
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
