#!/usr/bin/env python3
"""Regenerate the unicode_names module's data (src/Grail-Python-Modules/
unicode_names.class.st) from the Unicode Character Database that the running
CPython carries.

WHY THIS EXISTS.  Grail resolved ``\\N{NAME}`` against a HAND-CURATED table
of 33 names, in TWO places -- PythonTokenizer >> ___unicodeNameToCodePoint___:
for string literals, and stdlib/unicodedata.py's ``_name_to_codepoint`` for
unicodedata.lookup() and the ``\\N`` escape in regexes.  Both said "extend as
needed", and keeping two curated lists in sync by hand is a promise nobody
keeps.  A 5300-line CPython test module (test/pickletester.py) was blocked on
``"\\N{EMPTY SET}"``, a name neither list happened to contain.

WHAT IS GENERATED AND WHAT IS NOT.  The UCD names 148853 code points, but
only 34137 of them have a name that must be STORED.  The other 114716 are
ALGORITHMIC -- a fixed prefix plus the code point in hex (CJK ideographs,
Egyptian hieroglyphs, ...), or a Hangul syllable composed from jamo -- and
CPython computes those rather than storing them too.  So does the generated
module: this script emits the explicit table plus the RANGES of each
algorithmic family, read out of the UCD rather than written down here, and
the unicode_names module does the arithmetic.

ENCODING.  Unicode names use only ``A-Z``, ``0-9``, space and hyphen, so a
chunk is one Smalltalk string literal of ``NAME=HEX;NAME=HEX;...`` needing no
escaping at all, split across methods to keep any single literal modest.  The
module parses them once, lazily, into a dictionary cached in a class variable
-- most sessions never resolve a name, and the ones that do pay for it once.

Run with the SAME CPython version Grail vendors (3.14.x):
    python3.14 scripts/generate_unicode_names.py
"""
import io
import itertools
import os
import re
import sys
import unicodedata

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__))))
from tonel_methods import Method, remove_methods, set_class_comment, set_methods  # noqa: E402

TONEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                     'src', 'Grail-Python-Modules', 'unicode_names.class.st')
CHUNK = 1000

# A name ending in "-<hex of this code point>" is algorithmic.  Matched
# against the code point itself so that a name merely ENDING in hex digits
# (there are none today, but the UCD is not frozen) is not mistaken for one.
ALGO = re.compile(r'^(.*)-([0-9A-F]{4,6})$')

HANGUL_BASE, HANGUL_LAST = 0xAC00, 0xD7A3

# ---------------------------------------------------------------------------
# NAME ALIASES.  Unicode's NameAliases.txt, every category: control,
# correction, abbreviation, alternate and figment.  CPython's \N{} and
# unicodedata.lookup() accept them all, and code spells them: iniconfig
# 2.3.1 writes "\N{BYTE ORDER MARK}" (an alternate for U+FEFF), and once
# only the CONTROL aliases were stored, that one literal stopped iniconfig --
# and therefore pytest -- from importing at all (#1412).  The earlier reading,
# that a non-control alias "costs a spelling, not a character", was right
# about the character and wrong about the cost: a spelling in someone else's
# source is a SyntaxError.
#
# CPython exposes no list of them, so the file is read: given with --aliases,
# or fetched from unicode.org for the UCD version CPython carries.  Nothing in
# it is TRUSTED, though: every alias is looked up in CPython and must resolve
# to the code point the file claims, and every C0/C1 control must have one
# (a control has no name of its own, so its alias is its only name).
ALIASES_URL = 'https://www.unicode.org/Public/%s/ucd/NameAliases.txt'


def read_aliases(path):
    """[(alias, code point)] from NameAliases.txt -- fetched when path is None."""
    if path is None:
        import urllib.request
        url = ALIASES_URL % unicodedata.unidata_version
        with urllib.request.urlopen(url) as resp:
            text = resp.read().decode('utf-8')
    else:
        with open(path, encoding='utf-8') as fh:
            text = fh.read()
    out = []
    for line in text.splitlines():
        line = line.split('#', 1)[0].strip()
        if not line:
            continue
        cp, alias, _kind = line.split(';')
        out.append((alias, int(cp, 16)))
    return out


