"""CSV parsing and writing.
"""

# GRAIL: a port of CPython 3.14.8's Modules/_csv.c, which csv.py (vendored
# verbatim) imports: the same Dialect validation, reader state machine,
# writer quoting, dialect registry and field size limit, with _csv.c's
# messages.  Argument handling follows Modules/clinic/_csv.c.h and the
# PyArg_UnpackTuple / PyArg_ParseTupleAndKeywords calls in _csv.c.
#
# Where it differs from the C module:
#   * the reader and writer types are named Reader and Writer, as _csv
#     exports them, where CPython's are named 'reader' and 'writer' after
#     the functions that make them;
#   * the registry is a dict mutated in place, as in CPython, so a dialect
#     a program registers changes the committed module if its session
#     commits (docs/Persistent_Modules_and_Classes.md D14: "mutating a
#     value the module holds").  That is what lets csv.py's own body
#     register excel, excel-tab and unix for every later session.  The
#     field size limit is a global, so field_size_limit(n) is the
#     session's.
#
# The reader adds a run of ordinary characters to a field with one slice
# where _csv.c adds them one at a time.  In an unquoted field the run ends
# at the next delimiter, escapechar, \r or \n; in a quoted field at the next
# quotechar or escapechar.  Every other character goes through
# _process_char, which is _csv.c's parse_process_char.

QUOTE_MINIMAL = 0
QUOTE_ALL = 1
QUOTE_NONNUMERIC = 2
QUOTE_NONE = 3
QUOTE_STRINGS = 4
QUOTE_NOTNULL = 5

_QUOTE_STYLES = (QUOTE_MINIMAL, QUOTE_ALL, QUOTE_NONNUMERIC, QUOTE_NONE,
                 QUOTE_STRINGS, QUOTE_NOTNULL)

# _csv.c's NOT_SET is None here; EOL, the end of each input line, is the
# empty string, which equals no character.
_EOL = ''

(_START_RECORD, _START_FIELD, _ESCAPED_CHAR, _IN_FIELD, _IN_QUOTED_FIELD,
 _ESCAPE_IN_QUOTED_FIELD, _QUOTE_IN_QUOTED_FIELD, _EAT_CRNL,
 _AFTER_ESCAPED_CRNL) = range(9)


class _Unset:
    __slots__ = ()

    def __repr__(self):
        return '<unrepresentable>'


_UNSET = _Unset()


class Error(Exception):
    pass


_dialects = {}
_field_limit = 128 * 1024


def _type_name(obj):
    # %T: the type's fully qualified name, without builtins. or __main__.
    tp = type(obj)
    module = tp.__module__
    if module in ('builtins', '__main__'):
        return tp.__qualname__
    return '%s.%s' % (module, tp.__qualname__)


def _unpack(name, args, maximum):
    # PyArg_UnpackTuple(args, name, 1, maximum, ...)
    n = len(args)
    if n < 1:
        raise TypeError('%s expected at least 1 argument, got %d' % (name, n))
    if n > maximum:
        raise TypeError('%s expected at most %d arguments, got %d'
                        % (name, maximum, n))


def _suggest(wrong, names):
    # _Py_CalculateSuggestions in Python/suggestions.c, with traceback's
    # copy of its Levenshtein distance.
    try:
        from traceback import _levenshtein_distance
    except ImportError:
        return None
    best = None
    best_distance = 1 << 62
    for name in names:
        if name == wrong:
            continue
        limit = (len(name) + len(wrong) + 3) * 2 // 6
        limit = min(limit, best_distance - 1)
        distance = _levenshtein_distance(wrong, name, limit)
        if distance > limit:
            continue
        if best is None or distance < best_distance:
            best = name
            best_distance = distance
    return best


#
# DIALECT class
#

_DIALECT_KWS = ('dialect', 'delimiter', 'doublequote', 'escapechar',
                'lineterminator', 'quotechar', 'quoting', 'skipinitialspace',
                'strict')


