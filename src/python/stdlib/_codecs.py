# The `_codecs` accelerator module.
#
# In CPython this is a C extension holding (a) the interpreter's codec
# REGISTRY -- register/lookup/encode/decode plus the error-handler table --
# and (b) the low-level per-codec entry points (``utf_8_decode`` and friends)
# that the modules in the ``encodings`` package wire into their CodecInfo.
# ``codecs.py`` is a thin pure-Python layer over it (``from _codecs import *``).
#
# Grail keeps that split, because the ``encodings/*.py`` modules are written
# the way CPython writes them -- ``encode = codecs.utf_8_encode``,
# ``_buffer_decode = codecs.utf_8_decode`` -- and that only reads well if the
# entry points really live below ``codecs``.  Everything here is pure Python
# on top of Grail's ``str.encode`` / ``bytes.decode``, which are the actual
# Smalltalk codecs (see str.gs ``encode:_:`` and Bytes.gs ``decode:``).
#
# Two callers predate the registry and must keep working unchanged:
#
#   * pickle names ``_codecs.encode`` as the reconstructor for bytes under
#     protocols 0-2, which have no bytes opcode: b'abc' pickles as
#     ``_codecs.encode('abc', 'latin1')``.  Both directions need the module
#     under this exact name, and the call must stay cheap -- it must not drag
#     the whole ``encodings`` package in on every unpickle.  So encode/decode
#     try the direct str/bytes method first and only consult the registry if
#     that raises LookupError.
#
#   * werkzeug.urls calls ``codecs.register_error`` at import time.

# ---------------------------------------------------------------- registry

_search_path = []
# GRAIL: session-local, as re's caches are (see _grail_session).  CPython's
# registry cache is process memory.  A plain dict here is MUTATED, not
# rebound, so on a deployed _codecs a lookup wrote the committed dict, and a
# commit stored the CodecInfo -- and through it the codec module's classes,
# still reachable after that module's deployment was taken back (#1731).
from _grail_session import SessionDict as _GrailSessionDict
_registry_cache = _GrailSessionDict("_codecs._registry_cache")
_bootstrapped = False


def normalizestring(encoding):
    """The name a search function is handed, measured against CPython 3.14.

    Every run of characters that is neither alphanumeric nor a dot collapses
    to ONE underscore, leading and trailing runs vanish, and the result is
    lowercased -- so 'UTF-8', 'utf--8' and '  utf 8  ' all arrive as 'utf_8',
    which is why the alias table in ``encodings`` is keyed that way.

    Worth pinning rather than guessing: the older documented behaviour was
    only ' ' -> '-' plus lowercasing, and a search function written against
    that never matches its own name.  ``codecs.lookup('grail-test-upper')``
    reaches a custom search function as 'grail_test_upper'."""
    if isinstance(encoding, bytes):
        encoding = encoding.decode('ascii')
    if not isinstance(encoding, str):
        raise TypeError('encoding must be a string')
    chars = []
    punct = False
    for c in encoding:
        # ASCII alphanumerics only: CPython normalizes the UTF-8 BYTES with
        # Py_ISALNUM, so a non-ASCII letter is punctuation like any other --
        # 'aaa\xe9\u20ac-8' reaches a search function as 'aaa_8'
        # (test_codecs test_codecs_lookup).  str.isalnum() kept the \xe9.
        if (c.isascii() and c.isalnum()) or c == '.':
            if punct and chars:
                chars.append('_')
            chars.append(c)
            punct = False
        else:
            punct = True
    return ''.join(chars).lower()


def _bootstrap():
    """Import ``encodings`` once, on the first lookup.

    CPython does this from C at interpreter start-up.  Doing it lazily keeps
    ``import codecs`` (and therefore ``import pickle``) from pulling the whole
    ``encodings`` package in, and it breaks the import cycle: ``encodings``
    imports ``codecs``, which imports this module."""
    global _bootstrapped
    if _bootstrapped:
        return
    _bootstrapped = True
    try:
        __import__('encodings')
    except ImportError:
        # No encodings package: lookup() then just reports unknown encoding,
        # which is what the pre-registry stub did for every name.
        pass


def register(search_function):
    """Register a codec search function.

    It is called with a normalized encoding name and returns a CodecInfo
    (or None if it does not know the name)."""
    if not callable(search_function):
        raise TypeError('argument must be callable')
    _search_path.append(search_function)


def unregister(search_function):
    """Remove a codec search function and flush the lookup cache."""
    if search_function in _search_path:
        _search_path.remove(search_function)
        _registry_cache.clear()


def lookup(encoding):
    """Look up a codec by name, answering its CodecInfo.

    Raises LookupError if no registered search function claims the name --
    which is the contract werkzeug's CharsetAccept already relies on."""
    if isinstance(encoding, str):
        # CPython converts the name to UTF-8 before it normalizes it, so a
        # lone surrogate raises UnicodeEncodeError and a NUL ValueError, in
        # that order.  _pyio's TextIOWrapper leans on both
        # (test_io PyTextIOWrapperTest.test_constructor).  Only a non-ASCII
        # name can hold a surrogate, so the common lookup skips the encode.
        if not encoding.isascii():
            encoding.encode('utf-8')
        if '\0' in encoding:
            raise ValueError('embedded null character')
    norm = normalizestring(encoding)
    entry = _registry_cache.get(norm)
    if entry is not None:
        return entry
    _bootstrap()
    for search in _search_path:
        entry = search(norm)
        if entry is not None:
            if not isinstance(entry, tuple) or len(entry) < 4:
                raise TypeError('codec search functions must return '
                                '4-tuples or CodecInfo objects')
            _registry_cache[norm] = entry
            return entry
    raise LookupError('unknown encoding: ' + str(encoding))


def _forget_codec(encoding):
    """Drop one cached codec (CPython exposes this for test support)."""
    _registry_cache.pop(normalizestring(encoding), None)


def _note_codec_failure(exc, operation, encoding):
    """Attach CPython's codec-failure note to exc, as wrap_codec_error does.

    The text is Python/codecs.c's ``%s with %R codec failed``, which
    test_codecs reads back as ``exc.__notes__[0]``.  Guarded, because the
    note must never replace the exception it is describing: add_note is
    absent on a non-BaseException, and a note is a convenience either way.

    The registry paths here need their own copy because they call the codec
    directly; the str.encode / bytes.decode routes are noted in Smalltalk,
    at importlib's ___codecRoundTrip___."""
    try:
        exc.add_note("{} with {!r} codec failed".format(operation, encoding))
    except Exception:
        pass


def _call_codec(info, operation, encoding, obj, errors):
    """Call a registry codec and note the encoding on failure.

    The codec function is taken BY POSITION, as Python/codecs.c's
    _PyCodec_EncoderTuple does: a search function may answer any 4-tuple,
    and only a CodecInfo has the ``encode''/``decode'' names.  And the call
    must answer an (output, consumed) pair, refused in CPython's words --
    the decoder's without the space (:426-431, :470-475) -- and with no
    codec note, which CPython adds only when the codec itself raises."""
    encoding_ = operation == 'encoding'
    try:
        result = info[0 if encoding_ else 1](obj, errors)
    except Exception as exc:
        _note_codec_failure(exc, operation, encoding)
        raise
    if not isinstance(result, tuple) or len(result) != 2:
        raise TypeError('encoder must return a tuple (object, integer)' if encoding_
                        else 'decoder must return a tuple (object,integer)')
    return result[0]


def encode(obj, encoding='utf-8', errors='strict'):
    """codecs.encode(obj, encoding, errors): the codec's encoder, whatever it
    answers.

    THROUGH THE REGISTRY, always, as CPython's _PyCodec_Encode is -- and
    with no type check on either side: codecs.encode is the documented way
    to reach a codec with arbitrary types, where str.encode applies the text
    model.  It used to shortcut a str through str.encode, and then catch a
    TypeError to retry without ``errors'' -- which, once str.encode refused a
    codec answering str, turned CPython's result into a LookupError from the
    retry.  A name the registry does not know still falls back to the
    built-in methods, for any encoding only the Smalltalk side implements."""
    try:
        info = lookup(encoding)
    except LookupError:
        if isinstance(obj, str):
            return obj.encode(encoding, errors)
        raise
    return _call_codec(info, 'encoding', encoding, obj, errors)


def decode(obj, encoding='utf-8', errors='strict'):
    """codecs.decode(obj, encoding, errors): the mirror of encode -- through
    the registry for every input, so a memoryview or any other object reaches
    the codec (TransformCodecTest test_buffer_api_usage), with the built-in
    bytes.decode as the fallback for a name the registry does not know."""
    try:
        info = lookup(encoding)
    except LookupError:
        if isinstance(obj, (bytes, bytearray)):
            return obj.decode(encoding, errors)
        raise
    return _call_codec(info, 'decoding', encoding, obj, errors)


# ----------------------------------------------------------- error handlers

_error_registry = {}


