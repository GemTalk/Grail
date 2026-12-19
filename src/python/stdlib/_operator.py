# GRAIL: the _operator module.  In CPython it is the C module operator.py
# takes its functions from (``from _operator import *'' at its end), plus
# _compare_digest, which hmac.py imports as hmac.compare_digest.  Grail's
# operator is pure Python, so here the dependency runs the other way: this
# module re-exports operator's names, and adds _compare_digest, written in
# Python after Modules/_operator.c.
#
# test_operator builds its "C" variant with
# import_fresh_module('operator', fresh=['_operator']), which answers None
# while _operator cannot be imported, so those classes used to skip.  They now
# run, against the same pure-Python functions as the "Python" variant.

from operator import *


def _buffer_or_none(obj):
    # A str has no buffer protocol in CPython, whatever Grail's memoryview
    # would make of it.
    if isinstance(obj, str):
        return None
    try:
        return memoryview(obj)
    except TypeError:
        return None


def _compare_digest(a, b, /):
    """Return 'a == b'.

    This function uses an approach designed to prevent
    timing analysis, making it appropriate for cryptography.

    a and b must both be of the same type: either str (ASCII only),
    or any bytes-like object.

    Note: If a and b are of different lengths, or if an error occurs,
    a timing attack could theoretically reveal information about the
    types and lengths of a and b--but not their values.
    """
    if isinstance(a, str) and isinstance(b, str):
        if not (a.isascii() and b.isascii()):
            raise TypeError("comparing strings with non-ASCII characters is "
                            "not supported")
        a = a.encode('ascii')
        b = b.encode('ascii')
    else:
        # As the C code asks: the combination is refused only when NEITHER
        # side has the buffer protocol; otherwise each side is asked for its
        # buffer, so a str beside bytes is "a bytes-like object is required".
        # The C code asks with PyBUF_SIMPLE, which reads a C-contiguous
        # memoryview of any shape as its flat bytes, as tobytes() does.
        view_a = _buffer_or_none(a)
        view_b = _buffer_or_none(b)
        if view_a is None and view_b is None:
            raise TypeError("unsupported operand types(s) or combination of "
                            "types: '%s' and '%s'"
                            % (type(a).__name__, type(b).__name__))
        for obj, view in ((a, view_a), (b, view_b)):
            if view is None:
                raise TypeError("a bytes-like object is required, not '%s'"
                                % type(obj).__name__)
        a = view_a.tobytes()
        b = view_b.tobytes()
    # _tscmp: the loop runs over b's length whatever a is, and a length
    # mismatch compares b with itself, so the time does not depend on where
    # the inputs first differ.
    if len(a) == len(b):
        left = a
        result = 0
    else:
        left = b
        result = 1
    for x, y in zip(left, b):
        result |= x ^ y
    return result == 0
