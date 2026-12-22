# Grail unicodedata.
#
# CPython's unicodedata is C-implemented and exposes Unicode Character
# Database queries.  Here:
#
#   * REAL, over tables generated from CPython's own database by
#     scripts/generate_ucd.py and verified against it on every code point
#     (_ucd_current.py, read by _ucd.Database): category, bidirectional,
#     combining, decomposition, east_asian_width, mirrored, decimal, digit,
#     numeric, normalize and is_normalized, and unidata_version.  Likewise
#     ``ucd_3_2_0'' below, for stringprep/IDNA.
#   * REAL, from the generated name tables: lookup and name.
#
# normalize used to return its argument unchanged.  That silently disabled
# urllib.parse's _checknetloc (bpo-36742: a netloc character that NFKC-
# normalizes to one of '/?#@:' must raise), and it made Werkzeug's
# secure_filename keep combining marks.
#
# The two Databases are module globals, read once when the module is
# built.  They used to be fetched INSIDE every function, two imports and a
# cache lookup costing ~29us a call (#2675), because of a deploy-time NameError
# (the NOTE further down) that a module-level import no longer meets: array,
# struct and the rest import at module level.  What contextlib's NOTE warns
# of does not apply either: these are table modules, with no state of their
# own per session.  scripts/deployUnicodedata.gs builds both Databases and
# commits them with the module, so a session reads them and writes nothing.

import _ucd
import _ucd_3_2_0
import _ucd_current

_DB = _ucd.database(_ucd_current)
_DB_3_2_0 = _ucd.database(_ucd_3_2_0)

# A literal, not _ucd_current.VERSION, so it reads as CPython's does.
# tests/python/unicodedata_current.py pins the two equal.
unidata_version = '16.0.0'


def normalize(form, unistr):
    return _DB.normalize(form, unistr)


def is_normalized(form, unistr):
    return _DB.is_normalized(form, unistr)


def category(ch):
    return _DB.category(ch)


def bidirectional(ch):
    return _DB.bidirectional(ch)


def combining(ch):
    return _DB.combining(ch)


def decomposition(ch):
    return _DB.decomposition(ch)


def east_asian_width(ch):
    return _DB.east_asian_width(ch)


def mirrored(ch):
    return _DB.mirrored(ch)


def decimal(ch, *default):
    return _DB.decimal(ch, *default)


def digit(ch, *default):
    return _DB.digit(ch, *default)


def numeric(ch, *default):
    return _DB.numeric(ch, *default)


# Names come from ``unicode_names'' (src/smalltalk/Python/unicode_names.gs),
# GENERATED from the Unicode Character Database by
# scripts/generate_unicode_names.py.
#
# This module used to carry a hand-curated table of ~33 names, and
# PythonTokenizer.gs carried a SECOND curated copy for the ``\N{NAME}''
# escape in string literals -- two lists of the same data, with a comment on
# each asking the next person to keep them in sync.  Both are gone.  A name
# outside those lists was a hard failure rather than a fallback, so one
# ordinary literal (``"\N{EMPTY SET}"'' in test/pickletester.py) cost a whole
# 5300-line test module.
#
# 34137 names are stored, plus 65 C0/C1 control aliases; the 114716 Hangul
# syllables and hex-suffixed ideographs are computed instead of stored,
# exactly as CPython does.
#
# NOTE: ``unicode_names'' is imported INSIDE each function.  unicodedata is a
# DEPLOYED module, and a module-level import of it was once bound at DEPLOY
# time only, so a later session's globals lacked the name and every reader
# died with ``NameError: name 'unicode_names' is not defined'' (four
# DjangoTestCase errors, django reaching unicodedata through
# secure_filename).  unicode_names is a native module, made per session, so
# it stays imported where it is used.


def lookup(name):
    """Character for a Unicode name, KeyError if there is none.

    Matches case-insensitively, as the real UCD lookup does, and accepts
    the control ALIASES (``NULL'', ``LINE FEED'') that CPython accepts --
    those code points have no formal name, so an alias is the only way to
    name them at all.

    Every name ALIAS resolves too -- ``BYTE ORDER MARK'', ``BOM'', ``NBSP''
    -- as in CPython, and so does every named SEQUENCE: ``KEYCAP NUMBER
    SIGN'' answers its three characters (#1562).  Only lookup() answers a
    sequence; the \\N{} escape refuses one, in CPython too.
    """
    return _lookup_any(name)