def register_error(name, handler):
    """Register a Unicode error-handling callback under ``name``.

    The handler is called with a UnicodeEncodeError / UnicodeDecodeError and
    answers a ``(replacement, resume_index)`` pair.  Grail's Smalltalk-side
    str.encode / bytes.decode honour only the built-in policy names, so a
    handler registered here fires for the pure-Python codecs in this module
    (charmap, and the escape codecs) rather than for every encode in the
    system -- but the registration call itself has always had to succeed, for
    werkzeug.urls to import at all."""
    if not callable(handler):
        raise TypeError('handler must be callable')
    _error_registry[name] = handler


def lookup_error(name):
    """Symmetric companion to register_error -- answers the registered
    handler or raises LookupError per CPython."""
    handler = _error_registry.get(name)
    if handler is None:
        raise LookupError('unknown error handler name ' + repr(name))
    return handler


# The handlers _unregister_error refuses: codecs_builtin_error_handlers in
# CPython's Python/codecs.c:22-26.
_builtin_error_handlers = (
    'strict', 'ignore', 'replace',
    'xmlcharrefreplace', 'backslashreplace', 'namereplace',
    'surrogatepass', 'surrogateescape',
)


def _unregister_error(errors, /):
    """Un-register the specified error handler for the error handling `errors'.

Only custom error handlers can be un-registered. An exception is raised
if the error handling is a built-in one (e.g., 'strict'), or if an error
occurs.

Otherwise, this returns True if a custom handler has been successfully
un-registered, and False if no custom handler for the specified error
handling exists."""
    # _codecs__unregister_error_impl and _PyCodec_UnregisterError
    # (Modules/_codecsmodule.c:985-1007, Python/codecs.c:638-650).  The
    # argument is Argument Clinic's ``str'': a str without NUL, refused as
    # _PyArg_BadArgument words it (Python/getargs.c:621-629), None by name.
    if not isinstance(errors, str):
        refused = 'None' if errors is None else type(errors).__name__
        raise TypeError('_unregister_error() argument must be str, not ' + refused)
    if '\x00' in errors:
        raise ValueError('embedded null character')
    if errors in _builtin_error_handlers:
        raise ValueError(
            "cannot un-register built-in error handler '%s'" % errors)
    if errors not in _error_registry:
        return False
    del _error_registry[errors]
    return True


def _make_unicode_error(cls, encoding, obj, start, end, reason):
    """Build a UnicodeEncodeError / UnicodeDecodeError carrying the five
    CPython attributes.  Grail's exception classes keep positional args but do
    not name them, so the attributes are attached here; a handler that reads
    ``exc.object`` / ``exc.start`` therefore works."""
    exc = cls(encoding, obj, start, end, reason)
    try:
        exc.encoding = encoding
        exc.object = obj
        exc.start = start
        exc.end = end
        exc.reason = reason
    except Exception:
        pass
    return exc


def _call_error_handler(errors, exc):
    """Run a registered handler, checking the CPython return contract."""
    result = lookup_error(errors)(exc)
    if not isinstance(result, tuple) or len(result) != 2:
        raise TypeError('error handler must return a 2-tuple')
    return result


# ------------------------------- a registered handler, for str.encode / decode
#
# str.encode and bytes.decode are Smalltalk codecs, and they implement the
# built-in handlers themselves.  Any other name is one codecs.register_error
# registered, and CPython calls it for every error the codec meets, then
# resumes where it says: unicode_encode_call_errorhandler and
# unicode_decode_call_errorhandler_writer (Objects/unicodeobject.c:7327-7376,
# 4544-4637).  The Smalltalk codecs hand such a name here, for the codecs
# they implement natively.  A codec written in Python calls
# _call_error_handler itself.

_ENCODE_ANSWER = 'encoding error handler must return (str/bytes, int) tuple'
_DECODE_ANSWER = 'decoding error handler must return (str, int) tuple'
_SSIZE_LIMIT = 2 ** 63


class _Encoder:
    """One of the codecs str.encode implements, as its CPython encoder meets
    an error: unicode_encode_ucs1 for ascii and latin-1 (unicodeobject.c),
    utf8_encoder (Objects/stringlib/codecs.h) and _PyUnicode_EncodeUTF16 /
    _PyUnicode_EncodeUTF32 (unicodeobject.c:6129-6260, 6446-6600)."""

    def __init__(self, name, codec, limit, collects, bom, unit):
        self.name = name            # the codec an error names
        self.codec = codec          # the codec each run is encoded with
        self.limit = limit          # the first code point it cannot encode
        self.collects = collects    # one error spans a run of them
        self.bom = bom
        self.unit = unit            # the bytes a code unit takes

    def cannot_encode(self, point):
        if self.limit is None:
            return 0xD800 <= point <= 0xDFFF
        return point >= self.limit

    def reason(self):
        if self.limit is None:
            return 'surrogates not allowed'
        return 'ordinal not in range(%d)' % self.limit

    def encodes_in_replacement(self, point):
        """Whether a str replacement may hold point: what this codec
        encodes, and only ASCII for the UTFs."""
        if self.limit is None:
            return point < 128
        return point < self.limit

    def replacement_bytes(self, replacement, text, start, end):
        """The bytes a handler's replacement puts in the output.  Bytes are
        taken as they are, in whole code units; a str only if every
        character of it may be in one.  Anything else raises the error the
        handler was called for."""
        if isinstance(replacement, bytes):
            if len(replacement) % self.unit:
                raise UnicodeEncodeError(self.name, text, start, end, self.reason())
            return replacement
        for char in replacement:
            if not self.encodes_in_replacement(ord(char)):
                raise UnicodeEncodeError(self.name, text, start, end, self.reason())
        return replacement.encode(self.codec)


class _Latin9Encoder(_Encoder):
    """iso-8859-15, which CPython encodes with its charmap codec
    (Lib/encodings/iso8859_15.py, and charmap_encoding_error in
    unicodeobject.c): latin-1 with eight of its characters replaced by
    eight others, an error naming 'charmap'."""

    REPLACED = frozenset((0xA4, 0xA6, 0xA8, 0xB4, 0xB8, 0xBC, 0xBD, 0xBE))
    ADDED = frozenset((0x20AC, 0x160, 0x161, 0x17D, 0x17E, 0x152, 0x153, 0x178))

    def cannot_encode(self, point):
        if point < 256:
            return point in self.REPLACED
        return point not in self.ADDED

    def reason(self):
        return 'character maps to <undefined>'

    def encodes_in_replacement(self, point):
        return not self.cannot_encode(point)


_ASCII_ENCODER = _Encoder('ascii', 'ascii', 128, True, b'', 1)
_LATIN_1_ENCODER = _Encoder('latin-1', 'latin-1', 256, True, b'', 1)
_UTF_8_ENCODER = _Encoder('utf-8', 'utf-8', None, True, b'', 1)
_UTF_16_LE_ENCODER = _Encoder('utf-16-le', 'utf-16-le', None, False, b'', 2)
_UTF_16_BE_ENCODER = _Encoder('utf-16-be', 'utf-16-be', None, False, b'', 2)
_UTF_32_LE_ENCODER = _Encoder('utf-32-le', 'utf-32-le', None, False, b'', 4)
_UTF_32_BE_ENCODER = _Encoder('utf-32-be', 'utf-32-be', None, False, b'', 4)
_LATIN_9_ENCODER = _Latin9Encoder('charmap', 'iso-8859-15', None, True, b'', 1)

_ENCODERS = {
    'ascii': _ASCII_ENCODER, 'us-ascii': _ASCII_ENCODER,
    'latin-1': _LATIN_1_ENCODER, 'latin1': _LATIN_1_ENCODER,
    'iso-8859-1': _LATIN_1_ENCODER, 'iso8859-1': _LATIN_1_ENCODER,
    'utf-8': _UTF_8_ENCODER, 'utf8': _UTF_8_ENCODER,
    # The byte order a BOM announces is the machine's, little-endian on
    # every machine Grail runs on, as str.encode writes it.
    'utf-16': _Encoder('utf-16', 'utf-16-le', None, False, b'\xff\xfe', 2),
    'utf-16-le': _UTF_16_LE_ENCODER, 'utf-16le': _UTF_16_LE_ENCODER,
    'utf-16-be': _UTF_16_BE_ENCODER, 'utf-16be': _UTF_16_BE_ENCODER,
    'utf-32': _Encoder('utf-32', 'utf-32-le', None, False, b'\xff\xfe\x00\x00', 4),
    'utf-32-le': _UTF_32_LE_ENCODER, 'utf-32le': _UTF_32_LE_ENCODER,
    'utf-32-be': _UTF_32_BE_ENCODER, 'utf-32be': _UTF_32_BE_ENCODER,
    'iso-8859-15': _LATIN_9_ENCODER, 'iso8859-15': _LATIN_9_ENCODER,
    'latin-9': _LATIN_9_ENCODER, 'latin9': _LATIN_9_ENCODER, 'l9': _LATIN_9_ENCODER,
}

# The codecs bytes.decode implements that can fail; latin-1 cannot.
_DECODERS = frozenset((
    'ascii', 'us-ascii', 'utf-8', 'utf8',
    'utf-16', 'utf-16-le', 'utf-16le', 'utf-16-be', 'utf-16be',
    'utf-32', 'utf-32-le', 'utf-32le', 'utf-32-be', 'utf-32be',
    'unicode-escape', 'raw-unicode-escape',
))


