"""unicodedata answers from paged tables, and ucd_3_2_0 has name() and
lookup() (#2675).

Grail's unicodedata looked each property up by bisecting a list of runs, and
fetched its database with two imports on every call: 40-110us a call, where
test_unicodedata's checksum tests make ten calls for each of 65,536 code
points, for each of two databases.  Each run table is now CPython's
two-level table, built once with the Database (_ucd._paged), and the module
holds its two Databases as globals.

What that must not change is every answer, so each property of each database
is hashed here over a walk of the whole code space: every code point to
U+0FFF, then every 97th, which lands at least once in every 128-point page.
A wrong page shows as one row.  So is normalize(),
in each form, since a text that nothing in it can change is now answered
without decomposing it (CPython's quick check).

ucd_3_2_0 had no name() or lookup(), so test_unicodedata's
Unicode_3_2_0_FunctionsTest, which runs every test against it, could not
pass, and test_ucn errored.  CPython's (_getucname and _getcode,
Modules/unicodedata.c): a character unassigned in 3.2.0 has no name, and
lookup() finds every formal name, of a character added since 3.2.0 too, but
no alias and no named sequence.

And lookup() reads a computed name as CPython's _getcode does: its hex is
the code point's own, so ``CJK UNIFIED IDEOGRAPH-03400'' is unknown, and
``TANGUT IDEOGRAPH-17000'' is found although name() has no name for U+17000
(unicode_names ___lookupOnlyRanges).  The lookup rows answer code points,
not characters: repr() of a recent character is #2942's.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import hashlib
import sys
import unicodedata

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


POINTS = list(range(0x1000)) + list(range(0x1000, 0x110000, 97))


def digest(rows):
    """The SHA-1 of 'row;' for each row: hashed once, which in Grail is most
    of a walk's time saved over a hash update per point."""
    return hashlib.sha1((';'.join(rows) + ';').encode('ascii')).hexdigest()


def walk(db, fn):
    f = getattr(db, fn)
    if fn in ('decimal', 'digit', 'numeric', 'name'):
        return digest([repr(f(chr(p), None)) for p in POINTS])
    return digest([repr(f(chr(p))) for p in POINTS])


for label, db in (('current', unicodedata), ('3.2.0', unicodedata.ucd_3_2_0)):
    for fn in ('category', 'bidirectional', 'combining', 'decomposition', 'east_asian_width',
               'mirrored', 'decimal', 'digit', 'numeric', 'name'):
        t('%s %s walk' % (label, fn), lambda db=db, fn=fn: walk(db, fn))



def normalize_walk(db, form):
    rows = [ascii(db.normalize(form, chr(p))) for p in POINTS if not 0xD800 <= p <= 0xDFFF]
    for text in ('', 'ascii', 'Gr\xfc\xdfe', '\u1e0b\u0323', 'q\u0307\u0323', '\u1100\u1161\u11a8',
                 '\uac00\u11a8', 'e\u0301\u0327', '\ufb01\u2163', '\u212b\u2126'):
        rows.append(ascii(db.normalize(form, text)))
    return digest(rows)


# normalize() answers a text it cannot change without decomposing it (_ucd's
# quick check); every form of both databases is hashed over the same walk.
for label, db in (('current', unicodedata), ('3.2.0', unicodedata.ucd_3_2_0)):
    for form in ('NFC', 'NFD', 'NFKC', 'NFKD'):
        t('%s normalize %s walk' % (label, form), lambda db=db, form=form: normalize_walk(db, form))


class MyStr(str):
    pass


t('normalize answers a str for a subclass',
  lambda: [type(unicodedata.normalize(f, MyStr(x))).__name__
           for f in ('NFC', 'NFD', 'NFKC', 'NFKD') for x in ('', 'ascii', '\u1e0b\u0323')])

# ------------------------------------------------------------- 3.2.0 names

OLD = unicodedata.ucd_3_2_0
CHARS = ('a', '\u0221', '\u01a2', '\u9fa5', '\u9fa6', '\U00020000', '\U0002a6d6', '\U000323af',
         '\uac00', '\ud7a3', '\uf900', '\U0002fa1d', '\U000e0001', '\U00013460', '\ufeff',
         '\x00', '\uffff', '\ue000', '\U0010ffff')
t('3.2.0 name', lambda: [OLD.name(c, None) for c in CHARS])
t('current name', lambda: [unicodedata.name(c, None) for c in CHARS])
t('3.2.0 name without a default', lambda: OLD.name('\u0221'))
t('3.2.0 name with a default', lambda: (OLD.name('\u0221', 7), OLD.name('a', 7)))