def verified_aliases(path):
    """Every alias, each one confirmed by CPython itself."""
    good = []
    for alias, cp in read_aliases(path):
        try:
            got = ord(unicodedata.lookup(alias))
        except KeyError:
            raise SystemExit('alias %r does not resolve in CPython UCD %s'
                             % (alias, unicodedata.unidata_version))
        if got != cp:
            raise SystemExit('alias %r resolves to U+%04X, not U+%04X'
                             % (alias, got, cp))
        good.append((alias, cp))
    covered = set(cp for _, cp in good)
    missing = [cp for cp in list(range(0x20)) + list(range(0x7F, 0xA0))
               if cp not in covered]
    if missing:
        raise SystemExit('C0/C1 code points with no alias: %s'
                         % ' '.join('U+%04X' % c for c in missing))
    return sorted(good)


# ---------------------------------------------------------------------------
# NAMED SEQUENCES.  Unicode's NamedSequences.txt names a few hundred
# sequences of code points -- KEYCAP NUMBER SIGN is U+0023 U+FE0F U+20E3 --
# and CPython's unicodedata.lookup() answers them as the several characters
# they are (#1562).  Only lookup() does: the \N{} escape refuses them, in
# string literals and in regexes alike, and unicodedata.name() has no code
# point to ask about.  So they are a table of their own, which only lookup()
# reads.
#
# Read and verified as the aliases are: given with --sequences, or fetched
# for the UCD version CPython carries, and every entry must answer from
# CPython's own lookup() exactly the characters the file lists.
SEQUENCES_URL = 'https://www.unicode.org/Public/%s/ucd/NamedSequences.txt'


def read_sequences(path):
    """[(name, [code point, ...])] from NamedSequences.txt -- fetched when path is None."""
    if path is None:
        import urllib.request
        url = SEQUENCES_URL % unicodedata.unidata_version
        with urllib.request.urlopen(url) as resp:
            text = resp.read().decode('utf-8')
    else:
        with open(path, encoding='utf-8') as fh:
            text = fh.read()
    out = []
    for line in text.splitlines():
        line = line.split('#', 1)[0].strip()
        if not line:
            continue
        name, cps = line.split(';')
        out.append((name, [int(cp, 16) for cp in cps.split()]))
    return out


def verified_sequences(path):
    """Every named sequence, each one confirmed by CPython itself."""
    good = []
    for name, cps in read_sequences(path):
        try:
            got = unicodedata.lookup(name)
        except KeyError:
            raise SystemExit('named sequence %r does not resolve in CPython UCD %s'
                             % (name, unicodedata.unidata_version))
        if [ord(c) for c in got] != cps:
            raise SystemExit('named sequence %r resolves to %r, not %r'
                             % (name, got, ''.join(map(chr, cps))))
        good.append((name, cps))
    return sorted(good)


def collect():
    """Split every named code point into explicit, algorithmic and Hangul."""
    explicit, algo = [], {}
    hangul = 0
    for cp in range(0x110000):
        try:
            name = unicodedata.name(chr(cp))
        except ValueError:
            continue
        if HANGUL_BASE <= cp <= HANGUL_LAST:
            assert name.startswith('HANGUL SYLLABLE '), name
            hangul += 1
            continue
        m = ALGO.match(name)
        if m and int(m.group(2), 16) == cp:
            algo.setdefault(m.group(1), []).append(cp)
            continue
        explicit.append((name, cp))
    assert hangul == HANGUL_LAST - HANGUL_BASE + 1, hangul
    return explicit, algo


# Families that lookup() and \\N{} resolve but name() does not.  CPython
# 3.14's _getcode computes ``TANGUT IDEOGRAPH-<hex>'' while _getucname has
# no name for those code points, so collect() cannot find them by name.  The
# prefix is named here; its ranges are read out of CPython, by asking
# lookup() about every code point that name() leaves unnamed.
LOOKUP_ONLY_PREFIXES = ('TANGUT IDEOGRAPH',)


def collect_lookup_only():
    """{prefix: [code point, ...]} for LOOKUP_ONLY_PREFIXES."""
    found = {}
    for cp in range(0x110000):
        ch = chr(cp)
        if unicodedata.name(ch, None) is not None:
            continue
        for prefix in LOOKUP_ONLY_PREFIXES:
            try:
                hit = unicodedata.lookup('%s-%X' % (prefix, cp)) == ch
            except KeyError:
                hit = False
            if hit:
                found.setdefault(prefix, []).append(cp)
    for prefix in LOOKUP_ONLY_PREFIXES:
        if prefix not in found:
            sys.exit('lookup() resolves no %s: drop it from LOOKUP_ONLY_PREFIXES' % prefix)
    return found


def ranges(cps):
    out = []
    for _, group in itertools.groupby(enumerate(cps), lambda t: t[1] - t[0]):
        g = list(group)
        out.append((g[0][1], g[-1][1]))
    return out