def _get_dialect_from_registry(name):
    try:
        return _dialects[name]
    except KeyError:
        raise Error('unknown dialect') from None


def _set_bool(name, src, dflt):
    if src is _UNSET:
        return dflt
    return bool(src)


def _set_int(name, src, dflt):
    if src is _UNSET:
        return dflt
    if type(src) is not int:
        raise TypeError('"%s" must be an integer, not %s'
                        % (name, _type_name(src)))
    if not -2147483648 <= src <= 2147483647:
        raise OverflowError('Python int too large to convert to C int')
    return src


def _set_char_or_none(name, src, dflt):
    if src is _UNSET:
        return dflt
    if src is None:
        return None
    if not isinstance(src, str):
        raise TypeError('"%s" must be a unicode character or None, not %s'
                        % (name, _type_name(src)))
    if len(src) != 1:
        raise TypeError('"%s" must be a unicode character or None, '
                        'not a string of length %d' % (name, len(src)))
    return str(src)


def _set_char(name, src, dflt):
    if src is _UNSET:
        return dflt
    if not isinstance(src, str):
        raise TypeError('"%s" must be a unicode character, not %s'
                        % (name, _type_name(src)))
    if len(src) != 1:
        raise TypeError('"%s" must be a unicode character, '
                        'not a string of length %d' % (name, len(src)))
    return str(src)


def _set_str(name, src, dflt):
    if src is _UNSET:
        return dflt
    if not isinstance(src, str):
        raise TypeError('"%s" must be a string, not %s'
                        % (name, _type_name(src)))
    return src


def _check_char(name, c, lineterminator, allowspace):
    if c is None:
        return
    if c == '\r' or c == '\n' or (c == ' ' and not allowspace):
        raise ValueError('bad %s value' % name)
    if c in lineterminator:
        raise ValueError('bad %s or lineterminator value' % name)


def _check_chars(name1, name2, c1, c2):
    if c1 == c2 and c1 is not None:
        raise ValueError('bad %s or %s value' % (name1, name2))


# Attributes that _csv.c makes read-only: the getset ones say "is not
# writable", the member ones "readonly attribute".
_GETSET_ATTRS = frozenset(['delimiter', 'escapechar', 'lineterminator',
                           'quotechar', 'quoting'])
_MEMBER_ATTRS = frozenset(['skipinitialspace', 'doublequote', 'strict'])


