# Unicode Character Database queries over GENERATED tables.
#
# One ``Database`` per UCD version, built from a data module that
# scripts/generate_ucd.py writes from the tables of the CPython that runs it.
# Two are generated: _ucd_current.py, the version CPython itself answers with,
# behind unicodedata's module-level functions; and _ucd_3_2_0.py, as
# ``unicodedata.ucd_3_2_0'': what ``stringprep`` and ``encodings.idna`` are
# specified against (RFC 3454 / RFC 3490 freeze it), and until it existed
# Grail had no IDNA codec at all.
#
# The generator VERIFIES this module against CPython before it writes a byte:
# category, bidirectional, combining and decomposition for every code point,
# and all four normalization forms of every code point plus a batch of random
# mixed strings.  So a change here that makes an answer differ from CPython is
# caught by regenerating, not by a test that happens to probe the difference.
#
# Written to run under BOTH CPython (for that check) and Grail, which is why
# it sticks to the plainest constructs: dicts, lists, bytes.
#
# A property stored as runs (category, bidirectional, combining, east Asian
# width, mirrored) is looked up as CPython looks it up: through a two-level
# table, a page number for each 128 code points, then that page's byte for
# the code point, which numbers the value (_paged).  Pages are shared, so the
# current database's six tables hold 796 of them.  They are built from
# the runs once, with the rest of the Database.  The runs used to be searched
# with bisect on every call, which in Grail was most of a 40-110us call
# (#2675): test_unicodedata's checksum tests make ten calls for each of
# 65,536 code points.

_SBASE, _LBASE, _VBASE, _TBASE = 0xAC00, 0x1100, 0x1161, 0x11A7
_LCOUNT, _VCOUNT, _TCOUNT = 19, 21, 28
_NCOUNT = _VCOUNT * _TCOUNT
_SCOUNT = _LCOUNT * _NCOUNT


def _char(point):
    """chr(point), including a lone surrogate.  Grail's chr() refuses one on
    purpose (a GemStone string cannot hold it); the surrogatepass decoder is
    the path that builds one.  Normalization passes a surrogate through
    unchanged, and nameprep normalizes BEFORE its RFC 3454 table C.5 check
    rejects the string -- so without this the refusal never got to run."""
    if 0xD800 <= point <= 0xDFFF:
        return bytes((point & 0xFF, point >> 8)).decode('utf-16-le', 'surrogatepass')
    return chr(point)


def _text(table):
    """A generated table: one string, or a tuple of chunks of one (see
    generate_ucd.py for why they are chunked)."""
    if isinstance(table, tuple):
        return ''.join(table)
    return table


def _ranges(text):
    """``start:value;...`` (start in hex) -> (starts, values)."""
    text = _text(text)
    starts, values = [], []
    for item in text.split(';'):
        if item:
            start, value = item.split(':')
            starts.append(int(start, 16))
            values.append(value)
    return starts, values


_PAGE_SHIFT = 7
_PAGE_MASK = (1 << _PAGE_SHIFT) - 1
_POINTS = 0x110000


def _paged(text, convert=None):
    """``start:value;...`` runs -> (pages, page_bytes, values): the value of
    a code point is values[page_bytes[pages[point >> 7]][point & 127]]."""
    starts, raw = _ranges(text)
    if starts[0] != 0:
        raise ValueError('a run table must start at code point 0')
    values, numbers, codes = [], {}, []
    for value in raw:
        if convert is not None:
            value = convert(value)
        number = numbers.get(value)
        if number is None:
            number = numbers[value] = len(values)
            values.append(value)
        codes.append(number)
    if len(values) > 256:
        raise ValueError('a run table has more than 256 values')
    ends = starts[1:] + [_POINTS]
    every = b''.join(bytes((code,)) * (end - start)
                     for start, end, code in zip(starts, ends, codes))
    pages, page_bytes = _pages(every)
    return pages, page_bytes, values


def _pages(every):
    """One byte per code point -> (pages, page_bytes), sharing equal pages."""
    pages, page_bytes, seen = [], [], {}
    for first in range(0, _POINTS, _PAGE_MASK + 1):
        page = bytes(every[first:first + _PAGE_MASK + 1])
        number = seen.get(page)
        if number is None:
            number = seen[page] = len(page_bytes)
            page_bytes.append(page)
        pages.append(number)
    return pages, page_bytes