def hangul_jamo():
    """The three jamo name tables, DERIVED from the UCD rather than copied.

    The syllable name is 'HANGUL SYLLABLE ' + L + V + T, where the three
    parts are indexed by the standard decomposition
    (cp - 0xAC00) -> (l, v, t) with 21*28 and 28 as the strides.  Reading
    them off real syllables means the tables cannot disagree with the
    database this script is generating from.
    """
    def part(cp):
        return unicodedata.name(chr(cp))[len('HANGUL SYLLABLE '):]

    def common_prefix(strings):
        first = strings[0]
        for i in range(len(first), -1, -1):
            if all(s.startswith(first[:i]) for s in strings):
                return first[:i]
        return ''

    def common_suffix(strings):
        first = strings[0]
        for i in range(len(first), -1, -1):
            if all(s.endswith(first[len(first) - i:]) for s in strings):
                return first[len(first) - i:]
        return ''

    # Every name is lead + vowel + trail concatenated with no separator, so
    # the split has to be found rather than assumed.  Hold two of the three
    # indices at zero and the varying part is isolated by what the others
    # SHARE: across all 21 vowels the lead is the common prefix, and across
    # all 19 leads the vowel is the common suffix.  (Naively reading
    # lead[0] off syllable AC00 answers 'GA' -- lead AND vowel -- which is
    # the circularity this avoids.)
    v_zero_t_zero = [part(HANGUL_BASE + l * 21 * 28) for l in range(19)]
    l_zero_t_zero = [part(HANGUL_BASE + v * 28) for v in range(21)]
    lead0 = common_prefix(l_zero_t_zero)
    vowel0 = common_suffix(v_zero_t_zero)

    lead = [s[:len(s) - len(vowel0)] for s in v_zero_t_zero]
    vowel = [s[len(lead0):] for s in l_zero_t_zero]
    trail = [part(HANGUL_BASE + t)[len(lead0) + len(vowel0):]
             for t in range(28)]
    return lead, vowel, trail


