"""Fixture: an integer written with too many digits is refused with an error a
program can catch, wherever it is written.

sys.set_int_max_str_digits() limits a decimal integer to 4300 digits.  int()
applied the limit; a literal in source and json.loads() did not, and past some
39,000 digits they met the kernel's own limit on an integer (130,144 bits),
whose error is not a Python exception: no ``except`` caught it and the process
ended.  So did a ``0x`` literal of that size, which CPython has no limit for, a
``%`` width or precision, and a struct repeat count.

CPython reports the literal as a SyntaxError on its line, at no column.

Every check is CPython 3.14's answer.  What an integer past the kernel's limit
raises is Grail's own, so past_the_ceiling() is for the Smalltalk test to read.
"""

import ast
import json
import struct
import sys

LIMIT = 4300
OVER = '1' * (LIMIT + 1)
LENGTHS = (LIMIT + 1, 39000, 39178, 50000)


def limit_message(digits, limit=LIMIT):
    return ('Exceeds the limit (%d digits) for integer string conversion: value has %d digits; '
            'use sys.set_int_max_str_digits() to increase the limit' % (limit, digits))


def literal_message(digits, limit=LIMIT):
    return (limit_message(digits, limit) + ' - Consider hexadecimal for huge integer literals '
            'to avoid decimal conversion limits.')


def outcome(fn):
    """What fn() raises, as its class and message, or None."""
    try:
        fn()
    except SyntaxError as e:
        return type(e).__name__, e.msg, (e.lineno, e.offset, e.end_lineno, e.end_offset)
    except Exception as e:
        return type(e).__name__, str(e)


def refused(source, line=1, mode='exec', digits=LIMIT + 1):
    """Is source refused for the literal of that many digits on that line?"""
    got = outcome(lambda: compile(source, '<test>', mode))
    return got == ('SyntaxError', literal_message(digits), (line, 0, line, 0))


def with_limit(n, fn):
    old = sys.get_int_max_str_digits()
    sys.set_int_max_str_digits(n)
    try:
        return fn()
    finally:
        sys.set_int_max_str_digits(old)


def attempt(fn):
    try:
        return fn()
    except BaseException as e:
        return '%s: %s' % (type(e).__name__, str(e)[:100])


def a_literal_over_the_limit_is_a_syntaxerror():
    return (all(refused('1' * n, digits=n) and refused('1' * n, mode='eval', digits=n) for n in LENGTHS)
            and refused('1_' * LIMIT + '1')
            and refused('-' + OVER)
            and outcome(lambda: ast.literal_eval(OVER))[:2] == ('SyntaxError', literal_message(LIMIT + 1)))


def a_literal_at_the_limit_is_a_number():
    return (eval('1' * LIMIT) == int('1' * LIMIT) and eval('-' + '1_' * (LIMIT - 1) + '1') == -int('1' * LIMIT))


def the_error_names_the_line():
    return (refused('a = 1\nb = 2\nc = ' + OVER + '\nd = 4\n', 3)
            and refused('def f():\n    return [1,\n        ' + OVER + ']\n', 3)
            and refused('if x:\n    y = 1\nelse:\n    match x:\n        case ' + OVER + ': pass\n', 5)
            and refused('x = 1\ny = ' + OVER + '\nz = ' + OVER + '0\n', 2))


def a_replacement_field_names_its_own_line():
    return (refused('f"{' + OVER + '}"') and refused('f"{x:{' + OVER + '}}"')
            and refused('f"""\n{x}\n{\n  ' + OVER + '\n}"""', 4)
            and refused('y = 1\nt"{' + OVER + '!r}"', 2)
            and refused('f"""{f\'\'\'\n{\n' + OVER + '}\'\'\'}"""', 3))


def it_comes_before_the_statements_own_error():
    return all(refused(form % OVER) for form in (
        '%s = 1', 'del %s', '%s +', 'print %s', 'import x as %s', 'with x as %s: pass',
        'if %s = 1: pass', 'f(%s=1)', 'for %s in x: pass', 'x = %s y'))


def an_error_on_an_earlier_line_comes_first():
    got = outcome(lambda: compile('x = 1 1\ny = ' + OVER, '<test>', 'exec'))
    return got == ('SyntaxError', 'invalid syntax', (1, 7, 1, 8))


def a_literal_of_zeros_has_no_limit():
    return eval('0' * 50000) == 0 and eval('0_' * 5000 + '0') == 0


def nor_has_one_in_a_power_of_two_base():
    digits = '1' * 30000
    return (eval('0x' + digits) == int(digits, 16) and eval('0o' + digits) == int(digits, 8)
            and eval('0b' + digits) == int(digits, 2))


def a_float_or_imaginary_literal_is_not_an_integer():
    return (eval(OVER + 'e-4300') == 1.1111111111111112 and eval(OVER + '.0') == float('inf')
            and eval('9' * 400 + 'j') == complex(0, float('inf')) and eval('[-1e400j]') == [-1e400j]
            and repr(1e400j) == 'infj' and eval('12j, 1_0.5e1_0j') == (12j, 10.5e10j))


