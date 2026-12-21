"""An f-string whose literal text holds a lone-surrogate escape (#2674).

CPython's str holds any code point, lone surrogates included, and an f-string
may spell one with \\u or \\U like any other string literal.  Grail's
tokenizer stopped the program on one -- an error no ``except`` could catch --
so a module whose source held f'\\ud83d' could not even be imported (it kept
test_time and test_pathlib out of the corpus).  A plain string literal with
the same escape was already fine.

The f-strings are in this file's own source, as they were in those modules,
and a few go through compile() as well.  Results are compared with ascii(),
which spells a surrogate the same way in both implementations.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

EXPECTED = {
    'alone': "'\\ud83d'",
    'after_a_field': "'1\\udc80'",
    'before_a_field': "'\\udc801'",
    'between_fields': "'x\\ud8007'",
    'high_then_low': "'\\ud83d\\ude00'",
    'long_escape': "'\\udc80x'",
    'with_a_scalar_escape': "'\\xe9\\udc80\\U0001f600'",
    'beside_doubled_braces': "'\\udc80{}x'",
    'conversion_field': '"\'x\'\\udc80"',
    'format_spec_field': "'   7\\udc80'",
    'triple_quoted': "'\\ud800\\nx'",
    'raw_keeps_the_backslash': "'\\\\ud83dx'",
    'length': 3,
    'index': "'\\ud83d'",
    'equals_plain_literal': True,
    'equals_concatenation': True,
    'module_level': "'\\udc80x\\ud800'",
    'in_a_function': "'7\\udcff'",
    'class_body': "'\\ud83dx'",
    'compiled_alone': "'\\ud83d'",
    'compiled_after_field': "'1\\udc80'",
    'compiled_nested_quotes': "'\\udc80x'",
    'spec_in_source': "'\\udc80>4'",
    'compiled_spec': "'\\udc80>4'",
    'compiled_spec_with_a_field': "'\\udc80>5'",
    'compiled_spec_field_first': "'5\\ud800'",
    'ast_literal': '"JoinedStr(values=[FormattedValue(value=Name(id=\'X\', ctx=Load()), conversion=-1), Constant(value=\'\\\\udc80\')])"',
    'ast_spec': '"JoinedStr(values=[FormattedValue(value=Name(id=\'N\', ctx=Load()), conversion=-1, format_spec=JoinedStr(values=[Constant(value=\'\\\\udc80>4\')]))])"',
}

X = 'x'
N = 7


def _compiled(src):
    ns = {'X': X, 'N': N}
    exec(compile(src, '<fstring_lone_surrogate>', 'exec'), ns)
    return ascii(ns['s'])


class _ShowsItsSpec:
    """Formats as the spec it was given, so a check sees exactly what the
    f-string passed to __format__ -- without depending on how format() pads
    with a surrogate fill, which is a str-formatting question, not a parsing
    one."""

    def __format__(self, spec):
        return ascii(spec)


def _spec_passed(src):
    ns = {'V': _ShowsItsSpec(), 'W': 5}
    exec(compile(src, '<fstring_lone_surrogate>', 'exec'), ns)
    return ns['s']


def _ast_dump(src):
    import ast
    return ascii(ast.dump(ast.parse(src).body[0].value))


def _module_level():
    return ascii(MODULE_LEVEL)


MODULE_LEVEL = f'\udc80{X}\ud800'


def _in_a_function():
    return ascii(f'{N}\udcff')


class _Holder:
    value = f'\ud83d{X}'


CHECKS = [
    ('alone', lambda: ascii(f'\ud83d')),
    ('after_a_field', lambda: ascii(f'{1}\udc80')),
    ('before_a_field', lambda: ascii(f'\udc80{1}')),
    ('between_fields', lambda: ascii(f'{X}\ud800{N}')),
    ('high_then_low', lambda: ascii(f'\ud83d\ude00')),
    ('long_escape', lambda: ascii(f'\U0000dc80{X}')),
    ('with_a_scalar_escape', lambda: ascii(f'\u00e9\udc80\U0001f600')),
    ('beside_doubled_braces', lambda: ascii(f'\udc80{{}}{X}')),
    ('conversion_field', lambda: ascii(f'{X!r}\udc80')),
    ('format_spec_field', lambda: ascii(f'{N:>4}\udc80')),
    ('triple_quoted', lambda: ascii(f'''\ud800
{X}''')),
    ('raw_keeps_the_backslash', lambda: ascii(rf'\ud83d{X}')),
    ('length', lambda: len(f'{X}\ud83d\ude00')),
    ('index', lambda: ascii(f'{X}\ud83d'[1])),
    ('equals_plain_literal', lambda: f'\ud83d' == '\ud83d'),
    ('equals_concatenation', lambda: f'{X}\udc80' == X + '\udc80'),
    ('module_level', _module_level),
    ('in_a_function', _in_a_function),
    ('class_body', lambda: ascii(_Holder.value)),
    ('compiled_alone', lambda: _compiled("s = f'\\ud83d'")),
    ('compiled_after_field', lambda: _compiled("s = f'{1}\\udc80'")),
    ('compiled_nested_quotes', lambda: _compiled("s = f'{f\"\\udc80{X}\"}'")),
    ('spec_in_source', lambda: f'{_ShowsItsSpec():\udc80>4}'),
    ('compiled_spec', lambda: _spec_passed("s = f'{V:\\udc80>4}'")),
    ('compiled_spec_with_a_field',
     lambda: _spec_passed("s = f'{V:\\udc80>{W}}'")),
    ('compiled_spec_field_first',
     lambda: _spec_passed("s = f'{V:{W}\\ud800}'")),
    ('ast_literal', lambda: _ast_dump("f'{X}\\udc80'")),
    ('ast_spec', lambda: _ast_dump("f'{N:\\udc80>4}'")),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, ascii(str(exc)))
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %s, got %s' % (ascii(v), ascii(actual.get(k, '<missing>')))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %s,' % (k, ascii(v)))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