def verify(lead, vowel, trail):
    """Every Hangul syllable must round-trip through the emitted tables."""
    for cp in range(HANGUL_BASE, HANGUL_LAST + 1):
        i = cp - HANGUL_BASE
        built = ('HANGUL SYLLABLE ' + lead[i // (21 * 28)]
                 + vowel[i // 28 % 21] + trail[i % 28])
        if built != unicodedata.name(chr(cp)):
            raise SystemExit('hangul mismatch at %04X: %r != %r'
                             % (cp, built, unicodedata.name(chr(cp))))


def literal(s):
    return "'" + s + "'"


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument('--aliases', help='NameAliases.txt for the UCD version '
                    'CPython carries (default: fetched from unicode.org)')
    ap.add_argument('--sequences', help='NamedSequences.txt for the UCD version '
                    'CPython carries (default: fetched from unicode.org)')
    opts = ap.parse_args()
    explicit, algo = collect()
    explicit.sort()
    lookup_only = collect_lookup_only()
    aliases = verified_aliases(opts.aliases)
    sequences = verified_sequences(opts.sequences)
    lead, vowel, trail = hangul_jamo()
    verify(lead, vowel, trail)

    chunks = [explicit[i:i + CHUNK] for i in range(0, len(explicit), CHUNK)]
    comment = ("Unicode character names, GENERATED from the UCD.\n\n"
      "DO NOT EDIT: regenerate with scripts/generate_unicode_names.py, which\n"
      "documents why this exists.  In short, ``\\N{NAME}\'\' used to resolve\n"
      "against a hand-curated table of 33 names kept in TWO places, and a name\n"
      "outside it was a SyntaxError -- so one unremarkable literal,\n"
      "``\"\\N{EMPTY SET}\"\'\', cost a whole 5300-line test module.\n\n"
      "%d names are stored here, plus %d name ALIASES kept apart -- every\n"
      "category of NameAliases.txt, since CPython accepts them all and code\n"
      "spells them (\\N{BYTE ORDER MARK}), and %d named SEQUENCES, which only\n"
      "unicodedata.lookup() answers.  The other %d that the UCD names are\n"
      "ALGORITHMIC and computed instead: %d Hangul syllables composed from\n"
      "jamo, and %d code points whose name is a fixed prefix plus their own\n"
      "hex.  CPython does exactly this split, for the same reason -- storing\n"
      "them would quadruple the table to say nothing new.\n\n"
      "Unicode version: %s."
      % (len(explicit), len(aliases), len(sequences),
         sum(len(v) for v in algo.values()) + (HANGUL_LAST - HANGUL_BASE + 1),
         HANGUL_LAST - HANGUL_BASE + 1,
         sum(len(v) for v in algo.values()),
         unicodedata.unidata_version))

    def gen(source):
        return Method(meta=True, category='Grail-Generated Data', source=source)

    methods = []
    # ---- the explicit table, one literal per chunk ----------------------
    for i, chunk in enumerate(chunks, 1):
        body = ';'.join('%s=%X' % (n, cp) for n, cp in chunk)
        methods.append(gen("___nameChunk%d\n\t\"%d entries, %s .. %s.\"\n\n\t^ %s\n"
                           % (i, len(chunk), chunk[0][0], chunk[-1][0], literal(body))))

    # Aliases live APART from the names, because they are lookup-only.
    # unicodedata.name(chr(0)) raises in CPython even though
    # unicodedata.lookup('NULL') answers -- an alias names a code point
    # that HAS no name -- so only the forward map may see these.
    methods.append(gen("___aliasData\n"
      "\t\"%d name aliases.  LOOKUP-ONLY: they are merged into the\n"
      "\tname-to-code-point map and deliberately NOT into its inverse, because\n"
      "\tan alias is not a name -- unicodedata.name(chr(0)) raises in CPython\n"
      "\twhile unicodedata.lookup('NULL') answers 0, and name(chr(0xFEFF)) is\n"
      "\tZERO WIDTH NO-BREAK SPACE, never BYTE ORDER MARK.\"\n\n\t^ %s\n"
      % (len(aliases), literal(';'.join('%s=%X' % (n, cp) for n, cp in aliases)))))

    # Named sequences live apart too, and further: not even the name-to-code-
    # point map may see them, because a sequence is several code points and
    # the \N{} escape that reads that map must refuse it, as CPython's does.
    methods.append(gen("___namedSequenceData\n"
      "\t\"%d named sequences, each NAME=HEX HEX ...  Read by\n"
      "\tunicodedata.lookup() and nothing else: CPython's \\N{} refuses a\n"
      "\tsequence, in a string literal and in a regex.\"\n\n\t^ %s\n"
      % (len(sequences), literal(';'.join('%s=%s' % (n, ' '.join('%X' % cp for cp in cps))
                                         for n, cps in sequences)))))

    methods.append(gen("___chunkCount\n\t\"Number of ___nameChunkN methods above.\"\n\n\t^ %d\n"
                       % len(chunks)))

    # ---- algorithmic families ------------------------------------------
    parts = []
    for prefix in sorted(algo):
        for lo, hi in ranges(algo[prefix]):
            parts.append("\t\t{ '%s'. 16r%X. 16r%X }." % (prefix, lo, hi))
    methods.append(gen("___algorithmicRanges\n"
      "\t\"Families whose name is PREFIX-<own hex>.  Read out of the UCD by the\n"
      "\tgenerator, so a new range in a later Unicode version arrives by\n"
      "\tregenerating rather than by editing code.\"\n\n\t^ {\n%s\n\t}\n"
      % '\n'.join(parts)))
    only = []
    for prefix in sorted(lookup_only):
        for lo, hi in ranges(lookup_only[prefix]):
            only.append("\t\t{ '%s'. 16r%X. 16r%X }." % (prefix, lo, hi))
    methods.append(gen("___lookupOnlyRanges\n"
      "\t\"Families whose PREFIX-<own hex> lookup() and \\N{} resolve but name()\n"
      "\tdoes not, as in CPython: its lookup computes them and its name() has\n"
      "\tno name for them.  The generator names the prefixes and reads the\n"
      "\tranges out of CPython's lookup().\"\n\n\t^ {\n%s\n\t}\n"
      % '\n'.join(only)))

    for nm, tbl in (('Lead', lead), ('Vowel', vowel), ('Trail', trail)):
        methods.append(gen("___hangul%s\n\t\"Jamo name parts, derived from real syllables.\"\n\n\t^ #( %s )\n"
                           % (nm, ' '.join("'%s'" % p for p in tbl))))

    # a later Unicode version may need fewer chunks: drop the stale ones
    remove_methods(TONEL, lambda meta, sel: not (meta and re.fullmatch(r'___nameChunk(\d+)', sel)
                                                 and int(sel[len('___nameChunk'):]) > len(chunks)))
    set_methods(TONEL, 'unicode_names', methods)
    set_class_comment(TONEL, comment)
    print('%s: %d explicit names in %d chunks, %d algorithmic ranges, %d lookup-only'
          % (os.path.relpath(TONEL), len(explicit), len(chunks), len(parts), len(only)))
    print('Unicode %s' % unicodedata.unidata_version)


if __name__ == '__main__':
    sys.exit(main())