def _codec_key(encoding):
    return encoding.lower().replace('_', '-')


def _handler_position(position):
    """A handler's position as PyArg_ParseTuple's ``n'' takes it: what
    __index__ answers, in a Py_ssize_t (Python/getargs.c)."""
    import operator
    position = operator.index(position)
    if not -_SSIZE_LIMIT <= position < _SSIZE_LIMIT:
        raise OverflowError('Python int too large to convert to C ssize_t')
    return position


def _resume_position(position, size):
    """Where the codec resumes: a negative position counts from the end, and
    one outside the input is refused."""
    if position < 0:
        position = size + position
    if not 0 <= position <= size:
        raise IndexError('position %d from error handler out of bounds' % position)
    return position


def _encode_answer(answer, size):
    """(replacement, resume position) from what an encode handler answered:
    a 2-tuple whose position converts first, then a str or bytes
    replacement."""
    if not isinstance(answer, tuple) or len(answer) != 2:
        raise TypeError(_ENCODE_ANSWER)
    replacement, position = answer
    position = _handler_position(position)
    if not isinstance(replacement, (str, bytes)):
        raise TypeError(_ENCODE_ANSWER)
    return replacement, _resume_position(position, size)


def _decode_answer(answer):
    """(replacement, position) from what a decode handler answered: a
    2-tuple of a str and a position."""
    if not isinstance(answer, tuple) or len(answer) != 2 or not isinstance(answer[0], str):
        raise TypeError(_DECODE_ANSWER)
    return answer[0], _handler_position(answer[1])


def _decoded_object(exc):
    """The input a decode goes on in once a handler has returned: what
    exc.object holds then, which must be bytes."""
    source = exc.object
    if not isinstance(source, bytes):
        raise TypeError("UnicodeError 'object' attribute must be a bytes")
    return source


def _encode_calling_handler(text, encoding, errors):
    """text encoded by str.encode's own ``encoding'', calling the handler
    registered as ``errors'' for each error, or None for a codec str.encode
    does not implement.  The handler is looked up at the first error, as
    CPython looks it up."""
    encoder = _ENCODERS.get(_codec_key(encoding))
    if encoder is None:
        return None
    try:
        return encoder.bom + text.encode(encoder.codec)
    except UnicodeEncodeError:
        pass
    points = [ord(char) for char in text]
    size = len(points)
    out = [encoder.bom]
    handler = None
    pos = 0
    while pos < size:
        start = pos
        while start < size and not encoder.cannot_encode(points[start]):
            start += 1
        if start > pos:
            out.append(text[pos:start].encode(encoder.codec))
        if start == size:
            break
        end = start + 1
        if encoder.collects:
            while end < size and encoder.cannot_encode(points[end]):
                end += 1
        if handler is None:
            handler = lookup_error(errors)
        replacement, pos = _encode_answer(
            handler(UnicodeEncodeError(encoder.name, text, start, end, encoder.reason())), size)
        out.append(encoder.replacement_bytes(replacement, text, start, end))
    return b''.join(out)


def _decoding_start(encoding, data):
    """(the codec that decodes data past its BOM, where that begins).  The
    BOM is read once: a decode resumed after an error is not the start of a
    stream."""
    if encoding == 'utf-16':
        if data[:2] == b'\xfe\xff':
            return ('utf-16-be', 2)
        return ('utf-16-le', 2 if data[:2] == b'\xff\xfe' else 0)
    if encoding == 'utf-32':
        if data[:4] == b'\x00\x00\xfe\xff':
            return ('utf-32-be', 4)
        return ('utf-32-le', 4 if data[:4] == b'\xff\xfe\x00\x00' else 0)
    return (encoding, 0)


def _decoded_up_to_error(chunk, codec):
    """(what chunk decodes to before its first error, that error as
    (encoding, start, end, reason) or None).

    A decoder may report a later error first -- Grail's utf-32 reports
    truncated data before an earlier code point out of range -- so what
    precedes the error is decoded again until it decodes."""
    error_found = None
    stop = len(chunk)
    while True:
        try:
            return (chunk[:stop].decode(codec), error_found)
        except UnicodeDecodeError as error:
            if error.start is None or error.end is None:
                raise
            error_found = (error.encoding, error.start, error.end, error.reason)
            stop = error.start


def _decode_calling_handler(data, encoding, errors):
    """data decoded by bytes.decode's own ``encoding'', calling the handler
    registered as ``errors'' for each error, or None for a codec bytes.decode
    does not implement."""
    key = _codec_key(encoding)
    if key not in _DECODERS:
        return None
    return _decoding_with_handler(data, key, errors)[0]


def _decoding_with_handler(data, key, errors):
    """(data decoded by the codec ``key'' names, calling the handler
    registered as ``errors'' for each error, the stretches of input it
    decoded, in order).

    Each error is found by decoding the rest strictly, which reports where
    it is and why.  The handler may replace exc.object: the decode goes on
    in what it holds then, as CPython's does -- which is why the stretches
    are answered too, for the escape codecs to warn about what was really
    decoded."""
    source = bytes(data)
    try:
        return (source.decode(key), [source])
    except UnicodeDecodeError:
        pass
    codec, pos = _decoding_start(key, source)
    out = []
    decoded = []
    handler = None
    while True:
        text, error = _decoded_up_to_error(source[pos:], codec)
        out.append(text)
        if error is None:
            decoded.append(source[pos:])
            break
        decoded.append(source[pos:pos + error[1]])
        name, start, end, reason = error
        start, end = pos + start, pos + end
        if handler is None:
            handler = lookup_error(errors)
        exc = UnicodeDecodeError(name, source, start, end, reason)
        replacement, position = _decode_answer(handler(exc))
        source = _decoded_object(exc)
        out.append(replacement)
        pos = _resume_position(position, len(source))
    return (''.join(out), decoded)


# ------------------------------------------------------- charmap primitives
#
# webencodings builds its "replacement" and "x-user-defined" codecs entirely
# out of these three, so they are the reason ``import webencodings`` works.

def charmap_build(decoding_table):
    """Invert a 256-character decoding table into an encoding map.

    Keyed by CODE POINT, as CPython's EncodingMap is: charmap_encode looks a
    character up by ``ord``, and it is handed maps from two sources that must
    agree -- this one, and ``codecs.make_encoding_map``, which the dict-built
    codecs (cp437, cp850, ...) use and which has always been keyed by int.
    Keying this one by CHARACTER made those codecs unable to encode even
    ``'a'`` ("character maps to <undefined>").  A plain dict stands in for the
    opaque EncodingMap; nothing does anything with one but hand it back."""
    encoding_map = {}
    for index in range(len(decoding_table)):
        point = ord(decoding_table[index])
        if point != 0xFFFE and point not in encoding_map:
            encoding_map[point] = index
    return encoding_map


def _charmap_lookup_decode(mapping, byte):
    """What mapping says byte decodes to: a str, or None for undefined.

    CPython's rules (PyUnicode_DecodeCharmap).  A STR table is indexed, and
    U+FFFE or a short table means undefined.  Anything else is a mapping from
    the byte to an int code point, a str (of any length, including empty),
    or None; a LookupError means undefined too."""
    if isinstance(mapping, str):
        if byte >= len(mapping):
            return None
        char = mapping[byte]
        return None if char == '\ufffe' else char
    try:
        item = mapping[byte]
    except LookupError:
        return None
    if item is None:
        return None
    if isinstance(item, int):
        if not 0 <= item <= 0x10FFFF:
            raise TypeError('character mapping must be in range(0x110000)')
        if item == 0xFFFE:
            return None
        return chr(item)
    if isinstance(item, str):
        return None if item == '\ufffe' else item
    raise TypeError('character mapping must return integer, None or str')


def charmap_decode(input, errors='strict', mapping=None):
    """Decode bytes through a mapping, answering (str, consumed)."""
    if errors is None:
        errors = 'strict'
    data = _as_bytes(input)
    if mapping is None:
        return (data.decode('latin-1'), len(data))
    out = []
    index = 0
    length = len(data)
    while index < length:
        char = _charmap_lookup_decode(mapping, data[index])
        if char is None:
            exc = _make_unicode_error(
                UnicodeDecodeError, 'charmap', data, index, index + 1,
                'character maps to <undefined>')
            replacement, index = _handle_decode_error(errors, exc, data, index)
            out.append(replacement)
            continue
        out.append(char)
        index += 1
    return (''.join(out), length)


def _charmap_lookup_encode(mapping, char):
    """The bytes mapping gives char, or None for undefined.

    Looked up by ``ord`` (see charmap_build).  An int must fit in a byte; a
    bytes value is used as is; None or a LookupError means undefined."""
    try:
        item = mapping[ord(char)]
    except LookupError:
        return None
    if item is None:
        return None
    if isinstance(item, int):
        if not 0 <= item <= 255:
            raise TypeError('character mapping must be in range(256)')
        return bytes((item,))
    if isinstance(item, (bytes, bytearray)):
        return bytes(item)
    raise TypeError('character mapping must return integer, bytes or None, '
                    'not %s' % type(item).__name__)


