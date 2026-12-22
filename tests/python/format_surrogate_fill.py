"""format() with a lone surrogate in the spec's fill, or in the str it formats.

CPython takes any code point as a format spec's FILL character, a lone
surrogate included: ``format(7, '\\udc80>4')`` is ``'\\udc80\\udc80\\udc807'``.
It also pads, centres and cuts a str that holds lone surrogates like any other
str.  Grail's format engine works in GemStone strings, which cannot hold a
surrogate, so it raised NotImplementedError for all of these (#2883).  It now
formats them with a placeholder character standing in for each surrogate.

A surrogate anywhere else in a spec is an error in CPython too, and two of
those errors quote the spec, so the messages are checked as well.

Each check compares ascii() of its answers, so an expected value shows every
surrogate as an escape.  Every EXPECTED value was produced by running this
file under CPython 3.14 (``--emit``), not written by hand.
"""

import sys

EXPECTED = {
    'int_fill': "['\\udc80\\udc80\\udc807', '+\\udc80\\udc80\\udc807', '\\udc80\\udc800xff\\udc80\\udc80', '-\\udfff\\udfff\\udfff\\udfff3', '\\ud800\\ud800\\ud8001,234,567', '\\x07\\udc80\\udc80\\udc80', '\\udc80\\udc80\\udc807']",
    'float_fill': "['+1.5\\udc80\\udc80', '7.00e+00\\udc80', '\\udc80\\udc8050.0%']",
    'bool_fill': "'\\udc80\\udc801'",
    'str_fill': "['\\udc80ab\\udc80\\udc80', 'ab\\udc80\\udc80\\udc80', '\\udc80\\udc80\\udc80ab']",
    'complex_fill': "['\\udc80\\udc80\\udc80\\udc80(1+2j)', '1.50+0.50j\\udc80\\udc80\\udc80\\udc80']",
    'subclass_fill': "['\\udc80\\udc80\\udc807', '\\udc80ab\\udc80\\udc80', '\\udc80\\udc801.5']",
    'fstring_fill': "['\\udc80\\udc80\\udc807', '\\udc80ab\\udc80\\udc80', '\\udc80\\udc80\\udc807']",
    'surrogate_value': "['  \\udc80', '**\\udc80**', 'a\\udc80', '\\udc80', '\\ud800\\udfff  ', '  \\udc80']",
    'surrogates_in_value_and_fill': "['\\udc81\\ud800\\udfff\\udc81\\udc81', '\\udc80\\udc80\\udc80', '\\udc80\\udc80\\udc80\\udc80', 'x\\udc80y\\udc80']",
    'the_answer_is_a_str': "('str', 4, '\\udc80', b'\\x807', 'str', '7', True)",
    'unknown_format_code': '["ValueError: Unknown format code \'\\\\xdc80\' for object of type \'int\'", "ValueError: Unknown format code \'\\\\xdc80\' for object of type \'str\'", "ValueError: Unknown format code \'\\\\xdc80\' for object of type \'float\'", "ValueError: Unknown format code \'\\\\xdc80\' for object of type \'int\'", "ValueError: Unknown format code \'\\\\xd800\' for object of type \'I\'"]',
    'invalid_format_specifier': '["ValueError: Invalid format specifier \'x\\udc80\' for object of type \'int\'", "ValueError: Invalid format specifier \'\\udc80\\udc80\' for object of type \'int\'", "ValueError: Invalid format specifier \'\\udc80>4.2.f\' for object of type \'float\'"]',
    'other_refusals_unchanged': '["ValueError: \'=\' alignment not allowed in string format specifier", "ValueError: Unknown format code \'d\' for object of type \'str\'", \'ValueError: Precision not allowed in integer format specifier\', \'ValueError: Sign not allowed in string format specifier\', \'TypeError: unsupported format string passed to object.__format__\']',
}


class I(int):
    pass


class S(str):
    pass


class F(float):
    pass


def _outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        # args[0], not str(e), and + rather than %: in Grail, str() of an
        # exception whose message holds a lone surrogate still raises
        # (#2976), and such a str is not yet an operand of %.  Neither is
        # what this file checks; the message itself is.
        return type(e).__name__ + ': ' + e.args[0]


def _all(*thunks):
    return ascii([_outcome(t) for t in thunks])


def _results():
    out = {}
    out['int_fill'] = _all(
        lambda: format(7, '\udc80>4'),
        lambda: format(7, '\udc80=+5'),
        lambda: format(255, '\udc80^#8x'),
        lambda: format(-3, '\udfff=6'),
        lambda: format(1234567, '\ud800>12,'),
        lambda: format(7, '\udc80<4c'),
        lambda: format(7, '\udc80>4d'))
    out['float_fill'] = _all(
        lambda: format(1.5, '\udc80<+6.1f'),
        lambda: format(7.0, '\udc80^9.2e'),
        lambda: format(0.5, '\udc80>7.1%'))
    out['bool_fill'] = ascii(_outcome(lambda: format(True, '\udc80>3')))
    out['str_fill'] = _all(
        lambda: format('ab', '\udc80^5'),
        lambda: format('ab', '\udc80<5'),
        lambda: format('abcdef', '\udc80>5.2'))
    out['complex_fill'] = _all(
        lambda: format(1+2j, '\udc80>10'),
        lambda: format(1.5+0.5j, '\udc80<14.2f'))
    out['subclass_fill'] = _all(
        lambda: format(I(7), '\udc80>4'),
        lambda: format(S('ab'), '\udc80^5'),
        lambda: format(F(1.5), '\udc80>5'))
    out['fstring_fill'] = _all(
        lambda: f'{7:\udc80>4}',
        lambda: f'{"ab":\udc80^5}',
        lambda: f'{7:\udc80>{4}}')
    out['surrogate_value'] = _all(
        lambda: format('\udc80', '>3'),
        lambda: format('\udc80', '*^5'),
        lambda: format('a\udc80b', '.2'),
        lambda: format('\udc80', 's'),
        lambda: format('\ud800\udfff', '<4'),
        lambda: '{:>3}'.format('\udc80'))
    out['surrogates_in_value_and_fill'] = _all(
        lambda: format('\ud800\udfff', '\udc81^5'),
        lambda: format('\udc80', '\udc80>3'),
        lambda: format(S('\udc80'), '\udc80<4'),
        lambda: format('x\udc80y\udc80z', '\udfff<.4'))
    r = format(7, '\udc80>4')
    plain = format(7, '\udc80>1')
    out['the_answer_is_a_str'] = ascii((
        type(r).__name__, len(r), r[0],
        format(7, '\udc80>2').encode('utf-8', 'surrogateescape'),
        type(plain).__name__, plain, plain == '7'))
    out['unknown_format_code'] = _all(
        lambda: format(7, '>\udc80'),
        lambda: format('ab', '>\udc80'),
        lambda: format(1.5, '\udc80'),
        lambda: format(7, '\udc80>\udc80'),
        lambda: format(I(7), '\udc80>\ud800'))
    out['invalid_format_specifier'] = _all(
        lambda: format(7, 'x\udc80'),
        lambda: format(7, '\udc80\udc80'),
        lambda: format(1.5, '\udc80>4.2.f'))
    out['other_refusals_unchanged'] = _all(
        lambda: format('\udc80', '=3'),
        lambda: format('\udc80', 'd'),
        lambda: format(7, '\udc80>4.2d'),
        lambda: format('ab', '\udc80>+5'),
        lambda: format(object(), '\udc80>4'))
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