NAMES = ('LATIN SMALL LETTER A', 'latin small letter a', 'LATIN SMALL LETTER D WITH CURL',
         'CJK UNIFIED IDEOGRAPH-9FA6', 'CJK UNIFIED IDEOGRAPH-20000', 'CJK UNIFIED IDEOGRAPH-323AF',
         'HANGUL SYLLABLE GA', 'hangul syllable ga', 'CJK COMPATIBILITY IDEOGRAPH-F900',
         'EGYPTIAN HIEROGLYPH-13460', 'TANGUT IDEOGRAPH-17000', 'LATIN CAPITAL LETTER OI',
         'LATIN CAPITAL LETTER GHA', 'BOM', 'BYTE ORDER MARK', 'NULL', 'KEYCAP NUMBER SIGN',
         'NO SUCH NAME', 'CJK UNIFIED IDEOGRAPH-03400', 'CJK UNIFIED IDEOGRAPH-4e00',
         'TANGUT IDEOGRAPH-18D08', 'TANGUT IDEOGRAPH-18800', 'EGYPTIAN HIEROGLYPH-013460')


def lookups(db):
    out = []
    for n in NAMES:
        try:
            # Code points, not the characters: repr() of a recent character
            # is #2942's to fix, not this fixture's.
            out.append(' '.join('U+%04X' % ord(c) for c in db.lookup(n)))
        except KeyError as e:
            out.append('KeyError: %s' % e)
    return out


t('3.2.0 lookup', lambda: lookups(OLD))
t('current lookup', lambda: lookups(unicodedata))

# ------------------------------------------------------------- refusals


class S(str):
    pass


def refusals(db):
    out = []
    for fn in ('category', 'bidirectional', 'combining', 'decomposition', 'east_asian_width',
               'mirrored', 'decimal', 'name'):
        f = getattr(db, fn)
        for arg in ('ab', '', 5, None, b'a'):
            try:
                out.append((fn, f(arg)))
            except Exception as e:
                out.append((fn, '%s: %s' % (type(e).__name__, e)))
        out.append((fn, f(S('\u0661'))))
    for call in (lambda: db.decimal('1', 2, 3), lambda: db.name('a', 1, 2),
                 lambda: db.numeric('x'), lambda: db.digit('x'), lambda: db.decimal('x'),
                 lambda: db.name('\x00')):
        try:
            out.append(call())
        except Exception as e:
            out.append('%s: %s' % (type(e).__name__, e))
    return out