class Dialect:
    """CSV dialect

The Dialect type records CSV parsing and generation options.
"""

    __slots__ = ('_delimiter', '_doublequote', '_escapechar',
                 '_lineterminator', '_quotechar', '_quoting',
                 '_skipinitialspace', '_strict')

    def __new__(cls, *args, **kwargs):
        # PyArg_ParseTupleAndKeywords(args, kwargs, "|OOOOOOOOO", ...)
        nargs = len(args)
        given = nargs + len(kwargs)
        if given > 9:
            raise TypeError('function takes at most 9 %sarguments (%d given)'
                            % ('keyword ' if nargs == 0 else '', given))
        values = list(args) + [_UNSET] * (9 - nargs)
        for i in range(nargs):
            if _DIALECT_KWS[i] in kwargs:
                raise TypeError("argument for function given by name ('%s') "
                                "and position (%d)" % (_DIALECT_KWS[i], i + 1))
        for key, value in kwargs.items():
            if key not in _DIALECT_KWS:
                hint = _suggest(key, _DIALECT_KWS)
                if hint is not None:
                    raise TypeError("this function got an unexpected keyword "
                                    "argument '%s'. Did you mean '%s'?"
                                    % (key, hint))
                raise TypeError("this function got an unexpected keyword "
                                "argument '%s'" % key)
            values[_DIALECT_KWS.index(key)] = value
        (dialect, delimiter, doublequote, escapechar, lineterminator,
         quotechar, quoting, skipinitialspace, strict) = values

        if dialect is not _UNSET:
            if isinstance(dialect, str):
                dialect = _get_dialect_from_registry(dialect)
            # Can we reuse this instance?
            if (isinstance(dialect, Dialect) and
                    delimiter is _UNSET and doublequote is _UNSET and
                    escapechar is _UNSET and lineterminator is _UNSET and
                    quotechar is _UNSET and quoting is _UNSET and
                    skipinitialspace is _UNSET and strict is _UNSET):
                return dialect

        self = object.__new__(cls)
        if dialect is not _UNSET:
            def attr(value, name):
                if value is not _UNSET:
                    return value
                try:
                    return getattr(dialect, name)
                except Exception:
                    return _UNSET
            delimiter = attr(delimiter, 'delimiter')
            doublequote = attr(doublequote, 'doublequote')
            escapechar = attr(escapechar, 'escapechar')
            lineterminator = attr(lineterminator, 'lineterminator')
            quotechar = attr(quotechar, 'quotechar')
            quoting = attr(quoting, 'quoting')
            skipinitialspace = attr(skipinitialspace, 'skipinitialspace')
            strict = attr(strict, 'strict')

        # check types and convert to C values
        d_delimiter = _set_char('delimiter', delimiter, ',')
        d_doublequote = _set_bool('doublequote', doublequote, True)
        d_escapechar = _set_char_or_none('escapechar', escapechar, None)
        d_lineterminator = _set_str('lineterminator', lineterminator, '\r\n')
        d_quotechar = _set_char_or_none('quotechar', quotechar, '"')
        d_quoting = _set_int('quoting', quoting, QUOTE_MINIMAL)
        d_skipinitialspace = _set_bool('skipinitialspace', skipinitialspace,
                                       False)
        d_strict = _set_bool('strict', strict, False)

        # validate options
        if d_quoting not in _QUOTE_STYLES:
            raise TypeError('bad "quoting" value')
        if quotechar is None and quoting is _UNSET:
            d_quoting = QUOTE_NONE
        if d_quoting != QUOTE_NONE and d_quotechar is None:
            raise TypeError('quotechar must be set if quoting enabled')
        _check_char('delimiter', d_delimiter, d_lineterminator, True)
        _check_char('escapechar', d_escapechar, d_lineterminator,
                    not d_skipinitialspace)
        _check_char('quotechar', d_quotechar, d_lineterminator,
                    not d_skipinitialspace)
        _check_chars('delimiter', 'escapechar', d_delimiter, d_escapechar)
        _check_chars('delimiter', 'quotechar', d_delimiter, d_quotechar)
        _check_chars('escapechar', 'quotechar', d_escapechar, d_quotechar)

        object.__setattr__(self, '_delimiter', d_delimiter)
        object.__setattr__(self, '_doublequote', d_doublequote)
        object.__setattr__(self, '_escapechar', d_escapechar)
        object.__setattr__(self, '_lineterminator', d_lineterminator)
        object.__setattr__(self, '_quotechar', d_quotechar)
        object.__setattr__(self, '_quoting', d_quoting)
        object.__setattr__(self, '_skipinitialspace', d_skipinitialspace)
        object.__setattr__(self, '_strict', d_strict)
        return self

    def __init__(self, *args, **kwargs):
        pass

    @property
    def delimiter(self):
        return self._delimiter

    @property
    def doublequote(self):
        return self._doublequote

    @property
    def escapechar(self):
        return self._escapechar

    @property
    def lineterminator(self):
        return self._lineterminator

    @property
    def quotechar(self):
        return self._quotechar

    @property
    def quoting(self):
        return self._quoting

    @property
    def skipinitialspace(self):
        return self._skipinitialspace

    @property
    def strict(self):
        return self._strict

    def __setattr__(self, name, value):
        if name in _GETSET_ATTRS:
            raise AttributeError("attribute '%s' of '_csv.Dialect' objects "
                                 "is not writable" % name)
        if name in _MEMBER_ATTRS:
            raise AttributeError('readonly attribute')
        object.__setattr__(self, name, value)

    def __delattr__(self, name):
        if name in _GETSET_ATTRS:
            raise AttributeError("attribute '%s' of '_csv.Dialect' objects "
                                 "is not writable" % name)
        if name in _MEMBER_ATTRS:
            raise AttributeError('readonly attribute')
        object.__delattr__(self, name)

    def __reduce__(self, *args):
        """raises an exception to avoid pickling"""
        raise TypeError("cannot pickle '%s' instances" % type(self).__name__)

    def __reduce_ex__(self, *args):
        """raises an exception to avoid pickling"""
        raise TypeError("cannot pickle '%s' instances" % type(self).__name__)


