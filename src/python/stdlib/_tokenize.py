"""Pure-Python replacement for CPython's ``_tokenize`` C module.

This follows CPython 3.14's ``Parser/lexer/lexer.c`` (the lexer) and
``Python/Python-tokenize.c`` (the iterator: token strings, positions, lines
and the ``extra_tokens`` adjustments), together with
``Parser/tokenizer/readline_tokenizer.c`` (input) and
``Parser/tokenizer/helpers.c`` (errors and warnings).  It provides
``TokenizerIter``, which ``Lib/tokenize.py`` uses in
``_generate_tokens_from_c_tokenizer``, and produces the same tokens,
positions, lines, warnings and exceptions as the C iterator.

It matches 3.14.10, whose lexer differs from 3.14.4 in three ways: ``<>`` is
two tokens, error columns given as a byte range are reported in characters,
and a mismatched bracket inside an f-string expression is an error even with
``extra_tokens``.

The C lexer works on a UTF-8 byte buffer.  This version keeps the text as
``str`` and indexes it by character; the few places where the C code exposes
byte arithmetic (some error columns, the iterator's column cache, one
lone-lead-byte token after a carriage return) convert explicitly, so that
the results stay identical.

Original code written for the Grail project, following the structure and
behaviour of the CPython C sources named above, which are distributed under
the PSF license.
"""

import re as _re

from token import (
    ENDMARKER, NAME, NUMBER, STRING, NEWLINE, INDENT, DEDENT,
    LPAR, RPAR, LSQB, RSQB, COLON, COMMA, SEMI, PLUS, MINUS, STAR, SLASH,
    VBAR, AMPER, LESS, GREATER, EQUAL, DOT, PERCENT, LBRACE, RBRACE,
    EQEQUAL, NOTEQUAL, LESSEQUAL, GREATEREQUAL, TILDE, CIRCUMFLEX,
    LEFTSHIFT, RIGHTSHIFT, DOUBLESTAR, PLUSEQUAL, MINEQUAL, STAREQUAL,
    SLASHEQUAL, PERCENTEQUAL, AMPEREQUAL, VBAREQUAL, CIRCUMFLEXEQUAL,
    LEFTSHIFTEQUAL, RIGHTSHIFTEQUAL, DOUBLESTAREQUAL, DOUBLESLASH,
    DOUBLESLASHEQUAL, AT, ATEQUAL, RARROW, ELLIPSIS, COLONEQUAL,
    EXCLAMATION, OP, FSTRING_START, FSTRING_MIDDLE, FSTRING_END,
    TSTRING_START, TSTRING_MIDDLE, TSTRING_END, COMMENT, NL, ERRORTOKEN,
)

__all__ = ['TokenizerIter']

# Limits, from Parser/lexer/state.h and state.c.
_MAXINDENT = 100
_MAXLEVEL = 200
_MAXFSTRINGLEVEL = 150
_MAX_EXPR_NESTING = 3
_TABSIZE = 8
_ALTTABSIZE = 1

# tok->done codes (Include/errcode.h); only their identity matters here.
_E_OK = 10
_E_EOF = 11
_E_INTR = 12
_E_TOKEN = 13
_E_NOMEM = 15
_E_ERROR = 17
_E_TABSPACE = 18
_E_TOODEEP = 20
_E_DEDENT = 21
_E_DECODE = 22
_E_EOFS = 23
_E_EOLS = 24
_E_LINECONT = 25

# Tokenizer modes.
_REGULAR_MODE = 0
_FSTRING_MODE = 1
_FSTRING = 0
_TSTRING = 1

# tok_nextc() returns one character, or this at end of input.
_EOF = ''

_FILENAME = '<string>'

_ONE_CHAR = {
    '!': EXCLAMATION, '%': PERCENT, '&': AMPER, '(': LPAR, ')': RPAR,
    '*': STAR, '+': PLUS, ',': COMMA, '-': MINUS, '.': DOT, '/': SLASH,
    ':': COLON, ';': SEMI, '<': LESS, '=': EQUAL, '>': GREATER, '@': AT,
    '[': LSQB, ']': RSQB, '^': CIRCUMFLEX, '{': LBRACE, '|': VBAR,
    '}': RBRACE, '~': TILDE,
}

_TWO_CHARS = {
    '!=': NOTEQUAL, '%=': PERCENTEQUAL, '&=': AMPEREQUAL,
    '**': DOUBLESTAR, '*=': STAREQUAL, '+=': PLUSEQUAL, '-=': MINEQUAL,
    '->': RARROW, '//': DOUBLESLASH, '/=': SLASHEQUAL, ':=': COLONEQUAL,
    # '<>' is NOTEQUAL only under barry_as_FLUFL, which TokenizerIter
    # never enables (3.14.10 and later).
    '<<': LEFTSHIFT, '<=': LESSEQUAL, '==': EQEQUAL,
    '>=': GREATEREQUAL, '>>': RIGHTSHIFT, '@=': ATEQUAL,
    '^=': CIRCUMFLEXEQUAL, '|=': VBAREQUAL,
}

_THREE_CHARS = {
    '**=': DOUBLESTAREQUAL, '...': ELLIPSIS, '//=': DOUBLESLASHEQUAL,
    '<<=': LEFTSHIFTEQUAL, '>>=': RIGHTSHIFTEQUAL,
}

# Character classes.  Membership tests (and str.isascii) rather than
# ordering comparisons, so nothing depends on how str values sort.
_DIGITS = frozenset('0123456789')
_OCTDIGITS = frozenset('01234567')
_HEXDIGITS = frozenset('0123456789abcdefABCDEF')
_ASCII_IDENT_START = frozenset('abcdefghijklmnopqrstuvwxyz'
                               'ABCDEFGHIJKLMNOPQRSTUVWXYZ_')
_ASCII_IDENT_CHAR = _ASCII_IDENT_START | _DIGITS

# Runs of characters the C loops step over one at a time.  The lexer's
# identifier characters are ASCII letters, digits, '_' and every non-ASCII
# character; the complement below is the ASCII characters that are not.
_IDENT_RUN = _re.compile(r'[^\x00-\x2f\x3a-\x40\x5b-\x5e\x60\x7b-\x7f]*')
_COMMENT_RUN = _re.compile(r'[^\r\n]*')
# String bodies: stop at the quote, a backslash, and (single-quoted) newline.
_STRING_RUN = {
    ("'", 1): _re.compile(r"[^'\\\n]*"),
    ('"', 1): _re.compile(r'[^"\\\n]*'),
    ("'", 3): _re.compile(r"[^'\\]*"),
    ('"', 3): _re.compile(r'[^"\\]*'),
}
# f-/t-string middles: also stop at braces.
_FSTRING_RUN = {
    ("'", 1): _re.compile(r"[^'\\\n{}]*"),
    ('"', 1): _re.compile(r'[^"\\\n{}]*'),
    ("'", 3): _re.compile(r"[^'\\{}]*"),
    ('"', 3): _re.compile(r'[^"\\{}]*'),
}


