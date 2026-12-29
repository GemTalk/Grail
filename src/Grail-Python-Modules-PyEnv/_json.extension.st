Extension { #name : '_json' }

{ #category : 'Grail-Public' }
_json >> _decode: scanner _: s [
	"Grail's own: JSONDecoder.decode(s) for the decoder whose scan_once is
	scanner, in one call: the same value, or the same JSONDecodeError.
	json.loads(s) with every argument at its default calls it; the Python
	steps of decode() cost Grail far more than the parse of a small
	document (json/__init__.py)."

	(scanner @env0:isKindOf: PyJsonScanner) ifFalse: [
		^ TypeError ___signal___: '_decode() argument 1 must be _json.Scanner, not '
			@env0:, scanner ___pyTypeNameForError___].
	(PyJsonParse @env0:isStr: s) ifFalse: [
		^ TypeError ___signal___: 'first argument must be a string, not '
			@env0:, s ___pyTypeNameForError___].
	^ (PyJsonParse @env0:on: s scanner: scanner) @env0:decodeDocument

]

{ #category : 'Grail-Public' }
_json >> _encode: encoder _: obj [
	"Grail's own: encoder(obj, 0)'s one chunk, the str itself, which is what
	JSONEncoder.encode(obj) answers when iterencode() makes encoder.
	json.dumps(obj) with every argument at its default calls it; the Python
	steps of encode() and iterencode() cost Grail far more than encoding a
	small document (json/__init__.py)."

	(encoder @env0:isKindOf: PyJsonEncoder) ifFalse: [
		^ TypeError ___signal___: '_encode() argument 1 must be _json.Encoder, not '
			@env0:, encoder ___pyTypeNameForError___].
	^ (PyJsonEncode @env0:on: encoder) @env0:encode: obj level: 0

]

{ #category : 'Grail-Public' }
_json >> encode_basestring_ascii: s [
	"encode_basestring_ascii(s) -> str: s as a JSON string literal, with every
	character outside printable ASCII escaped (ascii_escape_unicode)."

	^ PyJsonEncode @env0:quoted: s ascii: true

]

{ #category : 'Grail-Public' }
_json >> encode_basestring: s [
	"encode_basestring(s) -> str: s as a JSON string literal, escaping only the
	quote, the backslash and the control characters (escape_unicode)."

	^ PyJsonEncode @env0:quoted: s ascii: false

]

{ #category : 'Grail-Initialization' }
_json >> initialize [
	"make_scanner and make_encoder are TYPES in CPython (_json.Scanner and
	_json.Encoder), so they are module attributes holding the classes, as
	struct's Struct is."

	self @env0:at: #make_scanner put: PyJsonScanner.
	self @env0:at: #make_encoder put: PyJsonEncoder

]

{ #category : 'Grail-Public' }
_json >> scanstring: s _: end [
	^ self scanstring: s _: end _: true

]

{ #category : 'Grail-Public' }
_json >> scanstring: s _: end _: strict [
	"scanstring(string, end, strict=True, /) -> (str, end): the JSON string
	literal whose opening quote is just before index end, decoded, and the
	index just after its closing quote (scanstring_unicode)."

	| index truth |
	index := PyJsonEncoder @env0:ssize: end ___asIndex___.
	truth := strict ___isTruthy___.
	(PyJsonParse @env0:isStr: s) ifFalse: [
		^ TypeError ___signal___: 'first argument must be a string, not '
			@env0:, s ___pyTypeNameForError___].
	^ (PyJsonParse @env0:on: s strict: truth) @env0:scanStringAt: index

]