def _call_dialect(dialect_inst, kwargs):
    if dialect_inst is not _UNSET:
        return Dialect(dialect_inst, **kwargs)
    return Dialect(**kwargs)


#
# READER
#

class Reader:
    """CSV reader

Reader objects are responsible for reading and parsing tabular data
in CSV format.
"""

    def __new__(cls, *args, **kwargs):
        raise TypeError("cannot create '%s.%s' instances"
                        % (cls.__module__, cls.__qualname__))

    @property
    def dialect(self):
        return self._dialect

    @property
    def line_num(self):
        return self._line_num

    def __iter__(self):
        return self

    def _parse_reset(self):
        self._fields = []
        self._field = []
        self._field_len = 0
        self._state = _START_RECORD
        self._unquoted_field = False

    def _save_field(self):
        quoting = self._dialect._quoting
        if (self._unquoted_field and self._field_len == 0 and
                (quoting == QUOTE_NOTNULL or quoting == QUOTE_STRINGS)):
            field = None
        else:
            field = ''.join(self._field)
            if (self._unquoted_field and self._field_len != 0 and
                    (quoting == QUOTE_NONNUMERIC or
                     quoting == QUOTE_STRINGS)):
                field = float(field)
            self._field = []
            self._field_len = 0
        self._fields.append(field)

    def _add_text(self, text):
        # parse_add_char, for each character of text.
        limit = _field_limit
        if self._field_len + len(text) > limit:
            raise Error('field larger than field limit (%d)' % limit)
        self._field.append(text)
        self._field_len += len(text)

    def _process_char(self, c):
        dialect = self._dialect
        state = self._state
        if state == _START_RECORD:
            # start of record
            if c == _EOL:
                # empty line - return []
                return
            if c == '\n' or c == '\r':
                self._state = _EAT_CRNL
                return
            # normal character - handle as START_FIELD
            state = self._state = _START_FIELD
        if state == _START_FIELD:
            # expecting field
            self._unquoted_field = True
            if c == '\n' or c == '\r' or c == _EOL:
                # save empty field - return [fields]
                self._save_field()
                self._state = _START_RECORD if c == _EOL else _EAT_CRNL
            elif c == dialect._quotechar and dialect._quoting != QUOTE_NONE:
                # start quoted field
                self._unquoted_field = False
                self._state = _IN_QUOTED_FIELD
            elif c == dialect._escapechar:
                # possible escaped character
                self._state = _ESCAPED_CHAR
            elif c == ' ' and dialect._skipinitialspace:
                # ignore spaces at start of field
                pass
            elif c == dialect._delimiter:
                # save empty field
                self._save_field()
            else:
                # begin new unquoted field
                self._add_text(c)
                self._state = _IN_FIELD
            return
        if state == _ESCAPED_CHAR:
            if c == '\n' or c == '\r':
                self._add_text(c)
                self._state = _AFTER_ESCAPED_CRNL
                return
            if c == _EOL:
                c = '\n'
            self._add_text(c)
            self._state = _IN_FIELD
            return
        if state == _AFTER_ESCAPED_CRNL:
            if c == _EOL:
                return
            state = _IN_FIELD
        if state == _IN_FIELD:
            # in unquoted field
            if c == '\n' or c == '\r' or c == _EOL:
                # end of line - return [fields]
                self._save_field()
                self._state = _START_RECORD if c == _EOL else _EAT_CRNL
            elif c == dialect._escapechar:
                # possible escaped character
                self._state = _ESCAPED_CHAR
            elif c == dialect._delimiter:
                # save field - wait for new field
                self._save_field()
                self._state = _START_FIELD
            else:
                # normal character - save in field.  The state stays as it
                # was: after an escaped \r or \n it is still
                # AFTER_ESCAPED_CRNL, so the end of this line does not end
                # the record.
                self._add_text(c)
            return
        if state == _IN_QUOTED_FIELD:
            # in quoted field
            if c == _EOL:
                pass
            elif c == dialect._escapechar:
                # Possible escape character
                self._state = _ESCAPE_IN_QUOTED_FIELD
            elif c == dialect._quotechar and dialect._quoting != QUOTE_NONE:
                if dialect._doublequote:
                    # doublequote; " represented by ""
                    self._state = _QUOTE_IN_QUOTED_FIELD
                else:
                    # end of quote part of field
                    self._state = _IN_FIELD
            else:
                # normal character - save in field
                self._add_text(c)
            return
        if state == _ESCAPE_IN_QUOTED_FIELD:
            if c == _EOL:
                c = '\n'
            self._add_text(c)
            self._state = _IN_QUOTED_FIELD
            return
        if state == _QUOTE_IN_QUOTED_FIELD:
            # doublequote - seen a quote in a quoted field
            if dialect._quoting != QUOTE_NONE and c == dialect._quotechar:
                # save "" as "
                self._add_text(c)
                self._state = _IN_QUOTED_FIELD
            elif c == dialect._delimiter:
                # save field - wait for new field
                self._save_field()
                self._state = _START_FIELD
            elif c == '\n' or c == '\r' or c == _EOL:
                # end of line - return [fields]
                self._save_field()
                self._state = _START_RECORD if c == _EOL else _EAT_CRNL
            elif not dialect._strict:
                self._add_text(c)
                self._state = _IN_FIELD
            else:
                # illegal
                raise Error("'%s' expected after '%s'"
                            % (dialect._delimiter, dialect._quotechar))
            return
        if state == _EAT_CRNL:
            if c == '\n' or c == '\r':
                pass
            elif c == _EOL:
                self._state = _START_RECORD
            else:
                raise Error("new-line character seen in unquoted field - "
                            "do you need to open the file with newline=''?")
            return

    def _process_line(self, line):
        dialect = self._dialect
        unquoted_stops = [c for c in ('\n', '\r', dialect._delimiter,
                                      dialect._escapechar) if c is not None]
        quoted_stops = [c for c in (dialect._escapechar, dialect._quotechar)
                        if c is not None]
        n = len(line)
        unquoted_next = [-1] * len(unquoted_stops)
        quoted_next = [-1] * len(quoted_stops)
        pos = 0
        while pos < n:
            state = self._state
            if state == _IN_FIELD:
                end = _run_end(line, pos, n, unquoted_stops, unquoted_next)
            elif state == _IN_QUOTED_FIELD:
                end = _run_end(line, pos, n, quoted_stops, quoted_next)
            else:
                end = pos
            if end > pos:
                self._add_text(line[pos:end])
                pos = end
                if pos == n:
                    break
            self._process_char(line[pos])
            pos += 1
        self._process_char(_EOL)

    def __next__(self):
        self._parse_reset()
        while True:
            try:
                line = next(self._input_iter)
            except StopIteration:
                # End of input
                if self._field_len != 0 or self._state == _IN_QUOTED_FIELD:
                    if self._dialect._strict:
                        raise Error('unexpected end of data') from None
                    self._save_field()
                    break
                raise
            if not isinstance(line, str):
                raise Error('iterator should return strings, not %.200s '
                            '(the file should be opened in text mode)'
                            % type(line).__name__)
            if self._fields is None:
                raise Error('iterator has already advanced the reader')
            self._line_num += 1
            self._process_line(line)
            if self._state == _START_RECORD:
                break
        fields = self._fields
        self._fields = None
        return fields


