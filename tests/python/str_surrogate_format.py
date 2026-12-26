"""str.format, str.format_map and ``%'' on a template holding a lone surrogate
(#2975).

CPython formats such a template like any other.  Grail keeps a str holding a
surrogate in its own class, which answered all three by refusing
(NotImplementedError).  It now swaps only the template's surrogates for
placeholders and formats the arguments as themselves, so a ``!r'' or ``%r''
of a surrogate argument shows its own escape.

Covers every spelling of the call (fixed arity, keywords, unary, the attribute
read, ``str.format''), format specs and conversions, mappings with their own
__getitem__, a str subclass's template, arguments that hold the code points the
placeholders are drawn from, and the errors a bad template raises.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import collections
import sys

r = {}


def err(thunk):
    try:
        v = thunk()
        return (type(v).__name__, ascii(v))
    except Exception as e:
        return '%s: %s' % (type(e).__name__, ascii(str(e)))


class Upper(dict):
    def __missing__(self, key):
        return key.upper()


class Echo:
    def __getitem__(self, key):
        return '<%s>' % (key,)


class Tag(str):
    pass


class Fmt:
    def __format__(self, spec):
        return '[\udc82' + spec + ']'


# ---- the issue's four
r["'\\udc80{}'.format(7)"] = err(lambda: '\udc80{}'.format(7))
r["'{:\\udc80^5}'.format('ab')"] = err(lambda: '{:\udc80^5}'.format('ab'))
r["'\\udc80{x}'.format_map({'x': 1})"] = err(lambda: '\udc80{x}'.format_map({'x': 1}))
r["'{}\\udc80{!r}'.format('a', '\\udc81')"] = err(
    lambda: '{}\udc80{!r}'.format('a', '\udc81'))

# ---- every spelling of the call
r["unary: '\\udc80{{}}'.format()"] = err(lambda: '\udc80{{}}'.format())
r['three positionals'] = err(lambda: '\udc80{}{}{}'.format(1, 2, 3))
r['six positionals'] = err(lambda: '{}{}{}\udc80{}{}{}'.format(1, 2, 3, 4, 5, 6))
r['keyword'] = err(lambda: '\udc80{x}'.format(x=1))
r['positional and keyword'] = err(lambda: '{}\udc80{y}'.format(0, y=2))
r['**kwargs'] = err(lambda: '\udc80{a}{b}'.format(**{'a': 1, 'b': 2}))
r['*args'] = err(lambda: '\udc80{}{}'.format(*(1, 2)))
r['attribute read, then call'] = err(lambda: getattr('\udc80{}', 'format')(3))
r['bound method kept'] = err(lambda: (lambda m: m(4) + m(5))('\udc80{}'.format))
r["str.format(t, 3)"] = err(lambda: str.format('\udc80{}', 3))
r["str.format_map(t, m)"] = err(lambda: str.format_map('\udc80{x}', {'x': 3}))
r["map(str.format, ...)"] = err(lambda: list(map('\udc80{}'.format, [1, 2])))

# ---- surrogates in arguments, beside the template's
r["{0}{0!s}, surrogate arg"] = err(lambda: '\udc80{0}{0!s}'.format('\udc81'))
r["!a of a surrogate arg"] = err(lambda: '\udc80{!a}'.format('\udc81'))
r["keyword surrogate arg"] = err(lambda: '\udc80{x}'.format(x='\udc81'))
r["format_map, surrogate value"] = err(lambda: '\udc80{x}'.format_map({'x': '\udc81'}))
r["the same surrogate in both"] = err(lambda: '\udc80{}\udc80'.format('\udc80'))
r["arg's __format__ answers a surrogate"] = err(lambda: '\udc80{:ab}'.format(Fmt()))

# ---- specs and conversions
r["nested spec from an arg"] = err(lambda: '\udc80{:{}}'.format(1, 4))
r["surrogate spec from an arg"] = err(lambda: '\udc80{:{}}'.format('ab', '\udc81^6'))
r["surrogate fill, right"] = err(lambda: '{:\udc80>4}'.format(7))
r["two fills"] = err(lambda: '{:\udc80<3}{:\udc81>3}'.format('a', 'b'))
r["numeric spec"] = err(lambda: '\udc80{:08.3f}'.format(3.14159))
r["thousands"] = err(lambda: '\udc80{:,}'.format(1234567))
r["!r of an int"] = err(lambda: '\udc80{!r}'.format(5))
r["index and attribute fields"] = err(
    lambda: '\udc80{0[1]}{1.real}'.format(['a', 'b'], 7))
r["{{ and }} around a surrogate"] = err(lambda: '{{\udc80}}{}'.format(1))
r["template is only a surrogate"] = err(lambda: '\udc80'.format())
r["surrogate between two fields"] = err(lambda: '{}\udc80\udc81{}'.format('x', 'y'))

# ---- mappings
r["format_map, __missing__"] = err(lambda: '\udc80{abc}'.format_map(Upper()))
r["format_map, not a dict"] = err(lambda: '\udc80{k}'.format_map(Echo()))
r["format_map, defaultdict"] = err(
    lambda: '\udc80{z}'.format_map(collections.defaultdict(lambda: 'dflt')))

# ---- a str subclass's template, and the placeholders' own code points
r["str subclass template"] = err(lambda: Tag('\udc80{}').format(1))
r["arg holds U+100000"] = err(lambda: '\udc80{}'.format('\U00100000'))
r["template holds U+100000"] = err(lambda: '\U00100000\udc80{}'.format(1))
r["format_map value holds U+100000"] = err(
    lambda: '\udc80{x}'.format_map({'x': '\U00100000'}))
r["keyword value holds U+100001"] = err(lambda: '\udc80\udc81{x}'.format(x='\U00100001'))

# ---- the errors a bad template raises
r["single {"] = err(lambda: '\udc80{'.format())
r["single }"] = err(lambda: '\udc80}'.format())
r["manual then automatic"] = err(lambda: '\udc80{0}{}'.format(1))
r["missing keyword"] = err(lambda: '\udc80{x}'.format())
r["missing positional"] = err(lambda: '\udc80{}{}'.format(1))
r["format_map, missing key"] = err(lambda: '\udc80{x}'.format_map({}))
r["bad conversion"] = err(lambda: '\udc80{!z}'.format(1))
r["bad spec"] = err(lambda: '\udc80{:q}'.format(1))

# ---- ``%'' takes the same route
r["'\\udc80%s' % 1"] = err(lambda: '\udc80%s' % 1)
r["%s and %r of surrogate args"] = err(lambda: '\udc80%s%r' % ('\udc81', '\udc82'))
r["%(x)d from a dict"] = err(lambda: '\udc80%(x)d' % {'x': 3})
r["%% beside a surrogate"] = err(lambda: '\udc80%%' % ())
r["%c of a surrogate code point"] = err(lambda: '\udc80%c' % 0xdc81)
r["%5s width"] = err(lambda: '\udc80%5s|' % 'ab')
r["% arg holds U+100000"] = err(lambda: '\udc80%s' % '\U00100000')
r["% dict value holds U+100000"] = err(lambda: '\udc80%(x)s' % {'x': '\U00100000'})
r["__mod__ read, then call"] = err(lambda: '\udc80%s'.__mod__(1))
r["str.__mod__(t, 2)"] = err(lambda: str.__mod__('\udc80%s', 2))
r["% too few arguments"] = err(lambda: '\udc80%s %s' % (1,))
r["% bad format character"] = err(lambda: '\udc80%y' % 1)

# ---- a template without surrogates still formats a surrogate argument
r["plain template, surrogate arg"] = err(lambda: '{:>3}'.format('\udc80'))
r["plain template, !r surrogate arg"] = err(lambda: '{!r}'.format('\udc80'))

EXPECTED = {
    "'\\udc80{}'.format(7)": ('str', "'\\udc807'"),
    "'{:\\udc80^5}'.format('ab')": ('str', "'\\udc80ab\\udc80\\udc80'"),
    "'\\udc80{x}'.format_map({'x': 1})": ('str', "'\\udc801'"),
    "'{}\\udc80{!r}'.format('a', '\\udc81')": ('str', '"a\\udc80\'\\\\udc81\'"'),
    "unary: '\\udc80{{}}'.format()": ('str', "'\\udc80{}'"),
    'three positionals': ('str', "'\\udc80123'"),
    'six positionals': ('str', "'123\\udc80456'"),
    'keyword': ('str', "'\\udc801'"),
    'positional and keyword': ('str', "'0\\udc802'"),
    '**kwargs': ('str', "'\\udc8012'"),
    '*args': ('str', "'\\udc8012'"),
    'attribute read, then call': ('str', "'\\udc803'"),
    'bound method kept': ('str', "'\\udc804\\udc805'"),
    'str.format(t, 3)': ('str', "'\\udc803'"),
    'str.format_map(t, m)': ('str', "'\\udc803'"),
    'map(str.format, ...)': ('list', "['\\udc801', '\\udc802']"),
    '{0}{0!s}, surrogate arg': ('str', "'\\udc80\\udc81\\udc81'"),
    '!a of a surrogate arg': ('str', '"\\udc80\'\\\\udc81\'"'),
    'keyword surrogate arg': ('str', "'\\udc80\\udc81'"),
    'format_map, surrogate value': ('str', "'\\udc80\\udc81'"),
    'the same surrogate in both': ('str', "'\\udc80\\udc80\\udc80'"),
    "arg's __format__ answers a surrogate": ('str', "'\\udc80[\\udc82ab]'"),
    'nested spec from an arg': ('str', "'\\udc80   1'"),
    'surrogate spec from an arg': ('str', "'\\udc80\\udc81\\udc81ab\\udc81\\udc81'"),
    'surrogate fill, right': ('str', "'\\udc80\\udc80\\udc807'"),
    'two fills': ('str', "'a\\udc80\\udc80\\udc81\\udc81b'"),
    'numeric spec': ('str', "'\\udc800003.142'"),
    'thousands': ('str', "'\\udc801,234,567'"),
    '!r of an int': ('str', "'\\udc805'"),
    'index and attribute fields': ('str', "'\\udc80b7'"),
    '{{ and }} around a surrogate': ('str', "'{\\udc80}1'"),
    'template is only a surrogate': ('str', "'\\udc80'"),
    'surrogate between two fields': ('str', "'x\\udc80\\udc81y'"),
    'format_map, __missing__': ('str', "'\\udc80ABC'"),
    'format_map, not a dict': ('str', "'\\udc80<k>'"),
    'format_map, defaultdict': ('str', "'\\udc80dflt'"),
    'str subclass template': ('str', "'\\udc801'"),
    'arg holds U+100000': ('str', "'\\udc80\\U00100000'"),
    'template holds U+100000': ('str', "'\\U00100000\\udc801'"),
    'format_map value holds U+100000': ('str', "'\\udc80\\U00100000'"),
    'keyword value holds U+100001': ('str', "'\\udc80\\udc81\\U00100001'"),
    'single {': 'ValueError: "Single \'{\' encountered in format string"',
    'single }': 'ValueError: "Single \'}\' encountered in format string"',
    'manual then automatic': "ValueError: 'cannot switch from manual field specification to automatic field numbering'",
    'missing keyword': 'KeyError: "\'x\'"',
    'missing positional': "IndexError: 'Replacement index 1 out of range for positional args tuple'",
    'format_map, missing key': 'KeyError: "\'x\'"',
    'bad conversion': "ValueError: 'Unknown conversion specifier z'",
    'bad spec': 'ValueError: "Unknown format code \'q\' for object of type \'int\'"',
    "'\\udc80%s' % 1": ('str', "'\\udc801'"),
    '%s and %r of surrogate args': ('str', '"\\udc80\\udc81\'\\\\udc82\'"'),
    '%(x)d from a dict': ('str', "'\\udc803'"),
    '%% beside a surrogate': ('str', "'\\udc80%'"),
    '%c of a surrogate code point': ('str', "'\\udc80\\udc81'"),
    '%5s width': ('str', "'\\udc80   ab|'"),
    '% arg holds U+100000': ('str', "'\\udc80\\U00100000'"),
    '% dict value holds U+100000': ('str', "'\\udc80\\U00100000'"),
    '__mod__ read, then call': ('str', "'\\udc801'"),
    'str.__mod__(t, 2)': ('str', "'\\udc802'"),
    '% too few arguments': "TypeError: 'not enough arguments for format string'",
    '% bad format character': 'ValueError: "unsupported format character \'y\' (0x79) at index 2"',
    'plain template, surrogate arg': ('str', "'  \\udc80'"),
    'plain template, !r surrogate arg': ('str', '"\'\\\\udc80\'"'),
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)