def _charmap_encode_replacement(mapping, replacement, exc):
    """Push an error handler's str replacement back through the map.

    CPython does this for every policy, built-in or registered: ``'replace'``
    means the map's ``'?'``, which is NOT byte 0x3F in EBCDIC (cp037 has it at
    0x6F), and a replacement the map cannot encode re-raises the original
    error rather than being smuggled through as ASCII."""
    out = bytearray()
    for char in replacement:
        encoded = _charmap_lookup_encode(mapping, char)
        if encoded is None:
            raise exc
        out.extend(encoded)
    return bytes(out)


def charmap_encode(input, errors='strict', mapping=None):
    """Encode a str through an encoding map, answering (bytes, consumed)."""
    if errors is None:
        errors = 'strict'
    text = str(input)
    if mapping is None:
        return (text.encode('latin-1', errors), len(text))
    out = bytearray()
    index = 0
    length = len(text)
    while index < length:
        char = text[index]
        encoded = _charmap_lookup_encode(mapping, char)
        if encoded is not None:
            out.extend(encoded)
            index += 1
            continue
        # A RUN of unencodable characters is one error, as in CPython: a
        # handler sees start..end over all of it.
        end = index + 1
        while end < length and _charmap_lookup_encode(mapping, text[end]) is None:
            end += 1
        exc = _make_unicode_error(
            UnicodeEncodeError, 'charmap', text, index, end,
            'character maps to <undefined>')
        if errors == 'strict':
            raise exc
        if errors == 'ignore':
            index = end
            continue
        if errors == 'replace':
            out.extend(_charmap_encode_replacement(mapping, '?' * (end - index), exc))
            index = end
            continue
        if errors == 'backslashreplace':
            out.extend(_charmap_encode_replacement(
                mapping, ''.join(_backslash_escape(c) for c in text[index:end]), exc))
            index = end
            continue
        if errors == 'xmlcharrefreplace':
            out.extend(_charmap_encode_replacement(
                mapping, ''.join('&#%d;' % ord(c) for c in text[index:end]), exc))
            index = end
            continue
        replacement, position = _call_error_handler(errors, exc)
        if position < 0:
            position = length + position
        if isinstance(replacement, (bytes, bytearray)):
            out.extend(replacement)
        else:
            out.extend(_charmap_encode_replacement(mapping, str(replacement), exc))
        index = position
    return (bytes(out), length)


def _surrogate_escape_char(byte):
    """One undecodable byte as PEP 383's U+DC00+byte, or None below 0x80.

    ``chr(0xDC00 + byte)`` is the obvious spelling, and Grail's chr()
    refuses it on purpose: a lone surrogate is not something a GemStone
    Unicode string can hold, and the deliberate ValueError makes that a
    catchable failure instead of an uncatchable one during string
    construction.  Grail DOES have a representation for it, and the one
    path that already builds one is reachable from here -- decoding the
    byte as ascii under this very policy.

    None below 0x80, because CPython escapes only 0x80..0xFF: a codec
    hole below that raises rather than escapes.  The callers turn None
    back into the original exception, which is the whole difference
    between "this policy does not apply" and "this policy silently
    invented a character"."""
    if byte < 0x80:
        return None
    return bytes([byte]).decode('ascii', 'surrogateescape')


def _handle_decode_error(errors, exc, data, index):
    """Apply a decode error policy, answering (replacement_str, next_index)."""
    if errors == 'strict':
        raise exc
    if errors == 'ignore':
        return ('', index + 1)
    if errors == 'replace':
        return ('\ufffd', index + 1)
    if errors == 'backslashreplace':
        return ('\\x%02x' % data[index], index + 1)
    if errors == 'surrogateescape':
        escaped = _surrogate_escape_char(data[index])
        if escaped is None:
            raise exc
        return (escaped, index + 1)
    replacement, position = _call_error_handler(errors, exc)
    if position < 0:
        position = len(data) + position
    return (replacement, position)


def _handle_encode_error(errors, exc, text, index):
    """Apply an encode error policy, answering (replacement_bytes, next)."""
    char = text[index]
    if errors == 'strict':
        raise exc
    if errors == 'ignore':
        return (b'', index + 1)
    if errors == 'replace':
        return (b'?', index + 1)
    if errors == 'backslashreplace':
        return (_backslash_escape(char).encode('ascii'), index + 1)
    if errors == 'xmlcharrefreplace':
        return (('&#%d;' % ord(char)).encode('ascii'), index + 1)
    replacement, position = _call_error_handler(errors, exc)
    if position < 0:
        position = len(text) + position
    if isinstance(replacement, bytes):
        return (replacement, position)
    return (str(replacement).encode('ascii', 'strict'), position)


def _backslash_escape(char):
    """One character as its Python \\x / \\u / \\U escape."""
    point = ord(char)
    if point < 0x100:
        return '\\x%02x' % point
    if point < 0x10000:
        return '\\u%04x' % point
    return '\\U%08x' % point


# ------------------------------------------------- per-codec entry points
#
# Each answers CPython's ``(result, consumed)`` pair.  ``consumed`` is what
# makes an incremental decoder possible: with ``final=False`` a decoder stops
# short of a trailing byte sequence that is incomplete rather than invalid,
# reports how much it used, and the caller re-feeds the remainder next time.

def _as_bytes(data):
    """A decoder's input as bytes, refusing anything without the buffer
    protocol.

    ``bytes(data)`` was the spelling, and it ACCEPTS an int -- forty-two zero
    bytes for ``utf_8_decode(42)`` -- and would build bytes out of an
    iterable of ints too, so every decoder turned CPython's TypeError into
    plausible-looking output (test_codecs test_bad_decode_args, 76 codecs).
    memoryview() is the buffer-protocol test, as in readbuffer_encode.

    A bytes SUBCLASS is copied too: the decoders below call .decode() on what
    this answers, and on a subclass that is the subclass's own decode(), which
    CPython's C codecs never call (#1393)."""
    if type(data) is bytes:
        return data
    if isinstance(data, (bytes, bytearray, memoryview)):
        return bytes(data)
    if isinstance(data, (str, int)):
        view = None
    else:
        try:
            view = memoryview(data)
        except TypeError:
            view = None
    if view is None:
        raise TypeError("a bytes-like object is required, not '%s'"
                        % type(data).__name__)
    return bytes(view)


def _as_escape_input(data):
    """The unicode-escape decoders' input: bytes-like, or a str taken as its
    UTF-8 encoding, which is what CPython's ``s*`` argument does.  Only these
    two decoders accept a str (test_codecs TypesTest test_unicode_escape)."""
    if isinstance(data, str):
        return data.encode('utf-8')
    return _as_bytes(data)


def utf_8_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('utf-8', errors), len(text))


def _utf8_second_byte_range(lead, errors='strict'):
    """The (low, high) a well-formed sequence allows after this lead byte,
    or None for a byte that cannot start a multi-byte sequence at all.

    Under ``surrogatepass`` an ED lead also admits A0..BF: that is an encoded
    surrogate, which the policy decodes, so ``ED A0'' is a sequence still
    waiting for its last byte rather than an invalid one
    (test_incremental_surrogatepass feeds ED A0 80 a byte at a time)."""
    if 0xC2 <= lead <= 0xDF:
        return (0x80, 0xBF)
    if lead == 0xE0:
        return (0xA0, 0xBF)
    if lead == 0xED:
        return (0x80, 0xBF if errors == 'surrogatepass' else 0x9F)
    if 0xE1 <= lead <= 0xEF:
        return (0x80, 0xBF)
    if lead == 0xF0:
        return (0x90, 0xBF)
    if 0xF1 <= lead <= 0xF3:
        return (0x80, 0xBF)
    if lead == 0xF4:
        return (0x80, 0x8F)
    return None


def _utf8_incomplete_tail(data, errors='strict'):
    """Length of a trailing byte run that is a TRUNCATED (not invalid) UTF-8
    sequence, so an incremental decoder can hold it back for the next chunk.

    A malformed run answers 0: an invalid sequence must reach the strict
    decoder and raise, not be silently withheld forever.

    TRUNCATED means every byte present could still begin a well-formed
    sequence -- CPython's rule, and the one test_codecs test_incremental_errors
    checks with final=False.  Looking only at the lead byte's length
    withheld ``C0`` (never a lead), ``E0 80`` (an overlong), ``ED A0`` (a
    surrogate), ``F0 8F`` and ``F4 90`` (out of range) as if more input could
    rescue them, so the decoder waited instead of raising."""
    length = len(data)
    index = length - 1
    limit = length - 4
    if limit < 0:
        limit = 0
    while index >= limit:
        byte = data[index]
        if byte < 0x80:
            return 0
        if byte >= 0xC0:
            if byte >= 0xF0:
                need = 4
            elif byte >= 0xE0:
                need = 3
            else:
                need = 2
            have = length - index
            if have >= need:
                return 0
            bounds = _utf8_second_byte_range(byte, errors)
            if bounds is None:
                return 0
            if have >= 2 and not bounds[0] <= data[index + 1] <= bounds[1]:
                return 0
            for k in range(index + 2, length):
                if not 0x80 <= data[k] <= 0xBF:
                    return 0
            return have
        index -= 1
    return 0