def _run_end(line, pos, n, stops, nexts):
    # Where the run of ordinary characters from pos ends: the first of the
    # stop characters at or after pos, or n.  nexts remembers where each stop
    # character is next found (n when it is not), so a line is searched for
    # each stop character once, however many fields it holds.
    end = n
    for i in range(len(stops)):
        at = nexts[i]
        if at < pos:
            at = line.find(stops[i], pos)
            if at < 0:
                at = n
            nexts[i] = at
        if at < end:
            end = at
    return end


def reader(*args, **fmtparams):
    """Return a reader object that will process lines from the given iterable.

The "iterable" argument can be any object that returns a line
of input for each iteration, such as a file object or a list.  The
optional "dialect" argument defines a CSV dialect.  The function
also accepts optional keyword arguments which override settings
provided by the dialect.

The returned object is an iterator.  Each iteration returns a row
of the CSV file (which can span multiple input lines).
"""
    self = object.__new__(Reader)
    self._dialect = None
    self._line_num = 0
    self._input_iter = None
    self._parse_reset()
    _unpack('reader', args, 2)
    self._input_iter = iter(args[0])
    self._dialect = _call_dialect(args[1] if len(args) > 1 else _UNSET,
                                  fmtparams)
    return self


#
# WRITER
#

def _is_number(obj):
    # PyNumber_Check: nb_index, nb_int or nb_float, or a complex.
    if isinstance(obj, complex):
        return True
    tp = type(obj)
    return (hasattr(tp, '__index__') or hasattr(tp, '__int__') or
            hasattr(tp, '__float__'))


