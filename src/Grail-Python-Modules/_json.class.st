"Python _json -- the accelerator CPython's json package imports:
scanstring, encode_basestring, encode_basestring_ascii, make_scanner
(PyJsonScanner, CPython's _json.Scanner) and make_encoder (PyJsonEncoder,
_json.Encoder), over Grail's native JSON code (PyJsonParse, PyJsonEncode).

json's decoder.py, scanner.py and encoder.py are CPython's own.  Each does
``from _json import ...'' and falls back to its pure-Python version when that
fails, so with this module json.loads and json.dumps parse and encode here,
and the package's Python is only the layer above (JSONDecoder.decode,
JSONEncoder.encode).  The parser and the encoder follow Modules/_json.c: the
same errors at the same positions, the same notes on an exception raised
while encoding (``when serializing list item 0''), and the same handling of
dict subclasses, int and float subclasses, and lone surrogates.

test.test_json runs its C tests (CTest) against this module and its Python
tests (PyTest) against the pure-Python fallbacks, blocking ``_json'' to get
them."
Class {
	#name : '_json',
	#superclass : 'NativeModule',
	#category : 'Grail-Modules'
}