def utf_8_decode(input, errors='strict', final=False):
    data = _as_bytes(input)
    if not final:
        tail = _utf8_incomplete_tail(data, errors)
        if tail:
            data = data[:len(data) - tail]
    return (data.decode('utf-8', errors), len(data))


def latin_1_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('latin-1', errors), len(text))


def latin_1_decode(input, errors='strict', final=False):
    data = _as_bytes(input)
    return (data.decode('latin-1', errors), len(data))


def ascii_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('ascii', errors), len(text))


def ascii_decode(input, errors='strict', final=False):
    data = _as_bytes(input)
    return (data.decode('ascii', errors), len(data))


def _utf16_incomplete_tail(data, byteorder):
    """Trailing bytes an incremental UTF-16 decoder must hold back: an odd
    byte, and a lone high surrogate whose partner is in the next chunk."""
    length = len(data)
    tail = length % 2
    body = length - tail
    if body >= 2:
        if byteorder < 0:
            unit = data[body - 2] | (data[body - 1] << 8)
        else:
            unit = (data[body - 2] << 8) | data[body - 1]
        if 0xD800 <= unit <= 0xDBFF:
            tail += 2
    return tail


def utf_16_le_decode(input, errors='strict', final=False):
    data = _as_bytes(input)
    if not final:
        tail = _utf16_incomplete_tail(data, -1)
        if tail:
            data = data[:len(data) - tail]
    return (data.decode('utf-16-le', errors), len(data))


def utf_16_be_decode(input, errors='strict', final=False):
    data = _as_bytes(input)
    if not final:
        tail = _utf16_incomplete_tail(data, 1)
        if tail:
            data = data[:len(data) - tail]
    return (data.decode('utf-16-be', errors), len(data))


def utf_16_le_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('utf-16-le', errors), len(text))


def utf_16_be_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('utf-16-be', errors), len(text))


def utf_16_encode(input, errors='strict', byteorder=0):
    text = str(input)
    if byteorder == 0:
        return (text.encode('utf-16', errors), len(text))
    if byteorder < 0:
        return (text.encode('utf-16-le', errors), len(text))
    return (text.encode('utf-16-be', errors), len(text))


def utf_16_decode(input, errors='strict', final=False):
    result, consumed, _ = utf_16_ex_decode(input, errors, 0, final)
    return (result, consumed)


def utf_16_ex_decode(input, errors='strict', byteorder=0, final=False):
    """UTF-16 with byte-order detection, answering (str, consumed, order).

    ``byteorder`` is 0 "unknown, sniff a BOM", -1 little, 1 big; the answered
    order is what the caller must pass back on the next chunk, which is how
    an incremental decoder keeps the BOM decision across a chunk boundary."""
    data = _as_bytes(input)
    # The ANSWERED order stays 0 when there is no BOM, as CPython's does: the
    # input is still read little-endian, but 0 is how the vendored
    # encodings/utf_16.py incremental decoder and StreamReader learn that the
    # stream had none, and they raise "Stream does not start with BOM" on it
    # (test_codecs UTF16Test test_badbom).  Answering -1 made them accept any
    # two bytes as a little-endian character.
    answered = byteorder
    consumed_bom = 0
    order = byteorder
    if byteorder == 0:
        if len(data) < 2:
            # Too short for a BOM.  With final set the byte is decoded, not
            # refused, so an error handler applies to it: ``replace'' gives
            # U+FFFD and ``ignore'' nothing (test_handlers).
            if final and data:
                result, consumed = utf_16_le_decode(data, errors, final)
                return (result, consumed, 0)
            return ('', 0, 0)
        head = data[0] | (data[1] << 8)
        if head == 0xFEFF:
            order = answered = -1
            data = data[2:]
            consumed_bom = 2
        elif head == 0xFFFE:
            order = answered = 1
            data = data[2:]
            consumed_bom = 2
        else:
            order = -1
    if order < 0:
        result, consumed = utf_16_le_decode(data, errors, final)
    else:
        result, consumed = utf_16_be_decode(data, errors, final)
    return (result, consumed + consumed_bom, answered)


# ------------------------------------------------------------------ UTF-32
#
# Simpler than UTF-16 in the one way that matters: every code point is
# exactly one four-byte unit, so there are no surrogate PAIRS to straddle a
# chunk boundary and the incomplete tail is just ``len % 4``.  What UTF-32
# does share is a byte ORDER, so the same BOM-sniffing dance applies -- see
# utf_32_ex_decode.
#
# The byte maths is DELEGATED to str.encode / bytes.decode, exactly as the
# UTF-16 entry points above delegate, and for a measured reason: doing it
# with a per-character Python loop here cost ~55us a character in Grail --
# 5000 characters took 278ms against utf-16's 1ms -- and timed test_codecs
# out entirely.  What stays here is the part that is cheap because it works
# on whole buffers: BOM detection and the incremental tail.


def _utf32_incomplete_tail(data):
    """Trailing bytes an incremental UTF-32 decoder must hold back.  Only a
    part-unit: unlike UTF-16 there is no surrogate half to wait on."""
    return len(data) % 4


def utf_32_le_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('utf-32-le', errors), len(text))


def utf_32_be_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('utf-32-be', errors), len(text))


def utf_32_le_decode(input, errors='strict', final=False):
    data = _as_bytes(input)
    if not final:
        tail = _utf32_incomplete_tail(data)
        if tail:
            data = data[:len(data) - tail]
    return (data.decode('utf-32-le', errors), len(data))


def utf_32_be_decode(input, errors='strict', final=False):
    data = _as_bytes(input)
    if not final:
        tail = _utf32_incomplete_tail(data)
        if tail:
            data = data[:len(data) - tail]
    return (data.decode('utf-32-be', errors), len(data))


def utf_32_encode(input, errors='strict', byteorder=0):
    """byteorder 0 answers a BOM followed by native order, which is what
    ``s.encode('utf-32')`` gives; -1 and 1 are the bare LE/BE forms."""
    text = str(input)
    if byteorder < 0:
        return (text.encode('utf-32-le', errors), len(text))
    if byteorder > 0:
        return (text.encode('utf-32-be', errors), len(text))
    return (text.encode('utf-32', errors), len(text))


def utf_32_decode(input, errors='strict', final=False):
    result, consumed, _ = utf_32_ex_decode(input, errors, 0, final)
    return (result, consumed)


def utf_32_ex_decode(input, errors='strict', byteorder=0, final=False):
    """UTF-32 with byte-order detection, answering (str, consumed, order).

    Mirrors utf_16_ex_decode: ``byteorder`` is 0 "unknown, sniff a BOM", -1
    little, 1 big, and the answered order is what the caller passes back on
    the next chunk -- which is how an incremental decoder keeps the BOM
    decision across a boundary."""
    import sys

    data = _as_bytes(input)
    # See utf_16_ex_decode for both rules: the answered order stays 0 without
    # a BOM, and a too-short final input is decoded so a handler applies.
    consumed_bom = 0
    native = -1 if sys.byteorder == 'little' else 1
    answered = byteorder
    order = byteorder
    if byteorder == 0:
        if len(data) < 4:
            if final and data:
                decode = utf_32_le_decode if native < 0 else utf_32_be_decode
                result, consumed = decode(data, errors, final)
                return (result, consumed, 0)
            return ('', 0, 0)
        if data[:4] == b'\xff\xfe\x00\x00':
            order = answered = -1
            data = data[4:]
            consumed_bom = 4
        elif data[:4] == b'\x00\x00\xfe\xff':
            order = answered = 1
            data = data[4:]
            consumed_bom = 4
        else:
            order = native
    if order < 0:
        result, consumed = utf_32_le_decode(data, errors, final)
    else:
        result, consumed = utf_32_be_decode(data, errors, final)
    return (result, consumed + consumed_bom, answered)


# ------------------------------------------------------------------- UTF-7
#
# Delegated to str.encode / bytes.decode for the reason the UTF-32 comment
# gives: a per-character Python loop is ~55us a character in Grail, which
# is what timed test_codecs out when utf-32's maths lived here.
#
# UTF-7 has no byte order and no BOM, so unlike the UTF-16/32 families
# there is nothing left for this layer to do beyond the shape of the entry
# points.  The incremental decoder is the interesting case: a shifted run
# has no length prefix, so a chunk may end anywhere inside one, and the
# safe stopping point is the last character that cannot be inside a run.


def utf_7_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('utf-7', errors), len(text))


_UTF7_BASE64 = b'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
_UTF7_VALUE = {c: i for i, c in enumerate(_UTF7_BASE64)}


def _lone_surrogate(point):
    """A one-character str holding the surrogate ``point``.  Grail's chr()
    refuses one on purpose; the surrogatepass decoder is the path that can
    build it (as a PyStrSurrogate)."""
    return bytes((point & 0xFF, point >> 8)).decode('utf-16-le', 'surrogatepass')