def _sparse(text, convert):
    """``point:value;...`` (point in hex) -> {point: convert(value)}."""
    table = {}
    for item in _text(text).split(';'):
        if item:
            point, value = item.split(':')
            table[int(point, 16)] = convert(value)
    return table


class Database:
    """The queries ``unicodedata`` answers, for one UCD version."""

    def __init__(self, data):
        self.unidata_version = data.VERSION
        self._data = data
        self._built = False

    def _build(self):
        if self._built:
            return
        data = self._data
        self._cat = _paged(data.CATEGORY)
        self._bidi = _paged(data.BIDI)
        self._ccc = _paged(data.COMBINING, int)
        # The classes NORMALIZATION uses, which for 3.2.0 are not the ones
        # combining() reports: CPython normalizes with the current database's
        # classes, so a character unassigned in 3.2.0 (combining() 0) still
        # reorders as the mark it later became (U+A9C0).
        self._norm = _paged(data.NORM_COMBINING, int)
        decomp = {}
        for item in _text(data.DECOMPOSITION).split(';'):
            if item:
                point, text = item.split(':')
                decomp[int(point, 16)] = text
        self._decomp = decomp
        # The FULL expansions normalization uses.  Stored rather than
        # rebuilt from the table above: CPython's 3.2.0 normalization applies
        # the Unicode normalization corrections, so for a handful of CJK
        # compatibility ideographs it disagrees with decomposition().
        self._canon = self._expansions(data.NFD)
        self._compat = self._expansions(data.NFKD)
        compose = {}
        for item in _text(data.COMPOSITION).split(';'):
            if item:
                first, second, composite = item.split(' ')
                compose[(int(first, 16), int(second, 16))] = int(composite, 16)
        self._compose = compose
        self._eaw = _paged(data.EAST_ASIAN_WIDTH)
        self._mirrored = _paged(data.MIRRORED, int)
        self._decimal = _sparse(data.DECIMAL, int)
        self._digit = _sparse(data.DIGIT, int)
        self._numeric = _sparse(data.NUMERIC, float)
        self._quick_canon = self._quick_check(data, self._canon)
        self._quick_compat = self._quick_check(data, self._compat)
        self._built = True

    def _quick_check(self, data, expansions):
        """Paged flags, one per code point, set where normalizing can change
        a text: a code point with an expansion, a non-starter (canonical
        ordering moves it), the second of a composition pair (it can join
        what precedes it), and the Hangul syllables and jamo.  A text with
        none of them is its own normalization in every form of this table,
        so normalize() answers it without decomposing (CPython's quick
        check, which test_unicodedata's per-character walks rely on).

        The flags are paged, not a set: in Grail a missed ``in'' walks the
        whole set (#2946).  And they are stored one byte at a time: a slice
        store copies the whole bytearray in Grail (#2954), which made this
        build take two minutes."""
        every = bytearray(_POINTS)
        for point in expansions:
            every[point] = 1
        starts, classes = _ranges(data.NORM_COMBINING)
        for start, end, cls in zip(starts, starts[1:] + [_POINTS], classes):
            if cls != '0':
                for point in range(start, end):
                    every[point] = 1
        for first, second in self._compose:
            every[second] = 1
        for first, count in ((_SBASE, _SCOUNT), (_LBASE, _LCOUNT),
                             (_VBASE, _VCOUNT), (_TBASE, _TCOUNT)):
            for point in range(first, first + count):
                every[point] = 1
        return _pages(every)

    @staticmethod
    def _expansions(text):
        table = {}
        for item in _text(text).split(';'):
            if item:
                point, points = item.split(':')
                table[int(point, 16)] = [int(p, 16) for p in points.split(' ')]
        return table

    @staticmethod
    def _point(ch, what, argument='argument'):
        """The code point of ch, refused as Argument Clinic's ``int(accept={str})''
        refuses anything but a one-character str (Modules/clinic/unicodedata.c.h).
        None is named ``None'', not by its type, as _PyArg_BadArgument names it
        (Python/getargs.c:628)."""
        if not isinstance(ch, str):
            raise TypeError('%s() %s must be a unicode character, not %s'
                            % (what, argument, 'None' if ch is None else type(ch).__name__))
        if len(ch) != 1:
            raise TypeError('%s(): %s must be a unicode character, not a string of length %d'
                            % (what, argument, len(ch)))
        return ord(ch)

    # Each query below takes a one-character str's code point inline and
    # leaves every other argument to _point, which refuses it.

    def _value(self, values, ch, default, what, refusal):
        """A numeric value of ch, the default when it has none, or ValueError
        when none is given (unicodedata_UCD_decimal_impl and its two siblings,
        Modules/unicodedata.c)."""
        if len(default) > 1:
            raise TypeError('%s expected at most 2 arguments, got %d' % (what, 1 + len(default)))
        if type(ch) is str and len(ch) == 1:
            point = ord(ch)
        else:
            point = self._point(ch, what, 'argument 1')
        # .get, not ``in'': in Grail a missed ``in'' walks the whole dict
        # (#2946), and most code points have no numeric value.  None is
        # never a stored value.
        value = values.get(point)
        if value is not None:
            return value
        if default:
            return default[0]
        raise ValueError(refusal)

    def decimal(self, ch, *default):
        if not self._built:
            self._build()
        return self._value(self._decimal, ch, default, 'decimal', 'not a decimal')

    def digit(self, ch, *default):
        if not self._built:
            self._build()
        return self._value(self._digit, ch, default, 'digit', 'not a digit')

    def numeric(self, ch, *default):
        if not self._built:
            self._build()
        return self._value(self._numeric, ch, default, 'numeric', 'not a numeric character')

    def east_asian_width(self, ch):
        if not self._built:
            self._build()
        if type(ch) is str and len(ch) == 1:
            point = ord(ch)
        else:
            point = self._point(ch, 'east_asian_width')
        pages, page_bytes, values = self._eaw
        return values[page_bytes[pages[point >> _PAGE_SHIFT]][point & _PAGE_MASK]]

    def mirrored(self, ch):
        if not self._built:
            self._build()
        if type(ch) is str and len(ch) == 1:
            point = ord(ch)
        else:
            point = self._point(ch, 'mirrored')
        pages, page_bytes, values = self._mirrored
        return values[page_bytes[pages[point >> _PAGE_SHIFT]][point & _PAGE_MASK]]

    def category(self, ch):
        if not self._built:
            self._build()
        if type(ch) is str and len(ch) == 1:
            point = ord(ch)
        else:
            point = self._point(ch, 'category')
        pages, page_bytes, values = self._cat
        return values[page_bytes[pages[point >> _PAGE_SHIFT]][point & _PAGE_MASK]]

    def bidirectional(self, ch):
        if not self._built:
            self._build()
        if type(ch) is str and len(ch) == 1:
            point = ord(ch)
        else:
            point = self._point(ch, 'bidirectional')
        pages, page_bytes, values = self._bidi
        return values[page_bytes[pages[point >> _PAGE_SHIFT]][point & _PAGE_MASK]]

    def combining(self, ch):
        if not self._built:
            self._build()
        if type(ch) is str and len(ch) == 1:
            point = ord(ch)
        else:
            point = self._point(ch, 'combining')
        # The reporting classes: for 3.2.0, not the ones _norm_ccc answers.
        pages, page_bytes, values = self._ccc
        return values[page_bytes[pages[point >> _PAGE_SHIFT]][point & _PAGE_MASK]]

    def _norm_ccc(self, point):
        pages, page_bytes, values = self._norm
        return values[page_bytes[pages[point >> _PAGE_SHIFT]][point & _PAGE_MASK]]

    def decomposition(self, ch):
        if not self._built:
            self._build()
        if type(ch) is str and len(ch) == 1:
            point = ord(ch)
        else:
            point = self._point(ch, 'decomposition')
        return self._decomp.get(point, '')

    # -- normalization (UAX #15) ------------------------------------------

    def _decompose(self, points, compat):
        table = self._compat if compat else self._canon
        out = []
        for point in points:
            if _SBASE <= point < _SBASE + _SCOUNT:
                index = point - _SBASE
                out.append(_LBASE + index // _NCOUNT)
                out.append(_VBASE + (index % _NCOUNT) // _TCOUNT)
                if index % _TCOUNT:
                    out.append(_TBASE + index % _TCOUNT)
                continue
            mapped = table.get(point)
            if mapped is None:
                out.append(point)
            else:
                out.extend(mapped)       # already the full expansion
        # Canonical ordering: a stable sort of each run of non-starters by
        # combining class.
        index = 0
        length = len(out)
        while index < length:
            if self._norm_ccc(out[index]) == 0:
                index += 1
                continue
            end = index
            while end < length and self._norm_ccc(out[end]) != 0:
                end += 1
            run = out[index:end]
            run.sort(key=self._norm_ccc)
            out[index:end] = run
            index = end
        return out

    def _pair(self, first, second):
        """The primary composite of two code points, or None."""
        if (_LBASE <= first < _LBASE + _LCOUNT
                and _VBASE <= second < _VBASE + _VCOUNT):
            return (_SBASE + ((first - _LBASE) * _VCOUNT
                              + (second - _VBASE)) * _TCOUNT)
        if (_SBASE <= first < _SBASE + _SCOUNT
                and (first - _SBASE) % _TCOUNT == 0
                and _TBASE < second < _TBASE + _TCOUNT):
            return first + (second - _TBASE)
        return self._compose.get((first, second))

    def _compose_points(self, points):
        """Canonical composition, UAX #15's reference algorithm: a character
        joins the last starter unless something between them is BLOCKING
        (a non-starter of equal or higher class, or any starter)."""
        if not points:
            return []
        result = [points[0]]
        starter_pos = 0
        starter = points[0]
        last_class = self._norm_ccc(starter)
        if last_class != 0:
            last_class = 256        # a leading non-starter blocks everything
        for point in points[1:]:
            point_class = self._norm_ccc(point)
            composite = self._pair(starter, point)
            if composite is not None and (last_class < point_class or last_class == 0):
                result[starter_pos] = composite
                starter = composite
                continue
            if point_class == 0:
                starter_pos = len(result)
                starter = point
            last_class = point_class
            result.append(point)
        return result

    def normalize(self, form, text):
        if not isinstance(form, str):
            raise TypeError('normalize() argument 1 must be str, not %s'
                            % type(form).__name__)
        if not isinstance(text, str):
            raise TypeError('normalize() argument 2 must be str, not %s'
                            % type(text).__name__)
        if form not in ('NFC', 'NFD', 'NFKC', 'NFKD'):
            raise ValueError('invalid normalization form')
        self._build()
        compat = form in ('NFKC', 'NFKD')
        pages, page_bytes = self._quick_compat if compat else self._quick_canon
        for c in text:
            point = ord(c)
            if page_bytes[pages[point >> _PAGE_SHIFT]][point & _PAGE_MASK]:
                break
        else:
            # Nothing in it can change: the text is its own normalization.
            # Always a str, never a subclass (gh-129569).
            return text if type(text) is str else ''.join(text)
        points = self._decompose([ord(c) for c in text], compat)
        if form in ('NFC', 'NFKC'):
            points = self._compose_points(points)
        return ''.join(_char(p) for p in points)

    def is_normalized(self, form, text):
        return self.normalize(form, text) == text


_databases = {}


def database(data):
    """The one Database for a data module, built on first use and cached
    here: parsing the tables costs a few hundred milliseconds, and most
    sessions never ask for 3.2.0 at all.

    scripts/deployUnicodedata.gs builds both and commits them, so in an
    installed image this dict is committed state and a lookup here writes
    nothing.  A cached Database is used only for the very module it was
    built from: a table module rebuilt since (its source edited, the
    deployment not redone) gets a fresh Database rather than the old
    tables under the same VERSION."""
    db = _databases.get(data.VERSION)
    if db is None or db._data is not data:
        db = Database(data)
        _databases[data.VERSION] = db
    return db
