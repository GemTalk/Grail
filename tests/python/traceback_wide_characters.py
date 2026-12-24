"""A traceback's caret row counts a wide character as two columns, as CPython's does.

A terminal draws an East Asian wide or fullwidth character (east_asian_width
W or F: 日, ｗ, most emoji) two columns wide, so CPython's renderer measures
the caret row in display columns (traceback._display_width).  Grail's counted
characters, so on a line holding wide characters before or inside the span the
carets started early and stopped short (#3069).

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
    end_colno = byte_col(last, last.index(stop) + len(stop))
    summary = traceback.FrameSummary(
        '<wide>', 1 + first_index, 'f', lookup_line=False,
        line='\n'.join(lines[first_index:last_index + 1]),
        end_lineno=1 + last_index, colno=colno, end_colno=end_colno)
    text = ''.join(traceback.StackSummary.from_list([summary]).format())
    return [each for each in text.splitlines() if not each.startswith('  File ')]


def wide_before_a_division():
    return render(['    x = 日本 + 1/0'], '1/0', '1/0')


def wide_operands_of_a_division():
    line = '    return 说明说明 / şçöğıĤellö'
    return render([line], '说明说明', 'şçöğıĤellö')


def fullwidth_letters_before_a_name():
    return render(['    ｗｉｄｔｈ = 1 + undefined_name'], 'undefined_name',
                  'undefined_name')


def emoji_before_a_call():
    line = '    return "✨🐍" + func_说明说明("📗🚛") + "🐍"'
    return render([line], 'func_', '("📗🚛")')


def wide_subscripts():
    line = '    return my_dct["✨🚛✨"]["说明"]["🐍"]'
    return render([line], 'my_dct', '["🐍"]')


def wide_characters_over_two_lines():
    lines = ['    print(1, ｗｗｗ(', '            ｔｈ))']
    return render(lines, 'ｗｗｗ(', 'ｔｈ)', 0, 1)


def a_whole_line_with_wide_characters():
    line = '    raise ValueError(ｗｉｄｔｈ)'
    return render([line], 'raise', ')')


def ambiguous_width_counts_one():
    return render(['    y = "€…" + 1/0'], '1/0', '1/0')


def narrow_non_ascii_is_unchanged():
    return render(["    s = 'clé' + 1/0"], '1/0', '1/0')


def ascii_is_unchanged():
    return render(["    s = 'cle' + 1/0"], '1/0', '1/0')


CASES = [
    wide_before_a_division,
    wide_operands_of_a_division,
    fullwidth_letters_before_a_name,
    emoji_before_a_call,
    wide_subscripts,
    wide_characters_over_two_lines,
    a_whole_line_with_wide_characters,
    ambiguous_width_counts_one,
    narrow_non_ascii_is_unchanged,
    ascii_is_unchanged,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'wide_before_a_division': ['    x = 日本 + 1/0', '               ~^~'],
    'wide_operands_of_a_division': ['    return 说明说明 / şçöğıĤellö', '           ~~~~~~~~~^~~~~~~~~~~~'],
    'fullwidth_letters_before_a_name': ['    ｗｉｄｔｈ = 1 + undefined_name', '                     ^^^^^^^^^^^^^^'],
    'emoji_before_a_call': ['    return "✨🐍" + func_说明说明("📗🚛") + "🐍"', '                    ~~~~~~~~~~~~~^^^^^^^^'],
    'wide_subscripts': ['    return my_dct["✨🚛✨"]["说明"]["🐍"]', '           ~~~~~~~~~~~~~~~~~~~~~~~~^^^^^^'],
    'wide_characters_over_two_lines': ['    print(1, ｗｗｗ(', '             ~~~~~~^', '            ｔｈ))', '            ^^^^^'],
    'a_whole_line_with_wide_characters': ['    raise ValueError(ｗｉｄｔｈ)'],
    'ambiguous_width_counts_one': ['    y = "€…" + 1/0', '               ~^~'],
    'narrow_non_ascii_is_unchanged': ["    s = 'clé' + 1/0", '                ~^~'],
    'ascii_is_unchanged': ["    s = 'cle' + 1/0", '                ~^~'],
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