def _is_digit(c):
    return c in _DIGITS


def _is_ident_start(c):
    # is_potential_identifier_start: every non-ASCII character counts.
    return c in _ASCII_IDENT_START or not c.isascii()


def _is_ident_char(c):
    # is_potential_identifier_char
    return c in _ASCII_IDENT_CHAR or not c.isascii()


def _u8len(s):
    """Length of s in UTF-8 bytes (the C lexer's unit)."""
    if s.isascii():
        return len(s)
    return len(s.encode('utf-8', 'surrogatepass'))


def _scan_identifier(s):
    """Index of the first character of s that breaks PEP 3131
    (_PyUnicode_ScanIdentifier): XID_Start or '_' first, XID_Continue
    after."""
    if not s:
        return 0
    if s.isidentifier():
        return len(s)
    ch = s[0]
    if ch != '_' and not ch.isidentifier():
        return 0
    for i in range(1, len(s)):
        if not ('_' + s[i]).isidentifier():
            return i
    return len(s)


class _Mode:
    """One entry of tok->tok_mode_stack (struct _tokenizer_mode)."""

    def __init__(self):
        self.kind = _REGULAR_MODE
        self.curly_bracket_depth = 0
        self.curly_bracket_expr_start_depth = 0
        self.quote = ''
        self.quote_size = 0
        self.raw = 0
        self.start = 0
        self.multi_line_start = 0
        self.first_line = 0
        self.in_debug = 0
        self.in_format_spec = 0
        self.string_kind = _FSTRING

    def prefix(self):
        return 't' if self.string_kind == _TSTRING else 'f'