def _utf7_error(errors, data, start, end, reason):
    """Apply a decode policy to data[start:end], answering (text, resume,
    the input to resume in).  A registered handler may replace exc.object,
    and the decode goes on in what it holds then, as CPython's does
    (unicode_decode_call_errorhandler_writer, Objects/unicodeobject.c)."""
    exc = _make_unicode_error(UnicodeDecodeError, 'utf7', data, start, end, reason)
    if errors == 'strict':
        raise exc
    if errors == 'ignore':
        return ('', end, data)
    if errors == 'replace':
        return ('\ufffd', end, data)
    if errors == 'backslashreplace':
        return (''.join('\\x%02x' % b for b in data[start:end]), end, data)
    if errors == 'surrogateescape':
        out = []
        for b in data[start:end]:
            escaped = _surrogate_escape_char(b)
            if escaped is None:
                raise exc
            out.append(escaped)
        return (''.join(out), end, data)
    replacement, position = _decode_answer(lookup_error(errors)(exc))
    source = _decoded_object(exc)
    return (replacement, _resume_position(position, len(source)), source)


def utf_7_decode(input, errors='strict', final=False):
    """UTF-7 (RFC 2152), a port of CPython's PyUnicode_DecodeUTF7Stateful.

    A PORT, not an approximation, because what an error handler produces
    depends on the state machine's every detail and test_codecs pins them:
    an error inside a shift spans from its ``+``, output already produced in
    that shift stays, a leftover of six or more bits is a partial character
    and of fewer must be zero padding, a high surrogate is kept as itself
    when the shift ends before its partner, and with final=False an open
    shift is handed back whole (consumed stops at its ``+``).  The old path
    delegated to a strict-only Smalltalk decoder, so ``replace`` raised and
    every error named no position.

    Input with no ``+`` and no high byte is plain ASCII to UTF-7, and is
    decoded as that without the per-byte loop."""
    if errors is None:
        errors = 'strict'
    data = _as_bytes(input)
    if 0x2B not in data and all(b < 0x80 for b in data):
        return (data.decode('ascii'), len(data))
    out = []
    length = len(data)
    in_shift = False
    bits = 0
    buffer = 0
    surrogate = 0
    shift_out_start = 0
    start = 0
    index = 0
    while index < length:
        ch = data[index]
        error = None
        if in_shift:
            if ch in _UTF7_VALUE:
                buffer = (buffer << 6) | _UTF7_VALUE[ch]
                bits += 6
                index += 1
                if bits >= 16:
                    unit = buffer >> (bits - 16)
                    bits -= 16
                    buffer &= (1 << bits) - 1
                    if surrogate:
                        if 0xDC00 <= unit <= 0xDFFF:
                            out.append(chr(0x10000 + ((surrogate - 0xD800) << 10)
                                           + (unit - 0xDC00)))
                            surrogate = 0
                            continue
                        out.append(_lone_surrogate(surrogate))
                        surrogate = 0
                    if 0xD800 <= unit <= 0xDBFF:
                        surrogate = unit
                    elif 0xDC00 <= unit <= 0xDFFF:
                        out.append(_lone_surrogate(unit))
                    else:
                        out.append(chr(unit))
            else:
                in_shift = False
                if bits > 0:
                    if bits >= 6:
                        index += 1
                        error = 'partial character in shift sequence'
                    elif buffer != 0:
                        index += 1
                        error = 'non-zero padding bits in shift sequence'
                if error is None:
                    if surrogate and ch < 0x80 and ch != 0x2B:
                        out.append(_lone_surrogate(surrogate))
                    surrogate = 0
                    if ch == 0x2D:
                        index += 1
        elif ch == 0x2B:
            start = index
            index += 1
            if index < length and data[index] == 0x2D:
                index += 1
                out.append('+')
            elif index < length and data[index] not in _UTF7_VALUE:
                index += 1
                error = 'ill-formed sequence'
            else:
                in_shift = True
                surrogate = 0
                shift_out_start = len(out)
                bits = 0
                buffer = 0
        elif ch < 0x80:
            index += 1
            out.append(chr(ch))
        else:
            start = index
            index += 1
            error = 'unexpected special character'
        if error is not None:
            text, index, data = _utf7_error(errors, data, start, index, error)
            length = len(data)
            out.append(text)
    if in_shift and final:
        in_shift = False
        if surrogate or bits >= 6 or (bits > 0 and buffer != 0):
            text, resume, data = _utf7_error(errors, data, start, length,
                                             'unterminated shift sequence')
            length = len(data)
            out.append(text)
            if resume < length:
                rest, _ = utf_7_decode(data[resume:], errors, final)
                out.append(rest)
    if not final and in_shift:
        del out[shift_out_start:]
        return (''.join(out), start)
    return (''.join(out), length)
# ----------------------------------------------- escape / buffer helpers
#
# CPython exposes these three from _codecs and the stdlib reaches for them
# directly: ``escape_decode`` is what ast.literal_eval and the
# unicode_escape codec are built on, ``escape_encode`` its inverse, and
# ``readbuffer_encode`` the buffer passthrough a codec uses to get bytes
# out of anything supporting the buffer protocol.
#
# All three answer CPython's ``(result, consumed)`` pair, and consumed is
# the length of the INPUT, not of the result -- which for escape_decode
# means the number of source bytes read, four for ``\\x41``.

_ESCAPE_DECODE_SIMPLE = {
    ord('\n'): b'',        # a backslash-newline is a line continuation
    ord('\\'): b'\\',
    ord("'"): b"'",
    ord('"'): b'"',
    ord('a'): b'\a',
    ord('b'): b'\b',
    ord('f'): b'\f',
    ord('n'): b'\n',
    ord('r'): b'\r',
    ord('t'): b'\t',
    ord('v'): b'\v',
}


def _warn_invalid_escape(first, prefix=''):
    """CPython's one DeprecationWarning for an escape decoder's FIRST invalid
    escape: ``first`` is the offending character (a str) or, for an octal
    escape past \\377, its value (an int); None means there was none.

    ONCE per call, about the first, with CPython's wording including the
    trailing sentence -- the bytes decoder's message carries a ``b`` prefix.
    Both decoders used to warn once PER invalid escape, with the sentence
    missing."""
    if first is None:
        return
    import warnings
    if isinstance(first, int):
        text = '%s"\\%o" is an invalid octal escape sequence. ' % (prefix, first)
    else:
        text = '%s"\\%s" is an invalid escape sequence. ' % (prefix, first)
    warnings.warn(text + 'Such sequences will not work in the future. ',
                  DeprecationWarning, stacklevel=3)


_unicode_escape_depth = 0

_UNICODE_ESCAPE_SIMPLE = frozenset(b'\n\\\'"abfnrtv')


def _first_invalid_unicode_escape(data):
    """What the unicode-escape decoder would warn about in data, or None.

    Walks the escapes as the decoder does, stepping over every valid one --
    ``\\x``, ``\\u``, ``\\U`` with their hex digits (a MALFORMED one is an
    error, not a warning, and the scan resumes after its digits as the
    decoder does), ``\\N{...}``, and one to three octal digits -- so a
    backslash inside a valid escape is never mistaken for a new one."""
    length = len(data)
    index = 0
    while index < length:
        if data[index] != 0x5C:
            index += 1
            continue
        if index + 1 >= length:
            return None
        nxt = data[index + 1]
        if nxt in _UNICODE_ESCAPE_SIMPLE:
            index += 2
            continue
        if nxt in (0x78, 0x75, 0x55):          # x u U
            width = {0x78: 2, 0x75: 4, 0x55: 8}[nxt]
            index += 2
            count = 0
            while (count < width and index < length
                   and data[index] in b'0123456789abcdefABCDEF'):
                index += 1
                count += 1
            continue
        if nxt == 0x4E:                        # N{name}
            close = data.find(b'}', index + 2)
            index = length if close < 0 else close + 1
            continue
        if 0x30 <= nxt <= 0x37:
            end = index + 2
            while end < length and end < index + 4 and 0x30 <= data[end] <= 0x37:
                end += 1
            value = int(data[index + 1:end], 8)
            if value > 0o377:
                return value
            index = end
            continue
        return chr(nxt)
    return None


