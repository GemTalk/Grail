"""Fixture: a numeral of thousands of characters is worth what it says, for
float(), complex(), json, a literal in source and float.fromhex(); and
float.hex() spells zero ``0x0.0p+0``.  From test_strtod.

GemStone's number reader rounds correctly but clips a decimal exponent at about
16,260, without counting the digits that offset it.  So '1', 20,000 zeros and
'e-20000' read as inf, and its mirror image as 0.0, where both are 1.0.  Past
39,177 integer digits it overflows LargeInteger, which float() reported as a
ValueError and a literal as an error no ``except`` could catch.

float.fromhex() judged the range by the exponent alone, so '0x1.' and 600 zeros
was 0.0.

Every check is CPython 3.14's answer.
"""

import json

LENGTHS = (500, 1000, 1001, 16263, 16264, 20000, 30000, 40000)


def shrinking(n):
    """1.0 as a 1 and n zeros, scaled back down."""
    return '1' + '0' * n + 'e-%d' % n


def growing(n):
    """1.0 as a fraction of n digits, scaled back up."""
    return '0.' + '0' * (n - 1) + '1e+%d' % n


def attempt(fn):
    try:
        return fn()
    except BaseException as e:
        return type(e).__name__


def float_counts_the_digits_an_exponent_offsets():
    return all(float(form(n)) == 1.0 for form in (shrinking, growing) for n in LENGTHS)


def so_do_bytes_signs_and_underscores():
    s = shrinking(20000)
    return (float(s.encode()) == 1.0 and float('-' + s) == -1.0 and float(' +' + s + '\n') == 1.0
            and float('1' + '_0' * 20000 + 'E-20000') == 1.0)


def complex_json_and_literals_agree_with_float():
    for s in (shrinking(20000), growing(20000)):
        if not (complex(s) == 1 and complex(s + 'j') == 1j and json.loads(s) == 1.0
                and json.loads('[-%s]' % s) == [-1.0] and eval(s) == 1.0 and eval(s + 'j') == 1j):
            return False
    return True


def an_integer_part_longer_than_a_largeinteger_reads():
    s = '1' * 40000
    return (float(s) == float('inf') and float(s + 'e-39999') == 1.1111111111111112
            and eval(s + '.0') == float('inf') and json.loads(s + '.0') == float('inf'))


def an_exponent_may_have_any_number_of_digits():
    return (float('1e' + '9' * 40000) == float('inf') and float('1e-' + '9' * 40000) == 0.0
            and float('1e' + '0' * 40000 + '2') == 100.0 and float('0e' + '9' * 40000) == 0.0)


def a_long_zero_keeps_its_sign():
    s = '0' * 20000 + '.' + '0' * 20000
    return repr(float(s)) == '0.0' and repr(float('-' + s)) == '-0.0' and repr(json.loads('-0.' + '0' * 2000)) == '-0.0'


def a_digit_far_out_still_breaks_a_tie():
    # 2**53 + 1 is halfway between two doubles, and ties go to the even one.
    tie = '9007199254740993.' + '0' * 5000
    return float(tie) == 9007199254740992.0 and float(tie + '1') == 9007199254740994.0


def the_ends_of_the_range_hold():
    pad = '0' * 2000
    return (repr(float('17976931348623157' + pad + 'e-1708')) == '1.7976931348623157e+308'
            and float('17976931348623159' + pad + 'e-1708') == float('inf')
            and float('49' + pad + 'e-2325') == 5e-324
            and float('24' + pad + 'e-2325') == 0.0)


def a_bad_long_numeral_is_still_a_valueerror():
    def refused(s):
        return attempt(lambda: float(s)) == 'ValueError'
    s = shrinking(20000)
    return refused(s + 'x') and refused(s + '_') and refused('1' * 20000 + 'e') and refused('1' * 20000 + '..5')


def fromhex_counts_its_digits_too():
    f = float.fromhex
    return all(f('0x1' + '0' * n + 'p-%d' % (4 * n)) == 1.0
               and f('0x0.' + '0' * (n - 1) + '1p+%d' % (4 * n)) == 1.0
               and f('-0x1.' + '0' * n) == -1.0 for n in (400, 501, 600, 40000))


def fromhex_breaks_a_tie_on_a_digit_far_out():
    f = float.fromhex
    tie = '0x20000000000001.' + '0' * 600
    return f(tie) == 9007199254740992.0 and f(tie + '1') == 9007199254740994.0


def fromhex_takes_an_exponent_of_any_length():
    f = float.fromhex
    return (attempt(lambda: f('0x1p' + '9' * 40000)) == 'OverflowError' and f('0x1p-' + '9' * 40000) == 0.0
            and f('0x0p' + '9' * 40000) == 0.0 and f('0x1p-1075') == 0.0 and f('0x1.8p-1075') == 5e-324
            and attempt(lambda: f('0x1.fffffffffffff8p1023')) == 'OverflowError')


def hex_spells_zero_with_one_digit():
    return ((0.0).hex() == '0x0.0p+0' and (-0.0).hex() == '-0x0.0p+0'
            and (5e-324).hex() == '0x0.0000000000001p-1022' and (1.0).hex() == '0x1.0000000000000p+0')


CHECKS = [
    float_counts_the_digits_an_exponent_offsets,
    so_do_bytes_signs_and_underscores,
    complex_json_and_literals_agree_with_float,
    an_integer_part_longer_than_a_largeinteger_reads,
    an_exponent_may_have_any_number_of_digits,
    a_long_zero_keeps_its_sign,
    a_digit_far_out_still_breaks_a_tie,
    the_ends_of_the_range_hold,
    a_bad_long_numeral_is_still_a_valueerror,
    fromhex_counts_its_digits_too,
    fromhex_breaks_a_tie_on_a_digit_far_out,
    fromhex_takes_an_exponent_of_any_length,
    hex_spells_zero_with_one_digit,
]


def results():
    return {fn.__name__: attempt(fn) is True for fn in CHECKS}


if __name__ == '__main__':
    for fn in CHECKS:
        print('%-4s %s' % ('OK' if attempt(fn) is True else 'FAIL', fn.__name__))