class Writer:
    """CSV writer

Writer objects are responsible for generating tabular data
in CSV format from sequence input.
"""

    def __new__(cls, *args, **kwargs):
        raise TypeError("cannot create '%s.%s' instances"
                        % (cls.__module__, cls.__qualname__))

    @property
    def dialect(self):
        return self._dialect

    def _join_append(self, field, quoted, record):
        # join_append and join_append_data: field is a str, or None for a
        # null field.  Appends the field's text to record.
        dialect = self._dialect
        delimiter = dialect._delimiter
        escapechar = dialect._escapechar
        quotechar = dialect._quotechar
        lineterminator = dialect._lineterminator
        quoting = dialect._quoting
        if (not field and delimiter == ' ' and dialect._skipinitialspace):
            if (quoting == QUOTE_NONE or
                    (field is None and
                     (quoting == QUOTE_STRINGS or quoting == QUOTE_NOTNULL))):
                raise Error('empty field must be quoted if delimiter is a '
                            'space and skipinitialspace is true')
            quoted = True
        text = field or ''
        special = (delimiter in text or '\n' in text or '\r' in text or
                   (escapechar is not None and escapechar in text) or
                   (quotechar is not None and quotechar in text))
        if not special:
            for c in lineterminator:
                if c in text:
                    special = True
                    break
        if special:
            out = []
            for c in text:
                want_escape = False
                if (c == delimiter or c == escapechar or c == quotechar or
                        c == '\n' or c == '\r' or c in lineterminator):
                    if quoting == QUOTE_NONE:
                        want_escape = True
                    else:
                        if c == quotechar:
                            if dialect._doublequote:
                                out.append(quotechar)
                            else:
                                want_escape = True
                        elif c == escapechar:
                            want_escape = True
                        if not want_escape:
                            quoted = True
                    if want_escape:
                        if escapechar is None:
                            raise Error('need to escape, but no escapechar '
                                        'set')
                        out.append(escapechar)
                out.append(c)
            text = ''.join(out)
        if quoted:
            text = quotechar + text + quotechar
        record.append(text)

    def writerow(self, row, /):
        """Construct and write a CSV record from an iterable of fields.

Non-string elements will be converted to string."""
        dialect = self._dialect
        quoting = dialect._quoting
        try:
            fields = iter(row)
        except TypeError:
            raise Error('iterable expected, not %.200s'
                        % type(row).__name__) from None
        record = []
        null_field = False
        for field in fields:
            if quoting == QUOTE_NONNUMERIC:
                quoted = not _is_number(field)
            elif quoting == QUOTE_ALL:
                quoted = True
            elif quoting == QUOTE_STRINGS:
                quoted = isinstance(field, str)
            elif quoting == QUOTE_NOTNULL:
                quoted = field is not None
            else:
                quoted = False
            null_field = field is None
            if isinstance(field, str):
                self._join_append(field, quoted, record)
            elif null_field:
                self._join_append(None, quoted, record)
            else:
                self._join_append(str(field), quoted, record)
        if len(record) == 1 and record[0] == '':
            if (quoting == QUOTE_NONE or
                    (null_field and
                     (quoting == QUOTE_STRINGS or
                      quoting == QUOTE_NOTNULL))):
                raise Error('single empty field record must be quoted')
            record = []
            self._join_append(None, True, record)
        line = dialect._delimiter.join(record) + dialect._lineterminator
        return self._write(line)

    def writerows(self, rows, /):
        """Construct and write a series of iterables to a csv file.

Non-string elements will be converted to string."""
        for row in rows:
            self.writerow(row)
        return None