def escape_decode(data, errors='strict'):
    """Interpret Python's byte escapes, answering (bytes, consumed).

    An UNRECOGNISED escape is left alone, backslash and all, with a
    DeprecationWarning -- CPython's wording, because test_codecs matches on
    it: ``"\\q" is an invalid escape sequence``.

    A malformed ``\\x`` is the one hard error, and it honours the errors
    argument: 'strict' raises ValueError, 'ignore' drops the escape, and
    'replace' substitutes a question mark.  ``consumed`` is the length of
    the INPUT throughout."""
    if isinstance(data, str):
        data = data.encode('latin-1')
    elif isinstance(data, (bytes, bytearray, memoryview)):
        data = _as_bytes(data)
    else:
        raise TypeError(
            'escape_decode() argument 1 must be str or bytes-like, not %s'
            % type(data).__name__)
    out = bytearray()
    index = 0
    length = len(data)
    first_invalid = None
    while index < length:
        byte = data[index]
        if byte != 0x5C:            # not a backslash
            out.append(byte)
            index += 1
            continue
        if index + 1 >= length:
            raise ValueError('Trailing \\ in string')
        nxt = data[index + 1]
        simple = _ESCAPE_DECODE_SIMPLE.get(nxt)
        if simple is not None:
            out += simple
            index += 2
            continue
        if nxt == ord('x'):
            digits = data[index + 2:index + 4]
            if len(digits) == 2:
                try:
                    out.append(int(digits, 16))
                    index += 4
                    continue
                except ValueError:
                    pass
            if errors == 'strict':
                raise ValueError(
                    'invalid \\x escape at position %d' % index)
            if errors == 'replace':
                out += b'?'
            elif errors != 'ignore':
                raise ValueError(
                    'decoding error; unknown error handling code: ' + errors)
            # Skip the backslash, the x, and whatever partial digits follow.
            index += 2
            while index < length and data[index] in b'0123456789abcdefABCDEF':
                index += 1
            continue
        if 0x30 <= nxt <= 0x37:     # up to three octal digits
            end = index + 2
            while end < length and end < index + 4 and 0x30 <= data[end] <= 0x37:
                end += 1
            value = int(data[index + 1:end], 8)
            if value > 0o377 and first_invalid is None:
                # Three octal digits can name a value no byte can hold.
                # CPython keeps the low eight bits and deprecates the
                # spelling; the message names the value as WRITTEN.
                first_invalid = value
            out.append(value & 0xFF)
            index = end
            continue
        # Unrecognised: keep the backslash and the character after it, and
        # say so -- CPython deprecated these rather than making them errors.
        if first_invalid is None:
            first_invalid = chr(nxt)
        out.append(byte)
        out.append(nxt)
        index += 2
    _warn_invalid_escape(first_invalid, 'b')
    return (bytes(out), length)


_ESCAPE_ENCODE_MAP = {
    ord('\\'): b'\\\\',
    ord("'"): b"\\'",
    ord('\t'): b'\\t',
    ord('\n'): b'\\n',
    ord('\r'): b'\\r',
}


def escape_encode(data, errors='strict'):
    """The inverse: bytes as their Python escape spelling.

    Only the five CPython escapes, and NOT the double quote -- ``b'a"b'``
    comes back unchanged, which is what repr() of a bytes object does when
    it picks single quotes."""
    # BYTES ONLY, deliberately: CPython's escape_encode refuses a bytearray
    # as well as a str, which is stricter than the buffer protocol its
    # neighbours accept (test_codecs asserts both refusals).
    if not isinstance(data, bytes) or isinstance(data, bytearray):
        raise TypeError(
            'escape_encode() argument 1 must be bytes, not %s'
            % type(data).__name__)
    data = _as_bytes(data)
    out = bytearray()
    for byte in data:
        mapped = _ESCAPE_ENCODE_MAP.get(byte)
        if mapped is not None:
            out += mapped
        elif byte < 0x20 or byte >= 0x7F:
            out += ('\\x%02x' % byte).encode('ascii')
        else:
            out.append(byte)
    return (bytes(out), len(data))


def readbuffer_encode(data, errors='strict'):
    """Anything supporting the buffer protocol as plain bytes.

    An int is NOT such a thing, and refusing it is the point of the type
    check: ``bytes(42)`` would answer forty-two zero bytes rather than
    raise, so the permissive spelling turns CPython's TypeError into
    plausible-looking data."""
    if isinstance(data, str):
        return (data.encode('latin-1'), len(data))
    if not isinstance(data, (bytes, bytearray, memoryview)):
        try:
            memoryview(data)
        except TypeError:
            raise TypeError(
                'readbuffer_encode() argument 1 must be read-only '
                'bytes-like object, not %s' % type(data).__name__)
    out = _as_bytes(data)
    return (out, len(out))


def raw_unicode_escape_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('raw-unicode-escape', errors), len(text))


def _escape_incomplete_tail(data, raw):
    """Bytes at the end of `data` that may still be part of an escape.

    An incremental decoder must hold those back rather than decode them:
    `b'a\\'` fed without `final` is not "a backslash at end of string", it is
    a caller who has not sent the rest yet.  Returns 0 when nothing is
    pending, so the common case costs one scan of the tail.

    WHICH escapes can be incomplete differs between the two codecs, which is
    why `raw` is a parameter rather than a guess:

        b'a\\x'   unicode-escape holds it, raw-unicode-escape does not
        b'a\\u'   both hold it

    -- raw-unicode-escape knows only `\\uXXXX` and `\\UXXXXXXXX`, so its `\\x`
    is an ordinary backslash followed by an ordinary x, already complete.
    Octal escapes and the one-letter ones (`\\t`, `\\n`) are never held: they
    are complete as soon as the backslash has one byte after it.
    """
    n = len(data)
    # \UXXXXXXXX is the longest escape, so nothing further back can be pending.
    for start in range(n - 1, max(-1, n - 11), -1):
        if data[start] != 0x5C:
            continue
        # A backslash preceded by an ODD run of backslashes is itself escaped,
        # so it begins nothing -- b'a\\\\' is a finished escaped backslash.
        preceding = 0
        j = start - 1
        while j >= 0 and data[j] == 0x5C:
            preceding += 1
            j -= 1
        if preceding % 2 == 1:
            continue
        body = data[start + 1:]
        if not body:
            return n - start
        kind = body[0]
        if kind == 0x75:                       # 'u'
            return n - start if len(body) - 1 < 4 else 0
        if kind == 0x55:                       # 'U'
            return n - start if len(body) - 1 < 8 else 0
        if kind == 0x78 and not raw:           # 'x'
            return n - start if len(body) - 1 < 2 else 0
        return 0
    return 0


def raw_unicode_escape_decode(input, errors='strict', final=True):
    data = _as_escape_input(input)
    if not final:
        tail = _escape_incomplete_tail(data, True)
        if tail:
            data = data[:len(data) - tail]
    return (data.decode('raw-unicode-escape', errors), len(data))


def unicode_escape_encode(input, errors='strict'):
    text = str(input)
    return (text.encode('unicode-escape', errors), len(text))


def unicode_escape_decode(input, errors='strict', final=True):
    data = _as_escape_input(input)
    if not final:
        tail = _escape_incomplete_tail(data, False)
        if tail:
            data = data[:len(data) - tail]
    # Decode FIRST: a strict error is raised before any warning, as in
    # CPython, which only warns once the decode has succeeded.
    #
    # Only the OUTERMOST call warns.  bytes.decode with an errors argument
    # consults the codec registry, which for unicode-escape comes straight
    # back here -- so a direct call nests one level and warned twice.
    #
    # A handler codecs.register_error registered may replace the input it is
    # shown, and the warning is about the first invalid escape the decode
    # really met, in what it decoded: _PyUnicode_DecodeUnicodeEscapeInternal2
    # notes it as it goes, and _PyUnicode_DecodeUnicodeEscapeStateful warns
    # (Objects/unicodeobject.c:6635-6882, 6885-6921).  So such a decode is
    # made here, where the stretches it decoded can be seen.
    global _unicode_escape_depth
    _unicode_escape_depth += 1
    try:
        if not isinstance(errors, str) or errors in _builtin_error_handlers:
            result = data.decode('unicode-escape', errors)
            decoded = [data]
        else:
            result, decoded = _decoding_with_handler(data, 'unicode-escape', errors)
    finally:
        _unicode_escape_depth -= 1
    if _unicode_escape_depth == 0:
        _warn_invalid_escape(_first_invalid_escape_in(decoded))
    return (result, len(data))


def _first_invalid_escape_in(stretches):
    """The first invalid escape of the first stretch of input that has one."""
    for stretch in stretches:
        if 0x5C in stretch:
            first = _first_invalid_unicode_escape(stretch)
            if first is not None:
                return first
    return None


def utf_8_sig_encode(input, errors='strict'):
    text = str(input)
    return (b'\xef\xbb\xbf' + text.encode('utf-8', errors), len(text))


def utf_8_sig_decode(input, errors='strict', final=False):
    data = _as_bytes(input)
    if data[:3] == b'\xef\xbb\xbf':
        result, consumed = utf_8_decode(data[3:], errors, final)
        return (result, consumed + 3)
    if len(data) < 3 and b'\xef\xbb\xbf'[:len(data)] == data and not final:
        return ('', 0)
    return utf_8_decode(data, errors, final)


# --------------------------------------------- the built-in error handlers
#
# CPython exposes these as C callables reachable both by name
# (``lookup_error('replace')``) and as module attributes that ``codecs.py``
# re-exports as ``replace_errors`` and friends.  Registering real functions
# here is what makes ``codecs.strict_errors`` -- which is just
# ``lookup_error('strict')`` -- resolvable at ``import codecs`` time.

def _is_error(exc, kinds):
    """Whether exc's real type is one of kinds, as PyObject_TypeCheck asks
    (Python/codecs.c:682-687): isinstance() would take a __class__ that
    only claims one."""
    return issubclass(type(exc), kinds)