class TokenizerIter:
    """TokenizerIter(readline, *, extra_tokens=False, encoding=None)

    Iterate over the tokens read from ``readline`` as 5-tuples
    ``(type, string, (srow, scol), (erow, ecol), line)``, exactly as the
    C ``_tokenize.TokenizerIter`` does.  ``readline`` returns str, or bytes
    to be decoded with ``encoding`` when that is given; it signals the end
    of input by returning an empty string or raising StopIteration.
    """

    def __init__(self, readline, /, *, extra_tokens=False, encoding=None):
        if encoding is not None and not isinstance(encoding, str):
            raise TypeError("TokenizerIter() argument 'encoding' must be "
                            "str, not %s" % type(encoding).__name__)
        self._readline = readline
        self._encoding = encoding
        self._extra = 1 if extra_tokens else 0

        # struct tok_state.  Indices stand for the C pointers into
        # tok->buf (see _slice for how the text is held); None stands for
        # NULL where the C code tests it.
        self._reset_buffer()
        self.start = None
        self.done = _E_OK
        self.indent = 0
        self.indstack = [0] * _MAXINDENT
        self.altindstack = [0] * _MAXINDENT
        self.atbol = 1
        self.pendin = 0
        self.lineno = 0
        self.first_lineno = 0
        self.level = 0
        self.parenstack = [''] * _MAXLEVEL
        self.parenlinenostack = [0] * _MAXLEVEL
        self.decoding_erred = 0
        self.cont_line = 0
        self.line_start = 0
        self.multi_line_start = 0
        self.comment_newline = 0
        self.implicit_newline = 0
        self.modes = [_Mode()]
        self.mode_index = 0

        # The pending exception (the C code's PyErr_Occurred()).
        self.exc = None
        # struct token: where the token text starts and ends, or None.
        self.p_start = None
        self.p_end = None

        # tokenizeriterobject
        self.it_done = 0
        self.last_line = None
        self.last_lineno = 0
        self.last_end_lineno = 0
        self.byte_col_offset_diff = 0
        self.last_line_ascii = True

    def __iter__(self):
        return self

    # ------------------------------------------------------------------
    # The buffer.  The C lexer keeps everything read since the buffer was
    # last reset in one array, tok->buf.  Here the newest line is held in
    # self.buf, which starts at index self.base, and the lines before it
    # (while the C buffer keeps growing: inside strings, f-strings and
    # continuation lines) are kept as separate chunks, so that reading a
    # line costs only its own length.  Indices count characters from the
    # start of the C buffer, and self.inp is its length.

    def _reset_buffer(self):
        self.buf = ''
        self.base = 0
        self.old = []
        self.old_starts = []
        self.cur = self.inp = 0
        self._bc_base = -1
        self._bc_pos = 0
        self._bc_bytes = 0

    def _append(self, text):
        if self.buf:
            self.old.append(self.buf)
            self.old_starts.append(self.base)
            self.base += len(self.buf)
        self.buf = text

    def _slice(self, a, b):
        # tok->buf[a:b]
        if a < 0:
            a = 0
        base = self.base
        if a >= base:
            return self.buf[a - base:b - base]
        if b <= a:
            return ''
        old = self.old
        starts = self.old_starts
        lo = 0
        hi = len(starts)
        while hi - lo > 1:
            mid = (lo + hi) // 2
            if starts[mid] <= a:
                lo = mid
            else:
                hi = mid
        parts = []
        n = len(old)
        i = lo
        while i < n and starts[i] < b:
            s0 = starts[i]
            parts.append(old[i][a - s0 if a > s0 else 0:b - s0])
            i += 1
        if b > base:
            parts.append(self.buf[:b - base])
        return ''.join(parts)

    def _at(self, i):
        # tok->buf[i]
        base = self.base
        if i >= base:
            return self.buf[i - base]
        return self._slice(i, i + 1)

    def _collapse(self):
        # Join the chunks, before the lexer moves back into earlier lines.
        if self.old:
            self.old.append(self.buf)
            self.buf = ''.join(self.old)
            self.base = 0
            self.old = []
            self.old_starts = []

    def _byte_offset(self, start, pos):
        # The length in UTF-8 bytes of tok->buf[start:pos], continuing from
        # the previous call when it measured from the same start.
        if self._bc_base == start and self._bc_pos <= pos:
            b = self._bc_bytes + _u8len(self._slice(self._bc_pos, pos))
        else:
            b = _u8len(self._slice(start, pos))
        self._bc_base = start
        self._bc_pos = pos
        self._bc_bytes = b
        return b

    # ------------------------------------------------------------------
    # The iterator (Python/Python-tokenize.c, tokenizeriter_next)

    def __next__(self):
        if self.it_done:
            # The C iterator runs the lexer once more and finds ENDMARKER
            # again, which has no effect.
            raise StopIteration('EOF')
        self.exc = None
        typ = self._tok_get()
        if typ == ERRORTOKEN:
            if self.exc is None:
                self._tokenizer_error()
            exc = self.exc
            self.exc = None
            raise exc
        p_start = self.p_start
        p_end = self.p_end
        if p_start is None or p_end is None:
            string = ''
        else:
            string = self._slice(p_start, p_end)

        extra = self._extra
        is_trailing = (typ == ENDMARKER
                       or (typ == DEDENT and self.done == _E_EOF))
        is_strlit = (typ == STRING or typ == FSTRING_MIDDLE
                     or typ == TSTRING_MIDDLE)
        line_start = self.multi_line_start if is_strlit else self.line_start

        line_changed = 1
        if extra and is_trailing:
            line = ''
        elif self.lineno != self.last_lineno:
            # _get_current_line: the line has changed, decode it again.
            size = self.inp - line_start
            if size >= 1 and self.implicit_newline:
                size -= 1
            if size > 0:
                line = self._slice(line_start, line_start + size)
            else:
                line = ''
            self.last_line = line
            self.last_line_ascii = line.isascii()
            self.byte_col_offset_diff = 0
        else:
            line = self.last_line
            line_changed = 0
        if line is None:
            # No line has been read at all (empty input): the C iterator
            # ends without producing a token.
            if typ == ENDMARKER:
                self.it_done = 1
            raise StopIteration

        lineno = self.first_lineno if is_strlit else self.lineno
        end_lineno = self.lineno
        col_offset = -1
        end_col_offset = -1

        # _get_col_offsets
        tok_line_start = self.line_start
        if self.last_line_ascii or (extra and is_trailing):
            if p_start is not None and p_start >= line_start:
                col_offset = p_start - line_start
            if p_end is not None and p_end >= tok_line_start:
                if lineno == end_lineno:
                    end_col_offset = col_offset + (p_end - p_start)
                else:
                    end_col_offset = p_end - tok_line_start
        else:
            self._col_offsets_bytes(p_start, p_end, line_start,
                                    tok_line_start, line_changed,
                                    lineno, end_lineno)
            col_offset = self._col
            end_col_offset = self._end_col
        self.last_lineno = lineno
        self.last_end_lineno = end_lineno

        if extra:
            if is_trailing:
                lineno = end_lineno = lineno + 1
                col_offset = end_col_offset = 0
            if DEDENT < typ < OP:
                typ = OP
            elif typ == NEWLINE:
                if not self.implicit_newline:
                    if self._at(self.start) == '\r':
                        string = '\r\n'
                    else:
                        string = '\n'
                end_col_offset += 1
            elif typ == NL:
                if self.implicit_newline:
                    string = ''

        if typ == ENDMARKER:
            self.it_done = 1
        return (typ, string, (lineno, col_offset), (end_lineno, end_col_offset),
                line)

    def _col_offsets_bytes(self, p_start, p_end, line_start, tok_line_start,
                           line_changed, lineno, end_lineno):
        # _get_col_offsets, for a line with non-ASCII characters, where the
        # C code's byte arithmetic (and its cached byte/character
        # difference) has to be reproduced.
        col = -1
        end_col = -1
        if p_start is not None and p_start >= line_start:
            byte_offset = self._byte_offset(line_start, p_start)
            if line_changed:
                col = p_start - line_start
                self.byte_col_offset_diff = byte_offset - col
            else:
                col = byte_offset - self.byte_col_offset_diff
        if p_end is not None and p_end >= tok_line_start:
            if lineno == end_lineno:
                token_col_offset = p_end - p_start
                end_col = col + token_col_offset
                self.byte_col_offset_diff += (
                    _u8len(self._slice(p_start, p_end)) - token_col_offset)
            else:
                end_col = p_end - tok_line_start
                self.byte_col_offset_diff += (
                    _u8len(self._slice(tok_line_start, p_end)) - end_col)
        self._col = col
        self._end_col = end_col

    def _tokenizer_error(self):
        # _tokenizer_error: build the exception for an ERRORTOKEN that
        # came without one.
        done = self.done
        errtype = SyntaxError
        if done == _E_TOKEN:
            msg = "invalid token"
        elif done == _E_EOF:
            exc = SyntaxError("unexpected EOF in multi-line statement")
            exc.lineno = self.lineno
            exc.offset = _u8len(self._slice(0, self.inp))
            exc.end_lineno = self.lineno
            exc.end_offset = None
            exc.filename = _FILENAME
            self.exc = exc
            return
        elif done == _E_DEDENT:
            msg = "unindent does not match any outer indentation level"
            errtype = IndentationError
        elif done == _E_INTR:
            self.exc = KeyboardInterrupt()
            return
        elif done == _E_NOMEM:
            self.exc = MemoryError()
            return
        elif done == _E_TABSPACE:
            errtype = TabError
            msg = "inconsistent use of tabs and spaces in indentation"
        elif done == _E_TOODEEP:
            errtype = IndentationError
            msg = "too many levels of indentation"
        elif done == _E_LINECONT:
            msg = "unexpected character after line continuation character"
        else:
            msg = "unknown tokenization error"
        error_line = self._slice(0, self.inp - 1)
        # The byte offset tok->inp - tok->buf is one past the end of the
        # line without its newline: one past its last character.
        offset = len(error_line) + 1
        self.exc = errtype(msg, (_FILENAME, self.lineno, offset, error_line,
                                 None, None))

    # ------------------------------------------------------------------
    # Input (Parser/tokenizer/readline_tokenizer.c)

    def _error_ret(self, exc):
        # _PyTokenizer_error_ret
        self.exc = exc
        self.decoding_erred = 1
        self._reset_buffer()
        self.start = None
        self.done = _E_DECODE
        return 0

    def _readline_string(self):
        # tok_readline_string
        try:
            raw_line = self._readline()
        except StopIteration:
            return 1
        except BaseException as e:
            return self._error_ret(e)
        if self._encoding is not None:
            if not isinstance(raw_line, bytes):
                return self._error_ret(
                    TypeError("readline() returned a non-bytes object"))
            try:
                line = str(raw_line, self._encoding, 'replace')
            except BaseException as e:
                return self._error_ret(e)
        else:
            if not isinstance(raw_line, str):
                return self._error_ret(
                    TypeError("readline() returned a non-string object"))
            line = raw_line
        if not line.isascii():
            # PyUnicode_AsUTF8AndSize() refuses lone surrogates.
            try:
                line.encode('utf-8')
            except UnicodeEncodeError as e:
                return self._error_ret(e)
        if line:
            self._append(line)
            self.inp += len(line)
        self.line_start = self.cur
        return 1

    def _underflow(self):
        # tok_underflow_readline
        if self.start is None and self.mode_index == 0:
            self._reset_buffer()
        if not self._readline_string():
            return 0
        if self.inp == self.cur:
            self.done = _E_EOF
            return 0
        self.implicit_newline = 0
        if self.buf[-1] != '\n':
            # Last line does not end in \n, fake one.
            self.buf += '\n'
            self.inp += 1
            self.implicit_newline = 1
        self.lineno += 1
        return 1

    def _nextc(self):
        # tok_nextc
        cur = self.cur
        if cur != self.inp:
            self.cur = cur + 1
            return self.buf[cur - self.base]
        while True:
            if self.cur != self.inp:
                cur = self.cur
                self.cur = cur + 1
                return self.buf[cur - self.base]
            if self.done != _E_OK:
                return _EOF
            if not self._underflow():
                self.cur = self.inp
                return _EOF
            self.line_start = self.cur
            if self.buf.find('\0', self.cur - self.base) >= 0:
                self._syntaxerror("source code cannot contain null bytes")
                self.cur = self.inp
                return _EOF

    def _backup(self, c):
        # tok_backup
        if c != _EOF:
            self.cur -= 1

    # ------------------------------------------------------------------
    # Errors and warnings (Parser/tokenizer/helpers.c)

    def _syntaxerror(self, msg, col_offset=-1, end_col_offset=-1):
        # _syntaxerror_range; returns ERRORTOKEN.
        if self.done == _E_ERROR:
            return ERRORTOKEN
        line_start = self.line_start
        cur = self.cur
        text = self._slice(line_start, self.inp)
        errtext = text[:cur - line_start] if cur > line_start else ''
        if col_offset == -1:
            col_offset = len(errtext)
        elif col_offset > 0:
            col_offset = self._byte_col_to_char_col(col_offset)
        if end_col_offset == -1:
            end_col_offset = col_offset
        elif end_col_offset > 0:
            end_col_offset = self._byte_col_to_char_col(end_col_offset)
        # strcspn(line_start, "\n"): up to a newline or the end of data
        # (or a NUL, which the C string functions also stop at).
        line_len = text.find('\n')
        if line_len < 0:
            line_len = len(text)
        nul = text.find('\0', 0, line_len)
        if nul >= 0:
            line_len = nul
        if line_len != cur - line_start:
            errtext = text[:line_len]
        self.exc = SyntaxError(msg, (_FILENAME, self.lineno, col_offset,
                                     errtext, self.lineno, end_col_offset))
        self.done = _E_ERROR
        return ERRORTOKEN

    def _byte_col_to_char_col(self, byte_col):
        # byte_col_to_char_col: a 1-based column in bytes of the line at
        # tok->line_start, as a 1-based column in characters.
        data = self._slice(self.line_start, self.inp).encode(
            'utf-8', 'surrogatepass')
        char_col = 1
        n = len(data)
        for i in range(byte_col - 1):
            if i >= n or (data[i] & 0xC0) != 0x80:
                char_col += 1
        return char_col

    def _syntaxerror_known_range(self, col_offset, end_col_offset, msg):
        return self._syntaxerror(msg, col_offset, end_col_offset)

    def _byte_col(self, pos):
        # (pos - tok->line_start) in bytes, as the C code computes it.
        return _u8len(self._slice(self.line_start, pos))

    def _indenterror(self):
        self.done = _E_TABSPACE
        self.cur = self.inp
        return ERRORTOKEN

    def _parser_warn(self, msg):
        # _PyTokenizer_parser_warn(tok, PyExc_SyntaxWarning, ...); returns
        # nonzero on error.
        import warnings
        try:
            warnings.warn_explicit(msg, SyntaxWarning, _FILENAME,
                                   self.lineno)
        except SyntaxWarning:
            self._syntaxerror(msg)
            self.done = _E_ERROR
            return -1
        except BaseException as e:
            self.exc = e
            self.done = _E_ERROR
            return -1
        return 0

    def _warn_invalid_escape_sequence(self, ch):
        # _PyTokenizer_warn_invalid_escape_sequence; returns nonzero on
        # error.
        import warnings
        msg = ('"\\%s" is an invalid escape sequence. Such sequences will '
               'not work in the future. Did you mean "\\\\%s"? A raw string '
               'is also an option.' % (ch, ch))
        try:
            warnings.warn_explicit(msg, SyntaxWarning, _FILENAME,
                                   self.lineno)
        except SyntaxWarning:
            return self._syntaxerror(
                '"\\%s" is an invalid escape sequence. Did you mean "\\\\%s"? '
                'A raw string is also an option.' % (ch, ch))
        except BaseException as e:
            self.exc = e
            return -1
        return 0

    # ------------------------------------------------------------------
    # The lexer (Parser/lexer/lexer.c)

    def _tok_get(self):
        # _PyTokenizer_Get / tok_get
        self.p_start = self.p_end = None
        current_tok = self.modes[self.mode_index]
        if current_tok.kind == _REGULAR_MODE:
            result = self._get_normal_mode(current_tok)
        else:
            result = self._get_fstring_mode(current_tok)
        if self.decoding_erred:
            result = ERRORTOKEN
            self.done = _E_DECODE
        return result

    def _token(self, typ, p_start, p_end):
        # MAKE_TOKEN
        self.p_start = p_start
        self.p_end = p_end
        return typ

    def _lookahead(self, test):
        res = 0
        i = 0
        n = len(test)
        while True:
            c = self._nextc()
            if i == n:
                res = not _is_ident_char(c)
            elif c == test[i]:
                i += 1
                continue
            self._backup(c)
            while i:
                i -= 1
                self._backup(test[i])
            return res

    def _verify_end_of_number(self, c, kind):
        if self._extra:
            # No warnings or errors about invalid literals with extra
            # tokens.
            return 1
        r = 0
        if c == 'a':
            r = self._lookahead("nd")
        elif c == 'e':
            r = self._lookahead("lse")
        elif c == 'f':
            r = self._lookahead("or")
        elif c == 'i':
            c2 = self._nextc()
            if c2 == 'f' or c2 == 'n' or c2 == 's':
                r = 1
            self._backup(c2)
        elif c == 'o':
            r = self._lookahead("r")
        elif c == 'n':
            r = self._lookahead("ot")
        if r:
            self._backup(c)
            if self._parser_warn("invalid %s literal" % kind):
                return 0
            self._nextc()
        elif c in _ASCII_IDENT_CHAR:
            self._backup(c)
            self._syntaxerror("invalid %s literal" % kind)
            return 0
        return 1

    def _verify_identifier(self):
        # Verify that the identifier follows PEP 3131.
        if self._extra:
            return 1
        if self.decoding_erred:
            return 0
        start = self.start
        s = self._slice(start, self.cur)
        invalid = _scan_identifier(s)
        if invalid < len(s):
            ch = s[invalid]
            if invalid + 1 < len(s):
                self.cur = start + invalid + 1
            if ch.isprintable():
                self._syntaxerror("invalid character '%s' (U+%04X)"
                                  % (ch, ord(ch)))
            else:
                self._syntaxerror("invalid non-printable character U+%04X"
                                  % ord(ch))
            return 0
        return 1

    def _decimal_tail(self):
        # tok_decimal_tail; returns the next character, or None on error.
        while True:
            c = self._nextc()
            while c in _DIGITS:
                c = self._nextc()
            if c != '_':
                break
            c = self._nextc()
            if not _is_digit(c):
                self._backup(c)
                self._syntaxerror("invalid decimal literal")
                return None
        return c

    def _continuation_line(self):
        # tok_continuation_line; returns None on error.
        c = self._nextc()
        if c == '\r':
            c = self._nextc()
        if c != '\n':
            self.done = _E_LINECONT
            return None
        c = self._nextc()
        if c == _EOF:
            self.done = _E_EOF
            self.cur = self.inp
            return None
        self._backup(c)
        return c

    def _string_prefix_error(self, saw_b, saw_r, saw_u, saw_f, saw_t):
        # maybe_raise_syntax_error_for_string_prefixes; returns -1 on
        # error.
        if saw_u and saw_b:
            pair = ('u', 'b')
        elif saw_u and saw_r:
            pair = ('u', 'r')
        elif saw_u and saw_f:
            pair = ('u', 'f')
        elif saw_u and saw_t:
            pair = ('u', 't')
        elif saw_b and saw_f:
            pair = ('b', 'f')
        elif saw_b and saw_t:
            pair = ('b', 't')
        elif saw_f and saw_t:
            pair = ('f', 't')
        else:
            return 0
        self._syntaxerror_known_range(
            self._byte_col(self.start) + 1, self._byte_col(self.cur),
            "'%s' and '%s' prefixes are incompatible" % pair)
        return -1

    def _get_normal_mode(self, current_tok):
        # tok_get_normal_mode
        extra = self._extra
        while True:
            # nextline:
            self.start = None
            blankline = 0

            # Get indentation level
            if self.atbol:
                col = 0
                altcol = 0
                self.atbol = 0
                cont_line_col = 0
                while True:
                    c = self._nextc()
                    if c == ' ':
                        col += 1
                        altcol += 1
                    elif c == '\t':
                        col = (col // _TABSIZE + 1) * _TABSIZE
                        altcol = (altcol // _ALTTABSIZE + 1) * _ALTTABSIZE
                    elif c == '\014':
                        col = altcol = 0
                    elif c == '\\':
                        # The first backslash found determines the
                        # indentation of what follows.
                        cont_line_col = cont_line_col if cont_line_col else col
                        c = self._continuation_line()
                        if c is None:
                            return ERRORTOKEN
                    elif c == _EOF and self.exc is not None:
                        return ERRORTOKEN
                    else:
                        break
                self._backup(c)
                if c == '#' or c == '\n' or c == '\r':
                    # Lines with only whitespace and/or comments do not
                    # affect the indentation.
                    blankline = 1
                if not blankline and self.level == 0:
                    if cont_line_col:
                        col = cont_line_col
                        altcol = cont_line_col
                    indent = self.indent
                    if col == self.indstack[indent]:
                        # No change
                        if altcol != self.altindstack[indent]:
                            return self._indenterror()
                    elif col > self.indstack[indent]:
                        # Indent -- always one
                        if indent + 1 >= _MAXINDENT:
                            self.done = _E_TOODEEP
                            self.cur = self.inp
                            return ERRORTOKEN
                        if altcol <= self.altindstack[indent]:
                            return self._indenterror()
                        self.pendin += 1
                        self.indent = indent = indent + 1
                        self.indstack[indent] = col
                        self.altindstack[indent] = altcol
                    else:
                        # Dedent -- any number, must be consistent
                        while indent > 0 and col < self.indstack[indent]:
                            self.pendin -= 1
                            indent -= 1
                        self.indent = indent
                        if col != self.indstack[indent]:
                            self.done = _E_DEDENT
                            self.cur = self.inp
                            return ERRORTOKEN
                        if altcol != self.altindstack[indent]:
                            return self._indenterror()

            self.start = self.cur

            # Return pending indents/dedents
            if self.pendin != 0:
                if self.pendin < 0:
                    self.pendin += 1
                    if extra:
                        return self._token(DEDENT, self.cur, self.cur)
                    return DEDENT
                else:
                    self.pendin -= 1
                    if extra:
                        return self._token(INDENT, 0, self.cur)
                    return INDENT

            # Peek ahead at the next character
            c = self._nextc()
            self._backup(c)

            while True:
                # again:
                self.start = None
                # Skip spaces
                c = self._nextc()
                while c == ' ' or c == '\t' or c == '\014':
                    c = self._nextc()

                # Set start of current token
                self.start = None if self.decoding_erred else self.cur - 1

                # Skip comment
                if c == '#':
                    self.cur = (_COMMENT_RUN.match(self.buf, self.cur - self.base)
                                .end() + self.base)
                    c = self._nextc()
                    if extra:
                        self._backup(c)
                        self.comment_newline = blankline
                        return self._token(COMMENT, self.start, self.cur)

                # Check for EOF and errors now
                if c == _EOF:
                    if self.level:
                        return ERRORTOKEN
                    return ENDMARKER if self.done == _E_EOF else ERRORTOKEN

                # Identifier (most frequent token!)
                quote_kind = 0      # 1: f/t-string, 2: other string
                if _is_ident_start(c):
                    # Process the legal combinations of b"", r"", u"",
                    # f"" and t"".
                    saw_b = saw_r = saw_u = saw_f = saw_t = 0
                    while True:
                        if not saw_b and (c == 'b' or c == 'B'):
                            saw_b = 1
                        elif not saw_u and (c == 'u' or c == 'U'):
                            saw_u = 1
                        elif not saw_r and (c == 'r' or c == 'R'):
                            saw_r = 1
                        elif not saw_f and (c == 'f' or c == 'F'):
                            saw_f = 1
                        elif not saw_t and (c == 't' or c == 'T'):
                            saw_t = 1
                        else:
                            break
                        c = self._nextc()
                        if c == '"' or c == "'":
                            if self._string_prefix_error(
                                    saw_b, saw_r, saw_u, saw_f, saw_t) < 0:
                                return ERRORTOKEN
                            quote_kind = 1 if (saw_f or saw_t) else 2
                            break
                    if not quote_kind:
                        if _is_ident_char(c):
                            self.cur = (_IDENT_RUN.match(self.buf,
                                                         self.cur - self.base)
                                        .end() + self.base)
                            c = self._nextc()
                        self._backup(c)
                        if (not self._slice(self.start, self.cur).isascii()
                                and not self._verify_identifier()):
                            return ERRORTOKEN
                        return self._token(NAME, self.start, self.cur)

                if not quote_kind:
                    if c == '\r':
                        c = self._nextc()
                        if not c.isascii():
                            # The C lexer reads one byte here: the lead
                            # byte of this character ends an OP token
                            # (from the '\r', or from a comment skipped
                            # before it) that then cannot be decoded.
                            data = (self._slice(self.start, self.cur - 1)
                                    .encode('utf-8', 'surrogatepass')
                                    + c.encode('utf-8', 'surrogatepass')[:1])
                            self.exc = UnicodeDecodeError(
                                'utf-8', data, len(data) - 1, len(data),
                                'unexpected end of data')
                            return ERRORTOKEN

                    # Newline
                    if c == '\n':
                        self.atbol = 1
                        if blankline or self.level > 0:
                            if extra:
                                if self.comment_newline:
                                    self.comment_newline = 0
                                return self._token(NL, self.start, self.cur)
                            break   # goto nextline
                        if self.comment_newline and extra:
                            self.comment_newline = 0
                            return self._token(NL, self.start, self.cur)
                        self.cont_line = 0
                        return self._token(NEWLINE, self.start, self.cur - 1)

                    # Period or number starting with period?
                    if c == '.':
                        c = self._nextc()
                        if _is_digit(c):
                            return self._number_tail(c, 0)
                        elif c == '.':
                            c = self._nextc()
                            if c == '.':
                                return self._token(ELLIPSIS, self.start,
                                                   self.cur)
                            else:
                                self._backup(c)
                            self._backup('.')
                        else:
                            self._backup(c)
                        return self._token(DOT, self.start, self.cur)

                    # Number
                    if _is_digit(c):
                        return self._number(c)

                if quote_kind == 1:
                    return self._fstring_start(c)

                # String
                if c == "'" or c == '"':
                    return self._string(c)

                # Line continuation
                if c == '\\':
                    if self._continuation_line() is None:
                        return ERRORTOKEN
                    self.cont_line = 1
                    continue    # goto again

                return self._punctuation(c, current_tok)

    def _punctuation(self, c, current_tok):
        extra = self._extra
        inside_fstring = self.mode_index > 0

        # Punctuation character
        if ((c == ':' or c == '}' or c == '!' or c == '{')
                and inside_fstring
                and current_tok.curly_bracket_expr_start_depth >= 0):
            # Runs before curly_bracket_depth is incremented by the '{'
            # case below.
            cursor = current_tok.curly_bracket_depth - (c != '{')
            if (c == ':'
                    and cursor == current_tok.curly_bracket_expr_start_depth):
                current_tok.kind = _FSTRING_MODE
                current_tok.in_format_spec = 1
                return self._token(COLON, self.start, self.cur)

        # Check for two-character token
        c2 = self._nextc()
        current_token = _TWO_CHARS.get(c + c2)
        if current_token is not None:
            c3 = self._nextc()
            current_token3 = _THREE_CHARS.get(c + c2 + c3)
            if current_token3 is not None:
                current_token = current_token3
            else:
                self._backup(c3)
            return self._token(current_token, self.start, self.cur)
        self._backup(c2)

        # Keep track of parentheses nesting level
        if c == '(' or c == '[' or c == '{':
            if self.level >= _MAXLEVEL:
                return self._syntaxerror("too many nested parentheses")
            self.parenstack[self.level] = c
            self.parenlinenostack[self.level] = self.lineno
            self.level += 1
            if inside_fstring:
                current_tok.curly_bracket_depth += 1
        elif c == ')' or c == ']' or c == '}':
            if (inside_fstring and not current_tok.curly_bracket_depth
                    and c == '}'):
                return self._syntaxerror(
                    "%s-string: single '}' is not allowed"
                    % current_tok.prefix())
            if not extra and not self.level:
                return self._syntaxerror("unmatched '%s'" % c)
            if self.level > 0:
                self.level -= 1
                opening = self.parenstack[self.level]
                if not ((opening == '(' and c == ')')
                        or (opening == '[' and c == ']')
                        or (opening == '{' and c == '}')):
                    # If the opening bracket belongs to an f-string's
                    # expression part and the closing one does not match,
                    # report an unmatched bracket in the f-string.
                    if inside_fstring and opening == '{':
                        previous_bracket = current_tok.curly_bracket_depth - 1
                        if (previous_bracket
                                == current_tok.curly_bracket_expr_start_depth):
                            return self._syntaxerror(
                                "%s-string: unmatched '%s'"
                                % (current_tok.prefix(), c))
                    if extra:
                        pass    # Allow other mismatched brackets.
                    elif self.parenlinenostack[self.level] != self.lineno:
                        return self._syntaxerror(
                            "closing parenthesis '%s' does not match "
                            "opening parenthesis '%s' on line %d"
                            % (c, opening, self.parenlinenostack[self.level]))
                    else:
                        return self._syntaxerror(
                            "closing parenthesis '%s' does not match "
                            "opening parenthesis '%s'" % (c, opening))
            if inside_fstring:
                current_tok.curly_bracket_depth -= 1
                if current_tok.curly_bracket_depth < 0:
                    return self._syntaxerror(
                        "%s-string: unmatched '%s'"
                        % (current_tok.prefix(), c))
                if (c == '}' and current_tok.curly_bracket_depth
                        == current_tok.curly_bracket_expr_start_depth):
                    current_tok.curly_bracket_expr_start_depth -= 1
                    current_tok.kind = _FSTRING_MODE
                    current_tok.in_format_spec = 0
                    current_tok.in_debug = 0

        if not c.isprintable():
            return self._syntaxerror(
                "invalid non-printable character U+%04X" % ord(c))

        if (c == '=' and current_tok.curly_bracket_depth
                - current_tok.curly_bracket_expr_start_depth == 1):
            current_tok.in_debug = 1

        # Punctuation character
        return self._token(_ONE_CHAR.get(c, OP), self.start, self.cur)

    def _number(self, c):
        if c == '0':
            # Hex, octal or binary -- maybe.
            c = self._nextc()
            if c == 'x' or c == 'X':
                # Hex
                c = self._nextc()
                while True:
                    if c == '_':
                        c = self._nextc()
                    if c not in _HEXDIGITS:
                        self._backup(c)
                        return self._syntaxerror(
                            "invalid hexadecimal literal")
                    c = self._nextc()
                    while c in _HEXDIGITS:
                        c = self._nextc()
                    if c != '_':
                        break
                if not self._verify_end_of_number(c, "hexadecimal"):
                    return ERRORTOKEN
            elif c == 'o' or c == 'O':
                # Octal
                c = self._nextc()
                while True:
                    if c == '_':
                        c = self._nextc()
                    if c not in _OCTDIGITS:
                        if _is_digit(c):
                            return self._syntaxerror(
                                "invalid digit '%s' in octal literal" % c)
                        else:
                            self._backup(c)
                            return self._syntaxerror("invalid octal literal")
                    c = self._nextc()
                    while c in _OCTDIGITS:
                        c = self._nextc()
                    if c != '_':
                        break
                if _is_digit(c):
                    return self._syntaxerror(
                        "invalid digit '%s' in octal literal" % c)
                if not self._verify_end_of_number(c, "octal"):
                    return ERRORTOKEN
            elif c == 'b' or c == 'B':
                # Binary
                c = self._nextc()
                while True:
                    if c == '_':
                        c = self._nextc()
                    if c != '0' and c != '1':
                        if _is_digit(c):
                            return self._syntaxerror(
                                "invalid digit '%s' in binary literal" % c)
                        else:
                            self._backup(c)
                            return self._syntaxerror(
                                "invalid binary literal")
                    c = self._nextc()
                    while c == '0' or c == '1':
                        c = self._nextc()
                    if c != '_':
                        break
                if _is_digit(c):
                    return self._syntaxerror(
                        "invalid digit '%s' in binary literal" % c)
                if not self._verify_end_of_number(c, "binary"):
                    return ERRORTOKEN
            else:
                nonzero = 0
                # Maybe old-style octal; in any case allow '0' as a
                # literal.
                while True:
                    if c == '_':
                        c = self._nextc()
                        if not _is_digit(c):
                            self._backup(c)
                            return self._syntaxerror(
                                "invalid decimal literal")
                    if c != '0':
                        break
                    c = self._nextc()
                zeros_end = self.cur
                if _is_digit(c):
                    nonzero = 1
                    c = self._decimal_tail()
                    if c is None:
                        return ERRORTOKEN
                if c == '.':
                    c = self._nextc()
                    return self._number_tail(c, 0)
                elif c == 'e' or c == 'E':
                    return self._number_tail(c, 1)
                elif c == 'j' or c == 'J':
                    return self._number_tail(c, 2)
                elif nonzero and not self._extra:
                    # Old-style octal: now disallowed.
                    self._backup(c)
                    return self._syntaxerror_known_range(
                        self._byte_col(self.start) + 1,
                        self._byte_col(zeros_end),
                        "leading zeros in decimal integer "
                        "literals are not permitted; "
                        "use an 0o prefix for octal integers")
                if not self._verify_end_of_number(c, "decimal"):
                    return ERRORTOKEN
        else:
            # Decimal
            c = self._decimal_tail()
            if c is None:
                return ERRORTOKEN
            if c == '.':
                c = self._nextc()
                return self._number_tail(c, 0)
            return self._number_tail(c, 3)
        self._backup(c)
        return self._token(NUMBER, self.start, self.cur)

    def _number_tail(self, c, stage):
        # The end of a decimal number, entered at the C code's labels:
        # stage 0 at 'fraction', 1 at 'exponent', 2 at 'imaginary', and 3
        # after the integer part (where an exponent or 'j' may follow).
        if stage == 0:
            # Fraction
            if _is_digit(c):
                c = self._decimal_tail()
                if c is None:
                    return ERRORTOKEN
            stage = 3
        if stage == 3:
            if c == 'e' or c == 'E':
                stage = 1
            elif c == 'j' or c == 'J':
                stage = 2
            else:
                if not self._verify_end_of_number(c, "decimal"):
                    return ERRORTOKEN
                self._backup(c)
                return self._token(NUMBER, self.start, self.cur)
        if stage == 1:
            # Exponent part
            e = c
            c = self._nextc()
            if c == '+' or c == '-':
                c = self._nextc()
                if not _is_digit(c):
                    self._backup(c)
                    return self._syntaxerror("invalid decimal literal")
            elif not _is_digit(c):
                self._backup(c)
                if not self._verify_end_of_number(e, "decimal"):
                    return ERRORTOKEN
                self._backup(e)
                return self._token(NUMBER, self.start, self.cur)
            c = self._decimal_tail()
            if c is None:
                return ERRORTOKEN
            if c == 'j' or c == 'J':
                stage = 2
            else:
                if not self._verify_end_of_number(c, "decimal"):
                    return ERRORTOKEN
                self._backup(c)
                return self._token(NUMBER, self.start, self.cur)
        # Imaginary part
        c = self._nextc()
        if not self._verify_end_of_number(c, "imaginary"):
            return ERRORTOKEN
        self._backup(c)
        return self._token(NUMBER, self.start, self.cur)

    def _fstring_start(self, c):
        quote = c
        quote_size = 1
        self.first_lineno = self.lineno
        self.multi_line_start = self.line_start

        # Find the quote size and start of string
        after_quote = self._nextc()
        if after_quote == quote:
            after_after_quote = self._nextc()
            if after_after_quote == quote:
                quote_size = 3
            else:
                self._backup(after_after_quote)
                self._backup(after_quote)
        if after_quote != quote:
            self._backup(after_quote)

        p_start = self.start
        p_end = self.cur
        if self.mode_index + 1 >= _MAXFSTRINGLEVEL:
            return self._syntaxerror("too many nested f-strings or t-strings")
        mode = _Mode()
        mode.kind = _FSTRING_MODE
        mode.quote = quote
        mode.quote_size = quote_size
        mode.start = self.start
        mode.multi_line_start = self.line_start
        mode.first_line = self.lineno
        first = self._at(self.start)
        second = self._at(self.start + 1)
        string_kind = _FSTRING
        if first == 't' or first == 'T':
            mode.raw = 1 if second in ('r', 'R') else 0
            string_kind = _TSTRING
        elif first == 'f' or first == 'F':
            mode.raw = 1 if second in ('r', 'R') else 0
        else:
            mode.raw = 1
            if second == 't' or second == 'T':
                string_kind = _TSTRING
        mode.string_kind = string_kind
        mode.curly_bracket_depth = 0
        mode.curly_bracket_expr_start_depth = -1
        self.mode_index += 1
        if self.mode_index < len(self.modes):
            self.modes[self.mode_index] = mode
        else:
            self.modes.append(mode)
        typ = TSTRING_START if string_kind == _TSTRING else FSTRING_START
        return self._token(typ, p_start, p_end)

    def _string(self, c):
        quote = c
        quote_size = 1
        end_quote_size = 0
        has_escaped_quote = 0

        self.first_lineno = self.lineno
        self.multi_line_start = self.line_start

        # Find the quote size and start of string
        c = self._nextc()
        if c == quote:
            c = self._nextc()
            if c == quote:
                quote_size = 3
            else:
                end_quote_size = 1      # empty string found
        if c != quote:
            self._backup(c)

        # Get rest of string
        run = _STRING_RUN[quote, quote_size]
        while end_quote_size != quote_size:
            j = run.match(self.buf, self.cur - self.base).end() + self.base
            if j != self.cur:
                self.cur = j
                end_quote_size = 0
            c = self._nextc()
            if self.done == _E_ERROR:
                return ERRORTOKEN
            if self.done == _E_DECODE:
                break
            if c == _EOF or (quote_size == 1 and c == '\n'):
                # Report the error from the initial quote character.
                self._collapse()
                self.cur = self.start + 1
                self.line_start = self.multi_line_start
                start = self.lineno
                self.lineno = self.first_lineno

                if self.mode_index > 0:
                    # Inside an f-string, a quote that matches the
                    # f-string's own means a missing '}'.
                    the_current_tok = self.modes[self.mode_index]
                    if (the_current_tok.quote == quote
                            and the_current_tok.quote_size == quote_size):
                        return self._syntaxerror(
                            "%s-string: expecting '}'"
                            % the_current_tok.prefix())

                if quote_size == 3:
                    self._syntaxerror(
                        "unterminated triple-quoted string literal"
                        " (detected at line %d)" % start)
                    if c != '\n':
                        self.done = _E_EOFS
                    return ERRORTOKEN
                else:
                    if has_escaped_quote:
                        self._syntaxerror(
                            "unterminated string literal (detected at line "
                            "%d); perhaps you escaped the end quote?" % start)
                    else:
                        self._syntaxerror(
                            "unterminated string literal (detected at line "
                            "%d)" % start)
                    if c != '\n':
                        self.done = _E_EOLS
                    return ERRORTOKEN
            if c == quote:
                end_quote_size += 1
            else:
                end_quote_size = 0
                if c == '\\':
                    c = self._nextc()     # skip escaped char
                    if c == quote:
                        has_escaped_quote = 1
                    if c == '\r':
                        c = self._nextc()

        return self._token(STRING, self.start, self.cur)

    def _get_fstring_mode(self, current_tok):
        # tok_get_fstring_mode
        end_quote_size = 0
        unicode_escape = 0

        self.start = self.cur
        self.first_lineno = self.lineno

        # If we start with a bracket, defer to the normal mode: there is
        # nothing to tokenize before it.
        start_char = self._nextc()
        if start_char == '{':
            peek1 = self._nextc()
            self._backup(peek1)
            self._backup(start_char)
            if peek1 != '{':
                current_tok.curly_bracket_expr_start_depth += 1
                if (current_tok.curly_bracket_expr_start_depth
                        >= _MAX_EXPR_NESTING):
                    return self._syntaxerror(
                        "%s-string: expressions nested too deeply"
                        % current_tok.prefix())
                self.modes[self.mode_index].kind = _REGULAR_MODE
                return self._get_normal_mode(current_tok)
        else:
            self._backup(start_char)

        # Check if we are at the end of the string
        quote = current_tok.quote
        quote_size = current_tok.quote_size
        at_end = True
        for i in range(quote_size):
            q = self._nextc()
            if q != quote:
                self._backup(q)
                at_end = False
                break
        if at_end:
            p_start = self.start
            p_end = self.cur
            self.mode_index -= 1
            typ = (TSTRING_END if current_tok.string_kind == _TSTRING
                   else FSTRING_END)
            return self._token(typ, p_start, p_end)

        # f_string_middle:
        middle = (TSTRING_MIDDLE if current_tok.string_kind == _TSTRING
                  else FSTRING_MIDDLE)
        self.multi_line_start = self.line_start
        run = _FSTRING_RUN[quote, quote_size]
        while end_quote_size != quote_size:
            j = run.match(self.buf, self.cur - self.base).end() + self.base
            if j != self.cur:
                self.cur = j
                end_quote_size = 0
            c = self._nextc()
            if self.done == _E_ERROR or self.done == _E_DECODE:
                return ERRORTOKEN
            in_format_spec = (current_tok.in_format_spec
                              and current_tok.curly_bracket_expr_start_depth
                              >= 0)

            if c == _EOF or (quote_size == 1 and c == '\n'):
                if self.decoding_erred:
                    return ERRORTOKEN

                # In a format spec, a newline ends the format spec and
                # returns to the regular mode.
                if in_format_spec and c == '\n':
                    if quote_size == 1:
                        p = current_tok.prefix()
                        return self._syntaxerror(
                            "%s-string: newlines are not allowed in format "
                            "specifiers for single quoted %s-strings"
                            % (p, p))
                    self._backup(c)
                    self.modes[self.mode_index].kind = _REGULAR_MODE
                    current_tok.in_format_spec = 0
                    return self._token(middle, self.start, self.cur)

                # Report the error from the initial quote character.
                self._collapse()
                self.cur = current_tok.start + 1
                self.line_start = current_tok.multi_line_start
                start = self.lineno
                the_current_tok = self.modes[self.mode_index]
                self.lineno = the_current_tok.first_line

                if quote_size == 3:
                    self._syntaxerror(
                        "unterminated triple-quoted %s-string literal"
                        " (detected at line %d)"
                        % (the_current_tok.prefix(), start))
                    if c != '\n':
                        self.done = _E_EOFS
                    return ERRORTOKEN
                else:
                    return self._syntaxerror(
                        "unterminated %s-string literal (detected at"
                        " line %d)" % (the_current_tok.prefix(), start))

            if c == quote:
                end_quote_size += 1
                continue
            else:
                end_quote_size = 0

            if c == '{':
                peek = self._nextc()
                if peek != '{' or in_format_spec:
                    self._backup(peek)
                    self._backup(c)
                    current_tok.curly_bracket_expr_start_depth += 1
                    if (current_tok.curly_bracket_expr_start_depth
                            >= _MAX_EXPR_NESTING):
                        return self._syntaxerror(
                            "%s-string: expressions nested too deeply"
                            % current_tok.prefix())
                    self.modes[self.mode_index].kind = _REGULAR_MODE
                    current_tok.in_format_spec = 0
                    return self._token(middle, self.start, self.cur)
                return self._token(middle, self.start, self.cur - 1)
            elif c == '}':
                if unicode_escape:
                    return self._token(middle, self.start, self.cur)
                peek = self._nextc()
                # Format specs cannot use double braces, so '}}' is an
                # escape only outside them and at the top level.
                if (peek == '}' and not in_format_spec
                        and current_tok.curly_bracket_depth == 0):
                    return self._token(middle, self.start, self.cur - 1)
                self._backup(peek)
                self._backup(c)
                self.modes[self.mode_index].kind = _REGULAR_MODE
                current_tok.in_format_spec = 0
                return self._token(middle, self.start, self.cur)
            elif c == '\\':
                peek = self._nextc()
                if peek == '\r':
                    peek = self._nextc()
                # A backslash right before a brace: give the brace back to
                # the loop.
                if peek == '{' or peek == '}':
                    if not current_tok.raw:
                        if self._warn_invalid_escape_sequence(peek):
                            return ERRORTOKEN
                    self._backup(peek)
                    continue
                if not current_tok.raw:
                    if peek == 'N':
                        # Named unicode escapes (\N{BULLET})
                        peek = self._nextc()
                        if peek == '{':
                            unicode_escape = 1
                        else:
                            self._backup(peek)

        # Back up the closing quotes, to emit a final middle now and the
        # quotes as the end token next time.
        for i in range(quote_size):
            self._backup(quote)
        return self._token(middle, self.start, self.cur)