t('current refusals', lambda: refusals(unicodedata))
t('3.2.0 refusals', lambda: refusals(OLD))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    '3.2.0 bidirectional walk': "'e97af730153f0d6fe4ba324133a3a2e8a43eb654'",
    '3.2.0 category walk': "'94c5c5c7a329f42e878cb05f14e7621ebc099d1b'",
    '3.2.0 combining walk': "'6eb53a756c76a1e18920fe19b85adfb4db8b7c1a'",
    '3.2.0 decimal walk': "'edfa3e58219f546b102a0125d3b001bb8e59ddd5'",
    '3.2.0 decomposition walk': "'6fbdd9b3fe627b5c528e19ef6b92c8a80470af47'",
    '3.2.0 digit walk': "'0de7c737f9c8e45f34422d02e6dec878b9684a43'",
    '3.2.0 east_asian_width walk': "'94b46a7a066903d834c6d2f1c976c802afb26ebc'",
    '3.2.0 lookup': '[\'U+0061\', \'U+0061\', \'U+0221\', \'U+9FA6\', \'U+20000\', \'U+323AF\', \'U+AC00\', \'U+AC00\', \'U+F900\', \'U+13460\', \'U+17000\', \'U+01A2\', \'KeyError: "undefined character name \\\'LATIN CAPITAL LETTER GHA\\\'"\', \'KeyError: "undefined character name \\\'BOM\\\'"\', \'KeyError: "undefined character name \\\'BYTE ORDER MARK\\\'"\', \'KeyError: "undefined character name \\\'NULL\\\'"\', \'KeyError: "undefined character name \\\'KEYCAP NUMBER SIGN\\\'"\', \'KeyError: "undefined character name \\\'NO SUCH NAME\\\'"\', \'KeyError: "undefined character name \\\'CJK UNIFIED IDEOGRAPH-03400\\\'"\', \'U+4E00\', \'U+18D08\', \'KeyError: "undefined character name \\\'TANGUT IDEOGRAPH-18800\\\'"\', \'KeyError: "undefined character name \\\'EGYPTIAN HIEROGLYPH-013460\\\'"\']',
    '3.2.0 mirrored walk': "'34b54517e6f0b4c7d88d522a66a170d0056157ff'",
    '3.2.0 name': "['LATIN SMALL LETTER A', None, 'LATIN CAPITAL LETTER OI', 'CJK UNIFIED IDEOGRAPH-9FA5', None, 'CJK UNIFIED IDEOGRAPH-20000', 'CJK UNIFIED IDEOGRAPH-2A6D6', None, 'HANGUL SYLLABLE GA', 'HANGUL SYLLABLE HIH', 'CJK COMPATIBILITY IDEOGRAPH-F900', 'CJK COMPATIBILITY IDEOGRAPH-2FA1D', 'LANGUAGE TAG', None, 'ZERO WIDTH NO-BREAK SPACE', None, None, None, None]",
    '3.2.0 name walk': "'8339e1bff3d892911b5e50a9b0021f389e2c00a1'",
    '3.2.0 name with a default': "(7, 'LATIN SMALL LETTER A')",
    '3.2.0 name without a default': 'ValueError: no such name',
    '3.2.0 normalize NFC walk': "'414d1087433713335c34b712e23df49c179f7cf0'",
    '3.2.0 normalize NFD walk': "'79e0dfbac995227ef2613843ccaf4cb2613542de'",
    '3.2.0 normalize NFKC walk': "'329e9cd0dbe45044214513a6ffb097557b1b0416'",
    '3.2.0 normalize NFKD walk': "'7d4e530db346c0b6d413dcd6a12418dfada5d944'",
    '3.2.0 numeric walk': "'09d10cd123745f64def5abaa64efdba1a8cda60a'",
    '3.2.0 refusals': "[('category', 'TypeError: category(): argument must be a unicode character, not a string of length 2'), ('category', 'TypeError: category(): argument must be a unicode character, not a string of length 0'), ('category', 'TypeError: category() argument must be a unicode character, not int'), ('category', 'TypeError: category() argument must be a unicode character, not None'), ('category', 'TypeError: category() argument must be a unicode character, not bytes'), ('category', 'Nd'), ('bidirectional', 'TypeError: bidirectional(): argument must be a unicode character, not a string of length 2'), ('bidirectional', 'TypeError: bidirectional(): argument must be a unicode character, not a string of length 0'), ('bidirectional', 'TypeError: bidirectional() argument must be a unicode character, not int'), ('bidirectional', 'TypeError: bidirectional() argument must be a unicode character, not None'), ('bidirectional', 'TypeError: bidirectional() argument must be a unicode character, not bytes'), ('bidirectional', 'AN'), ('combining', 'TypeError: combining(): argument must be a unicode character, not a string of length 2'), ('combining', 'TypeError: combining(): argument must be a unicode character, not a string of length 0'), ('combining', 'TypeError: combining() argument must be a unicode character, not int'), ('combining', 'TypeError: combining() argument must be a unicode character, not None'), ('combining', 'TypeError: combining() argument must be a unicode character, not bytes'), ('combining', 0), ('decomposition', 'TypeError: decomposition(): argument must be a unicode character, not a string of length 2'), ('decomposition', 'TypeError: decomposition(): argument must be a unicode character, not a string of length 0'), ('decomposition', 'TypeError: decomposition() argument must be a unicode character, not int'), ('decomposition', 'TypeError: decomposition() argument must be a unicode character, not None'), ('decomposition', 'TypeError: decomposition() argument must be a unicode character, not bytes'), ('decomposition', ''), ('east_asian_width', 'TypeError: east_asian_width(): argument must be a unicode character, not a string of length 2'), ('east_asian_width', 'TypeError: east_asian_width(): argument must be a unicode character, not a string of length 0'), ('east_asian_width', 'TypeError: east_asian_width() argument must be a unicode character, not int'), ('east_asian_width', 'TypeError: east_asian_width() argument must be a unicode character, not None'), ('east_asian_width', 'TypeError: east_asian_width() argument must be a unicode character, not bytes'), ('east_asian_width', 'N'), ('mirrored', 'TypeError: mirrored(): argument must be a unicode character, not a string of length 2'), ('mirrored', 'TypeError: mirrored(): argument must be a unicode character, not a string of length 0'), ('mirrored', 'TypeError: mirrored() argument must be a unicode character, not int'), ('mirrored', 'TypeError: mirrored() argument must be a unicode character, not None'), ('mirrored', 'TypeError: mirrored() argument must be a unicode character, not bytes'), ('mirrored', 0), ('decimal', 'TypeError: decimal(): argument 1 must be a unicode character, not a string of length 2'), ('decimal', 'TypeError: decimal(): argument 1 must be a unicode character, not a string of length 0'), ('decimal', 'TypeError: decimal() argument 1 must be a unicode character, not int'), ('decimal', 'TypeError: decimal() argument 1 must be a unicode character, not None'), ('decimal', 'TypeError: decimal() argument 1 must be a unicode character, not bytes'), ('decimal', 1), ('name', 'TypeError: name(): argument 1 must be a unicode character, not a string of length 2'), ('name', 'TypeError: name(): argument 1 must be a unicode character, not a string of length 0'), ('name', 'TypeError: name() argument 1 must be a unicode character, not int'), ('name', 'TypeError: name() argument 1 must be a unicode character, not None'), ('name', 'TypeError: name() argument 1 must be a unicode character, not bytes'), ('name', 'ARABIC-INDIC DIGIT ONE'), 'TypeError: decimal expected at most 2 arguments, got 3', 'TypeError: name expected at most 2 arguments, got 3', 'ValueError: not a numeric character', 'ValueError: not a digit', 'ValueError: not a decimal', 'ValueError: no such name']",
    'current bidirectional walk': "'ef9010a9db8386c2c7d1f07c479414a6e1622db0'",
    'current category walk': "'3f1ffc4e1323f352440542e994a9ec83a0edfc6a'",
    'current combining walk': "'aa5366928f063add1dbd22e613730d6efa5e5c84'",
    'current decimal walk': "'097673943ab8cd8abbf3cb8ba867b7f97ab16654'",
    'current decomposition walk': "'c261c06195ebcccc8782be9c8f382ddc830f9948'",
    'current digit walk': "'0de7c737f9c8e45f34422d02e6dec878b9684a43'",
    'current east_asian_width walk': "'69d2573994686f6096239707062808a326bf20ec'",
    'current lookup': '[\'U+0061\', \'U+0061\', \'U+0221\', \'U+9FA6\', \'U+20000\', \'U+323AF\', \'U+AC00\', \'U+AC00\', \'U+F900\', \'U+13460\', \'U+17000\', \'U+01A2\', \'U+01A2\', \'U+FEFF\', \'U+FEFF\', \'U+0000\', \'U+0023 U+FE0F U+20E3\', \'KeyError: "undefined character name \\\'NO SUCH NAME\\\'"\', \'KeyError: "undefined character name \\\'CJK UNIFIED IDEOGRAPH-03400\\\'"\', \'U+4E00\', \'U+18D08\', \'KeyError: "undefined character name \\\'TANGUT IDEOGRAPH-18800\\\'"\', \'KeyError: "undefined character name \\\'EGYPTIAN HIEROGLYPH-013460\\\'"\']',
    'current mirrored walk': "'e9d75c49f4b7b3ed9ad1e219aaee35451657e5bb'",
    'current name': "['LATIN SMALL LETTER A', 'LATIN SMALL LETTER D WITH CURL', 'LATIN CAPITAL LETTER OI', 'CJK UNIFIED IDEOGRAPH-9FA5', 'CJK UNIFIED IDEOGRAPH-9FA6', 'CJK UNIFIED IDEOGRAPH-20000', 'CJK UNIFIED IDEOGRAPH-2A6D6', 'CJK UNIFIED IDEOGRAPH-323AF', 'HANGUL SYLLABLE GA', 'HANGUL SYLLABLE HIH', 'CJK COMPATIBILITY IDEOGRAPH-F900', 'CJK COMPATIBILITY IDEOGRAPH-2FA1D', 'LANGUAGE TAG', 'EGYPTIAN HIEROGLYPH-13460', 'ZERO WIDTH NO-BREAK SPACE', None, None, None, None]",
    'current name walk': "'2cc953e48c12ec052e6fb1fae9307b787de7c446'",
    'current normalize NFC walk': "'02d0b9728e8d6f9507fed73a5edc5dddfd6cdc4c'",
    'current normalize NFD walk': "'2e7c797e859bef82e0249f2e0755bce006264662'",
    'current normalize NFKC walk': "'1fe510537f1a31d603d2726dc2763cb498d96b8a'",
    'current normalize NFKD walk': "'f91914e3d914d9b183219660fef34165121f3109'",
    'current numeric walk': "'16f181aea9e08bccf52361c7922fd71e2812cf70'",
    'current refusals': "[('category', 'TypeError: category(): argument must be a unicode character, not a string of length 2'), ('category', 'TypeError: category(): argument must be a unicode character, not a string of length 0'), ('category', 'TypeError: category() argument must be a unicode character, not int'), ('category', 'TypeError: category() argument must be a unicode character, not None'), ('category', 'TypeError: category() argument must be a unicode character, not bytes'), ('category', 'Nd'), ('bidirectional', 'TypeError: bidirectional(): argument must be a unicode character, not a string of length 2'), ('bidirectional', 'TypeError: bidirectional(): argument must be a unicode character, not a string of length 0'), ('bidirectional', 'TypeError: bidirectional() argument must be a unicode character, not int'), ('bidirectional', 'TypeError: bidirectional() argument must be a unicode character, not None'), ('bidirectional', 'TypeError: bidirectional() argument must be a unicode character, not bytes'), ('bidirectional', 'AN'), ('combining', 'TypeError: combining(): argument must be a unicode character, not a string of length 2'), ('combining', 'TypeError: combining(): argument must be a unicode character, not a string of length 0'), ('combining', 'TypeError: combining() argument must be a unicode character, not int'), ('combining', 'TypeError: combining() argument must be a unicode character, not None'), ('combining', 'TypeError: combining() argument must be a unicode character, not bytes'), ('combining', 0), ('decomposition', 'TypeError: decomposition(): argument must be a unicode character, not a string of length 2'), ('decomposition', 'TypeError: decomposition(): argument must be a unicode character, not a string of length 0'), ('decomposition', 'TypeError: decomposition() argument must be a unicode character, not int'), ('decomposition', 'TypeError: decomposition() argument must be a unicode character, not None'), ('decomposition', 'TypeError: decomposition() argument must be a unicode character, not bytes'), ('decomposition', ''), ('east_asian_width', 'TypeError: east_asian_width(): argument must be a unicode character, not a string of length 2'), ('east_asian_width', 'TypeError: east_asian_width(): argument must be a unicode character, not a string of length 0'), ('east_asian_width', 'TypeError: east_asian_width() argument must be a unicode character, not int'), ('east_asian_width', 'TypeError: east_asian_width() argument must be a unicode character, not None'), ('east_asian_width', 'TypeError: east_asian_width() argument must be a unicode character, not bytes'), ('east_asian_width', 'N'), ('mirrored', 'TypeError: mirrored(): argument must be a unicode character, not a string of length 2'), ('mirrored', 'TypeError: mirrored(): argument must be a unicode character, not a string of length 0'), ('mirrored', 'TypeError: mirrored() argument must be a unicode character, not int'), ('mirrored', 'TypeError: mirrored() argument must be a unicode character, not None'), ('mirrored', 'TypeError: mirrored() argument must be a unicode character, not bytes'), ('mirrored', 0), ('decimal', 'TypeError: decimal(): argument 1 must be a unicode character, not a string of length 2'), ('decimal', 'TypeError: decimal(): argument 1 must be a unicode character, not a string of length 0'), ('decimal', 'TypeError: decimal() argument 1 must be a unicode character, not int'), ('decimal', 'TypeError: decimal() argument 1 must be a unicode character, not None'), ('decimal', 'TypeError: decimal() argument 1 must be a unicode character, not bytes'), ('decimal', 1), ('name', 'TypeError: name(): argument 1 must be a unicode character, not a string of length 2'), ('name', 'TypeError: name(): argument 1 must be a unicode character, not a string of length 0'), ('name', 'TypeError: name() argument 1 must be a unicode character, not int'), ('name', 'TypeError: name() argument 1 must be a unicode character, not None'), ('name', 'TypeError: name() argument 1 must be a unicode character, not bytes'), ('name', 'ARABIC-INDIC DIGIT ONE'), 'TypeError: decimal expected at most 2 arguments, got 3', 'TypeError: name expected at most 2 arguments, got 3', 'ValueError: not a numeric character', 'ValueError: not a digit', 'ValueError: not a decimal', 'ValueError: no such name']",
    'normalize answers a str for a subclass': "['str', 'str', 'str', 'str', 'str', 'str', 'str', 'str', 'str', 'str', 'str', 'str']",
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