def _wrong_exception_type(exc):
    """The TypeError a handler raises for an exception it does not handle
    (wrong_exception_type, Python/codecs.c:675-679), naming its type fully
    qualified, as %T does: without the module for builtins and __main__."""
    kind = type(exc)
    module = getattr(kind, '__module__', None)
    name = kind.__qualname__
    if isinstance(module, str) and module not in ('builtins', '__main__'):
        name = module + '.' + name
    return TypeError("don't know how to handle %s in error callback" % name)


def _unicode_error_params(exc, as_bytes):
    """(object, start, end) of a Unicode error, as _PyUnicodeError_GetParams
    reads them (Objects/exceptions.c:3310-3359): the object must be bytes
    for a decode error and a str for the others, and start and end are the
    attributes, which read clipped to it."""
    obj = getattr(exc, 'object', None)
    if obj is None:
        raise TypeError("UnicodeError 'object' attribute is not set")
    if not isinstance(obj, bytes if as_bytes else str):
        raise TypeError("UnicodeError 'object' attribute must be a %s"
                        % ('bytes' if as_bytes else 'string'))
    return (obj, exc.start, exc.end)


def strict_errors(exc):
    """'strict' -- raise the exception passed (PyCodec_StrictErrors)."""
    if _is_error(exc, BaseException):
        raise exc
    raise TypeError('codec must pass exception instance')


def ignore_errors(exc):
    """'ignore' -- drop the offending run (PyCodec_IgnoreErrors)."""
    if _is_error(exc, (UnicodeEncodeError, UnicodeTranslateError)):
        _obj, _start, end = _unicode_error_params(exc, False)
    elif _is_error(exc, UnicodeDecodeError):
        _obj, _start, end = _unicode_error_params(exc, True)
    else:
        raise _wrong_exception_type(exc)
    return ('', end)


def replace_errors(exc):
    """'replace' -- a '?' for each character an encode could not encode, one
    U+FFFD for the bytes a decode could not decode, and one for each
    character a translation could not translate (PyCodec_ReplaceErrors)."""
    if _is_error(exc, UnicodeEncodeError):
        _obj, start, end = _unicode_error_params(exc, False)
        return ('?' * max(0, end - start), end)
    if _is_error(exc, UnicodeDecodeError):
        _obj, _start, end = _unicode_error_params(exc, True)
        return ('�', end)
    if _is_error(exc, UnicodeTranslateError):
        _obj, start, end = _unicode_error_params(exc, False)
        return ('�' * max(0, end - start), end)
    raise _wrong_exception_type(exc)


def xmlcharrefreplace_errors(exc):
    """'xmlcharrefreplace' -- encode only; &#NNN; per unencodable character
    (PyCodec_XMLCharRefReplaceErrors)."""
    if not _is_error(exc, UnicodeEncodeError):
        raise _wrong_exception_type(exc)
    obj, start, end = _unicode_error_params(exc, False)
    return (''.join(['&#%d;' % ord(ch) for ch in obj[start:end]]), end)


def backslashreplace_errors(exc):
    """'backslashreplace' -- \\xNN / \\uNNNN / \\UNNNNNNNN escapes of the
    characters, or \\xNN of the bytes (PyCodec_BackslashReplaceErrors)."""
    if _is_error(exc, (UnicodeEncodeError, UnicodeTranslateError)):
        obj, start, end = _unicode_error_params(exc, False)
        return (''.join([_backslash_escape(ch) for ch in obj[start:end]]), end)
    if _is_error(exc, UnicodeDecodeError):
        obj, start, end = _unicode_error_params(exc, True)
        return (''.join(['\\x%02x' % byte for byte in obj[start:end]]), end)
    raise _wrong_exception_type(exc)


def namereplace_errors(exc):
    """'namereplace' -- encode only; \\N{NAME} for a character that has a
    name and the backslash escape for one that has not, a lone surrogate
    among them (PyCodec_NameReplaceErrors)."""
    if not _is_error(exc, UnicodeEncodeError):
        raise _wrong_exception_type(exc)
    obj, start, end = _unicode_error_params(exc, False)
    import unicodedata
    out = []
    for ch in obj[start:end]:
        out.append(_character_name_escape(ch, unicodedata))
    return (''.join(out), end)


def _character_name_escape(ch, unicodedata):
    """\\N{NAME} for a character that has a name, its backslash escape for
    one that has not."""
    if 0xD800 <= ord(ch) <= 0xDFFF:
        return _backslash_escape(ch)
    try:
        return '\\N{%s}' % unicodedata.name(ch)
    except ValueError:
        return _backslash_escape(ch)


def surrogateescape_errors(exc):
    """PEP 383 (PyCodec_SurrogateEscapeErrors): an encode turns each
    U+DC80..U+DCFF back into its byte; a decode escapes up to four
    undecodable bytes at a time, each as U+DC00+byte, and refuses an ASCII
    one.  Anything else raises the error it was called for."""
    if _is_error(exc, UnicodeEncodeError):
        obj, start, end = _unicode_error_params(exc, False)
        out = bytearray()
        for ch in obj[start:end]:
            point = ord(ch)
            if not 0xDC80 <= point <= 0xDCFF:
                raise exc
            out.append(point - 0xDC00)
        return (bytes(out), end)
    if _is_error(exc, UnicodeDecodeError):
        obj, start, end = _unicode_error_params(exc, True)
        escaped = []
        for byte in obj[start:min(end, start + 4)]:
            if byte < 0x80:
                break
            escaped.append(_surrogate_escape_char(byte))
        if not escaped:
            raise exc
        return (''.join(escaped), start + len(escaped))
    raise _wrong_exception_type(exc)


def _surrogatepass_codec(exc):
    """(codec, bytes a surrogate takes) for the UTF an error names, as
    get_standard_encoding reads the name (Python/codecs.c:1157-1215), or
    None for any other codec.  A UTF without a byte order is the machine's,
    little-endian on every machine Grail runs on."""
    encoding = exc.encoding
    if not isinstance(encoding, str):
        raise TypeError("UnicodeError 'encoding' attribute must be a string")
    if encoding[:3].lower() != 'utf':
        return None
    rest = encoding[3:]
    if rest[:1] in ('-', '_'):
        rest = rest[1:]
    if rest == '8':
        return ('utf-8', 3)
    for digits, width in (('16', 2), ('32', 4)):
        if rest[:2] != digits:
            continue
        order = rest[2:]
        if order == '':
            return ('utf-%s-le' % digits, width)
        if order[:1] in ('-', '_'):
            order = order[1:]
        if order.lower() in ('be', 'le'):
            return ('utf-%s-%s' % (digits, order.lower()), width)
        return None
    return None


def _surrogate_bytes(point, codec):
    """A surrogate as surrogatepass writes it in codec."""
    if codec == 'utf-8':
        return bytes((0xE0 | (point >> 12), 0x80 | ((point >> 6) & 0x3F), 0x80 | (point & 0x3F)))
    width = 2 if codec.startswith('utf-16') else 4
    return point.to_bytes(width, 'big' if codec.endswith('be') else 'little')


def _surrogate_point(unit, codec):
    """The code point surrogatepass reads from one unit of codec, or 0."""
    if codec == 'utf-8':
        if (unit[0] & 0xF0) == 0xE0 and (unit[1] & 0xC0) == 0x80 and (unit[2] & 0xC0) == 0x80:
            return ((unit[0] & 0x0F) << 12) + ((unit[1] & 0x3F) << 6) + (unit[2] & 0x3F)
        return 0
    return int.from_bytes(unit, 'big' if codec.endswith('be') else 'little')


def surrogatepass_errors(exc):
    """'surrogatepass' (PyCodec_SurrogatePassErrors): a lone surrogate
    passes through a UTF as its code unit would, one at a time when
    decoding.  Anything else raises the error it was called for."""
    if _is_error(exc, UnicodeEncodeError):
        found = _surrogatepass_codec(exc)
        if found is None:
            raise exc
        obj, start, end = _unicode_error_params(exc, False)
        out = []
        for ch in obj[start:end]:
            point = ord(ch)
            if not 0xD800 <= point <= 0xDFFF:
                raise exc
            out.append(_surrogate_bytes(point, found[0]))
        return (b''.join(out), end)
    if _is_error(exc, UnicodeDecodeError):
        found = _surrogatepass_codec(exc)
        if found is None:
            raise exc
        codec, width = found
        obj, start, _end = _unicode_error_params(exc, True)
        point = 0
        if len(obj) - start >= width:
            point = _surrogate_point(obj[start:start + width], codec)
        if not 0xD800 <= point <= 0xDFFF:
            raise exc
        return (_lone_surrogate(point), start + width)
    raise _wrong_exception_type(exc)


register_error('strict', strict_errors)
register_error('ignore', ignore_errors)
register_error('replace', replace_errors)
register_error('xmlcharrefreplace', xmlcharrefreplace_errors)
register_error('backslashreplace', backslashreplace_errors)
register_error('namereplace', namereplace_errors)
register_error('surrogateescape', surrogateescape_errors)
register_error('surrogatepass', surrogatepass_errors)
