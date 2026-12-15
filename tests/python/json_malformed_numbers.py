"""Fixture: json.loads() refuses a number JSON's grammar does not have.

The grammar is ``-?(0|[1-9][0-9]*)(\\.[0-9]+)?([eE][-+]?[0-9]+)?``.  CPython
takes the longest match and leaves the rest of the text to be refused, so '1.'
is the number 1 and then ``Extra data``.  Grail took a '.' or an 'e' with no
digits after it, and leading zeros, as part of the number: '1.', '1e', '1e+'
and '01' read as 1.0, 1.0, 1.0 and 1.

Every check is CPython 3.14's answer.
"""

import json


def error(text, **kw):
    """What loads() says is wrong with text, and where; or the value it read."""
    try:
        return repr(json.loads(text, **kw))
    except json.JSONDecodeError as e:
        return '%s @%d' % (e.msg, e.pos)


def a_point_needs_a_digit_after_it():
    return ([error(s) for s in ('1.', '-1.', '1.e5', '1..5', '0.')]
            == ['Extra data @1', 'Extra data @2', 'Extra data @1', 'Extra data @1', 'Extra data @1'])


def an_exponent_needs_a_digit_after_it():
    return ([error(s) for s in ('1e', '1E', '1e+', '1e-', '1.5e', '1.5e+x', '1e++1')]
            == ['Extra data @1'] * 4 + ['Extra data @3'] * 2 + ['Extra data @1'])


def a_zero_takes_no_more_digits():
    return ([error(s) for s in ('01', '00', '-01', '01.5', '-00', '0123')]
            == ['Extra data @1', 'Extra data @1', 'Extra data @2', 'Extra data @1', 'Extra data @2', 'Extra data @1'])


def a_number_needs_a_digit_first():
    return ([error(s) for s in ('-', '--1', '- 1', '+1', '.5', '-.5', 'e5', '[-]', '[-.5]')]
            == ['Expecting value @0'] * 7 + ['Expecting value @1'] * 2)


def only_ascii_digits_count():
    return ([error(s) for s in ('1\N{ARABIC-INDIC DIGIT THREE}', '1.\N{ARABIC-INDIC DIGIT THREE}',
                                '1e\N{FULLWIDTH DIGIT ONE}', '\N{FULLWIDTH DIGIT ONE}', '1_000', '0x10')]
            == ['Extra data @1'] * 3 + ['Expecting value @0'] + ['Extra data @1'] * 2)


def a_container_wants_its_comma_there():
    comma = "Expecting ',' delimiter @%d"
    return ([error(s) for s in ('[1.]', '[1.,2]', '[01]', '[1e]', '[1, 2.]', '{"a":1.}', '{"a":00}', '{"a":[1e+]}')]
            == [comma % n for n in (2, 2, 2, 2, 5, 6, 6, 7)])


def raw_decode_stops_where_the_number_does():
    raw = json.JSONDecoder().raw_decode
    return ([raw(s) for s in ('1.', '1e+', '012', '-0.', '1.5e', '1.5e3.', '2e5e6')]
            == [(1, 1), (1, 1), (0, 1), (0, 2), (1.5, 3), (1500.0, 5), (200000.0, 3)]
            and [type(raw(s)[0]) for s in ('1.', '1e', '1.5e')] == [int, int, float])


def the_hooks_get_the_text_of_the_match():
    seen = []
    raw = json.JSONDecoder(parse_int=lambda t: seen.append('i' + t), parse_float=lambda t: seen.append('f' + t)).raw_decode
    for s in ('-12.', '1e', '1.50e', '1E+05', '-0.0'):
        raw(s)
    return seen == ['i-12', 'i1', 'f1.50', 'f1E+05', 'f-0.0']


def good_numbers_still_read():
    texts = ('0', '-0', '10', '-7', '0.5', '-0.0', '1.50', '1e5', '1E+5', '25e-1', '-1.5E-3', '0e0', '0.10e01', '100200300400500600700')
    return ([repr(json.loads(s)) for s in texts]
            == ['0', '0', '10', '-7', '0.5', '-0.0', '1.5', '100000.0', '100000.0', '2.5', '-0.0015', '0.0', '1.0', '100200300400500600700']
            and json.loads(' [0,1.5,-2e1 , 0] ') == [0, 1.5, -20.0, 0])


CHECKS = [
    a_point_needs_a_digit_after_it,
    an_exponent_needs_a_digit_after_it,
    a_zero_takes_no_more_digits,
    a_number_needs_a_digit_first,
    only_ascii_digits_count,
    a_container_wants_its_comma_there,
    raw_decode_stops_where_the_number_does,
    the_hooks_get_the_text_of_the_match,
    good_numbers_still_read,
]


def attempt(fn):
    try:
        return fn()
    except BaseException as e:
        return type(e).__name__


def results():
    return {fn.__name__: attempt(fn) is True for fn in CHECKS}


if __name__ == '__main__':
    for fn in CHECKS:
        print('%-4s %s' % ('OK' if attempt(fn) is True else 'FAIL', fn.__name__))