def _lookup_any(name):
    """lookup(), for ucd_3_2_0's lookup() too: a method there named lookup
    calls this rather than a global of its own name."""
    import unicode_names
    cp = unicode_names.codepoint_for_name(name)
    if cp is not None:
        return chr(cp)
    sequence = unicode_names.sequence_for_name(name)
    if sequence is None:
        raise KeyError("undefined character name '" + name + "'")
    return sequence


def name(chr_, *default):
    """Name of a character, ValueError if it has none.

    Unassigned code points and control characters have no name -- their
    ALIASES are not names, so ``name(chr(0))'' raises here exactly as it
    does in CPython even though ``lookup('NULL')'' succeeds.

    A default given, None too, is the answer for a character without a name
    (unicodedata_UCD_name_impl, Modules/unicodedata.c:1613-1645): it is CPython's
    positional-only ``default=<unrepresentable>'', so only its absence
    raises.
    """
    if len(default) > 1:
        raise TypeError('name expected at most 2 arguments, got %d' % (1 + len(default)))
    found = _formal_name(chr_)
    if found is None:
        if default:
            return default[0]
        raise ValueError('no such name')
    return found


def _formal_name(chr_):
    """The name of chr_, or None, for name() and ucd_3_2_0's name()."""
    # Argument Clinic's one-character check, as every other function here
    # makes it: a str of another length, bytes, an int or None is CPython's
    # TypeError naming what it got.
    if type(chr_) is str and len(chr_) == 1:
        point = ord(chr_)
    else:
        point = _ucd.Database._point(chr_, 'name', 'argument 1')
    import unicode_names
    return unicode_names.name_for_codepoint(point)


# ``unicodedata.ucd_3_2_0'': the Unicode 3.2.0 database, which stringprep and
# encodings.idna are specified against (RFC 3454 / RFC 3490 freeze it).  Unlike
# the stubs above it is REAL -- category, bidirectional, combining,
# decomposition and all four normalization forms, over tables generated from
# CPython's own ucd_3_2_0 by scripts/generate_ucd.py and verified against it.
#
# name() and lookup() are CPython's for an old version (_getucname and
# _getcode, Modules/unicodedata.c): a character unassigned in 3.2.0 has no
# name, and lookup() finds every FORMAL name -- of a character added since
# 3.2.0 too, and a computed one name() does not answer -- but no alias and
# no named sequence.


class _UCD_3_2_0:
    unidata_version = '3.2.0'

    def category(self, ch):
        return _DB_3_2_0.category(ch)

    def bidirectional(self, ch):
        return _DB_3_2_0.bidirectional(ch)

    def combining(self, ch):
        return _DB_3_2_0.combining(ch)

    def decomposition(self, ch):
        return _DB_3_2_0.decomposition(ch)

    def east_asian_width(self, ch):
        return _DB_3_2_0.east_asian_width(ch)

    def mirrored(self, ch):
        return _DB_3_2_0.mirrored(ch)

    def decimal(self, ch, *default):
        return _DB_3_2_0.decimal(ch, *default)

    def digit(self, ch, *default):
        return _DB_3_2_0.digit(ch, *default)

    def numeric(self, ch, *default):
        return _DB_3_2_0.numeric(ch, *default)

    def normalize(self, form, unistr):
        return _DB_3_2_0.normalize(form, unistr)

    def is_normalized(self, form, unistr):
        return _DB_3_2_0.is_normalized(form, unistr)

    def name(self, chr_, *default):
        if len(default) > 1:
            raise TypeError('name expected at most 2 arguments, got %d' % (1 + len(default)))
        found = _formal_name(chr_)
        if found is not None and _DB_3_2_0.category(chr_) != 'Cn':
            return found
        if default:
            return default[0]
        raise ValueError('no such name')

    def lookup(self, name_):
        found = _lookup_any(name_)
        if len(found) == 1:
            formal = _formal_name(found)
            if formal is None:
                # A family lookup() computes and name() does not (TANGUT
                # IDEOGRAPH-17000): spelled PREFIX-<its own hex>, which no
                # alias is.
                if name_.upper().endswith('-%04X' % ord(found)):
                    return found
            elif formal == name_.upper():
                return found
        raise KeyError("undefined character name '" + name_ + "'")


ucd_3_2_0 = _UCD_3_2_0()