def the_limit_is_the_one_set():
    return (with_limit(700, lambda: outcome(lambda: eval('1' * 701))[1]) == literal_message(701, 700)
            and with_limit(700, lambda: eval('1' * 700)) == int('1' * 700)
            and with_limit(0, lambda: eval('1' * 30000) == json.loads('1' * 30000) == int('1' * 30000))
            and with_limit(700, lambda: outcome(lambda: json.loads('1' * 701))) == ('ValueError', limit_message(701, 700)))


def json_has_the_limit_too():
    return (all(outcome(lambda: json.loads(form % ('1' * n))) == ('ValueError', limit_message(n))
                for n in LENGTHS for form in ('%s', '-%s', '[1, %s]', '{"a": %s}'))
            and json.loads('1' * LIMIT) == int('1' * LIMIT)
            and json.loads('[-%s]' % ('1' * LIMIT)) == [-int('1' * LIMIT)]
            and json.loads(OVER, parse_int=len) == LIMIT + 1)


def a_percent_width_is_bounded():
    return all(outcome(lambda: fmt % 1) == ('ValueError', 'width too big')
               for w in ('9223372036854775808', '1' * 50000)
               for fmt in ('%' + w + 'd', '%-' + w + 's', b'%' + w.encode() + b'd'))


def a_percent_precision_is_bounded():
    return all(outcome(lambda: ('%.' + p + 'f') % 1.0) == ('ValueError', 'precision too big')
               and outcome(lambda: (b'%.' + p.encode() + b'f') % 1.0) == ('ValueError', 'prec too big')
               for p in ('2147483648', '1' * 50000))


def a_struct_count_is_bounded():
    over = '9223372036854775808'
    return (all(outcome(lambda: struct.calcsize(fmt)) == ('error', 'total struct size too long')
                for fmt in (over + 'x', over, over + '!', '1' * 50000 + 'i', 'i' + '1' * 50000 + 's'))
            and struct.calcsize('9223372036854775807x') == 9223372036854775807)


def leading_zeros_do_not_count_as_size():
    zeros = '0' * 50000
    return (('%' + '-' + zeros + '3d|') % 1 == '1  |' and (b'%.' + zeros.encode() + b'1f') % 1.5 == b'1.5'
            and struct.calcsize(zeros + '3x') == 3 and int(zeros + 'ff', 16) == 255 and eval('0x' + zeros + 'ff') == 255)


def a_bad_digit_far_out_is_an_invalid_literal():
    digits = '1' * 60000
    return all(outcome(lambda: int(text, base)) == ('ValueError', 'invalid literal for int() with base %d: %s'
                                                    % (base, repr(text)[:200]))
               for text, base in ((digits + 'g', 16), (digits + '_', 16), (digits + '__1', 16), (digits + '2' * 80000, 2)))


CHECKS = [
    a_literal_over_the_limit_is_a_syntaxerror,
    a_literal_at_the_limit_is_a_number,
    the_error_names_the_line,
    a_replacement_field_names_its_own_line,
    it_comes_before_the_statements_own_error,
    an_error_on_an_earlier_line_comes_first,
    a_literal_of_zeros_has_no_limit,
    nor_has_one_in_a_power_of_two_base,
    a_float_or_imaginary_literal_is_not_an_integer,
    the_limit_is_the_one_set,
    json_has_the_limit_too,
    a_percent_width_is_bounded,
    a_percent_precision_is_bounded,
    a_struct_count_is_bounded,
    leading_zeros_do_not_count_as_size,
    a_bad_digit_far_out_is_an_invalid_literal,
]


def results():
    return {fn.__name__: attempt(fn) is True for fn in CHECKS}


def past_the_ceiling():
    """The rows that are wrong, of those at and past the largest integer Grail
    holds, 2**130144 - 1."""
    top = 'f' * 32536
    literal = ('SyntaxError', 'integer literal exceeds Grail integer capacity', (1, 0, 1, 0))
    number = ('OverflowError', 'result exceeds Grail integer capacity')
    value = int(top, 16)
    decimal = with_limit(0, lambda: str(value))
    more = decimal[:-1] + str(int(decimal[-1]) + 1)
    rows = {
        'hex': eval('0x' + top) == value and outcome(lambda: eval('0x1' + top)) == literal,
        'octal': outcome(lambda: eval('0o' + '7' * 50000)) == literal,
        'binary': eval('0b' + '1' * 130144) == value and outcome(lambda: eval('0b1' + '0' * 130144)) == literal,
        'field': outcome(lambda: eval('f"{0x1' + top + '}"')) == literal,
        'int': int('-' + top, 16) == -value and outcome(lambda: int('1' + top, 16)) == number,
        'int base 2': int('1' * 130144, 2) == value and outcome(lambda: int('1' * 130145, 2)) == number,
        'decimal literal': with_limit(0, lambda: eval(decimal) == value and outcome(lambda: eval(more)) == literal),
        'decimal int': with_limit(0, lambda: int(decimal) == value and outcome(lambda: int(more)) == number),
        'json': with_limit(0, lambda: json.loads(decimal) == value and outcome(lambda: json.loads(more)) == number),
    }
    return [name for name in rows if rows[name] is not True]


if __name__ == '__main__':
    for fn in CHECKS:
        print('%-4s %s' % ('OK' if attempt(fn) is True else 'FAIL', fn.__name__))