def writer(*args, **fmtparams):
    """Return a writer object that will write user data on the given file object.

The "fileobj" argument can be any object that supports the file API.
The optional "dialect" argument defines a CSV dialect.  The function
also accepts optional keyword arguments which override settings
provided by the dialect.
"""
    self = object.__new__(Writer)
    self._dialect = None
    self._write = None
    _unpack('writer', args, 2)
    try:
        write = getattr(args[0], 'write')
    except AttributeError:
        write = None
    if write is None or not callable(write):
        raise TypeError('argument 1 must have a "write" method')
    self._write = write
    self._dialect = _call_dialect(args[1] if len(args) > 1 else _UNSET,
                                  fmtparams)
    return self


#
# DIALECT REGISTRY
#

def list_dialects():
    """Return a list of all known dialect names."""
    return list(_dialects)


def register_dialect(*args, **fmtparams):
    """Create a mapping from a string name to a CVS dialect.

The optional "dialect" argument specifies the base dialect instance
or the name of the registered dialect.  The function also accepts
optional keyword arguments which override settings provided by the
dialect.
"""
    _unpack('register_dialect', args, 2)
    name = args[0]
    if not isinstance(name, str):
        raise TypeError('dialect name must be a string')
    dialect = _call_dialect(args[1] if len(args) > 1 else _UNSET, fmtparams)
    _dialects[name] = dialect
    return None


def unregister_dialect(name):
    """Delete the name/dialect mapping associated with a string name."""
    try:
        del _dialects[name]
    except KeyError:
        raise Error('unknown dialect') from None
    return None


def get_dialect(name):
    """Return the dialect instance associated with name."""
    return _get_dialect_from_registry(name)


def field_size_limit(new_limit=_UNSET):
    """Sets an upper limit on parsed fields.

Returns old limit. If limit is not given, no new limit is set and
the old limit is returned"""
    global _field_limit
    old_limit = _field_limit
    if new_limit is not _UNSET:
        if type(new_limit) is not int:
            raise TypeError('limit must be an integer')
        if not -9223372036854775808 <= new_limit <= 9223372036854775807:
            raise OverflowError('Python int too large to convert to C ssize_t')
        _field_limit = new_limit
    return old_limit
