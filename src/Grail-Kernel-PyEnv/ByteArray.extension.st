Extension { #name : 'ByteArray' }

{ #category : 'Grail-Type' }
ByteArray class >> ___bufferOperand___: value [
	"Resolve a bytes-like ARGUMENT to a ByteArray, or nil when it is not one.

	The narrower sibling of ___searchOperand___: -- that one also accepts an int
	(a byte needle) and carries a resize check, which is right for find/split and
	wrong for an argument that must be a buffer.

	PEP 688's ``__buffer__'' is the protocol, so this accepts anything that
	implements it rather than naming types.  It exists because making memoryview
	a real type (it used to be an identity stub, so ``memoryview(x)'' WAS x)
	revealed that join and strip had no buffer path at all -- they took bytes or
	nothing, and had simply never been handed anything else."

	(value isKindOf: bytes) ifTrue: [^ value].
	(self ___foreignBufferBytes___: value) @env0:ifNotNil: [:b | ^ b].
	(value ___respondsTo___: #'__buffer__:') ifTrue: [
		^ [self ___exportBuffer___: value]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	^ nil

]

{ #category : 'Grail-Buffer Protocol' }
ByteArray class >> ___bytesOfBuffer___: anObject [
	"The bytes anObject's buffer holds, as CPython's ``y*'' argument converter
	reads them -- bytes itself, or a copy of what a memoryview, an array or any
	other exporter holds -- or CPython's TypeError for an object with none."

	(anObject isKindOf: bytes) ifTrue: [^ anObject].
	"The view is released once its bytes are copied, so an exporter's
	__release_buffer__ runs, as PyBuffer_Release runs it (#2815)."
	^ [| view |
		view := memoryview __new__: anObject.
		[view tobytes] @env0:ensure: [view release]]
		@env0:on: TypeError
		do: [:ex | ex @env0:return: (TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (bytes ___pyTypeNameOf___: anObject) @env0:, ''''))]

]

{ #category : 'Grail-Constructors' }
ByteArray class >> ___coerceByteValue___: obj [
	"Coerce obj to an int in [0, 255] for use as a byte, honoring __index__
	(CPython): an int is used directly; a non-int with __index__ is converted
	(and its exception, e.g. from a raising __index__, propagates unchanged);
	anything else is a TypeError; an out-of-range result is a ValueError."

	| v |
	v := (obj isKindOf: Integer)
		ifTrue: [obj]
		ifFalse: [
			(obj ___hasIndexDunder___)
				ifTrue: [obj __index__]
				ifFalse: [TypeError ___signal___:
					('''' @env0:, obj @env0:class @env0:name @env0:,
					''' object cannot be interpreted as an integer')]].
	(v isKindOf: Integer) ifFalse: [
		TypeError ___signal___: '__index__ returned non-int'].
	((v @env0:< 0) or: [v @env0:> 255]) ifTrue: [
		ValueError ___signal___: 'bytes must be in range(0, 256)'].
	^ v

]

{ #category : 'Grail-Constructors' }
ByteArray class >> ___coerceIndex___: obj [
	"Coerce obj to an integer index, honoring __index__ (which may run Python
	code that mutates the receiver -- callers must re-read the size after).

	Delegates to object>>___asIndex___, the single implementation shared with
	every sequence type; kept as an alias because bytes / bytearray / slice
	call it by this name in a dozen places."

	^ obj ___asIndex___

]

{ #category : 'Grail-Constructors' }
ByteArray class >> ___copyBytesOf___: source [
	"A fresh instance of the RECEIVER class holding source's bytes, in one
	primitive copy: a loop of at:put: cost ~38 ns a byte, 38 ms for a
	megabyte (#2974)."

	| size result |
	size := source @env0:size.
	result := self ___new___: size.
	result @env0:replaceFrom: 1 to: size with: source startingAt: 1.
	^ result

]

{ #category : 'Grail-Constructors' }
ByteArray class >> ___encodeSourceToSelf___: source _: enc _: errs [
	"Encode a string ``source'' to bytes via str>>encode:_: (the single codec
	authority -- utf-8 multi-byte, utf-16, ascii, latin-1, idna,
	unicode_escape, with 'strict'/'ignore' errors), then copy into a fresh
	instance of the RECEIVER class so a bytearray subclass ctor is self-typed."
	| encoded r |
	((source isKindOf: CharacterCollection) or: [source isKindOf: AbstractPyStr]) ifFalse: [
		"A non-str source with a __bytes__ hook still converts through it
		(gh-25766: bytes(StrWithBytes(b'abc'), 'iso8859-15'))."
		TypeError ___signal___: 'encoding without a string argument'].
	(enc isKindOf: CharacterCollection) ifFalse: [
		TypeError ___signal___: ('bytes() argument ''encoding'' must be str, not '
			@env0:, (bytes ___pyTypeNameOf___: enc))].
	(errs isKindOf: CharacterCollection) ifFalse: [
		TypeError ___signal___: ('bytes() argument ''errors'' must be str, not '
			@env0:, (bytes ___pyTypeNameOf___: errs))].
	encoded := source encode: enc _: errs.
	r := self ___new___: encoded @env0:size.
	r @env0:replaceFrom: 1 to: encoded @env0:size with: encoded startingAt: 1.
	^ r

]

{ #category : 'Grail-Type' }
ByteArray class >> ___exportBuffer___: value [
	"``value.__buffer__(0)'' as a ByteArray; its exceptions propagate.

	Grail's own memoryview answers bytes, but a Python class's __buffer__ --
	and pickle.PickleBuffer's -- answers a memoryview, as PEP 688 says.  The
	bytes(x) constructor unwrapped that; ___bufferOperand___: did not, so
	b''.join([obj]) refused every Python-level exporter.  Callers that run
	before MemoryView.gs is filed (Bytearray.gs) come here rather than
	naming memoryview themselves.

	A Python class's own __buffer__ is released as soon as its bytes are
	copied (memoryview class >> ___bytesExportedBy___: says why, #2815); the
	builtin exporters' __buffer__ answers bytes and holds nothing."

	| exported |
	(memoryview ___definesPythonHook___: #'__buffer__:' for: value) ifTrue: [
		^ memoryview ___bytesExportedBy___: value].
	exported := value @env1:__buffer__: 0.
	(exported isKindOf: memoryview) ifTrue: [exported := exported @env1:tobytes].
	(exported isKindOf: bytes) ifTrue: [^ exported].
	^ TypeError ___signal___: '__buffer__ returned non-memoryview object'

]

{ #category : 'Grail-Constructors' }
ByteArray class >> ___foreignBufferBytes___: value [
	"The bytes of a C extension's object that exports a buffer -- cffi's
	``ffi.buffer(p, n)'', a numpy array -- as a ByteArray; nil for anything
	else, a C object with no buffer included.  CPython takes these through
	PyObject_GetBuffer; here C copies them out (CPythonShim>>
	foreignBuffer:mode:index:value:).  argon2's hash_secret_raw answers
	``bytes(ffi.buffer(buf, hash_len))'', which went to the __index__ branch
	of bytes(): '_cffi_backend.buffer' object cannot be interpreted as an
	integer."

	value @env0:___foreignProxy___ @env0:isNil ifTrue: [^ nil].
	^ [(CPythonShim @env0:current) @env0:foreignBuffer: value @env0:___foreignProxy___ @env0:cPtr
			mode: 1 index: 0 value: 0]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray class >> ___hexDigitValue___: code [
	"0..15 for an ASCII hex digit code point (0-9, A-F, a-f), else nil."
	((code @env0:>= 48) and: [code @env0:<= 57]) ifTrue: [^ code @env0:- 48].
	((code @env0:>= 65) and: [code @env0:<= 70]) ifTrue: [^ code @env0:- 55].
	((code @env0:>= 97) and: [code @env0:<= 102]) ifTrue: [^ code @env0:- 87].
	^ nil

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray class >> ___hexSourceCodes___: source [
	"The fromhex() argument as an indexable of codepoints: a str yields its
	characters' code points; a bytes-like buffer yields its byte values.
	Anything else is a TypeError (CPython names the offending type)."

	(source isKindOf: CharacterCollection) ifTrue: [
		^ (1 @env0:to: source @env0:size) @env0:collect: [:i | (source @env0:at: i) @env0:asInteger]].
	(source isKindOf: bytes) ifTrue: [^ source].
	"A non-str bytes-like buffer (array.array, ...): materialize its bytes via
	the bytes CONSTRUCTOR (__new__:, not the size allocator ___new___:)."
	(source ___respondsTo___: #'tobytes') ifTrue: [^ bytes __new__: source].
	TypeError ___signal___: ('fromhex() argument must be str or bytes-like, not '
		@env0:, (source @env1:__class__ @env1:__name__))

]

{ #category : 'Grail-Type' }
ByteArray class >> ___isBytesConversion___: convByte [
	"Is ``convByte'' a conversion character bytes %-formatting accepts?  b and
	r are bytes-only (str has no %b; %r here is an alias for %a), and ``%'' is
	excluded because the caller consumes a literal ``%%'' before asking."

	^ #(98 115 97 114 99 100 105 117 111 120 88 101 69 102 70 103 71)
		@env0:includes: convByte

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray class >> ___isHexWhitespace___: code [
	"ASCII whitespace CPython's fromhex() skips between pairs: TAB, LF, VT, FF,
	CR, and space -- NOT other Unicode whitespace (which is rejected)."
	^ #(9 10 11 12 13 32) @env0:includes: code

]

{ #category : 'Grail-String Operations' }
ByteArray class >> ___isUtf7Base64___: aCodePoint [
	"Is aCodePoint one of modified base64's characters -- a letter, a digit,
	``+'' or ``/'' (IS_BASE64, Objects/unicodeobject.c:4651)?"

	^ (aCodePoint @env0:between: 65 and: 90)
		or: [(aCodePoint @env0:between: 97 and: 122)
		or: [(aCodePoint @env0:between: 48 and: 57)
		or: [aCodePoint @env0:= 43 or: [aCodePoint @env0:= 47]]]]

]

{ #category : 'Grail-Constructors' }
ByteArray class >> ___newZeroed___: count [
	"bytes(n) / bytearray(n) -- n zero bytes, self-typed.  CPython raises
	ValueError for a negative count, OverflowError for a count that does not
	fit a Py_ssize_t, and MemoryError for one that does fit but cannot be
	allocated; without these guards GemStone's ``new:'' signalled an
	uncatchable OutOfRange."

	(count @env0:< 0) ifTrue: [
		ValueError ___signal___: 'negative count'].
	"Beyond sys.maxsize the count does not fit an index at all -- CPython's
	OverflowError."
	(count @env0:> 16r7FFFFFFFFFFFFFFF) ifTrue: [
		OverflowError ___signal___:
			'cannot fit ''int'' into an index-sized integer'].
	"A GemStone byte object cannot approach Py_ssize_t max; anything at that
	scale is the MemoryError CPython raises for the same request."
	(count @env0:> 1073741823) ifTrue: [
		MemoryError ___signal___: 'cannot allocate bytes object'].
	^ self ___new___: count

]

{ #category : 'Grail-String Operations' }
ByteArray class >> ___pyQualifiedTypeNameOf___: value [
	"The name CPython's %T format code gives value's type
	(_PyType_GetFullyQualifiedName, Objects/typeobject.c:1589-1619):
	``module.qualname'' for a class a Python statement made, the qualname
	alone when that module is builtins or __main__, and a built-in's own name
	(``float'', not ``builtins.float'').  It used to answer the bare __name__
	where CPython has the qualname, and kept __main__."

	"``name'' is an instance variable of Class, so a class-side temp cannot
	use that identifier -- hence shortName."
	| shortName cls modName qualName |
	shortName := bytes ___pyTypeNameOf___: value.
	(#('NoneType' 'float' 'bool' 'int' 'bytearray' 'bytes' 'str')
		@env0:includes: shortName) ifTrue: [^ shortName].
	cls := [value @env1:__class__] @env0:on: Error do: [:ex | ex @env0:return: nil].
	cls @env0:isNil ifTrue: [^ shortName].
	qualName := [(cls @env1:__qualname__) @env0:asString]
		@env0:on: AbstractException do: [:ex | ex @env0:return: shortName].
	"ClassDefAst emits a ``__module__'' class-side accessor on every Python
	class, holding the defining module's dotted name string."
	modName := [ | m | m := cls @env1:__module__.
		m @env0:isNil ifTrue: [nil] ifFalse: [m @env0:asString] ]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(modName @env0:isNil or: [modName @env0:isEmpty
		or: [modName @env0:= 'builtins' or: [modName @env0:= '__main__']]])
			ifTrue: [^ qualName].
	^ modName @env0:, '.' @env0:, qualName

]

{ #category : 'Grail-Type' }
ByteArray class >> ___pyTypeNameOf___: value [
	"CPython-facing type name for error messages: a few kernel-backed
	builtins carry a Smalltalk class name (Float, Integer, Unicode7, ...) that
	does not match their Python name, so map those; everything else (complex,
	tuple, user classes) already reports the right __name__."

	(value @env0:== None) ifTrue: [^ 'NoneType'].
	value @env0:___foreignProxy___ @env0:notNil ifTrue: [^ value ___pyTypeNameForError___].
	(value isKindOf: Float) ifTrue: [^ 'float'].
	(value isKindOf: Boolean) ifTrue: [^ 'bool'].
	(value isKindOf: Integer) ifTrue: [^ 'int'].
	(value isKindOf: bytearray) ifTrue: [^ 'bytearray'].
	(value isKindOf: ByteArray) ifTrue: [^ 'bytes'].
	(value isKindOf: CharacterCollection) ifTrue: [^ 'str'].
	^ [value @env1:__class__ ___pyTpName___]
		@env0:on: Error do: [:ex | ex @env0:return: value @env0:class @env0:name @env0:asString]

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray class >> ___utf7FromCodePoints___: points [
	"Encode code points as UTF-7 (RFC 2152).

	Three kinds of character.  A DIRECT one stands for itself: tab, LF, CR,
	and printable ASCII except ``+'' (which introduces a shift), backslash
	and tilde (which RFC 2152 leaves out of the direct set).  A literal
	``+'' is written ``+-''.  Everything else -- controls, non-ASCII, and a
	lone surrogate, which UTF-7 carries rather than refuses -- goes into a
	SHIFTED run: ``+'', then the UTF-16BE code units in modified base64.
	CPython ends a run with ``-'' only where it has to (_PyUnicode_EncodeUTF7,
	Objects/unicodeobject.c:4938): before a base64 character or a ``-'', and
	at the end of the string; any other direct character ends it implicitly.
	And a ``+'' met inside a run is encoded in it, not written ``+-''.  Grail
	wrote the ``-'' always and the ``+'' always as ``+-'', and the corpus
	compares bytes (test_str test_codecs_utf7).

	The run is a BIT accumulator rather than a per-character encode: base64
	takes six bits at a time and a UTF-16 unit gives sixteen, so the two
	realign only every three units.  A supplementary character contributes a
	surrogate PAIR, spelled out here rather than left to the code point.

	Keyed by CODE POINTS rather than defined on the string, because both
	CharacterCollection and PyStrSurrogate need it -- the latter being how
	Grail holds a string containing a lone surrogate, and exactly the case
	UTF-7 must encode instead of refusing."
	| ws alphabet acc accBits inRun flush emit |
	ws := AppendStream @env0:on: ByteArray @env0:new.
	alphabet := 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'.
	acc := 0. accBits := 0. inRun := false.
	emit := [:unit |
		acc := (acc @env0:bitShift: 16) @env0:bitOr: unit.
		accBits := accBits @env0:+ 16.
		[accBits @env0:>= 6] @env0:whileTrue: [
			accBits := accBits @env0:- 6.
			ws @env0:nextPut: (alphabet @env0:at:
				(((acc @env0:bitShift: accBits @env0:negated) @env0:bitAnd: 63)
					@env0:+ 1)) @env0:codePoint]].
	flush := [:next |
		inRun ifTrue: [
			accBits @env0:> 0 ifTrue: [
				ws @env0:nextPut: (alphabet @env0:at:
					(((acc @env0:bitShift: (6 @env0:- accBits)) @env0:bitAnd: 63)
						@env0:+ 1)) @env0:codePoint].
			(next @env0:isNil or: [next @env0:= 45 or: [self ___isUtf7Base64___: next]])
				ifTrue: [ws @env0:nextPut: 45].
			acc := 0. accBits := 0. inRun := false]].
	points @env0:do: [:cp | | direct |
		direct := (cp @env0:= 9 or: [cp @env0:= 10 or: [cp @env0:= 13]])
			or: [cp @env0:>= 32 and: [cp @env0:<= 125
				and: [cp @env0:~= 43 and: [cp @env0:~= 92]]]].
		direct
			ifTrue: [flush @env0:value: cp. ws @env0:nextPut: cp]
			ifFalse: [
				(cp @env0:= 43 and: [inRun @env0:not])
					ifTrue: [ws @env0:nextPut: 43. ws @env0:nextPut: 45]
					ifFalse: [
						inRun ifFalse: [ws @env0:nextPut: 43. inRun := true].
						cp @env0:<= 16rFFFF
							ifTrue: [emit @env0:value: cp]
							ifFalse: [ | v |
								v := cp @env0:- 16r10000.
								emit @env0:value: (16rD800 @env0:+ (v @env0:bitShift: -10)).
								emit @env0:value: (16rDC00 @env0:+ (v @env0:bitAnd: 16r3FF))]]]].
	flush @env0:value: nil.
	^ bytes @env0:withAll: ws @env0:contents

]

{ #category : 'Grail-Introspection' }
ByteArray class >> __doc__ [
	"``bytes.__doc__'' -- CPython's constructor docstring.  Without this the
	class-side lookup reached object>>__doc__ and reported object's docstring
	(classes are objects, so the instance-side method is on the metaclass
	chain).  bytearray overrides it with its own text."

	^ 'bytes(iterable_of_ints) -> bytes
bytes(string, encoding[, errors]) -> bytes
bytes(bytes_or_buffer) -> immutable copy of bytes_or_buffer
bytes(int) -> bytes object of size given by the parameter initialized with null bytes
bytes() -> empty bytes object

Construct an immutable array of bytes from:
  - an iterable yielding integers in range(256)
  - a text string encoded using the specified encoding
  - any object implementing the buffer API.
  - an integer
'

]

{ #category : 'Grail-Python protocol' }
ByteArray class >> __getitem__: index [
	^ TypeError ___signal___: 'type ''bytes'' is not subscriptable'

]

{ #category : 'Grail-Constructors' }
ByteArray class >> __new__ [
	"bytes() — create empty bytes. Receiver is the class."

	^ self ___new___

]

{ #category : 'Grail-Constructors' }
ByteArray class >> __new__: source [
	"bytes(source) — create bytes from various sources. Receiver is
	the class (so subclasses like bytearray instantiate themselves)."

	| sourceClass materialized ba size hook |
	sourceClass := source @env0:class.

	"Fast paths: the kernel classes that can never carry a __bytes__ hook
	(a Python subclass of int / bytes / bytearray has its own class, so it
	falls through to the general path below and IS hook-checked)."

	"If source is an integer, create bytes of that size filled with zeros"
	sourceClass == SmallInteger ifTrue: [
		^ self ___newZeroed___: source
	].
	(sourceClass == ByteArray or: [sourceClass == bytearray]) ifTrue: [
		^ self ___copyBytesOf___: source
	].

	"CPython's bytes_new_impl consults __bytes__ BEFORE the
	str / buffer / int / iterable fallbacks.  A class may also set
	``__bytes__ = None'' to BLOCK the conversion (gh-24731 /
	test_bytes_blocking), which is a TypeError even for a bytes subclass."
	"...but prove the hook ABSENT before asking for it.  A failed
	___pyAttrLoad___: raises AttributeError, and building that exception (its
	frame-locals snapshot above all) was ~94% of a bytes(list) call -- about
	35 of 39 us (#1399) -- for what is by far the commonest answer.  With no
	compiled __bytes__ anywhere in the class chain, and nothing
	___typeDunderMayHold___: can see (a class-body value or ``None'' blocker,
	a store in this session, a secondary base), there is no hook on the type,
	which is the only place CPython looks for one (_PyObject_LookupSpecial).
	That gate is str()'s, bool()'s and format()'s, with the one gap its
	comment names: a class attribute committed by an EARLIER session."
	hook := ((sourceClass @env0:whichClassIncludesSelector: #'__bytes__' environmentId: 1) == nil
			and: [(source @env1:___typeDunderMayHold___: #'__bytes__') @env0:not])
		ifTrue: [nil]
		ifFalse: [
			"A class attribute on the type -- ``C.__bytes__ = f'', a descriptor --
			is the hook as CPython's _PyObject_LookupSpecial finds it: read off the
			TYPE and bound by the descriptor protocol, so a descriptor's __get__
			runs and what it raises propagates, and never through the instance's
			__getattribute__ or __getattr__ (test_descr
			test_special_method_lookup).  ``__bytes__ = None'' reads as absent
			there, and the load below answers the None that blocks."
			(source @env1:___typeDunder___: #'__bytes__')
				@env0:ifNil: [
					[source @env1:___pyAttrLoad___: #'__bytes__']
						@env0:on: AbstractException do: [:ex | ex @env0:return: nil]]
				ifNotNil: [:___v | source @env1:___typeAttrBound___: ___v]].
	"...on the TYPE (#1481): an instance attribute named __bytes__ is not the
	hook, and the ``source __bytes__'' send below would not find it either --
	so a stored one must not route there."
	(hook @env0:notNil and: [(source @env0:dynamicInstVarAt: #'__bytes__') @env0:== hook])
		ifTrue: [
			hook := ((sourceClass @env0:whichClassIncludesSelector: #'__bytes__' environmentId: 1) @env0:notNil
					or: [(source @env1:___typeDunder___: #'__bytes__') @env0:notNil])
				ifTrue: [true]
				ifFalse: [nil]].
	hook @env0:== None ifTrue: [
		TypeError ___signal___: ('cannot convert '''
			@env0:, (bytes ___pyTypeNameOf___: source)
			@env0:, ''' object to bytes')].
	"Consult __bytes__ for a non-bytes-like source, OR for a bytes-like source
	whose class OVERRIDES __bytes__ (gh-24731: a bytes subclass with a custom
	__bytes__ -- e.g. test_bytes' BytesWithBytes -- must use the override, not
	copy its raw content).  A plain bytes/bytearray, or a subclass that only
	inherits the gh-100242 default (owner == ByteArray), still routes to the
	byte-copy path below so ``bytes(bytearray)'' re-types rather than aliasing."
	(hook @env0:notNil and: [(source isKindOf: bytes) @env0:not
		or: [(source @env0:class @env0:whichClassIncludesSelector: #'__bytes__' environmentId: 1)
			@env0:~~ ByteArray]]) ifTrue: [
		| converted |
		"The attribute that was found, for an object whose class has no
		compiled __bytes__ to send: numpy.bytes_'s is bytes' own, read through
		C, and the send was a doesNotUnderstand: no Python except sees."
		converted := (hook @env0:~~ true
				and: [(sourceClass @env0:whichClassIncludesSelector: #'__bytes__' environmentId: 1) == nil])
			ifTrue: [hook @env1:___pyCallValue___: #() kw: nil]
			ifFalse: [source @env1:__bytes__].
		(converted isKindOf: bytes) ifFalse: [
			TypeError ___signal___: ('__bytes__ returned non-bytes (type '
				@env0:, (bytes ___pyTypeNameOf___: converted) @env0:, ')')].
		"CPython returns the hook's object as-is for a plain bytes() call and
		re-types it for a subclass constructor."
		^ (self == ByteArray)
			ifTrue: [converted]
			ifFalse: [self ___copyBytesOf___: converted]].

	"Any other integer (LargePositiveInteger, a bool, ...) is still a count."
	(source isKindOf: Integer) ifTrue: [
		^ self ___newZeroed___: source
	].

	"If source is a string, raise TypeError (need encoding)"
	(source isKindOf: CharacterCollection) ifTrue: [
		TypeError ___signal___: 'string argument without an encoding'
	].

	"If source is any bytes-like object (bytes / bytearray / subclasses --
	all ByteArray, same byte-storage layout), make a copy.  Previously the
	bytearray path fell through to the default empty-bytes branch, which
	silently produced ``bytes(0)`` from any bytearray and broke
	re._compiler._optimize_charset's BIGCHARSET path (``charmap =
	bytes(charmap)`` lost all 256 bytes of the bitmap)."
	(source isKindOf: bytes) ifTrue: [
		^ self ___copyBytesOf___: source
	].

	"PEP 688: a Python class exports a buffer by defining ``__buffer__'', which
	answers a memoryview -- pickle.PickleBuffer is one, and test_pickle's
	out-of-band tests rebuild with ``bytearray(pb)''.  Without this branch the
	object fell through to iteration and raised ``not iterable''.  A bytes
	answer is accepted too: that is what Grail's own memoryview>>__buffer__:
	hands back, and what ___bufferOperand___: already takes from it.
	___exportBuffer___: releases the export once it is copied."
	(source ___respondsTo___: #'__buffer__:') ifTrue: [
		^ self ___copyBytesOf___: (ByteArray ___exportBuffer___: source)].

	"If source is a list, tuple, or array, convert elements to bytes.
	The length is re-read on every step (as CPython's _PyBytes_FromList does):
	an element's __index__ may mutate the very list being consumed (gh-34973 --
	bytes([X(), X()]) where X.__index__ clears the list yields b'*', and a
	self-appending Y grows it to 1000), and indexing a stale length crashed
	with an uncatchable OffsetError."
	(sourceClass == list or: [
		sourceClass == tuple or: [
			sourceClass == Array
		]
	]) ifTrue: [
		| collected i |
		collected := AppendStream @env0:on: ByteArray @env0:new.
		i := 1.
		[i @env0:<= source @env0:size] @env0:whileTrue: [
			collected @env0:nextPut: (self ___coerceByteValue___: (source @env0:at: i)).
			i := i @env0:+ 1
		].
		^ self ___copyBytesOf___: collected @env0:contents
	].

	"If source is a range, convert to bytes"
	(sourceClass == Interval) ifTrue: [
		| aSize aBa |
		aSize := source @env0:size.
		aBa := self ___new___: aSize.
		1 @env0:to: aSize do: [:i |
			| val |
			val := self ___coerceByteValue___: (source @env0:at: i).
			aBa @env0:at: i put: val
		].
		^ aBa
	].

	"A non-integer source with __index__ (and not a sequence handled above)
	is treated as a count, like bytes(n) -- so bytes(Indexable(5)) is five
	zero bytes and bytes(BadInt()) propagates BadInt.__index__'s exception."
	((source isKindOf: Integer) @env0:not
		and: [source ___hasIndexDunder___]) ifTrue: [
		^ self __new__: (source __index__)
	].

	"A C extension's object that exports a buffer, after __index__ as in
	CPython (bytes_new_impl, then PyBytes_FromObject)."
	(self ___foreignBufferBytes___: source) @env0:ifNotNil: [:b |
		^ self ___copyBytesOf___: b].

	"Any other iterable (generators, reversed_iterator, __iter__/__next__
	or __getitem__-protocol objects, ...) -- materialize via list()'s
	general iterable handling, then validate/convert elements the same
	way as the list/tuple/Array branch above (test_float.py:
	bytes(reversed(b'...')) -- previously fell through to 'empty bytes'
	below, silently losing the whole byte string)."
	"...but only an iterable.  Anything else is CPython's TypeError, which names
	the conversion -- ``cannot convert 'object' object to bytes'' -- where list()
	said ``not iterable''."
	((source ___hasProtocolForCall___: '__iter__')
		or: [source ___hasProtocolForCall___: '__getitem__']) ifFalse: [
		^ TypeError ___signal___: ('cannot convert ''' @env0:, source ___pyTypeNameForError___
			@env0:, ''' object to ' @env0:, (self @env1:__name__) @env0:asString)].
	materialized := list __new__: source.
	size := materialized @env0:size.
	ba := self ___new___: size.
	1 @env0:to: size do: [:i |
		| val |
		val := self ___coerceByteValue___: (materialized @env0:at: i).
		ba @env0:at: i put: val].
	^ ba

]

{ #category : 'Grail-Constructors' }
ByteArray class >> __new__: source _: encoding [
	"bytes(str, encoding) -- encode the string to bytes, self-typed (so a
	bytearray subclass instantiates itself), default 'strict' error policy.

	Also accepts CPython's EXPLICIT-cls spelling ``bytes.__new__(cls, x)'':
	Grail models __new__ as a classmethod whose receiver is already the
	class, so a hand-written subclass __new__ that forwards to the base
	arrives here with the class as the first positional.  A class is never a
	valid bytes() source, so the two forms are unambiguous."
	((source @env0:isKindOf: Behavior)
		@env0:and: [(source == ByteArray) @env0:or: [source @env0:inheritsFrom: ByteArray]])
			ifTrue: [^ source __new__: encoding].
	^ self ___encodeSourceToSelf___: source _: encoding _: 'strict'

]

{ #category : 'Grail-Constructors' }
ByteArray class >> __new__: source _: encoding _: errors [
	"bytes(str, encoding, errors) -- 3-arg form with an explicit error policy
	('strict' raises, 'ignore' drops un-encodable characters).  Also the
	explicit-cls spelling ``bytes.__new__(cls, str, encoding)'' -- see
	__new__:_:."
	((source @env0:isKindOf: Behavior)
		@env0:and: [(source == ByteArray) @env0:or: [source @env0:inheritsFrom: ByteArray]])
			ifTrue: [^ source __new__: encoding _: errors].
	^ self ___encodeSourceToSelf___: source _: encoding _: errors

]

{ #category : 'Grail-Constructors' }
ByteArray class >> _new: positional kw: kwargs [
	"bytes(...) / bytearray(...) called with KEYWORD arguments.  CPython's
	signature is ``bytes(source=b'', encoding=None, errors=None)'': encoding
	or errors given without a str source is a TypeError, and so is a non-str
	encoding / errors.  Without this entry point any keyword call died with an
	uncatchable ``#_new:kw: not understood'' on the metaclass."

	| arguments source encoding errors |
	"bytes(source=b'', encoding=None, errors=None) and bytearray's, bound as
	Argument Clinic binds them, under the name of the type being built:
	bytearray's refusals spoke of bytes()."
	arguments := TypeError @env0:___argumentsOf___: (positional ifNil: [#()]) keywords: kwargs
		named: #('source' 'encoding' 'errors') positionalOnly: 0 required: 0
		for: self @env0:___constructorName___.
	source := arguments @env0:at: 1.
	encoding := arguments @env0:at: 2.
	errors := arguments @env0:at: 3.

	"encoding / errors are only meaningful for a str source."
	(encoding @env0:notNil or: [errors @env0:notNil]) ifTrue: [
		"AbstractPyStr counts: a str holding lone surrogates is a PyStrSurrogate,
		and bytes(s, 'utf-8') refused it as not a string at all rather than
		raising the UnicodeEncodeError its encode does."
		((source isKindOf: CharacterCollection) or: [source isKindOf: AbstractPyStr]) ifFalse: [
			TypeError ___signal___: (encoding @env0:notNil
				ifTrue: ['encoding without a string argument']
				ifFalse: ['errors without a string argument'])].
		(encoding @env0:notNil and: [(encoding isKindOf: CharacterCollection) @env0:not])
			ifTrue: [TypeError ___signal___: 'bytes() argument ''encoding'' must be str'].
		(errors @env0:notNil and: [(errors isKindOf: CharacterCollection) @env0:not])
			ifTrue: [TypeError ___signal___: 'bytes() argument ''errors'' must be str'].
		encoding ifNil: [
			TypeError ___signal___: 'string argument without an encoding'].
		^ self ___encodeSourceToSelf___: source _: encoding _: (errors ifNil: ['strict'])].

	source ifNil: [^ self __new__].
	^ self __new__: source

]

{ #category : 'Grail-Constructors' }
ByteArray class >> fromhex: source [
	"bytes.fromhex(s) -- parse pairs of hex digits, ignoring ASCII whitespace
	BETWEEN pairs (not within one), matching CPython.  ``source'' may be a str
	or a bytes-like buffer (bytes / bytearray / memoryview / array); anything
	else is a TypeError.  Errors report the 0-based position of the offending
	character.  Self-typed, so a subclass fromhex builds that subclass."

	| src size out i contents |
	src := self ___hexSourceCodes___: source.
	size := src @env0:size.
	out := AppendStream @env0:on: (ByteArray @env0:new).
	i := 1.
	[i @env0:<= size] @env0:whileTrue: [
		| c hi |
		c := src @env0:at: i.
		(self ___isHexWhitespace___: c)
			ifTrue: [i := i @env0:+ 1]
			ifFalse: [
				hi := self ___hexDigitValue___: c.
				(hi @env0:== nil) ifTrue: [
					ValueError ___signal___: ('non-hexadecimal number found in fromhex() arg at position '
						@env0:, (i @env0:- 1) @env0:printString)].
				(i @env0:>= size) ifTrue: [
					ValueError ___signal___:
						'fromhex() arg must contain an even number of hexadecimal digits'].
				[ | lo |
					lo := self ___hexDigitValue___: (src @env0:at: (i @env0:+ 1)).
					(lo @env0:== nil) ifTrue: [
						ValueError ___signal___: ('non-hexadecimal number found in fromhex() arg at position '
							@env0:, i @env0:printString)].
					out @env0:nextPut: ((hi @env0:* 16) @env0:+ lo) ] value.
				i := i @env0:+ 2]].
	contents := out @env0:contents.
	"On a SUBCLASS, run the subclass CONSTRUCTOR rather than allocating raw
	storage: CPython's bytes.fromhex calls the type, so a user __new__ /
	__init__ that sets instance attributes still fires (test_bytes'
	SubclassTest.test_fromhex checks b.foo)."
	((self == ByteArray) @env0:or: [self == bytearray]) ifTrue: [
		^ self ___copyBytesOf___: contents].
	^ self value: { contents } value: nil

]

{ #category : 'Grail-Translation Methods' }
ByteArray class >> maketrans: frm _: to [
	"Create translation table (identity table with replacements)
	Note: This is actually a staticmethod in Python (doesn't receive cls),
	but Grail doesn't have a staticmethod: directive for hand-written methods."
	| from into frmSize toSize table |
	"Both arguments must be bytes-like -- any buffer, as CPython's converter
	reads it: base64 passes a memoryview of altchars.  CPython rejects str with
	a TypeError (without the check, ``frm at: i'' handed a Character to
	arithmetic below and died with an uncatchable env-0 DNU)."
	from := self ___bytesOfBuffer___: frm.
	into := self ___bytesOfBuffer___: to.
	frmSize := from @env0:size.
	toSize := into @env0:size.

	"frm and to must be same size"
	(frmSize @env0:= toSize) ifFalse: [
		ValueError ___signal___: 'maketrans arguments must have same length'
	].

	"Create identity table (0-255)"
	table := bytes ___new___: 256.
	0 @env0:to: 255 do: [:i |
		table @env0:at: (i @env0:+ 1) put: i
	].

	"Apply replacements"
	1 @env0:to: frmSize do: [:i |
		| frmByte toByte |
		frmByte := from @env0:at: i.
		toByte := into @env0:at: i.
		table @env0:at: (frmByte @env0:+ 1) put: toByte
	].

	^ table

]

{ #category : 'Grail-Bytes Methods' }
ByteArray >> ___asReceiverClass___: aByteObject [
	"aByteObject as the class this receiver's methods answer: bytes for bytes
	or a bytes subclass, bytearray for bytearray or a bytearray subclass
	(___translateResultClass___).  A no-op when it already is.

	replace answers ``new join: parts'', and join follows its RECEIVER, which
	is the REPLACEMENT.  So bytearray(b'aXb').replace(b'X', b'-') came back a
	plain bytes: the result type tracked an argument instead of the object the
	method was called on.  CPython's rule is the receiver's base type, never a
	subclass (#2999)."

	| target |
	target := self ___translateResultClass___.
	(aByteObject @env0:class @env0:== target) ifTrue: [^ aByteObject].
	^ target ___copyBytesOf___: aByteObject

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> ___beginBufferExport___ [
	"Mark the receiver as having a live buffer export, and answer a block that
	releases it.

	CPython's buffer protocol is what makes ``bytearray.join'' refuse a
	separator that the iterable MUTATES: join holds a buffer view of self
	while it consumes the iterable, and resizing an object with a live export
	raises BufferError.  Grail has no buffer protocol, so it simply used
	whatever self had become AFTER the iterable ran:

	    array = bytearray(b',')
	    def it():
	        array.clear()
	        yield b'A'; yield b'B'
	    array.join(it())      -- bytearray(b'AB'), the separator gone

	A wrong answer rather than an error, and a silent one: the separator
	vanishes and the join looks like it worked.

	A COUNT rather than a flag, because joins can nest -- ``sep.join(x for x
	in [sep.join(...)])'' -- and a flag would be cleared by the inner one
	while the outer export is still live.

	Keyed by identity in SessionTemps: a bytearray is a byte object and
	cannot carry a dynamic instVar (that is the same no-__dict__ property
	object>>___pyStoreDynamic___ refuses stores for), so the mark cannot live
	on the object itself."

	| reg n |
	reg := SessionTemps @env0:current @env0:at: #'GrailBufferExports' otherwise: nil.
	reg @env0:isNil ifTrue: [
		reg := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current @env0:at: #'GrailBufferExports' put: reg].
	n := reg @env0:at: self otherwise: 0.
	reg @env0:at: self put: n @env0:+ 1.
	"The last release drops the registry too, so that every later resize is
	back to the one nil test ___refuseIfBufferExported___ makes when there is
	none: a ``with memoryview(b)'' (memoryview >> ___holdExportForWith___)
	would otherwise leave every bytearray resize in the session paying a
	dictionary lookup."
	^ [ | m |
		m := reg @env0:at: self otherwise: 1.
		m @env0:<= 1
			ifTrue: [reg @env0:removeKey: self ifAbsent: [nil]]
			ifFalse: [reg @env0:at: self put: m @env0:- 1].
		(reg @env0:isEmpty
			and: [(SessionTemps @env0:current @env0:at: #'GrailBufferExports' otherwise: nil) == reg])
			ifTrue: [SessionTemps @env0:current @env0:removeKey: #'GrailBufferExports' ifAbsent: [nil]] ]

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> ___boundedSlice___: start end: end [
	"self[start:end] with CPython negative-index clamping -- shared by the
	bounded startswith/endswith forms."
	| size s e |
	size := self @env0:size.
	s := start. e := end.
	"CPython accepts None for start/end (== the default bound)."
	(s @env0:== None) ifTrue: [s := 0].
	(e @env0:== None) ifTrue: [e := size].
	"Coerced through __index__ (PEP 357) AFTER the None defaulting and
	BEFORE the slice arithmetic below, which is env-0 and on a Python
	object is an uncatchable MessageNotUnderstood.  None must be
	resolved first: it is a legal bound here and has no __index__."
	s := s ___asSliceIndex___. e := e ___asSliceIndex___.
	s @env0:< 0 ifTrue: [s := (size @env0:+ s) @env0:max: 0].
	e @env0:< 0 ifTrue: [e := (size @env0:+ e) @env0:max: 0].
	e := e @env0:min: size. s := s @env0:min: size.
	e @env0:< s ifTrue: [e := s].
	^ self @env0:copyFrom: s @env0:+ 1 to: e

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesCenter___: width _: fillchar [
	"bytes.center(width, fillbyte) -- centered, padded with the given fill."
	| mySize result totalPadding leftPadding rightPadding fill |
	mySize := self @env0:size.
	(width @env0:<= mySize) ifTrue: [^ self ___unchangedResult___].
	fill := self ___byteValueOf___: fillchar.
	totalPadding := width @env0:- mySize.
	"CPython's split for an ODD margin: left = marg // 2 + (marg & width & 1),
	so when margin AND width are both odd the extra byte goes LEFT.
	``b'ab'.center(7, b'*')'' is b'***ab**', not b'**ab***' -- which is what
	this answered, and the str side answered the same way."
	leftPadding := (totalPadding @env0:// 2)
		@env0:+ ((totalPadding @env0:bitAnd: width) @env0:bitAnd: 1).
	rightPadding := totalPadding @env0:- leftPadding.
	"The receiver's base type (___translateResultClass___): a bytearray
	answers a bytearray, and a subclass of either its base, never itself
	(#2999)."
	result := self ___translateResultClass___ ___new___: width.
	result ___fillWith___: fill from: 1 to: leftPadding.
	result @env0:replaceFrom: leftPadding @env0:+ 1 to: leftPadding @env0:+ mySize with: self startingAt: 1.
	result ___fillWith___: fill from: leftPadding @env0:+ mySize @env0:+ 1 to: width.
	^ result

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesCount___: rawSub [
	"Count non-overlapping occurrences of sub"
	| subSize mySize count i sub |
	sub := self ___searchOperand___: rawSub.

	"sub must be bytes or integer"
	(sub isKindOf: Integer) ifTrue: [
		"Count occurrences of a single byte value (range-checked)."
		self ___checkByteValue___: sub.
		count := 0.
		mySize := self @env0:size.
		1 @env0:to: mySize do: [:idx |
			| byte |
			byte := self @env0:at: idx.
			(byte @env0:= sub) ifTrue: [
				count := count @env0:+ 1
			]
		].
		^ count
	].

	"sub must be a bytes-like object (bytes / bytearray / subclasses) or an int"
	(sub isKindOf: bytes) ifFalse: [
		TypeError ___signal___: 'argument should be bytes or integer'
	].

	subSize := sub @env0:size.
	mySize := self @env0:size.

	"Empty sub matches between every position (CPython: len+1)."
	(subSize == 0) ifTrue: [
		^ mySize @env0:+ 1
	].

	count := 0.
	i := 1.

	[i @env0:<= (mySize @env0:- (subSize @env0:- 1))] @env0:whileTrue: [
		| match |
		match := true.
		1 @env0:to: subSize do: [:j |
			| myByte subByte |
			myByte := self @env0:at: (i @env0:+ (j @env0:- (1))).
			subByte := sub @env0:at: j.
			(myByte @env0:= subByte) ifFalse: [
				match := false
			]
		].
		match ifTrue: [
			count := count @env0:+ 1.
			i := i @env0:+ subSize
		] ifFalse: [
			i := i @env0:+ 1
		]
	].

	^ count

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesCount___: sub _: start _: end [
	"bytes.count(sub, start, end) -- count within the [start, end)
	slice, CPython clamping rules.  re._constants.PatternError builds
	error line numbers with the 3-arg form on byte patterns."

	| size s e |
	size := self @env0:size.
	s := start. e := end.
	"CPython accepts None for start/end (== the default bound)."
	(s @env0:== None) ifTrue: [s := 0].
	(e @env0:== None) ifTrue: [e := size].
	"Coerced through __index__ (PEP 357) AFTER the None defaulting and
	BEFORE the slice arithmetic below, which is env-0 and on a Python
	object is an uncatchable MessageNotUnderstood.  None must be
	resolved first: it is a legal bound here and has no __index__."
	s := s ___asSliceIndex___. e := e ___asSliceIndex___.
	s @env0:< 0 ifTrue: [s := (size @env0:+ s) @env0:max: 0].
	e @env0:< 0 ifTrue: [e := (size @env0:+ e) @env0:max: 0].
	e := e @env0:min: size.
	"``> e'' (not ``>= e'') so an empty window (s = e) still yields the
	one empty-substring match that count: returns for an empty slice."
	s @env0:> e ifTrue: [^ 0].
	^ (self @env0:copyFrom: s @env0:+ 1 to: e) ___bytesCount___: sub

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesDecode___: encoding [
	"Decode bytes to string using specified encoding"

	| name encodingStr info |
	"A non-str encoding is Clinic's TypeError, checked first; it reached
	asLowercase as an uncatchable MessageNotUnderstood.  A str subclass goes
	on as the plain str it holds."
	name := TypeError @env0:___requireStr___: encoding argument: 'encoding' of: 'decode'.
	name == encoding ifFalse: [^ self ___bytesDecode___: name].
	"Normalise the codec name before dispatching, as CPython does and as
	str>>encode already did on this side of the pair.  Without it every
	branch below was an EXACT match on a lowercase hyphenated spelling, so
	``b'x'.decode('UTF-8')'' -- the spelling that appears verbatim in a MIME
	or .mo Content-Type header -- raised LookupError while 'utf-8' worked.
	Lowercase plus underscore-to-hyphen also subsumes the alias spellings
	('utf_8', 'unicode_escape') without enumerating them per branch."
	encodingStr := (encoding @env0:asLowercase)
		@env0:collect: [:c | (c @env0:= $_) ifTrue: [$-] ifFalse: [c]].

	"Support UTF-8.  Ill-formed input raises Python's catchable
	UnicodeDecodeError, not GemStone's raw ArgumentError (which escapes
	try/except -- CPython test_re's locale tests decode latin-1-laden
	byte patterns and expect a Python exception)."
	((encodingStr @env0:= 'utf-8') or: [
		encodingStr @env0:= 'utf8'
	]) ifTrue: [ | ___decoded |
		___decoded := [self @env0:decodeFromUTF8]
			@env0:on: ArgumentError
			do: [:ex | self ___signalUTF8DecodeError___].
		"decodeFromUTF8 is not a complete validator: it ACCEPTS an encoded
		surrogate (ED A0..BF xx) once the result is already a wide string --
		``b'\xf0\x90\xbf\xbf\xed\xb2\x80'' decoded to U+10FFF U+DC80, where
		CPython raises 'invalid continuation byte' (test_codecs
		test_lone_surrogates, the supplementary-before case).  A surrogate is
		ill-formed UTF-8 whatever precedes it, so any ED A0..BF sends the
		input to the re-scan, which reports it with CPython's span.  The
		byte scan runs only when an ED is present at all."
		(self @env0:includes: 16rED) ifTrue: [ | n |
			n := self @env0:size.
			1 @env0:to: n @env0:- 1 do: [:k |
				((self @env0:at: k) @env0:= 16rED
					@env0:and: [(self @env0:at: k @env0:+ 1) @env0:>= 16rA0])
						ifTrue: [^ self ___signalUTF8DecodeError___]]].
		^ ___decoded
	].

	"Support ASCII.  ``us-ascii'' is the same codec under the name that appears
	in a MIME Content-Type header, and str>>encode already accepted it on the
	way out -- difflib's HtmlDiff round-trips through
	``.encode(charset, 'xmlcharrefreplace').decode(charset)'', so accepting the
	spelling in only one direction made ``make_file(..., charset='us-ascii')''
	a LookupError (test_difflib)."
	((encodingStr @env0:= 'ascii') or: [encodingStr @env0:= 'us-ascii']) ifTrue: [
		| result size |
		size := self @env0:size.
		result := Unicode7 ___new___: size.
		1 @env0:to: size do: [:i |
			| byte char |
			byte := self @env0:at: i.
			(byte @env0:> 127) ifTrue: [
				"The five arguments CPython carries, not a bare message: the
				position is known HERE and nowhere else, and it is what makes
				the message say ``in position 1''.  See UnicodeDecodeError >>
				__str__."
				UnicodeDecodeError ___signalNew___:
					{ 'ascii'. self. i @env0:- 1. i. 'ordinal not in range(128)' }
					kw: nil
			].
			char := Character @env0:codePoint: byte.
			result @env0:at: i put: char
		].
		^ result
	].

	"Support Latin-1.  ``iso-8859-1'' is the same codec under the name the
	wire actually uses -- it is the default charset of a GNU .mo catalog
	header -- and str>>encode already accepted it on the way out."
	((encodingStr @env0:= 'latin-1') or: [
		(encodingStr @env0:= 'latin1') or: [
		(encodingStr @env0:= 'iso-8859-1') or: [
		encodingStr @env0:= 'iso8859-1'
	]]]) ifTrue: [
		| result size |
		size := self @env0:size.
		result := Unicode7 ___new___: size.
		1 @env0:to: size do: [:i |
			| byte char |
			byte := self @env0:at: i.
			char := Character @env0:codePoint: byte.
			result @env0:at: i put: char
		].
		^ result
	].

	"Support unicode-escape: interpret Python source-style backslash
	escapes (n, t, r, b, f, v, a, hex xHH, uHHHH, UHHHHHHHH, octal ooo).
	Non-backslash bytes pass through as Latin-1 code points."
	((encodingStr @env0:= 'unicode-escape') or: [
		encodingStr @env0:= 'unicode_escape'
	]) ifTrue: [
		^ self @env0:___decodeUnicodeEscape___
	].

	"raw-unicode-escape: Latin-1 EXCEPT that \uXXXX and \UXXXXXXXX name a
	code point.  Unlike unicode-escape this leaves every other backslash
	sequence alone -- \n stays backslash-n, and a DOUBLED backslash keeps
	both, so b'\\u00e9' decodes to the six literal characters rather than to
	e-acute.  test_builtin builds its Arabic-Indic digit cases with it."
	((encodingStr @env0:= 'raw-unicode-escape') or: [
		encodingStr @env0:= 'raw_unicode_escape'
	]) ifTrue: [
		^ self @env0:___decodeRawUnicodeEscape___
	].

	"UTF-16 (BOM-detected for plain 'utf-16', explicit for -le/-be) --
	the inverse of str>>___pyEncodeUTF16___."
	((encodingStr @env0:= 'utf-16') or: [(encodingStr @env0:= 'utf-16-le')
		or: [(encodingStr @env0:= 'utf-16le') or: [(encodingStr @env0:= 'utf-16-be')
		or: [encodingStr @env0:= 'utf-16be']]]]) ifTrue: [
		^ self ___pyDecodeUTF16___: encodingStr].

	"UTF-7 (RFC 2152), the inverse of bytes class >> ___utf7FromCodePoints___:."
	((encodingStr @env0:= 'utf-7') or: [encodingStr @env0:= 'utf7']) ifTrue: [
		^ self ___pyDecodeUTF7___].

	"UTF-32, the inverse of str>>___pyEncodeUTF32___ and the same three
	shapes: BOM-detected for plain 'utf-32', explicit for -le/-be."
	((encodingStr @env0:= 'utf-32') or: [(encodingStr @env0:= 'utf-32-le')
		or: [(encodingStr @env0:= 'utf-32le') or: [(encodingStr @env0:= 'utf-32-be')
		or: [encodingStr @env0:= 'utf-32be']]]]) ifTrue: [
		^ self ___pyDecodeUTF32___: encodingStr].

	"``idna'' is NOT handled here: it reaches the registry below, and so the
	vendored encodings/idna.py (RFC 3490 over nameprep, on the generated
	Unicode 3.2.0 tables).  This used to be an ASCII-only shortcut that
	refused any byte above 127 and could not decode an ``xn--'' label at
	all; the real codec keeps an ASCII fast path of its own."

	"iso-8859-15 (latin-9): the inverse of str>>encode's latin-9 branch --
	latin-1 with 8 code points substituted.  encode has supported it since
	test_bytes needed ``bytes('€', 'iso8859-15')''; decode did not, so a
	round-trip raised LookupError on the way back."
	((encodingStr @env0:= 'iso-8859-15') or: [(encodingStr @env0:= 'iso8859-15')
		or: [(encodingStr @env0:= 'latin-9') or: [(encodingStr @env0:= 'latin9')
		or: [encodingStr @env0:= 'l9']]]]) ifTrue: [
		| result size map |
		"byte -> code point for the 8 that differ from latin-1."
		map := IdentityKeyValueDictionary @env0:new.
		map @env0:at: 16rA4 put: 16r20AC; @env0:at: 16rA6 put: 16r0160;
			@env0:at: 16rA8 put: 16r0161; @env0:at: 16rB4 put: 16r017D;
			@env0:at: 16rB8 put: 16r017E; @env0:at: 16rBC put: 16r0152;
			@env0:at: 16rBD put: 16r0153; @env0:at: 16rBE put: 16r0178.
		size := self @env0:size.
		result := Unicode7 ___new___: size.
		1 @env0:to: size do: [:i |
			| byte |
			byte := self @env0:at: i.
			result @env0:at: i put: (Character @env0:codePoint:
				(map @env0:at: byte otherwise: byte))].
		^ result
	].

	"A REGISTERED codec, before giving up -- see importlib class >>
	___registeredCodecInfoFor___:.  CodecInfo.decode answers (str, length),
	of which the caller wants the str."
	info := (Python @env0:at: #importlib)
		@env0:___codecRoundTrip___: encodingStr selector: #'decode' with: self
		errors: 'strict' asWritten: encoding.
	info == nil ifFalse: [^ info].

	"Unsupported encoding, named AS THE CALLER WROTE IT.  bytes.decode
	lowercases and hyphenates before it looks anything up, and reporting that
	spelling back made the message describe Grail's normalisation rather than
	the argument: ``b'x'.decode('exception_notes_test')'' answered ``unknown
	encoding: exception-notes-test''.  CPython echoes the name unchanged, which
	is what test_codecs' ExceptionNotesTest.test_codec_lookup_failure asserts
	-- and the as-written name is already carried here for
	___refuseNonTextCodec___, for the same reason."
	LookupError ___signal___: ('unknown encoding: ' @env0:, encoding @env0:asString)

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesDecode___: encoding _: errors [
	"``bytes.decode(encoding, errors)`` 2-arg form.  For UTF-8 with
	errors='ignore', invalid bytes are skipped; otherwise (strict, or a
	non-UTF-8 codec) decode via the 1-arg form, which raises on ill-formed
	input."

	| name policy enc info |
	"Both must be str, as Clinic checks them: see decode:."
	name := TypeError @env0:___requireStr___: encoding argument: 'encoding' of: 'decode'.
	policy := TypeError @env0:___requireStr___: errors argument: 'errors' of: 'decode'.
	(name == encoding and: [policy == errors]) ifFalse: [^ self ___bytesDecode___: name _: policy].
	"``strict'' is what the one-argument form does.  The registry below would
	give the same answer, at 40 times the cost (#3750)."
	policy @env0:= 'strict' ifTrue: [^ self ___bytesDecode___: encoding].
	enc := (encoding @env0:asLowercase)
		@env0:collect: [:c | (c @env0:= $_) ifTrue: [$-] ifFalse: [c]].
	"The policy matters only where a byte cannot be decoded, so in the codecs
	most used, try without it first."
	(#('utf-8' 'utf8' 'ascii' 'us-ascii' 'latin-1' 'latin1' 'iso-8859-1' 'iso8859-1')
		@env0:includes: enc) ifTrue: [ | decoded |
			decoded := [self ___bytesDecode___: enc]
				@env0:on: UnicodeDecodeError do: [:ex | ex @env0:return: nil].
			decoded == nil ifFalse: [^ decoded]].
	"A handler codecs.register_error registered is called at each error, and
	the decode resumes where it says, as CPython's does.  _codecs answers None
	for a codec it leaves to the rest of this method."
	((Python @env0:at: #importlib) @env0:___namesARegisteredHandler___: policy) ifTrue: [ | decoded |
		decoded := (Python @env0:at: #importlib) @env0:___decode___: self as: enc callingHandler: policy.
		decoded == None ifFalse: [^ decoded]].
	(((enc @env0:= 'utf-8') or: [enc @env0:= 'utf8']) and: [errors @env0:= 'ignore'])
		ifTrue: [^ self ___pyDecodeUTF8Ignore___].
	(errors @env0:asString @env0:= 'surrogateescape') ifTrue: [
		^ self ___decodeSurrogateEscape___: enc].
	"``surrogatepass'' DECODE, for the UTF families that can carry one.  The
	strict decoders reject a surrogate -- correctly -- and there was no path
	that did anything else, so every surrogatepass decode raised.  Answers
	nil for a codec with no surrogate form, which leaves the rest of this
	method to handle it as before."
	(errors @env0:asString @env0:= 'surrogatepass') ifTrue: [ | ___sp |
		___sp := self ___decodeSurrogatePass___: enc.
		___sp @env0:isNil ifFalse: [^ ___sp]].
	"A REGISTERED codec is consulted HERE rather than through the 1-arg
	form below, because that form has no errors to pass: the fall-through
	drops the policy and every codec then behaves as ``strict''.  A codec
	that implements the policies itself -- as the utf-32 entry points in
	_codecs do, through _handle_decode_error -- needs the argument to do
	it with."
	info := (Python @env0:at: #importlib)
		@env0:___codecRoundTrip___: enc selector: #'decode' with: self errors: errors
		asWritten: encoding.
	info == nil ifFalse: [^ info].
	"THE SUBSTITUTING DECODE POLICIES, tried AFTER the registry above.

	Order matters: a REGISTERED codec (punycode, and every encodings.*
	module) implements its own policies and is only reachable through
	___codecRoundTrip___.  Running this first sent such a decode into the
	one-argument form below, which does not know those names at all --
	``b'xn--w&'.decode('punycode', 'replace')'' became LookupError.

	Original note follows.  Every builtin decoder here is written
	to RAISE on ill-formed input, and the one-argument ``decode:'' it falls
	through to below has no errors to consult -- so ``replace'', ``ignore''
	and ``backslashreplace'' all behaved as ``strict'' for ascii, utf-16 and
	utf-32, and for utf-8 everything but ``ignore''.  Nine of thirty
	codec/handler pairs agreed with CPython.

	Implemented by RE-ENTERING the strict decoder rather than by teaching
	each decoder a policy: the strict decoders already report an accurate
	[start, end) for the bytes they choked on, which is the only thing a
	policy needs.  That also reproduces CPython's granularity for free --
	one replacement per ERROR RANGE, so two bad bytes give two U+FFFD and a
	truncated multi-byte sequence gives one."
	(#('replace' 'ignore' 'backslashreplace') @env0:includes: errors @env0:asString)
		ifTrue: [^ self ___decodeSubstituting___: enc errors: errors @env0:asString].
	^ self ___bytesDecode___: encoding

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesEndswith___: suffix [
	"Check if bytes ends with suffix"
	| suffixClass suffixSize mySize offset |
	suffixClass := suffix @env0:class.

	"A tuple of suffixes: True if self ends with ANY of them (CPython).
	Each element is validated by the recursive single-suffix call."
	(suffix isKindOf: tuple) ifTrue: [
		1 @env0:to: (suffix @env0:size) do: [:ti |
			(self ___bytesEndswith___: (suffix @env0:at: ti)) ifTrue: [^ true]].
		^ false
	].

	"otherwise the suffix must be a single bytes-like object"
	(suffix isKindOf: bytes) ifFalse: [
		TypeError ___signal___: ('endswith first arg must be bytes or a tuple of bytes, not '
			@env0:, (suffix @env0:class @env0:name @env0:asString))
	].

	suffixSize := suffix @env0:size.
	mySize := self @env0:size.

	"If suffix is longer, can't match"
	(suffixSize @env0:> mySize) ifTrue: [
		^ false
	].

	offset := mySize @env0:- (suffixSize).

	"Compare each byte"
	1 @env0:to: suffixSize do: [:i |
		| myByte suffixByte |
		myByte := self @env0:at: (offset @env0:+ i).
		suffixByte := suffix @env0:at: i.
		(myByte @env0:= suffixByte) ifFalse: [
			^ false
		]
	].

	^ true

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesEndswith___: suffix _: start _: end [
	"bytes.endswith(suffix, start, end) -- tested against the [start, end)
	slice."
	^ (self ___boundedSlice___: start end: end) ___bytesEndswith___: suffix

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesExpandtabs___: tabsize [
	"bytes.expandtabs(tabsize): each TAB becomes the spaces up to the next
	multiple of ``tabsize'' (none at all when tabsize <= 0, as in CPython),
	and LF or CR resets the column.  Two passes, as CPython's stringlib
	makes: size the result, then fill it, copying each run between tabs
	with one primitive copy.  Appending a byte at a time copied the result
	so far for every byte, so 128 KB took 650 ms (#3006)."
	| size total column result out runStart |
	size := self @env0:size.
	total := 0.
	column := 0.
	1 @env0:to: size do: [:i | | byte |
		byte := self @env0:at: i.
		byte == 9
			ifTrue: [
				tabsize @env0:> 0 ifTrue: [ | incr |
					incr := tabsize @env0:- (column @env0:\\ tabsize).
					column := column @env0:+ incr.
					total := total @env0:+ incr]]
			ifFalse: [
				total := total @env0:+ 1.
				column := ((byte == 10) or: [byte == 13])
					ifTrue: [0]
					ifFalse: [column @env0:+ 1]]].
	result := self ___translateResultClass___ ___new___: total.
	out := 0.
	column := 0.
	runStart := 1.
	1 @env0:to: size do: [:i | | byte |
		byte := self @env0:at: i.
		byte == 9
			ifTrue: [
				i @env0:> runStart ifTrue: [
					result @env0:replaceFrom: out @env0:+ 1 to: out @env0:+ (i @env0:- runStart)
						with: self startingAt: runStart.
					out := out @env0:+ (i @env0:- runStart)].
				runStart := i @env0:+ 1.
				tabsize @env0:> 0 ifTrue: [ | incr |
					incr := tabsize @env0:- (column @env0:\\ tabsize).
					result ___fillWith___: 32 from: out @env0:+ 1 to: out @env0:+ incr.
					out := out @env0:+ incr.
					column := column @env0:+ incr]]
			ifFalse: [
				column := ((byte == 10) or: [byte == 13])
					ifTrue: [0]
					ifFalse: [column @env0:+ 1]]].
	runStart @env0:<= size ifTrue: [
		result @env0:replaceFrom: out @env0:+ 1 to: total with: self startingAt: runStart].
	^ result

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesFind___: rawSub [
	"Find first occurrence of sub, return index or -1"
	| subSize mySize i sub |
	sub := self ___searchOperand___: rawSub.

	"sub must be bytes or integer"
	(sub isKindOf: Integer) ifTrue: [
		"Find first occurrence of a single byte value (range-checked)."
		self ___checkByteValue___: sub.
		mySize := self @env0:size.
		1 @env0:to: mySize do: [:idx |
			| byte |
			byte := self @env0:at: idx.
			(byte @env0:= sub) ifTrue: [
				^ idx @env0:- (1)  "Convert to 0-based"
			]
		].
		^ -1
	].

	"sub must be a bytes-like object (bytes / bytearray / subclasses)"
	(sub isKindOf: bytes) ifFalse: [
		TypeError ___signal___: 'argument should be bytes, bytearray or int'
	].

	subSize := sub @env0:size.
	mySize := self @env0:size.

	"Empty sub always returns 0"
	(subSize == 0) ifTrue: [
		^ 0
	].

	i := 1.
	[i @env0:<= (mySize @env0:- (subSize @env0:- 1))] @env0:whileTrue: [
		| match |
		match := true.
		1 @env0:to: subSize do: [:j |
			| myByte subByte |
			myByte := self @env0:at: (i @env0:+ (j @env0:- (1))).
			subByte := sub @env0:at: j.
			(myByte @env0:= subByte) ifFalse: [
				match := false
			]
		].
		match ifTrue: [
			^ i @env0:- (1)  "Convert to 0-based"
		].
		i := i @env0:+ 1
	].

	^ -1

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesFind___: sub _: start _: end [
	"bytes.find(sub, start, end) -- first 0-based index of sub within the
	[start, end) slice (CPython negative-index clamping), else -1.  Reuses the
	1-arg scan on the slice and offsets the hit back to an absolute index."
	| size s e r |
	size := self @env0:size.
	s := start. e := end.
	"CPython accepts None for start/end (== the default bound)."
	(s @env0:== None) ifTrue: [s := 0].
	(e @env0:== None) ifTrue: [e := size].
	"Coerced through __index__ (PEP 357) AFTER the None defaulting and
	BEFORE the slice arithmetic below, which is env-0 and on a Python
	object is an uncatchable MessageNotUnderstood.  None must be
	resolved first: it is a legal bound here and has no __index__."
	s := s ___asSliceIndex___. e := e ___asSliceIndex___.
	s @env0:< 0 ifTrue: [s := (size @env0:+ s) @env0:max: 0].
	e @env0:< 0 ifTrue: [e := (size @env0:+ e) @env0:max: 0].
	e := e @env0:min: size.
	"Do NOT clamp s to size: a start past the end must miss (empty sub
	included) -- ``s > e'' then rejects it, since e <= size < s."
	s @env0:> e ifTrue: [^ -1].
	r := (self @env0:copyFrom: s @env0:+ 1 to: e) ___bytesFind___: sub.
	^ (r @env0:= -1) ifTrue: [-1] ifFalse: [r @env0:+ s]

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesLjust___: width _: fillchar [
	"bytes.ljust(width, fillbyte)."
	| mySize result padding fill |
	mySize := self @env0:size.
	(width @env0:<= mySize) ifTrue: [^ self ___unchangedResult___].
	fill := self ___byteValueOf___: fillchar.
	padding := width @env0:- mySize.
	result := self ___translateResultClass___ ___new___: width.
	result @env0:replaceFrom: 1 to: mySize with: self startingAt: 1.
	result ___fillWith___: fill from: mySize @env0:+ 1 to: width.
	^ result

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesReplace___: old _: new [
	"Replace all occurrences of old with new"
	| oldClass newClass oldSize newSize mySize parts found |
	oldClass := old @env0:class.
	newClass := new @env0:class.

	"old and new must be bytes-like (bytes / bytearray / subclasses)"
	(old isKindOf: bytes) ifFalse: [
		TypeError ___signal___: 'first argument must be bytes'
	].
	(new isKindOf: bytes) ifFalse: [
		TypeError ___signal___: 'second argument must be bytes'
	].

	oldSize := old @env0:size.
	newSize := new @env0:size.
	mySize := self @env0:size.

	"Empty old: insert new at every gap (CPython interleave)."
	(oldSize == 0) ifTrue: [
		^ self ___replaceEmptyOld___: new count: -1
	].

	"No occurrence: unchanged, which is the receiver itself for an exact
	bytes (CPython's return_self)."
	found := self count: old.
	found == 0 ifTrue: [^ self ___unchangedResult___].

	"Guard against a gigabyte-scale result before building it (OverflowError,
	not an OOM VM crash): resultLen = mySize + occurrences * (newSize - oldSize)."
	self ___checkReplaceResultLen___:
		(mySize @env0:+ (found @env0:* (newSize @env0:- oldSize))).

	"Split by old, then join with new"
	parts := self split: old.
	^ self ___asReceiverClass___: (new join: parts)

]

{ #category : 'Grail-String Representation' }
ByteArray >> ___bytesRepr___ [
	"What str() and repr() of bytes render, b'...', whatever a subclass's
	__repr__ says (ByteArray >> __str__)."

	^ self ___reprBody___

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesRfind___: rawSub _: start _: end [
	"bytes.rfind(sub, start, end) -- highest 0-based index of sub within
	[start, end), or -1.  re._constants.PatternError computes error
	column positions with it on byte patterns."

	| size s e subSize i sub |
	sub := self ___searchOperand___: rawSub.
	size := self @env0:size.
	s := start. e := end.
	"CPython accepts None for start/end (== the default bound)."
	(s @env0:== None) ifTrue: [s := 0].
	(e @env0:== None) ifTrue: [e := size].
	"Coerced through __index__ (PEP 357) AFTER the None defaulting and
	BEFORE the slice arithmetic below, which is env-0 and on a Python
	object is an uncatchable MessageNotUnderstood.  None must be
	resolved first: it is a legal bound here and has no __index__."
	s := s ___asSliceIndex___. e := e ___asSliceIndex___.
	s @env0:< 0 ifTrue: [s := (size @env0:+ s) @env0:max: 0].
	e @env0:< 0 ifTrue: [e := (size @env0:+ e) @env0:max: 0].
	e := e @env0:min: size.
	subSize := (sub isKindOf: SmallInteger)
		@env0:ifTrue: [1] @env0:ifFalse: [sub @env0:size].
	i := e @env0:- subSize.
	[i @env0:>= s] @env0:whileTrue: [
		| match |
		match := true.
		(sub isKindOf: SmallInteger)
			ifTrue: [match := (self @env0:at: i @env0:+ 1) @env0:= sub]
			ifFalse: [
				1 @env0:to: subSize do: [:j |
					(self @env0:at: i @env0:+ j) @env0:= (sub @env0:at: j)
						ifFalse: [match := false]]].
		match ifTrue: [^ i].
		i := i @env0:- 1].
	^ -1

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesRjust___: width _: fillchar [
	"bytes.rjust(width, fillbyte)."
	| mySize result padding fill |
	mySize := self @env0:size.
	(width @env0:<= mySize) ifTrue: [^ self ___unchangedResult___].
	fill := self ___byteValueOf___: fillchar.
	padding := width @env0:- mySize.
	result := self ___translateResultClass___ ___new___: width.
	result ___fillWith___: fill from: 1 to: padding.
	result @env0:replaceFrom: padding @env0:+ 1 to: width with: self startingAt: 1.
	^ result

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesRsplit___: rawSep _: maxsplit [
	"Split from right with maximum number of splits.  A None separator splits
	on runs of ASCII whitespace, from the right (honoring maxsplit)."
	| sepClass sepSize mySize parts positions i actualSplits lastEnd firstPart firstPartSize cap sep |
	(rawSep @env0:== None) ifTrue: [^ self ___rsplitWhitespace___: maxsplit].
	sep := self ___searchOperand___: rawSep.
	sepClass := sep @env0:class.

	"sep must be a bytes-like object (bytes / bytearray / subclasses); an int
	gets CPython's message, which names its type."
	(sep isKindOf: bytes) ifFalse: [
		TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (bytes ___pyTypeNameOf___: rawSep) @env0:, '''')
	].

	sepSize := sep @env0:size.
	mySize := self @env0:size.

	"Empty separator not allowed"
	(sepSize == 0) ifTrue: [
		ValueError ___signal___: 'empty separator'
	].

	"A negative maxsplit means UNLIMITED, but it cannot be delegated to
	split(): with an overlapping separator the two disagree
	(b'abbbc'.rsplit(b'bb') is [b'ab', b'c'], split() gives [b'a', b'bc']),
	so scan right-to-left here with no split cap."
	cap := maxsplit @env0:< 0 ifTrue: [mySize @env0:+ 1] ifFalse: [maxsplit].

	"Find all separator positions from right to left"
	positions := list ___new___.
	i := mySize @env0:- (sepSize @env0:- 1).
	
	[i @env0:>= 1] @env0:whileTrue: [
		| match |
		match := true.
				1 @env0:to: sepSize do: [:j |
			| myByte sepByte |
			myByte := self @env0:at: (i @env0:+ (j @env0:- (1))).
			sepByte := sep @env0:at: j.
			(myByte @env0:= sepByte) ifFalse: [
				match := false
			]
		].
		match ifTrue: [
			positions append: i.
			"Matches must not OVERLAP (CPython scans for disjoint separators):
			skip the whole separator, or 'a////b'.rsplit('//', 2) would record
			adjacent starts 14 and 13 and then build a negative-length part."
			i := i @env0:- sepSize
		] ifFalse: [
			i := i @env0:- 1
		].
		"Nothing beyond the first maxsplit (rightmost) separators can matter."
		(positions @env0:size @env0:>= cap) ifTrue: [i := 0]
	].

	"Limit to maxsplit splits (take first maxsplit positions since we collected from right)"
	actualSplits := positions @env0:size.
	(actualSplits @env0:> cap) ifTrue: [
		| newPositions |
		newPositions := list ___new___.
		1 @env0:to: cap do: [:idx |
			newPositions append: (positions @env0:at: idx)
		].
		positions := newPositions
	].

	"Build parts from right to left"
	parts := list ___new___.
	lastEnd := mySize @env0:+ 1.
	
	1 @env0:to: positions @env0:size do: [:idx |
		| pos part partSize |
		pos := positions @env0:at: idx.
		partSize := lastEnd @env0:- (pos @env0:+ sepSize).
		part := self ___translateResultClass___ ___new___: partSize.
		part @env0:replaceFrom: 1 to: partSize with: self startingAt: pos @env0:+ sepSize.
		parts @env0:addFirst: part.
		lastEnd := pos
	].

	"Add first part (everything before first split position)"
	firstPartSize := lastEnd @env0:- (1).
	firstPart := self ___translateResultClass___ ___new___: firstPartSize.
	firstPart @env0:replaceFrom: 1 to: firstPartSize with: self startingAt: 1.
	parts @env0:addFirst: firstPart.

	^ parts

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesSplit___: rawSep [
	"Split bytes by separator, return list of bytes.  A ``None'' separator
	(``b.split(None)'') splits on runs of ASCII whitespace."
	| sepClass sepSize mySize sep |
	"None is the whitespace-split sentinel, checked BEFORE operand resolution
	(which requires a bytes-like or an int)."
	(rawSep @env0:== None) ifTrue: [^ self ___splitWhitespace___].
	sep := self ___searchOperand___: rawSep.
	sepClass := sep @env0:class.

	"sep must be a bytes-like object (bytes / bytearray / subclasses); an int
	gets CPython's message, which names its type."
	(sep isKindOf: bytes) ifFalse: [
		TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (bytes ___pyTypeNameOf___: rawSep) @env0:, '''')
	].

	sepSize := sep @env0:size.
	mySize := self @env0:size.

	"Empty separator not allowed"
	(sepSize == 0) ifTrue: [
		ValueError ___signal___: 'empty separator'
	].
	^ self ___splitAtSep___: sep max: -1

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesStartswith___: prefix [
	"Check if bytes starts with prefix"
	| prefixClass prefixSize mySize |
	prefixClass := prefix @env0:class.

	"A tuple of prefixes: True if self starts with ANY of them (CPython).
	Each element is validated by the recursive single-prefix call, so a
	non-bytes-like element raises the same TypeError."
	(prefix isKindOf: tuple) ifTrue: [
		1 @env0:to: (prefix @env0:size) do: [:ti |
			(self ___bytesStartswith___: (prefix @env0:at: ti)) ifTrue: [^ true]].
		^ false
	].

	"otherwise the prefix must be a single bytes-like object"
	(prefix isKindOf: bytes) ifFalse: [
		TypeError ___signal___: ('startswith first arg must be bytes or a tuple of bytes, not '
			@env0:, (prefix @env0:class @env0:name @env0:asString))
	].

	prefixSize := prefix @env0:size.
	mySize := self @env0:size.

	"If prefix is longer, can't match"
	(prefixSize @env0:> mySize) ifTrue: [
		^ false
	].

	"Compare each byte"
	1 @env0:to: prefixSize do: [:i |
		| myByte prefixByte |
		myByte := self @env0:at: i.
		prefixByte := prefix @env0:at: i.
		(myByte @env0:= prefixByte) ifFalse: [
			^ false
		]
	].

	^ true

]

{ #category : 'Grail-Private' }
ByteArray >> ___bytesStartswith___: prefix _: start _: end [
	"bytes.startswith(prefix, start, end) -- tested against the [start, end)
	slice."
	^ (self ___boundedSlice___: start end: end) ___bytesStartswith___: prefix

]

{ #category : 'Grail-Padding Methods' }
ByteArray >> ___byteValueOf___: aFill [
	"The single byte value of a center/ljust/rjust fill argument.  CPython
	requires the fill to be a byte STRING of length 1 -- an int (or str) is a
	TypeError, unlike the fills accepted elsewhere (e.g. a bytes constructor)."
	(aFill isKindOf: ByteArray) ifFalse: [
		TypeError ___signal___: ('a bytes-like object of length 1 is required, not '''
			@env0:, (aFill @env1:__class__ @env1:__name__) @env0:, '''')].
	(aFill @env0:size @env0:= 1) ifFalse: [
		TypeError ___signal___: 'The fill character must be a byte string of length 1'].
	^ aFill @env0:at: 1

]

{ #category : 'Grail-Search Methods' }
ByteArray >> ___checkByteValue___: n [
	"An int used as a single-byte needle (count/find/index/rfind/rindex) or
	membership test must be in range(0, 256); CPython raises ValueError
	otherwise -- including for a large int such as sys.maxsize + 1."
	((n @env0:>= 0) and: [n @env0:<= 255]) ifFalse: [
		ValueError ___signal___: 'byte must be in range(0, 256)'].
	^ n

]

{ #category : 'Grail-Search Methods' }
ByteArray >> ___checkReplaceResultLen___: resultLen [
	"CPython raises OverflowError (``replace bytes is too long'') when the
	result length overflows Py_ssize_t.  Grail additionally cannot materialize
	a multi-gigabyte result in the temp-object cache, so cap at 2**31 - 1 (the
	32-bit ssize_t limit test_replace_overflow checks) and raise rather than
	exhaust VM memory."
	resultLen @env0:> 2147483647 ifTrue: [
		OverflowError ___signal___: 'replace bytes is too long'].

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___decodeSubstituting___: enc errors: errors [
	"Decode under ``replace'', ``ignore'' or ``backslashreplace'' by
	decoding strictly and handling each refusal in turn.

	THE BOM IS RESOLVED ONCE, up front.  A BOM-detecting spelling
	(``utf-16'', ``utf-32'') would read one again at every re-entry, so the
	remainder after an error would be decoded as though it began a fresh
	stream; resolving to the explicit byte order and dropping the mark
	leaves a loop that can restart anywhere."

	| data pos out resolved |
	resolved := enc.
	data := self.
	(enc @env0:= 'utf-16') ifTrue: [
		(data @env0:size @env0:>= 2) ifTrue: [
			((data @env0:at: 1) @env0:= 16rFF @env0:and: [(data @env0:at: 2) @env0:= 16rFE])
				ifTrue: [resolved := 'utf-16-le'. data := data @env0:copyFrom: 3 to: data @env0:size]
				ifFalse: [((data @env0:at: 1) @env0:= 16rFE @env0:and: [(data @env0:at: 2) @env0:= 16rFF])
					ifTrue: [resolved := 'utf-16-be'. data := data @env0:copyFrom: 3 to: data @env0:size]
					ifFalse: [resolved := 'utf-16-le']]]
		ifFalse: [resolved := 'utf-16-le']].
	(enc @env0:= 'utf-32') ifTrue: [
		(data @env0:size @env0:>= 4) ifTrue: [
			((data @env0:at: 1) @env0:= 16rFF @env0:and: [(data @env0:at: 2) @env0:= 16rFE])
				ifTrue: [resolved := 'utf-32-le'. data := data @env0:copyFrom: 5 to: data @env0:size]
				ifFalse: [(((data @env0:at: 3) @env0:= 16rFE) @env0:and: [(data @env0:at: 4) @env0:= 16rFF])
					ifTrue: [resolved := 'utf-32-be'. data := data @env0:copyFrom: 5 to: data @env0:size]
					ifFalse: [resolved := 'utf-32-le']]]
		ifFalse: [resolved := 'utf-32-le']].
	out := WriteStream @env0:on: String @env0:new.
	pos := 1.
	[pos @env0:<= data @env0:size] @env0:whileTrue: [
		[ | tail |
		  tail := data @env0:copyFrom: pos to: data @env0:size.
		  out @env0:nextPutAll: (tail @env1:decode: resolved) @env0:asString.
		  pos := data @env0:size @env0:+ 1 ]
			@env0:on: UnicodeDecodeError
			do: [:ex | | st en |
				"start / end are ZERO-BASED offsets into the slice just tried.

				A DECODER THAT DOES NOT SAY WHERE IS LEFT ALONE.  Several raise
				a UnicodeDecodeError carrying only a message -- punycode,
				unicode-escape, raw-unicode-escape, utf-7 -- and there is
				nothing for a policy to consume: without this guard ``nil > 0''
				turned each of them into an uncatchable MessageNotUnderstood,
				which is a worse answer than the strict error they meant to
				give.  They keep raising, exactly as before, until they learn
				to report a range the way utf-16 and utf-32 now do."
				st := ex start.
				en := ex end.
				((st @env0:isNil) @env0:or: [en @env0:isNil]) ifTrue: [ex @env0:pass].
				st @env0:> 0 ifTrue: [
					out @env0:nextPutAll: ((data @env0:copyFrom: pos to: pos @env0:+ st @env0:- 1)
						@env1:decode: resolved) @env0:asString].
				out @env0:nextPutAll: (self ___substituteFor___: data
					from: pos @env0:+ st to: pos @env0:+ en @env0:- 1 errors: errors).
				pos := pos @env0:+ en.
				ex @env0:return: nil]].
	^ out @env0:contents

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___decodeSurrogateEscape___: enc [
	"PEP 383's ``surrogateescape'': a byte the codec cannot decode becomes the
	code point U+DC00+byte, so the bytes survive a decode/encode round trip
	unchanged.  It is how CPython carries an OS byte string -- a filename,
	argv, environ -- that is not valid in the filesystem encoding, and it is
	what difflib.diff_bytes uses to run the TEXT differ over arbitrary bytes
	(test_difflib's TestBytes).

	The escaped code points land in the surrogate block, which a GemStone
	Character cannot hold -- PyStrSurrogate is the representation for exactly
	that, and its ___fromCodePoints___: demotes back to an ordinary string
	when nothing actually escaped."

	| cps info |
	((enc @env0:= 'ascii') or: [enc @env0:= 'us-ascii']) ifTrue: [
		cps := OrderedCollection @env0:new.
		1 @env0:to: self @env0:size do: [:i |
			| b |
			b := self @env0:at: i.
			cps @env0:add: (b @env0:> 127 ifTrue: [16rDC00 @env0:+ b] ifFalse: [b])].
		^ PyStrSurrogate @env0:___fromCodePoints___: cps].
	"latin-1 decodes every byte there is, so nothing can ever escape."
	((enc @env0:= 'latin-1') or: [(enc @env0:= 'latin1')
		or: [enc @env0:= 'iso-8859-1']]) ifTrue: [^ self decode: enc].
	((enc @env0:= 'utf-8') or: [enc @env0:= 'utf8']) ifTrue: [
		^ self ___decodeUTF8SurrogateEscape___].
	"A REGISTERED codec gets the policy handed to it, because it is the
	only thing that knows which of its bytes are undecodable.  A charmap
	has HOLES -- iso-8859-3 does not map 0xa5 -- and _codecs'
	charmap_decode already implements every error policy including this
	one; what was missing was reaching it.  Falling through to the strict
	decoder instead raised UnicodeDecodeError for a call that asked, in
	as many words, not to raise (test_codecs SurrogateEscapeTest
	test_charmap)."
	info := (Python @env0:at: #importlib)
		@env0:___codecRoundTrip___: enc selector: #'decode' with: self
		errors: 'surrogateescape' asWritten: enc.
	info == nil ifFalse: [^ info].
	"Nothing else knows where the undecodable bytes are, so let the
	strict decoder speak rather than guess."
	^ self decode: enc

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___decodeSurrogatePass___: enc [
	"Decode under ``surrogatepass'': like the strict decoder, except that a
	lone surrogate is carried through instead of refused.  Answers nil when
	the codec has no surrogate form, so the caller can fall through.

	Each UTF spells a surrogate the way it spells any other code point --
	utf-8 the three-byte WTF-8 form, utf-16 a bare 16-bit unit, utf-32 a
	bare 32-bit one -- so this reads them exactly as the strict decoders do
	and simply declines to reject the result.  The answer goes through
	___stringFromCodePoints___:, which is what can express a lone surrogate
	at all: an ordinary string cannot hold one.

	A supplementary character is still a surrogate PAIR in utf-16 here, for
	the same reason it is on the encode side -- the handler changes what is
	allowed through, not how the codec works."

	| norm data cps le wide |
	norm := (enc @env0:asString @env0:asLowercase)
		@env0:select: [:c | (c @env0:= $-) @env0:not @env0:and: [(c @env0:= $_) @env0:not]].
	data := self.
	cps := OrderedCollection @env0:new.
	"utf-8 and its BOM-bearing spelling: WTF-8, read byte by byte."
	((norm @env0:= 'utf8') @env0:or: [norm @env0:= 'utf8sig']) ifTrue: [ | i n |
		n := data @env0:size.
		i := 1.
		(norm @env0:= 'utf8sig' @env0:and: [n @env0:>= 3
			@env0:and: [(data @env0:at: 1) @env0:= 16rEF
			@env0:and: [(data @env0:at: 2) @env0:= 16rBB
			@env0:and: [(data @env0:at: 3) @env0:= 16rBF]]]]) ifTrue: [i := 4].
		"Anything that is not well-formed apart from an encoded surrogate
		answers nil, so the STRICT decoder raises on it with CPython's
		message and position.  The continuation bytes were never checked, so
		``b'abc\xed\xa0z'`` decoded to a garbage U+D83A with the ``z'' folded
		into it (test_codecs test_surrogatepass_handler).  Leads 80..C1 and
		F5..FF never start a sequence, and a 3- or 4-byte lead also bounds
		its SECOND byte (overlongs and values past U+10FFFF); ED is left
		open above 9F, because A0..BF there is exactly the surrogate block."
		[i @env0:<= n] @env0:whileTrue: [ | b len cp lo hi |
			b := data @env0:at: i.
			lo := 16r80. hi := 16rBF.
			b @env0:< 16r80
				ifTrue: [len := 1. cp := b]
				ifFalse: [
					(b @env0:< 16rC2 @env0:or: [b @env0:> 16rF4]) ifTrue: [^ nil].
					b @env0:< 16rE0 ifTrue: [len := 2. cp := b @env0:bitAnd: 16r1F]
						ifFalse: [b @env0:< 16rF0
							ifTrue: [len := 3. cp := b @env0:bitAnd: 16r0F.
								b @env0:= 16rE0 ifTrue: [lo := 16rA0]]
							ifFalse: [len := 4. cp := b @env0:bitAnd: 16r07.
								b @env0:= 16rF0 ifTrue: [lo := 16r90].
								b @env0:= 16rF4 ifTrue: [hi := 16r8F]]]].
			(i @env0:+ len @env0:- 1) @env0:> n ifTrue: [^ nil].
			2 @env0:to: len do: [:k | | c |
				c := data @env0:at: i @env0:+ k @env0:- 1.
				(k @env0:= 2
					ifTrue: [c @env0:< lo @env0:or: [c @env0:> hi]]
					ifFalse: [c @env0:< 16r80 @env0:or: [c @env0:> 16rBF]]) ifTrue: [^ nil].
				cp := (cp @env0:bitShift: 6) @env0:+ (c @env0:bitAnd: 16r3F)].
			cps @env0:add: cp.
			i := i @env0:+ len].
		^ bytes @env0:___stringFromCodePoints___: cps].
	"utf-16 / utf-32, with the byte order resolved once."
	(#('utf16' 'utf16le' 'utf16be' 'utf32' 'utf32le' 'utf32be')
		@env0:includes: norm) ifFalse: [^ nil].
	wide := (norm @env0:copyFrom: 1 to: 5) @env0:= 'utf32'.
	le := (norm @env0:endsWith: 'be') @env0:not.
	(norm @env0:= 'utf16') ifTrue: [
		(data @env0:size @env0:>= 2) ifTrue: [
			((data @env0:at: 1) @env0:= 16rFE @env0:and: [(data @env0:at: 2) @env0:= 16rFF])
				ifTrue: [le := false. data := data @env0:copyFrom: 3 to: data @env0:size]
				ifFalse: [((data @env0:at: 1) @env0:= 16rFF @env0:and: [(data @env0:at: 2) @env0:= 16rFE])
					ifTrue: [le := true. data := data @env0:copyFrom: 3 to: data @env0:size]]]].
	(norm @env0:= 'utf32') ifTrue: [
		(data @env0:size @env0:>= 4) ifTrue: [
			((data @env0:at: 1) @env0:= 16rFF @env0:and: [(data @env0:at: 2) @env0:= 16rFE])
				ifTrue: [le := true. data := data @env0:copyFrom: 5 to: data @env0:size]
				ifFalse: [((data @env0:at: 3) @env0:= 16rFE @env0:and: [(data @env0:at: 4) @env0:= 16rFF])
					ifTrue: [le := false. data := data @env0:copyFrom: 5 to: data @env0:size]]]].
	wide
		ifTrue: [ | i n |
			n := data @env0:size.
			(n @env0:\\ 4) @env0:= 0 ifFalse: [^ nil].
			i := 1.
			[i @env0:<= n] @env0:whileTrue: [ | v |
				v := le
					ifTrue: [(data @env0:at: i) @env0:+ ((data @env0:at: i @env0:+ 1) @env0:bitShift: 8)
						@env0:+ ((data @env0:at: i @env0:+ 2) @env0:bitShift: 16)
						@env0:+ ((data @env0:at: i @env0:+ 3) @env0:bitShift: 24)]
					ifFalse: [((data @env0:at: i) @env0:bitShift: 24)
						@env0:+ ((data @env0:at: i @env0:+ 1) @env0:bitShift: 16)
						@env0:+ ((data @env0:at: i @env0:+ 2) @env0:bitShift: 8)
						@env0:+ (data @env0:at: i @env0:+ 3)].
				v @env0:> 16r10FFFF ifTrue: [^ nil].
				cps @env0:add: v.
				i := i @env0:+ 4]]
		ifFalse: [ | i n |
			n := data @env0:size.
			(n @env0:\\ 2) @env0:= 0 ifFalse: [^ nil].
			i := 1.
			[i @env0:<= n] @env0:whileTrue: [ | u |
				u := le
					ifTrue: [(data @env0:at: i) @env0:+ ((data @env0:at: i @env0:+ 1) @env0:bitShift: 8)]
					ifFalse: [((data @env0:at: i) @env0:bitShift: 8) @env0:+ (data @env0:at: i @env0:+ 1)].
				"A REAL PAIR still combines; a lone unit rides through."
				((u @env0:>= 16rD800 @env0:and: [u @env0:<= 16rDBFF])
					@env0:and: [i @env0:+ 3 @env0:<= n]) ifTrue: [ | lo |
						lo := le
							ifTrue: [(data @env0:at: i @env0:+ 2) @env0:+ ((data @env0:at: i @env0:+ 3) @env0:bitShift: 8)]
							ifFalse: [((data @env0:at: i @env0:+ 2) @env0:bitShift: 8) @env0:+ (data @env0:at: i @env0:+ 3)].
						(lo @env0:>= 16rDC00 @env0:and: [lo @env0:<= 16rDFFF]) ifTrue: [
							cps @env0:add: 16r10000 @env0:+ (((u @env0:- 16rD800) @env0:bitShift: 10)
								@env0:+ (lo @env0:- 16rDC00)).
							i := i @env0:+ 4.
							u := nil]].
				u @env0:isNil ifFalse: [cps @env0:add: u. i := i @env0:+ 2]]].
	^ bytes @env0:___stringFromCodePoints___: cps

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___decodeUTF8SurrogateEscape___ [
	"UTF-8 with PEP 383 escaping.  GemStone's decodeFromUTF8 is
	all-or-nothing -- it raises on the first ill-formed byte and tells you
	nothing about where -- so the scan is done here: each well-formed
	sequence decodes, and every other byte escapes to U+DC00+byte ONE AT A
	TIME, which is CPython's rule.

	Overlong forms, encoded surrogates and values above U+10FFFF are
	ill-formed and escape byte by byte, so ``b'\xed\xa0\x80''' comes back as
	three escaped bytes rather than one U+D800 -- surrogatepass is the
	handler that decodes those, and it is a different handler on purpose."

	| cps i n |
	cps := OrderedCollection @env0:new.
	n := self @env0:size.
	i := 1.
	[i @env0:<= n] @env0:whileTrue: [
		| b len cp ok j |
		b := self @env0:at: i.
		len := nil.
		cp := nil.
		b @env0:< 16r80 ifTrue: [len := 1. cp := b].
		((b @env0:>= 16rC2) and: [b @env0:<= 16rDF]) ifTrue: [
			len := 2. cp := b @env0:bitAnd: 16r1F].
		((b @env0:>= 16rE0) and: [b @env0:<= 16rEF]) ifTrue: [
			len := 3. cp := b @env0:bitAnd: 16r0F].
		((b @env0:>= 16rF0) and: [b @env0:<= 16rF4]) ifTrue: [
			len := 4. cp := b @env0:bitAnd: 16r07].
		ok := (len @env0:~~ nil) and: [i @env0:+ len @env0:- 1 @env0:<= n].
		ok ifTrue: [
			j := i @env0:+ 1.
			[ok and: [j @env0:<= (i @env0:+ len @env0:- 1)]] @env0:whileTrue: [
				| c |
				c := self @env0:at: j.
				((c @env0:>= 16r80) and: [c @env0:<= 16rBF])
					ifTrue: [
						cp := (cp @env0:bitShift: 6) @env0:bitOr: (c @env0:bitAnd: 16r3F).
						j := j @env0:+ 1]
					ifFalse: [ok := false]]].
		ok ifTrue: [
			(((len @env0:= 2) and: [cp @env0:< 16r80])
				or: [((len @env0:= 3) and: [cp @env0:< 16r800])
				or: [((len @env0:= 4) and: [cp @env0:< 16r10000])
				or: [((cp @env0:>= 16rD800) and: [cp @env0:<= 16rDFFF])
				or: [cp @env0:> 16r10FFFF]]]]) ifTrue: [ok := false]].
		ok
			ifTrue: [cps @env0:add: cp. i := i @env0:+ len]
			ifFalse: [cps @env0:add: 16rDC00 @env0:+ b. i := i @env0:+ 1]].
	^ PyStrSurrogate @env0:___fromCodePoints___: cps

]

{ #category : 'Grail-Private' }
ByteArray >> ___fillByRepeating___: source size: size [
	"Fill the receiver, whose size is a multiple of size, with the first size
	bytes of source over and over: one primitive copy of source, then the
	receiver doubles what it holds, copying from itself (the ranges never
	overlap), so about log2(n) copies fill n repetitions.  bytes * n and
	bytearray *= n copied a byte at a time, ~32 ns a byte (#2968).  Answers
	the receiver."

	| total filled chunk |
	total := self @env0:size.
	(size @env0:= 0 or: [total @env0:= 0]) ifTrue: [^ self].
	self @env0:replaceFrom: 1 to: size with: source startingAt: 1.
	filled := size.
	[filled @env0:< total] @env0:whileTrue: [
		chunk := filled @env0:min: (total @env0:- filled).
		self @env0:replaceFrom: filled @env0:+ 1 to: filled @env0:+ chunk with: self startingAt: 1.
		filled := filled @env0:+ chunk].
	^ self

]

{ #category : 'Grail-Private' }
ByteArray >> ___fillWith___: byte from: start to: stop [
	"Store byte at every index from start to stop: one store, then the run
	doubles by copying from itself (the ranges never overlap), so n bytes
	take about log2(n) primitive copies.  The padding methods (center,
	ljust, rjust, zfill) stored their fill a byte at a time (#2974).  An
	empty range stores nothing.  Answers the receiver."

	| total filled chunk |
	stop @env0:< start ifTrue: [^ self].
	self @env0:at: start put: byte.
	total := stop @env0:- start @env0:+ 1.
	filled := 1.
	[filled @env0:< total] @env0:whileTrue: [
		chunk := filled @env0:min: (total @env0:- filled).
		self @env0:replaceFrom: start @env0:+ filled to: start @env0:+ filled @env0:+ chunk @env0:- 1
			with: self startingAt: start.
		filled := filled @env0:+ chunk].
	^ self

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___hexSepByteOf: sep [

	"The byte of a one-byte bytes separator, otherwise CPython's TypeError: a
	bytearray or a memoryview is not a bytes object here (PyBytes_Check)."

	((sep isKindOf: bytes) and: [(sep isKindOf: bytearray) not]) ifFalse: [
		^ TypeError ___signal___: 'sep must be str or bytes.'].
	^ sep @env0:at: 1

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___hexSepCode___: sep [

	"A hex() separator's single ASCII code point (0..127), checked in the order
	CPython's _Py_strhex_impl checks it (Python/pystrhex.c:15-41): its len()
	first, so an int or None raises len()'s own TypeError; then a length other
	than 1; then the type, which a str or a bytes passes and a bytearray does
	not; then the code point."

	| code |

	((builtins instance) len: sep) @env0:= 1 ifFalse: [
		^ ValueError ___signal___: 'sep must be length 1.'].
	code := sep @env0:___isPyStr___
		ifTrue: [sep @env0:___pyCodePoints___ @env0:first]
		ifFalse: [self ___hexSepByteOf: sep].
	code @env0:> 127 ifTrue: [^ ValueError ___signal___: 'sep must be ASCII.'].
	^ code

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___hexWithSep___: sep bytesPerSep: nArg [
	"Lowercase hex with a validated one-ASCII-character separator inserted
	between groups of ``nArg'' bytes: positive counts groups from the right,
	negative from the left, and 0 or |nArg| >= size yields no separator (the
	modulo test never fires for a divisor larger than the gap)."
	| size n sepCode ws |
	size := self @env0:size.
	sepCode := self ___hexSepCode___: sep.
	n := nArg.
	ws := AppendStream @env0:on: String @env0:new.
	1 @env0:to: size do: [:i |
		| idx0 needSep byte hexStr |
		idx0 := i @env0:- 1.
		needSep := false.
		((idx0 @env0:> 0) and: [(n @env0:= 0) @env0:not]) ifTrue: [
			(n @env0:> 0)
				ifTrue: [needSep := ((size @env0:- idx0) @env0:\\ n) @env0:= 0]
				ifFalse: [needSep := (idx0 @env0:\\ (n @env0:negated)) @env0:= 0]].
		needSep ifTrue: [ws @env0:nextPut: (Character @env0:codePoint: sepCode)].
		byte := self @env0:at: i.
		hexStr := (byte @env0:printStringRadix: 16) @env0:asLowercase.
		(hexStr @env0:size @env0:= 1) ifTrue: [hexStr := '0' @env0:, hexStr].
		ws @env0:nextPutAll: hexStr].
	^ ws @env0:contents

]

{ #category : 'Grail-Type' }
ByteArray >> ___indexTypeName___ [
	"The type name CPython puts in ``<T> indices must be integers or slices'':
	``byte'' for bytes (and its subclasses), ``bytearray'' for bytearray."

	^ (self isKindOf: bytearray) ifTrue: ['bytearray'] ifFalse: ['byte']

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> ___isAsciiSpaceByte___: byte [
	"True if ``byte'' is one of CPython's six ASCII whitespace bytes:
	TAB(9) LF(10) VT(11) FF(12) CR(13) SPACE(32).  The no-argument
	strip/lstrip/rstrip forms trim exactly this set (VT and FF were
	previously omitted)."
	^ #(9 10 11 12 13 32) @env0:includes: byte

]

{ #category : 'Grail-Buffer Protocol' }
ByteArray >> ___isHeldByAKeptView___: aRegistry [
	"Whether a view that a Python __release_buffer__ kept
	(___keepExportWhileReachable___:) still holds the receiver exported:
	unreleased, and reachable.

	Reachable is the refcount question Grail cannot otherwise answer, so it
	is answered by a mark-sweep (WeakReference class >>
	___collectUnreachable___ has its cost) -- but only when an unreleased
	kept view over the receiver is still in the table.  A view the hook dropped dies at that collection
	and frees the receiver for good; one it stored keeps refusing, as
	CPython's does until the view is released (test_buffer
	test_release_saves_reference_no_subclassing).  Nothing else pays: no
	shipped code defines a Python __release_buffer__ or calls
	_pyio.BytesIO.getbuffer, so the table exists only after one of them has
	kept a view over a bytearray."

	| kept |
	kept := aRegistry @env0:at: #'___keptViews___' otherwise: nil.
	kept @env0:isNil ifTrue: [^ false].
	(self ___keptViewOverMeIn___: kept registry: aRegistry) ifFalse: [^ false].
	WeakReference ___collectUnreachable___.
	^ self ___keptViewOverMeIn___: kept registry: aRegistry

]

{ #category : 'Grail-Buffer Protocol' }
ByteArray >> ___keepExportWhileReachable___: aView [
	"Count aView, a view over the receiver that a Python __release_buffer__
	was handed and did not release, as an export for as long as anything
	reaches it.  Held WEAKLY, so that this table is not what keeps it alive;
	___isHeldByAKeptView___: decides at the next resize."

	| reg kept |
	reg := SessionTemps @env0:current @env0:at: #'GrailBufferExports' otherwise: nil.
	reg @env0:isNil ifTrue: [
		reg := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current @env0:at: #'GrailBufferExports' put: reg].
	kept := reg @env0:at: #'___keptViews___' otherwise: nil.
	kept @env0:isNil ifTrue: [
		kept := IdentitySet @env0:new.
		reg @env0:at: #'___keptViews___' put: kept].
	kept @env0:add: (WeakReference @env0:on: aView).
	^ self

]

{ #category : 'Grail-Buffer Protocol' }
ByteArray >> ___keptViewOverMeIn___: aKeptSet registry: aRegistry [
	"Forget every kept view that is collected or released, and answer whether
	one left is over the receiver.  An emptied table is removed, and the
	registry with it once nothing else is in it, as ___beginBufferExport___'s
	release does."

	| over |
	over := false.
	(aKeptSet @env0:select: [:ref | | view |
		view := ref @env0:value.
		view @env0:isNil
			@env0:or: [(view @env0:dynamicInstVarAt: #'_released') @env0:= true]])
		@env0:do: [:ref | aKeptSet @env0:remove: ref].
	aKeptSet @env0:do: [:ref |
		(ref @env0:value @env0:dynamicInstVarAt: #'_obj') == self ifTrue: [over := true]].
	aKeptSet @env0:isEmpty ifTrue: [
		aRegistry @env0:removeKey: #'___keptViews___' ifAbsent: [nil].
		(aRegistry @env0:isEmpty
			and: [(SessionTemps @env0:current @env0:at: #'GrailBufferExports' otherwise: nil) == aRegistry])
			ifTrue: [SessionTemps @env0:current @env0:removeKey: #'GrailBufferExports' ifAbsent: [nil]]].
	^ over

]

{ #category : 'Grail-String Operations' }
ByteArray >> ___modBytesArg___: value [
	"%b/%s operand: a bytes-like object, or one implementing __bytes__."

	(value isKindOf: ByteArray) ifTrue: [^ value].
	(value ___respondsTo___: #'__bytes__') ifTrue: [^ value __bytes__].
	TypeError ___signal___: ('%b requires a bytes-like object, or an object that implements __bytes__, not '''
		@env0:, (self ___modTypeName___: value) @env0:, '''')

]

{ #category : 'Grail-String Operations' }
ByteArray >> ___modCharByte___: value [
	"%c operand: an int in range(256) or a single byte."

	(value isKindOf: Integer) ifTrue: [
		((value @env0:>= 0) @env0:and: [value @env0:<= 255]) ifTrue: [^ value].
		OverflowError ___signal___: '%c arg not in range(256)'].
	((value isKindOf: ByteArray) @env0:and: [value @env0:size @env0:= 1]) ifTrue: [^ value @env0:at: 1].
	"A bytes-like of the WRONG LENGTH reports that length rather than just its
	type -- ``not a bytes object of length 2'' (test_format
	test_bytes_and_bytearray_format), which the generic message below cannot
	say."
	(value isKindOf: ByteArray) ifTrue: [
		TypeError ___signal___:
			('%c requires an integer in range(256) or a single byte, not a '
				@env0:, (bytes ___pyTypeNameOf___: value)
				@env0:, ' object of length ' @env0:, value @env0:size @env0:printString)].
	"CPython's byte_converter formats the type with %T, i.e. the FULLY
	QUALIFIED module.qualname -- unlike the %x/%o/%d converters next door,
	which print the bare tp_name.  test_mod pins both spellings."
	TypeError ___signal___: ('%c requires an integer in range(256) or a single byte, not '
		@env0:, (bytes ___pyQualifiedTypeNameOf___: value))

]

{ #category : 'Grail-String Operations' }
ByteArray >> ___modEmit___: value conv: conv flags: flags width: width precision: precision into: out [
	"Emit one formatted %-field (conv is the conversion byte) into the ByteArray
	stream ``out''.  b/s/a produce a byte sequence (precision truncates, width
	pads with spaces); c is a single byte; the numeric conversions render ASCII
	via the shared str %-converter."

	| content leftAlign num res |
	leftAlign := flags @env0:includes: $-.
	"b (98) / s (115) / a (97) / r (114): byte-sequence conversions.  %r is an
	ALIAS for %a here (PEP 461) and was missing, so b'%r' % b'ghi' fell through
	to the NUMERIC branch and raised ``%r format: a real number is required,
	not bytes'' (test_format test_bytes_and_bytearray_format)."
	((conv @env0:= 98) @env0:or: [(conv @env0:= 115) @env0:or: [
		(conv @env0:= 97) @env0:or: [conv @env0:= 114]]]) ifTrue: [
		((conv @env0:= 97) @env0:or: [conv @env0:= 114])
			ifTrue: [ | s |
				s := (builtins instance ascii: value) @env0:asString.
				content := ByteArray @env0:new: s @env0:size.
				1 @env0:to: s @env0:size do: [:k | content @env0:at: k put: (s @env0:at: k) @env0:codePoint] ]
			ifFalse: [ content := self ___modBytesArg___: value ].
		(precision ~~ nil @env0:and: [content @env0:size @env0:> precision]) ifTrue: [
			content := content @env0:copyFrom: 1 to: precision].
		^ self ___modPad___: content width: width leftAlign: leftAlign into: out ].
	"c (99): a single byte, width-padded (no precision)."
	conv @env0:= 99 ifTrue: [
		content := ByteArray @env0:with: (self ___modCharByte___: value).
		^ self ___modPad___: content width: width leftAlign: leftAlign into: out ].
	"numeric: d i u o x X e E f F g G -- render ASCII, emit as bytes."
	num := self ___modNumeric___: value conv: (Character @env0:codePoint: conv).
	res := builtins instance ___printfConvert___: num conv: (Character @env0:codePoint: conv)
		flags: flags width: width precision: precision.
	1 @env0:to: res @env0:size do: [:k | out @env0:nextPut: (res @env0:at: k) @env0:codePoint]

]

{ #category : 'Grail-String Operations' }
ByteArray >> ___modNumeric___: value conv: conv [
	"Resolve a numeric %-arg to a Smalltalk Integer/Float per the conversion,
	raising CPython's message on a type mismatch.  o/x/X require a strict
	integer (via __index__); e/E/f/F/g/G a float; d/i/u a real number."

	| tn |
	tn := self ___modTypeName___: value.
	((conv @env0:= $o) @env0:or: [(conv @env0:= $x) @env0:or: [conv @env0:= $X]]) ifTrue: [
		(value isKindOf: Integer) ifTrue: [^ value].
		(value ___hasIndexDunder___) ifTrue: [^ value __index__].
		TypeError ___signal___: ('%' @env0:, (String @env0:with: conv)
			@env0:, ' format: an integer is required, not ' @env0:, tn)].
	(#($e $E $f $F $g $G) @env0:includes: conv) ifTrue: [
		(value isKindOf: Integer) ifTrue: [^ value @env0:asFloat].
		(value isKindOf: Float) ifTrue: [^ value].
		(value ___respondsTo___: #'__float__') ifTrue: [^ value __float__].
		"bytes formatting has its OWN wording for a bad float operand -- plain
		``float argument required, not str'', where the d/i/u converters below
		use the ``%i format: ...'' shape.  test_format pins both spellings."
		TypeError ___signal___: ('float argument required, not ' @env0:, tn)].
	"d i u: a real number (int or float or __index__/__int__)."
	(value isKindOf: Integer) ifTrue: [^ value].
	(value isKindOf: Float) ifTrue: [^ value].
	(value ___hasIndexDunder___) ifTrue: [^ value __index__].
	(value ___respondsTo___: #'__int__') ifTrue: [^ value __int__].
	TypeError ___signal___: ('%' @env0:, (String @env0:with: conv)
		@env0:, ' format: a real number is required, not ' @env0:, tn)

]

{ #category : 'Grail-String Operations' }
ByteArray >> ___modPad___: content width: width leftAlign: leftAlign into: out [
	"Emit ``content'' (a ByteArray) into ``out'', space-padded to ``width''."

	| pad |
	pad := width @env0:- content @env0:size.
	(pad @env0:> 0 @env0:and: [leftAlign @env0:not]) ifTrue: [
		pad @env0:timesRepeat: [out @env0:nextPut: 32]].
	1 @env0:to: content @env0:size do: [:k | out @env0:nextPut: (content @env0:at: k)].
	(pad @env0:> 0 @env0:and: [leftAlign]) ifTrue: [
		pad @env0:timesRepeat: [out @env0:nextPut: 32]]

]

{ #category : 'Grail-String Operations' }
ByteArray >> ___modTypeName___: value [
	"CPython-facing type name for %-format error messages."

	^ bytes ___pyTypeNameOf___: value

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___pyDecodeUTF16___: enc [
	"Decode UTF-16 bytes to a str.  Plain 'utf-16' detects a leading BOM
	(FE FF = big-endian, FF FE = little-endian; default little-endian);
	'utf-16-le'/'utf-16-be' force the byte order.  Surrogate pairs are
	reassembled into supplementary codepoints."
	| e n start bigEndian ws i reported |
	e := enc @env0:asLowercase.
	n := self @env0:size. start := 1.
	((e @env0:= 'utf-16-be') or: [e @env0:= 'utf-16be'])
		ifTrue: [bigEndian := true]
		ifFalse: [((e @env0:= 'utf-16-le') or: [e @env0:= 'utf-16le'])
			ifTrue: [bigEndian := false]
			ifFalse: [
				bigEndian := false.
				(n @env0:>= 2) ifTrue: [
					((self @env0:at: 1) @env0:= 16rFE and: [(self @env0:at: 2) @env0:= 16rFF])
						ifTrue: [bigEndian := true. start := 3]
						ifFalse: [((self @env0:at: 1) @env0:= 16rFF and: [(self @env0:at: 2) @env0:= 16rFE])
							ifTrue: [bigEndian := false. start := 3]]]]].
	"Plain ``utf-16'' reports the order the BOM RESOLVED to, which is the
	name CPython uses -- and both refusals below have to agree on it."
	reported := (enc @env0:= 'utf-16')
		ifTrue: [bigEndian ifTrue: ['utf-16-be'] ifFalse: ['utf-16-le']]
		ifFalse: [enc].
	ws := AppendStream @env0:on: Unicode16 @env0:new.
	i := start.
	[i @env0:+ 1 @env0:<= n] @env0:whileTrue: [ | b0 b1 unit cp lo |
		b0 := self @env0:at: i. b1 := self @env0:at: i @env0:+ 1.
		unit := bigEndian ifTrue: [(b0 @env0:bitShift: 8) @env0:+ b1] ifFalse: [(b1 @env0:bitShift: 8) @env0:+ b0].
		"A HIGH SURROGATE PAIRS ONLY WITH A LOW ONE.  Having two more bytes
		is not enough -- this used to combine a high surrogate with WHATEVER
		followed, so ``b'[\x00\xd8]a\x00'.decode('utf-16-le')'' answered a
		circled digit two: 0x10000 + (0 bitShift: 10) + (16r61 - 16rDC00) is
		16r2461.  A wrong character, and the ``a'' after it eaten with it,
		for input CPython refuses outright.

		Leaving lo nil drops through to the lone-surrogate refusal below and
		advances by two, so the unit that did not pair is read again on its
		own -- which is why the survivor survives."
		lo := nil.
		((unit @env0:>= 16rD800) @env0:and: [(unit @env0:<= 16rDBFF) @env0:and: [i @env0:+ 3 @env0:<= n]])
			ifTrue: [ | b2 b3 v |
				b2 := self @env0:at: i @env0:+ 2. b3 := self @env0:at: i @env0:+ 3.
				v := bigEndian ifTrue: [(b2 @env0:bitShift: 8) @env0:+ b3] ifFalse: [(b3 @env0:bitShift: 8) @env0:+ b2].
				((v @env0:>= 16rDC00) @env0:and: [v @env0:<= 16rDFFF]) ifTrue: [lo := v]].
		lo @env0:isNil
			ifTrue: [cp := unit. i := i @env0:+ 2]
			ifFalse: [
				cp := 16r10000 @env0:+ (((unit @env0:- 16rD800) @env0:bitShift: 10) @env0:+ (lo @env0:- 16rDC00)).
				i := i @env0:+ 4].
		"A LONE SURROGATE IS AN ERROR, and has to be raised as one.

		``Character codePoint:'' refuses a surrogate -- GemStone has no such
		Character -- so this line used to die with an uncatchable OutOfRange
		(2723) rather than the UnicodeDecodeError CPython raises.  It fired
		for EVERY handler, ``strict'', ``replace'' and ``ignore'' alike,
		because the one-argument decode this runs under never receives them:
		``b'[\\x00\\x80\\xdc]\\x00'.decode('utf-16-le')'' took the session's
		error path instead of the program's.

		utf-32 already raised properly; this brings utf-16 alongside it.
		CPython's position is of the BYTES, and its end is exclusive, so a
		unit at stream index i spans i-1 to i+1 zero-based.

		The handler is still not honoured -- ``replace'' answers this error
		rather than U+FFFD -- because the decoder cannot see it; threading
		``errors'' through the one-argument form is its own change, and
		docs/Issues.md carries it.  A catchable error is the part that
		cannot wait."
		((cp @env0:>= 16rD800) @env0:and: [cp @env0:<= 16rDFFF]) ifTrue: [ | high |
			"The unit just consumed spans two bytes ending at i-1 (1-based),
			so zero-based it is [i-3, i-1) -- CPython's end is exclusive.

			CPYTHON NAMES THREE DIFFERENT CASES, and a handler reads the span
			as much as the message, so they cannot all be ``illegal encoding'':

			  * a HIGH surrogate that ran off the end -- fewer than two bytes
			    after it -- is ``unexpected end of data'', and spans from the
			    surrogate THROUGH THE END, so a dangling odd byte is part of
			    this one error rather than a second one;
			  * a HIGH surrogate followed by a unit that is not a low one is
			    ``illegal UTF-16 surrogate'', two bytes wide;
			  * an unpaired LOW surrogate is ``illegal encoding''."
			high := cp @env0:<= 16rDBFF.
			(high @env0:and: [i @env0:+ 1 @env0:> n]) ifTrue: [
				^ UnicodeDecodeError ___signalNew___:
					{ reported. self. i @env0:- 3. n. 'unexpected end of data' }
					kw: nil].
			^ UnicodeDecodeError ___signalNew___:
				{ reported. self. i @env0:- 3. i @env0:- 1.
				  high ifTrue: ['illegal UTF-16 surrogate'] ifFalse: ['illegal encoding'] }
				kw: nil].
		ws @env0:nextPut: (Character @env0:codePoint: cp)].
	"AN ODD TRAILING BYTE IS AN ERROR, not something to drop.

	The walk above advances two bytes at a time -- four across a surrogate
	pair -- so on exit either nothing is left or exactly ONE byte is: a byte
	that begins a unit nothing finishes.  It used to end the loop and simply
	vanish.  ``b'a\x00b'.decode('utf-16-le')'' answered 'a' where CPython
	raises, and answered 'a' under ``replace'' too, where CPython gives
	'a' followed by U+FFFD.  Losing a byte WITHOUT SAYING SO is a worse
	answer than either of them.

	Positioning it here is all the substituting handlers need:
	___decodeSubstituting___ reads start/end off the error and puts one
	replacement in that span.  It is also what ``surrogatepass'' and
	``surrogateescape'' fall through to, correctly -- half a unit is not a
	surrogate, and CPython refuses a truncated tail under both.

	utf-32 already length-checked and raised; this brings utf-16 alongside."
	i @env0:<= n ifTrue: [
		^ UnicodeDecodeError ___signalNew___:
			{ reported. self. i @env0:- 1. i. 'truncated data' }
			kw: nil].
	^ ws @env0:contents

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___pyDecodeUTF32___: enc [
	"Decode UTF-32 bytes: four-byte units, one code point each.

	Plain 'utf-32' sniffs a BOM and falls back to LITTLE-endian when there
	is none, which is what CPython does on the platforms Grail targets.  A
	length that is not a multiple of four, a unit beyond U+10FFFF, and a
	unit in the surrogate range are all UnicodeDecodeError -- the last
	because a surrogate is not a code point, only half of a UTF-16 spelling
	of one.

	Here rather than in _codecs for the reason str>>___pyEncodeUTF32___
	gives: a per-character Python loop is ~55us a character in Grail and
	timed test_codecs out."
	| data little size ws start |
	data := self.
	start := 1.
	little := true.
	(enc @env0:= 'utf-32') ifTrue: [
		(self @env0:size @env0:>= 4) ifTrue: [
			(((self @env0:at: 1) @env0:= 16rFF) and: [((self @env0:at: 2) @env0:= 16rFE)
				and: [((self @env0:at: 3) @env0:= 0) and: [(self @env0:at: 4) @env0:= 0]]])
				ifTrue: [little := true. start := 5]
				ifFalse: [
					(((self @env0:at: 1) @env0:= 0) and: [((self @env0:at: 2) @env0:= 0)
						and: [((self @env0:at: 3) @env0:= 16rFE) and: [(self @env0:at: 4) @env0:= 16rFF]]])
						ifTrue: [little := false. start := 5]]]]
		ifFalse: [
			((enc @env0:= 'utf-32-be') or: [enc @env0:= 'utf-32be'])
				ifTrue: [little := false]].
	size := self @env0:size @env0:- (start @env0:- 1).
	"POSITIONS, not just a message.  These raises carried only text, so
	``ex start'' answered nil -- which left every substituting handler with
	nothing to work from, and made the strict wording differ from CPython's
	too.  utf-16 was converted alongside; this is the same change for
	utf-32."
	(size @env0:\\ 4) @env0:= 0 ifFalse: [
		| tail |
		tail := self @env0:size @env0:- ((self @env0:size @env0:- start @env0:+ 1) @env0:\\ 4).
		^ UnicodeDecodeError ___signalNew___:
			{ enc. self. tail. tail @env0:+ 1. 'truncated data' } kw: nil].
	ws := AppendStream @env0:on: Unicode32 @env0:new.
	start @env0:to: self @env0:size @env0:by: 4 do: [:i | | cp |
		cp := little
			ifTrue: [(self @env0:at: i)
				@env0:+ ((self @env0:at: i @env0:+ 1) @env0:bitShift: 8)
				@env0:+ ((self @env0:at: i @env0:+ 2) @env0:bitShift: 16)
				@env0:+ ((self @env0:at: i @env0:+ 3) @env0:bitShift: 24)]
			ifFalse: [((self @env0:at: i) @env0:bitShift: 24)
				@env0:+ ((self @env0:at: i @env0:+ 1) @env0:bitShift: 16)
				@env0:+ ((self @env0:at: i @env0:+ 2) @env0:bitShift: 8)
				@env0:+ (self @env0:at: i @env0:+ 3)].
		(cp @env0:> 16r10FFFF or: [cp @env0:>= 16rD800 and: [cp @env0:<= 16rDFFF]])
			ifTrue: [
				"CPython names the four bytes of the offending unit, zero-based
				with an exclusive end, and words the surrogate case as a RANGE
				rather than ``surrogates not allowed''."
				^ UnicodeDecodeError ___signalNew___:
					{ enc. self. i @env0:- 1. i @env0:+ 3.
					  (cp @env0:> 16r10FFFF
						ifTrue: ['code point not in range(0x110000)']
						ifFalse: ['code point in surrogate code point range(0xd800, 0xe000)']) }
					kw: nil].
		ws @env0:nextPut: (Character @env0:codePoint: cp)].
	^ ws @env0:contents

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___pyDecodeUTF7___ [
	"Decode UTF-7 (RFC 2152), the inverse of bytes class >>
	___utf7FromCodePoints___:.

	A ``+'' opens a SHIFTED run of modified base64 holding UTF-16 code
	units.  The run ends at ``-'' (which is consumed) or at any character
	outside the base64 alphabet (which is not), or at the end of input.
	``+-'' is the escape for a literal ``+''.

	A surrogate PAIR inside a run combines into one code point; a LONE
	surrogate is kept as itself, which is why the result may have to be a
	PyStrSurrogate -- CPython decodes b'+3ADYAA-' to two lone surrogates
	rather than refusing it.

	Three ways a run can be malformed, each with CPython's wording: leftover
	bits worth six or more when a ``-'' arrives is a PARTIAL character; the
	same at end of input is UNTERMINATED; and a run with no base64 at all
	stopped by some other character is ILL-FORMED."
	| cps size i alphabet valueOf hasSurrogate result |
	size := self @env0:size.
	alphabet := 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'.
	valueOf := [:b | | idx |
		idx := alphabet @env0:indexOf: (Character @env0:codePoint: b).
		idx @env0:= 0 ifTrue: [nil] ifFalse: [idx @env0:- 1]].
	cps := OrderedCollection @env0:new.
	hasSurrogate := false.
	i := 1.
	[i @env0:<= size] @env0:whileTrue: [ | b |
		b := self @env0:at: i.
		b @env0:~= 43
			ifTrue: [
				"UTF-7 is a SEVEN-BIT encoding: a byte with the high bit set
				cannot appear in it at all.  Passing it through as a code point
				would decode b'\xff' to U+00FF, which is a plausible-looking
				wrong answer rather than the error CPython gives."
				b @env0:> 127 ifTrue: [
					^ UnicodeDecodeError ___signal___:
						'''utf7'' codec can''t decode byte: unexpected special character'].
				cps @env0:add: b. i := i @env0:+ 1]
			ifFalse: [
				(i @env0:< size and: [(self @env0:at: i @env0:+ 1) @env0:= 45])
					ifTrue: [cps @env0:add: 43. i := i @env0:+ 2]
					ifFalse: [ | acc bits j any pending |
						acc := 0. bits := 0. any := false. pending := nil.
						j := i @env0:+ 1.
						[j @env0:<= size and: [(valueOf @env0:value: (self @env0:at: j)) @env0:notNil]]
							@env0:whileTrue: [
								any := true.
								acc := (acc @env0:bitShift: 6)
									@env0:bitOr: (valueOf @env0:value: (self @env0:at: j)).
								bits := bits @env0:+ 6.
								[bits @env0:>= 16] @env0:whileTrue: [ | unit |
									bits := bits @env0:- 16.
									unit := (acc @env0:bitShift: bits @env0:negated) @env0:bitAnd: 16rFFFF.
									pending @env0:isNil
										ifTrue: [
											(unit @env0:>= 16rD800 and: [unit @env0:<= 16rDBFF])
												ifTrue: [pending := unit]
												ifFalse: [
													(unit @env0:>= 16rDC00 and: [unit @env0:<= 16rDFFF])
														ifTrue: [hasSurrogate := true].
													cps @env0:add: unit]]
										ifFalse: [
											(unit @env0:>= 16rDC00 and: [unit @env0:<= 16rDFFF])
												ifTrue: [
													cps @env0:add: 16r10000
														@env0:+ ((pending @env0:- 16rD800) @env0:bitShift: 10)
														@env0:+ (unit @env0:- 16rDC00)]
												ifFalse: [
													hasSurrogate := true.
													cps @env0:add: pending.
													(unit @env0:>= 16rD800 and: [unit @env0:<= 16rDBFF])
														ifTrue: [pending := unit]
														ifFalse: [cps @env0:add: unit. pending := nil]].
											(unit @env0:>= 16rDC00 and: [unit @env0:<= 16rDFFF])
												ifTrue: [pending := nil]]].
								j := j @env0:+ 1].
						pending @env0:isNil ifFalse: [
							hasSurrogate := true. cps @env0:add: pending. pending := nil].
						j @env0:> size
							ifTrue: [
								bits @env0:>= 6 ifTrue: [
									^ UnicodeDecodeError ___signal___:
										'''utf7'' codec can''t decode bytes: unterminated shift sequence'].
								i := j]
							ifFalse: [
								(self @env0:at: j) @env0:= 45
									ifTrue: [
										bits @env0:>= 6 ifTrue: [
											^ UnicodeDecodeError ___signal___:
												'''utf7'' codec can''t decode bytes: partial character in shift sequence'].
										i := j @env0:+ 1]
									ifFalse: [
										any ifFalse: [
											^ UnicodeDecodeError ___signal___:
												'''utf7'' codec can''t decode bytes: ill-formed sequence'].
										bits @env0:>= 6 ifTrue: [
											^ UnicodeDecodeError ___signal___:
												'''utf7'' codec can''t decode bytes: partial character in shift sequence'].
										i := j]]]]].
	hasSurrogate ifTrue: [
		^ PyStrSurrogate @env0:___fromCodePoints___: cps @env0:asArray].
	result := Unicode32 @env0:new: cps @env0:size.
	1 @env0:to: cps @env0:size do: [:k |
		result @env0:at: k put: (Character @env0:codePoint: (cps @env0:at: k))].
	^ result

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___pyDecodeUTF8Ignore___ [
	"UTF-8 decode with errors='ignore': decode well-formed sequences and skip
	the ill-formed ones exactly as CPython does.  (Strict decoding uses
	GemStone's decodeFromUTF8.)

	WELL-FORMED is the same rule ___signalUTF8DecodeError___ reports by: a
	lead in C2..F4, and a SECOND byte inside the range the lead allows --
	E0 needs A0.., ED needs ..9F, F0 needs 90.., F4 needs ..8F -- which is
	what excludes overlongs, values past U+10FFFF and encoded surrogates.
	This used to check only that each continuation byte looked like
	10xxxxxx, so ``ED B2 80'' was reassembled into U+DC80 and handed to a
	Unicode16 stream, which refuses a surrogate with an UNCATCHABLE
	OutOfRange (error 2723) -- the whole session died on
	``b'\xed\xb2\x80'.decode('utf-8', 'ignore')'' (test_codecs
	test_lone_surrogates).

	An ill-formed sequence drops its VALID PREFIX and resumes at the byte
	that broke it, CPython's error span: ``ED B2 80'' is three errors (ED,
	then B2 and 80 as bad leads), all skipped.  Code points are collected and
	turned into a string at the end, so a supplementary character widens the
	result instead of depending on the stream's class."

	| n i cps |
	n := self @env0:size. i := 1.
	cps := OrderedCollection @env0:new.
	[i @env0:<= n] @env0:whileTrue: [ | b0 cp len lo hi j good |
		b0 := self @env0:at: i.
		b0 @env0:< 16r80
			ifTrue: [cps @env0:add: b0. i := i @env0:+ 1]
			ifFalse: [
				(b0 @env0:< 16rC2 @env0:or: [b0 @env0:> 16rF4])
					ifTrue: [i := i @env0:+ 1]
					ifFalse: [
						lo := 16r80. hi := 16rBF.
						b0 @env0:< 16rE0
							ifTrue: [len := 2. cp := b0 @env0:bitAnd: 16r1F]
							ifFalse: [b0 @env0:< 16rF0
								ifTrue: [len := 3. cp := b0 @env0:bitAnd: 16r0F.
									b0 @env0:= 16rE0 ifTrue: [lo := 16rA0].
									b0 @env0:= 16rED ifTrue: [hi := 16r9F]]
								ifFalse: [len := 4. cp := b0 @env0:bitAnd: 16r07.
									b0 @env0:= 16rF0 ifTrue: [lo := 16r90].
									b0 @env0:= 16rF4 ifTrue: [hi := 16r8F]]].
						j := 1. good := true.
						[good @env0:and: [j @env0:< len]] @env0:whileTrue: [ | c |
							(i @env0:+ j) @env0:> n
								ifTrue: [good := false]
								ifFalse: [
									c := self @env0:at: i @env0:+ j.
									((j @env0:= 1)
										ifTrue: [c @env0:between: lo and: hi]
										ifFalse: [c @env0:between: 16r80 and: 16rBF])
											ifTrue: [cp := (cp @env0:bitShift: 6) @env0:+ (c @env0:bitAnd: 16r3F).
												j := j @env0:+ 1]
											ifFalse: [good := false]]].
						good
							ifTrue: [cps @env0:add: cp. i := i @env0:+ len]
							ifFalse: [i := i @env0:+ j]]]].
	^ bytes @env0:___stringFromCodePoints___: cps

]

{ #category : 'Grail-Buffer Protocol' }
ByteArray >> ___refuseIfBufferExported___ [
	"Raise CPython's BufferError when the receiver is being resized while a
	buffer export is live.  Checked by every bytearray operation that changes
	the SIZE; reads and in-place byte writes are unaffected, which is what the
	buffer protocol allows.

	Two kinds of export: a COUNTED one (a join, a ``with''), live until its
	release block runs, and a view a Python __release_buffer__ KEPT, live
	while anything still reaches it (___isHeldByAKeptView___:).  Both live in
	the one registry, so a session that has neither pays one nil test here."

	| reg |
	reg := SessionTemps @env0:current @env0:at: #'GrailBufferExports' otherwise: nil.
	reg @env0:isNil ifTrue: [^ self].
	((reg @env0:at: self otherwise: 0) @env0:> 0
		@env0:or: [self ___isHeldByAKeptView___: reg]) ifTrue: [
		^ BufferError ___signal___:
			'Existing exports of data: object cannot be re-sized'].
	^ self

]

{ #category : 'Grail-Search Methods' }
ByteArray >> ___replaceEmptyOld___: new count: count [
	"replace(b'', new, count): CPython inserts ``new'' at every gap -- before
	each byte and after the last -- for the first ``count'' gaps (all of them
	when count < 0).  A string of length n has n + 1 gaps, so b''.replace(b'',
	x) is x and b'AA'.replace(b'', b'*-') is b'*-A*-A*-'."
	| n newSize maxInsert result pos |
	n := self @env0:size.
	newSize := new @env0:size.
	maxInsert := n @env0:+ 1.
	((count @env0:>= 0) and: [count @env0:< maxInsert]) ifTrue: [maxInsert := count].
	self ___checkReplaceResultLen___: (n @env0:+ (maxInsert @env0:* newSize)).
	result := self ___translateResultClass___ ___new___: (n @env0:+ (maxInsert @env0:* newSize)).
	pos := 1.
	"insert ``new'' before each of the first maxInsert bytes"
	1 @env0:to: (n @env0:min: maxInsert) do: [:i |
		result @env0:replaceFrom: pos to: pos @env0:+ newSize @env0:- 1 with: new startingAt: 1.
		pos := pos @env0:+ newSize.
		result @env0:at: pos put: (self @env0:at: i). pos := pos @env0:+ 1].
	"the bytes after the last insertion, in one copy"
	(maxInsert @env0:< n) ifTrue: [
		result @env0:replaceFrom: pos to: pos @env0:+ (n @env0:- maxInsert) @env0:- 1 with: self startingAt: maxInsert @env0:+ 1.
		pos := pos @env0:+ (n @env0:- maxInsert)].
	"final gap after the last byte, when the whole (n+1) budget is available"
	(n @env0:< maxInsert) ifTrue: [
		result @env0:replaceFrom: pos to: pos @env0:+ newSize @env0:- 1 with: new startingAt: 1].
	^ result

]

{ #category : 'Grail-String Representation' }
ByteArray >> ___reprBody___ [
	"The ``b'...'''-style representation used by bytes repr."
	^ self ___reprBody___: false

]

{ #category : 'Grail-String Representation' }
ByteArray >> ___reprBody___: alwaysEscapeSingle [
	"The ``b'...'''-style representation shared by bytes and bytearray repr.
	Matches CPython: single quotes, unless the data holds a single quote and
	no double quote (then double quotes); escape backslash, \t, \n, \r and the
	active quote; other non-printable bytes as LOWERCASE \xNN; printable ASCII
	(32-126) literally.

	``alwaysEscapeSingle'' reproduces bytearray_repr, which backslash-escapes
	an apostrophe even when the chosen quote is a double quote -- so a
	bytearray holding one apostrophe reprs with a backslash before it, while
	the corresponding bytes object does not."
	| size hasSingle hasDouble quote out bs |
	size := self @env0:size.
	hasSingle := false. hasDouble := false.
	1 @env0:to: size do: [:i | | b |
		b := self @env0:at: i.
		(b @env0:= 39) ifTrue: [hasSingle := true].
		(b @env0:= 34) ifTrue: [hasDouble := true]].
	quote := (hasSingle @env0:and: [hasDouble @env0:not]) ifTrue: [34] ifFalse: [39].
	bs := Character @env0:codePoint: 92.
	out := AppendStream @env0:on: Unicode7 @env0:new.
	out @env0:nextPut: $b; @env0:nextPut: (Character @env0:codePoint: quote).
	1 @env0:to: size do: [:i | | b |
		b := self @env0:at: i.
		((b @env0:= 92) @env0:or: [(b @env0:= quote)
			@env0:or: [alwaysEscapeSingle @env0:and: [b @env0:= 39]]])
				ifTrue: [out @env0:nextPut: bs; @env0:nextPut: (Character @env0:codePoint: b)] ifFalse: [
		(b @env0:= 9)  ifTrue: [out @env0:nextPut: bs; @env0:nextPut: $t] ifFalse: [
		(b @env0:= 10) ifTrue: [out @env0:nextPut: bs; @env0:nextPut: $n] ifFalse: [
		(b @env0:= 13) ifTrue: [out @env0:nextPut: bs; @env0:nextPut: $r] ifFalse: [
		((b @env0:>= 32) @env0:and: [b @env0:<= 126]) ifTrue: [out @env0:nextPut: (Character @env0:codePoint: b)] ifFalse: [
		| hx | hx := (b @env0:printStringRadix: 16) @env0:asLowercase.
		(hx @env0:size @env0:= 1) ifTrue: [hx := '0' @env0:, hx].
		out @env0:nextPut: bs; @env0:nextPut: $x; @env0:nextPutAll: hx ]]]]]].
	out @env0:nextPut: (Character @env0:codePoint: quote).
	^ out @env0:contents

]

{ #category : 'Grail-Private' }
ByteArray >> ___resultCopyFrom___: start to: stop [
	"The receiver's bytes from start to stop, as a new object of its base type
	(___translateResultClass___), in one primitive copy.  The kernel's
	copyFrom:to: keeps the receiver's class, so a subclass got itself back
	(#2999)."

	| size result |
	size := stop @env0:- start @env0:+ 1.
	result := self ___translateResultClass___ ___new___: size.
	result @env0:replaceFrom: 1 to: size with: self startingAt: start.
	^ result

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> ___rsplitWhitespace___: maxsplit [
	"rsplit(None, maxsplit): like ___splitWhitespace___: but from the RIGHT --
	the piece before the maxsplit-th token (counting from the end) is kept
	whole (its trailing whitespace stripped, leading/internal retained).
	maxsplit < 0 means unlimited (identical to split)."
	| acc size i splits ws result done |
	(maxsplit @env0:< 0) ifTrue: [^ self ___splitWhitespace___].
	acc := OrderedCollection @env0:new.
	size := self @env0:size.
	ws := #(9 10 11 12 13 32).
	i := size.
	splits := 0.
	done := false.
	[(splits @env0:< maxsplit) and: [done @env0:not]] @env0:whileTrue: [
		[(i @env0:>= 1) and: [ws @env0:includes: (self @env0:at: i)]] @env0:whileTrue: [i := i @env0:- 1].
		(i @env0:< 1)
			ifTrue: [done := true]
			ifFalse: [ | stop |
				stop := i.
				[(i @env0:>= 1) and: [(ws @env0:includes: (self @env0:at: i)) @env0:not]] @env0:whileTrue: [i := i @env0:- 1].
				acc @env0:add: (self ___resultCopyFrom___: i @env0:+ 1 to: stop).
				splits := splits @env0:+ 1]].
	"left remainder: strip trailing whitespace, keep whole"
	[(i @env0:>= 1) and: [ws @env0:includes: (self @env0:at: i)]] @env0:whileTrue: [i := i @env0:- 1].
	(i @env0:>= 1) ifTrue: [acc @env0:add: (self ___resultCopyFrom___: 1 to: i)].
	result := list ___new___.
	acc @env0:reverseDo: [:p | result append: p].
	^ result

]

{ #category : 'Grail-Search Methods' }
ByteArray >> ___searchOperand___: sub [
	"Resolve a search / membership operand to an int byte value or a bytes-like
	object, honoring the two protocols CPython's converters use: __index__ (an
	int needle) and PEP 688's __buffer__ (a bytes-like needle).  Either can run
	arbitrary Python that shrinks a bytearray receiver mid-call; CPython holds a
	buffer export over the receiver and raises BufferError, which we reproduce
	by comparing the receiver's length across the conversion (gh-142560).

	Before this existed an arbitrary object fell through to the sub-sequence
	branch, where ``sub @env0:size'' on a PythonInstance answers 0, so
	``ba.find(obj)'' silently reported an empty-needle match at index 0."

	| size0 resolved |
	"Fast paths -- the overwhelmingly common operands.  Neither can run Python
	code, so neither needs the stability check below."
	(sub isKindOf: bytes) ifTrue: [^ sub].
	(sub isKindOf: Integer) ifTrue: [^ sub].

	size0 := self @env0:size.
	resolved := nil.
	(sub ___respondsTo___: #'__buffer__:')
		ifTrue: [resolved := ByteArray ___exportBuffer___: sub]
		ifFalse: [
			(sub ___hasIndexDunder___) ifTrue: [
				resolved := bytes ___coerceIndex___: sub]].
	resolved @env0:isNil ifTrue: [
		TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (bytes ___pyTypeNameOf___: sub) @env0:, '''')].
	self @env0:size @env0:= size0 ifFalse: [
		BufferError ___signal___:
			'Existing exports of data: object cannot be re-sized'].
	^ resolved

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___signalUTF8DecodeError___ [
	"Raise the UnicodeDecodeError that GemStone's decodeFromUTF8 could not.

	decodeFromUTF8 is all-or-nothing: it raises ArgumentError on the first
	ill-formed byte and says nothing about WHERE, so the strict path used
	to raise ``'utf-8' codec can't decode bytes: invalid continuation
	byte'' -- one wording for every kind of malformation, no position, and
	no arguments for a handler to read.

	So the input is re-scanned here to find the first ill-formed sequence.
	Only on the failure path, which has already lost, so the second pass
	costs nothing that matters.  CPython's three reasons, and its spans:

	  * a byte that cannot LEAD (0x80..0xC1, 0xF5..0xFF) is 'invalid start
	    byte', one byte wide;
	  * a byte that is not a legal CONTINUATION of the lead -- including
	    the narrower ranges 0xE0/0xED/0xF0/0xF4 impose, which is what
	    rejects overlongs and encoded surrogates -- is 'invalid
	    continuation byte', as wide as the VALID PREFIX consumed so far;
	  * running off the end mid-sequence is 'unexpected end of data', as
	    wide as the bytes that are there.

	If the re-scan finds nothing ill-formed -- decodeFromUTF8 refused for a
	reason this does not model -- the whole input is blamed, which is no
	worse than the single message it replaces."

	| n i |
	n := self @env0:size.
	i := 1.
	[i @env0:<= n] @env0:whileTrue: [
		| b len j ok lo hi |
		b := self @env0:at: i.
		b @env0:< 128
			ifTrue: [len := 1]
			ifFalse: [
				(b @env0:< 16rC2 or: [b @env0:> 16rF4]) ifTrue: [
					^ UnicodeDecodeError ___signalNew___:
						{ 'utf-8'. self. i @env0:- 1. i. 'invalid start byte' }
						kw: nil].
				len := b @env0:< 16rE0 ifTrue: [2] ifFalse: [b @env0:< 16rF0 ifTrue: [3] ifFalse: [4]]].
		len @env0:> 1 ifTrue: [
			j := 1.
			[j @env0:< len] @env0:whileTrue: [
				"The first continuation byte carries the range restriction that
				makes overlongs and surrogates ill-formed; the rest are plain
				0x80..0xBF."
				lo := 16r80. hi := 16rBF.
				j @env0:= 1 ifTrue: [
					b @env0:= 16rE0 ifTrue: [lo := 16rA0].
					b @env0:= 16rED ifTrue: [hi := 16r9F].
					b @env0:= 16rF0 ifTrue: [lo := 16r90].
					b @env0:= 16rF4 ifTrue: [hi := 16r8F]].
				(i @env0:+ j) @env0:> n ifTrue: [
					^ UnicodeDecodeError ___signalNew___:
						{ 'utf-8'. self. i @env0:- 1. n. 'unexpected end of data' }
						kw: nil].
				ok := (self @env0:at: i @env0:+ j) @env0:between: lo and: hi.
				ok ifFalse: [
					^ UnicodeDecodeError ___signalNew___:
						{ 'utf-8'. self. i @env0:- 1. i @env0:- 1 @env0:+ j.
						  'invalid continuation byte' }
						kw: nil].
				j := j @env0:+ 1]].
		i := i @env0:+ len].
	^ UnicodeDecodeError ___signalNew___:
		{ 'utf-8'. self. 0. n. 'invalid continuation byte' } kw: nil

]

{ #category : 'Grail-Padding Methods' }
ByteArray >> ___spaceByteString___ [
	"A length-1 bytes holding the ASCII space -- the default fill for the
	no-fill center/ljust/rjust forms, passed through the same (int-rejecting)
	fill validation as an explicit fill argument."
	| b |
	b := bytes ___new___: 1.
	b @env0:at: 1 put: 32.
	^ b

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> ___splitAtSep___: sep max: maxsplit [
	"The parts of the receiver between occurrences of ``sep'' (a non-empty
	bytes-like), left to right, splitting at most ``maxsplit'' times
	(unlimited when negative).  Each part is copied once, with a primitive
	copy.  Appending a byte at a time copied the part so far for every
	byte, so a 128 KB part took 600 ms (#3006).  With no split, an exact
	bytes answers itself as the only part, as CPython's does."
	| parts mySize sepSize first last start i count |
	mySize := self @env0:size.
	sepSize := sep @env0:size.
	first := sep @env0:at: 1.
	last := mySize @env0:- sepSize @env0:+ 1.
	parts := list ___new___.
	start := 1.
	i := 1.
	count := 0.
	[(i @env0:<= last) and: [(maxsplit @env0:< 0) or: [count @env0:< maxsplit]]] @env0:whileTrue: [
		| match j |
		match := (self @env0:at: i) == first.
		j := 2.
		[match and: [j @env0:<= sepSize]] @env0:whileTrue: [
			match := (self @env0:at: i @env0:+ j @env0:- 1) == (sep @env0:at: j).
			j := j @env0:+ 1].
		match
			ifTrue: [
				parts append: (self ___resultCopyFrom___: start to: i @env0:- 1).
				i := i @env0:+ sepSize.
				start := i.
				count := count @env0:+ 1]
			ifFalse: [i := i @env0:+ 1]].
	count == 0 ifTrue: [
		parts append: self ___unchangedResult___.
		^ parts].
	parts append: (self ___resultCopyFrom___: start to: mySize).
	^ parts

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> ___splitLinesKeeping___: keep [
	"The lines of the receiver, split at LF, CR and CR LF, each with its
	break when ``keep''.  A last line without a break is included; there is
	no empty line after a final break.  Each line is copied once, with a
	primitive copy.  Appending a byte at a time copied the line so far for
	every byte, so a 128 KB line took 600 ms (#3006).  With no break, an
	exact bytes answers itself as the only line, as CPython's does."
	| parts size start i |
	size := self @env0:size.
	parts := list ___new___.
	start := 1.
	i := 1.
	[i @env0:<= size] @env0:whileTrue: [
		| byte |
		byte := self @env0:at: i.
		((byte == 10) or: [byte == 13])
			ifTrue: [ | eol |
				eol := ((byte == 13) and: [(i @env0:< size) and: [(self @env0:at: i @env0:+ 1) == 10]])
					ifTrue: [i @env0:+ 1]
					ifFalse: [i].
				parts append: (self ___resultCopyFrom___: start to: (keep ifTrue: [eol] ifFalse: [i @env0:- 1])).
				i := eol @env0:+ 1.
				start := i]
			ifFalse: [i := i @env0:+ 1]].
	start @env0:<= size ifTrue: [
		parts append: (start == 1
			ifTrue: [self ___unchangedResult___]
			ifFalse: [self ___resultCopyFrom___: start to: size])].
	^ parts

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> ___splitWhitespace___ [
	"split() / split(None): split on runs of ASCII whitespace
	(HT LF VT FF CR SP), discarding empty parts (no leading/trailing/
	repeated-whitespace empty strings).  Each token is one copy of the
	receiver's bytes, as its base type: the tokens were always bytes, so a
	bytearray split into bytes, and each grew by one concatenation a byte
	(#2999)."
	| parts mySize ws i start |
	parts := list ___new___.
	mySize := self @env0:size.
	ws := #(9 10 11 12 13 32).
	i := 1.
	[i @env0:<= mySize] @env0:whileTrue: [
		[(i @env0:<= mySize) and: [ws @env0:includes: (self @env0:at: i)]] @env0:whileTrue: [i := i @env0:+ 1].
		start := i.
		[(i @env0:<= mySize) and: [(ws @env0:includes: (self @env0:at: i)) @env0:not]] @env0:whileTrue: [i := i @env0:+ 1].
		(i @env0:> start) ifTrue: [parts append: (self ___resultCopyFrom___: start to: i @env0:- 1)]].
	^ parts

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> ___splitWhitespace___: maxsplit [
	"split(None, maxsplit): at most maxsplit splits on runs of ASCII
	whitespace, from the LEFT.  The piece after the maxsplit-th token is kept
	whole -- its leading whitespace stripped, internal/trailing retained.
	maxsplit < 0 means unlimited."
	| parts size i splits ws |
	(maxsplit @env0:< 0) ifTrue: [^ self ___splitWhitespace___].
	parts := list ___new___.
	size := self @env0:size.
	ws := #(9 10 11 12 13 32).
	i := 1.
	splits := 0.
	[splits @env0:< maxsplit] @env0:whileTrue: [
		| start |
		[(i @env0:<= size) and: [ws @env0:includes: (self @env0:at: i)]] @env0:whileTrue: [i := i @env0:+ 1].
		(i @env0:> size) ifTrue: [^ parts].
		start := i.
		[(i @env0:<= size) and: [(ws @env0:includes: (self @env0:at: i)) @env0:not]] @env0:whileTrue: [i := i @env0:+ 1].
		parts append: (self ___resultCopyFrom___: start to: i @env0:- 1).
		splits := splits @env0:+ 1].
	"remainder: strip leading whitespace, keep the rest whole"
	[(i @env0:<= size) and: [ws @env0:includes: (self @env0:at: i)]] @env0:whileTrue: [i := i @env0:+ 1].
	(i @env0:<= size) ifTrue: [parts append: (self ___resultCopyFrom___: i to: size)].
	^ parts

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> ___substituteFor___: data from: lo to: hi errors: errors [
	"What one refused byte range contributes under a substituting policy.

	``replace'' answers ONE U+FFFD for the whole range and
	``backslashreplace'' one escape per BYTE -- CPython's own asymmetry,
	which is why the range is passed rather than a single index."

	| out digits |
	(errors @env0:= 'ignore') ifTrue: [^ ''].
	(errors @env0:= 'replace') ifTrue: [^ String @env0:with: (Character @env0:codePoint: 16rFFFD)].
	"Two lowercase hex digits from a table, as ___unencodable___ does.
	Not printStringRadix:, which answers GemStone's ``16r80'' notation."
	digits := '0123456789abcdef'.
	out := WriteStream @env0:on: String @env0:new.
	lo @env0:to: hi do: [:i | | b |
		b := data @env0:at: i.
		out @env0:nextPut: $\.
		out @env0:nextPut: $x.
		out @env0:nextPut: (digits @env0:at: (b @env0:bitShift: -4) @env0:+ 1).
		out @env0:nextPut: (digits @env0:at: (b @env0:bitAnd: 15) @env0:+ 1)].
	^ out @env0:contents

]

{ #category : 'Grail-Translation Methods' }
ByteArray >> ___translateResultClass___ [
	"CPython's translate() / string methods on a SUBCLASS return the base
	type, never the subclass -- bytearray subclasses yield bytearray, bytes
	subclasses yield bytes."

	^ (self isKindOf: bytearray) ifTrue: [bytearray] ifFalse: [ByteArray]

]

{ #category : 'Grail-Private' }
ByteArray >> ___unchangedResult___ [
	"What a method answers when it changes nothing (a pad to a width the
	receiver already fills, a prefix or suffix that is not there, a replace
	of no occurrences): an exact bytes ITSELF, as CPython answers it, and
	otherwise a new object of the base type -- never a subclass instance, and
	never a bytearray itself, which the caller could then mutate (#2999)."

	(self @env0:class @env0:== ByteArray) ifTrue: [^ self].
	^ self ___translateResultClass___ ___copyBytesOf___: self

]

{ #category : 'Grail-Concatenation' }
ByteArray >> __add__: other [
	"Concatenate bytes"
	| operand size1 size2 result |

	"Concatenate with any bytes-like object (bytes / bytearray / subclasses).
	A non-bytes-like operand is a TypeError -- built from the Python type NAMES
	(``can't concat str to bytes''); appending the class OBJECT to the message
	string used to blow up with an uncatchable MNU (Unicode7 class do:).

	Any BUFFER is bytes-like here, as bytes_concat reads its operand with
	PyObject_GetBuffer: ``b'' + memoryview(x)'' and ``b'' + array.array(...)''
	concatenate their bytes.  memoryview() is Grail's test of a buffer
	(___bytesOfBuffer___:), and, as in bytes_concat, ANY failure to read one
	is the concat TypeError.  http.client's send() found it: a socket's
	``data += chunk'' refused an array, and the fallback sent it item by item."
	operand := other.
	(other isKindOf: bytes) ifFalse: [
		operand := [ByteArray ___bytesOfBuffer___: other]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		operand @env0:isNil ifTrue: [
			^ TypeError ___signal___: ('can''t concat '
				@env0:, (other @env1:__class__ @env1:__name__)
				@env0:, ' to '
				@env0:, (self @env1:__class__ @env1:__name__))]
	].

	size1 := self @env0:size.
	size2 := operand @env0:size.
	result := self ___translateResultClass___ ___new___: (size1 @env0:+ size2).

	"Two primitive copies.  A loop of at:put: cost ~38 ns a byte, so
	``data += chunk'' on a megabyte took 38 ms (#2974)."
	result @env0:replaceFrom: 1 to: size1 with: self startingAt: 1.
	result @env0:replaceFrom: size1 @env0:+ 1 to: size1 @env0:+ size2 with: operand startingAt: 1.

	^ result

]

{ #category : 'Grail-Buffer Protocol' }
ByteArray >> __buffer__: flags [
	"PEP 688: a view onto the receiver's bytes, as bytes_getbuffer and
	bytearray_getbuffer export them; a subclass's own __buffer__ reaches it
	through super().  flags is the C int PyBUF_* mask, and this view meets
	every one of them."

	(flags isKindOf: Integer) ifFalse: [
		^ TypeError ___signal___: ('''' @env0:, (bytes ___pyTypeNameOf___: flags)
			@env0:, ''' object cannot be interpreted as an integer')].
	(flags @env0:between: -2147483648 and: 2147483647) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large to convert to C int'].
	^ memoryview ___over___: self format: 'B'

]

{ #category : 'Grail-Type' }
ByteArray >> __bytes__ [
	"bytes(obj) protocol hook.  CPython defines bytes.__bytes__ (gh-100242)
	returning a plain ``bytes'' -- for a bytes SUBCLASS instance it returns a
	base-class copy, not the subclass."

	| size result |
	(self @env0:class == ByteArray) ifTrue: [^ self].
	size := self @env0:size.
	result := ByteArray @env0:new: size.
	result @env0:replaceFrom: 1 to: size with: self startingAt: 1.
	^ result

]

{ #category : 'Grail-Type' }
ByteArray >> __class__ [
	"Return the Python type -- the receiver's ACTUAL class, so a
	``class MyBytes(bytes)'' instance reports MyBytes while a plain
	bytes literal still reports bytes (a bytes literal's class IS the
	ByteArray kernel, which is the ``bytes'' type object)."
	^ self @env0:class

]

{ #category : 'Grail-Sequence Protocol' }
ByteArray >> __contains__: rawItem [
	"Python membership: ``int in bytes'' tests for that byte value (which must
	be in range(0, 256), else ValueError); ``bytes/bytearray in bytes'' does a
	subsequence search (itsdangerous's ``self.sep not in signed_value'' with a
	bytes sep relies on it).  Any other type -- None, float, str -- is a
	TypeError (``'a' in b'abc''' raises, matching CPython)."

	| item |
	item := self ___searchOperand___: rawItem.
	(item isKindOf: Integer) ifTrue: [
		self ___checkByteValue___: item.
		^ self @env0:includes: item
	].
	(item isKindOf: ByteArray) ifTrue: [
		"An empty subsequence is always contained (CPython); GemStone's
		indexOfSubCollection: reports 0 (not found) for it."
		item @env0:isEmpty ifTrue: [^ true].
		^ (self @env0:indexOfSubCollection: item) @env0:> 0
	].
	^ TypeError ___signal___: ('a bytes-like object is required, not '''
		@env0:, (bytes ___pyTypeNameOf___: item) @env0:, '''')

]

{ #category : 'Grail-Introspection' }
ByteArray >> __dict__ [
	<grailSubclassInstanceDict>
	"``obj.__dict__'' for a bytes / bytearray SUBCLASS instance -- a live view
	of its dynamic-instVar storage, the same one PythonInstance publishes.
	Subclassing bytes is how user code attaches attributes (``a.x = 10''), and
	copy / pickle round-trips need to enumerate them.  An EXACT bytes or
	bytearray has no instance dict, exactly as in CPython."

	((self @env0:class == ByteArray) @env0:or: [self @env0:class == bytearray])
		ifTrue: [
			^ AttributeError ___signal___: ('''' @env0:, (bytes ___pyTypeNameOf___: self)
				@env0:, ''' object has no attribute ''__dict__''')].
	^ self ___grailInstanceDictView___

]

{ #category : 'Grail-Comparison' }
ByteArray >> __eq__: other [
	"Compare bytes for equality"
	| otherClass size |
	otherClass := other @env0:class.

	"Equal only to a bytes-like object (bytes / bytearray / subclasses); CPython
	compares bytes and bytearray by value across the two types."
	(other isKindOf: bytes) ifFalse: [
		"...and a memoryview by ITS rule: bytes answers NotImplemented to one,
		and the reflected memoryview.__eq__ compares the buffers, so
		``b'abc' == memoryview(b'abc')'' is True.  Asked directly here rather than
		by answering NotImplemented, because Grail's own code sends __eq__: and
		expects a Boolean."
		(other isKindOf: memoryview) ifTrue: [^ other __eq__: self].
		"Anything else: NotImplemented, as CPython's bytes_richcompare answers,
		so ___cmpEq___ gives the OTHER operand's __eq__ its turn and falls back
		to identity when it has none -- str, list and tuple already do this.
		Answering false skipped the reflected side: ``b'x' == Binary(b'x')''
		(xmlrpc.client, whose __eq__ compares its data) was False, and
		``b'x' == ALWAYS_EQ'' too."
		^ NotImplemented
	].

	"Check sizes"
	size := self @env0:size.
	(size @env0:= other @env0:size) ifFalse: [
		^ false
	].

	"Compare each byte"
	1 @env0:to: size do: [:i |
		| myByte otherByte |
		myByte := self @env0:at: i.
		otherByte := other @env0:at: i.
		(myByte @env0:= otherByte) ifFalse: [
			^ false
		]
	].

	^ true

]

{ #category : 'Grail-Sequence Protocol' }
ByteArray >> __getitem__: index [
	"Get byte at index (0-based, supports negative indices) or a slice."
	| idx size |
	(index isKindOf: slice) ifTrue: [
		^ self ___getslice___: index start
			_: index stop
			_: index step
	].
	"Non-integer, non-slice index: catchable TypeError instead of an
	uncatchable env-0 comparison DNU on the index."
	((index isKindOf: Integer)
		or: [index ___hasIndexDunder___]) ifFalse: [
		TypeError ___signal___: (self ___indexTypeName___
			@env0:, ' indices must be integers or slices, not '
			@env0:, (bytes ___pyTypeNameOf___: index))].
	"__index__ may run Python code that mutates the receiver, so coerce the
	index BEFORE reading the size."
	idx := bytes ___coerceIndex___: index.
	size := self @env0:size.

	"Handle negative indices"
	(idx @env0:< 0) ifTrue: [
		idx := size @env0:+ idx
	].

	"Check bounds"
	((idx @env0:< 0) or: [
		idx @env0:>= size
	]) ifTrue: [
		IndexError ___signal___: 'index out of range'
	].

	"Return byte value (convert to 1-based index)"
	^ self @env0:at: (idx @env0:+ 1)

]

{ #category : 'Grail-Pickle Support' }
ByteArray >> __getnewargs__ [
	"CPython's bytes.__getnewargs__: the bytes themselves, as a plain bytes
	(Objects/bytesobject.c:2664-2668).  A Python subclass of bytes inherits it
	and answers its value unwrapped, as str's does (CharacterCollection >>
	__getnewargs__)."

	| tupleClass |
	tupleClass := Python @env0:at: #tuple otherwise: Array.
	^ tupleClass @env0:withAll: { ByteArray @env0:withAll: self }

]

{ #category : 'Grail-Hashing' }
ByteArray >> __hash__ [
	"Return hash of bytes"
	^ self @env0:hash

]

{ #category : 'Grail-Sequence Protocol' }
ByteArray >> __len__ [
	"Return the number of bytes"
	^ self @env0:size

]

{ #category : 'Grail-String Operations' }
ByteArray >> __mod__: args [
	"``bytes % args'' printf-style formatting (PEP 461).  Byte-native engine:
	%b/%s take a bytes-like (or __bytes__) object; %a is ascii(obj); %c is an
	int in range(256) or a single byte; %d %i %u %o %x %X %e %E %f %F %g %G are
	numeric (rendered ASCII via the shared str %-converter); %% is a literal %.
	Mapping form %(key)conv indexes a dict by the (bytes) key (balanced parens).
	Flags, width and precision (including '*' args) are honored.  The result is
	the receiver's own type (bytes -> bytes, bytearray -> bytearray)."

	| n out i isMap argSeq argIdx nextArg content result fmt checkStable |
	n := self @env0:size.
	"Drive the scan off a SNAPSHOT of the format bytes.  A conversion can run
	arbitrary Python (%a calls repr, %s calls str, a '*' width calls __index__)
	and that code may clear or shrink a bytearray receiver -- indexing the live
	object with the captured length then died with an uncatchable GemStone
	OffsetError (CPython's gh-142557 crash, same cause)."
	fmt := ByteArray @env0:new: n.
	fmt @env0:replaceFrom: 1 to: n with: self startingAt: 1.
	"CPython holds a buffer export over the format string for the duration, so
	a mid-format mutation is a BufferError.  Grail has no export machinery;
	compare the length instead, which catches every case the tests describe."
	checkStable := [
		self @env0:size @env0:= n ifFalse: [
			BufferError ___signal___:
				'Existing exports of data: object cannot be re-sized']].
	out := AppendStream @env0:on: ByteArray @env0:new.
	"CPython's mapping test, shared with str's -- see CharacterCollection
	class >> ___percentOperandIsMapping___:forBytes:.  Bytes and bytearray are
	not mappings HERE, though str's % treats them as one."
	isMap := CharacterCollection ___percentOperandIsMapping___: args forBytes: true.
	"Only a TUPLE unpacks into positional arguments; a list is a single value
	(tuple is an Array subclass, so one test covers both).  See the fuller note
	in CharacterCollection>>__mod__: -- unpacking OrderedCollection too meant a
	list operand formatted only its first element.  A MAPPING is a single
	positional value too, as in str's: ``b'%r' % {}'' is b'{}'."
	(isMap @env0:not @env0:and: [args isKindOf: Array]) ifTrue: [argSeq := args]
		ifFalse: [argSeq := Array @env0:with: args].
	argIdx := 1.
	nextArg := [ | v |
		argIdx @env0:> argSeq @env0:size ifTrue: [
			TypeError ___signal___: 'not enough arguments for format string'].
		v := argSeq @env0:at: argIdx. argIdx := argIdx @env0:+ 1. v ].
	i := 1.
	[i @env0:<= n] @env0:whileTrue: [
		| byte |
		byte := fmt @env0:at: i.
		byte @env0:= 37 ifFalse: [ out @env0:nextPut: byte. i := i @env0:+ 1 ]
		ifTrue: [
			| key flags width precision conv value |
			i := i @env0:+ 1.
			i @env0:> n ifTrue: [ValueError ___signal___: 'incomplete format'].
			"mapping key: %(...) matching balanced parens"
			key := nil.
			(fmt @env0:at: i) @env0:= 40 ifTrue: [
				| depth start kk klen |
				i := i @env0:+ 1. start := i. depth := 1.
				[depth @env0:> 0] @env0:whileTrue: [
					i @env0:> n ifTrue: [ValueError ___signal___: 'incomplete format key'].
					(fmt @env0:at: i) @env0:= 40 ifTrue: [depth := depth @env0:+ 1].
					(fmt @env0:at: i) @env0:= 41 ifTrue: [depth := depth @env0:- 1].
					depth @env0:> 0 ifTrue: [i := i @env0:+ 1]].
				"Key is always a plain (hashable) bytes -- a slice of a bytearray
				receiver would be an unhashable bytearray, unusable as a dict key."
				klen := i @env0:- start.
				kk := bytes @env0:___new___: klen.
				kk @env0:replaceFrom: 1 to: klen with: fmt startingAt: start.
				key := kk.
				i := i @env0:+ 1].
			"flags: - + space # 0  (45 43 32 35 48)"
			flags := OrderedCollection @env0:new.
			[i @env0:<= n @env0:and: [ | c | c := fmt @env0:at: i.
				(c @env0:= 45) @env0:or: [(c @env0:= 43) @env0:or: [(c @env0:= 32) @env0:or: [
					(c @env0:= 35) @env0:or: [c @env0:= 48]]]] ]]
				@env0:whileTrue: [
					flags @env0:add: (Character @env0:codePoint: (fmt @env0:at: i)). i := i @env0:+ 1 ].
			"width: digits or '*' (consumes an arg; negative -> '-' flag)"
			width := 0.
			(i @env0:<= n @env0:and: [(fmt @env0:at: i) @env0:= 42]) ifTrue: [
				width := (nextArg @env0:value) @env0:asInteger.
				checkStable @env0:value.
				width @env0:< 0 ifTrue: [ flags @env0:add: $-. width := width @env0:abs ].
				i := i @env0:+ 1
			] ifFalse: [
				[i @env0:<= n @env0:and: [ | c | c := fmt @env0:at: i. (c @env0:>= 48) @env0:and: [c @env0:<= 57]]]
					@env0:whileTrue: [
						width := (width @env0:* 10) @env0:+ ((fmt @env0:at: i) @env0:- 48).
						"As str's: past a Py_ssize_t, in CPython's words."
						width @env0:> 16r7FFFFFFFFFFFFFFF ifTrue: [
							ValueError ___signal___: 'width too big'].
						i := i @env0:+ 1 ]].
			"precision: '.' then digits or '*'  ('.' alone means 0)"
			precision := nil.
			(i @env0:<= n @env0:and: [(fmt @env0:at: i) @env0:= 46]) ifTrue: [
				i := i @env0:+ 1.
				(i @env0:<= n @env0:and: [(fmt @env0:at: i) @env0:= 42]) ifTrue: [
					precision := (nextArg @env0:value) @env0:asInteger.
					checkStable @env0:value.
					precision @env0:< 0 ifTrue: [precision := nil].
					i := i @env0:+ 1
				] ifFalse: [
					precision := 0.
					[i @env0:<= n @env0:and: [ | c | c := fmt @env0:at: i. (c @env0:>= 48) @env0:and: [c @env0:<= 57]]]
						@env0:whileTrue: [
							precision := (precision @env0:* 10) @env0:+ ((fmt @env0:at: i) @env0:- 48).
							"A literal one past a C int is a ValueError, as str's is,
							and CPython words it differently for bytes."
							precision @env0:> 2147483647 ifTrue: [
								ValueError ___signal___: 'prec too big'].
							i := i @env0:+ 1 ]].
				"Same cap as str's %-format: an arbitrary-precision Integer here made
				``b'%.*d' % (sys.maxsize, 1)'' try to build a sys.maxsize-digit result
				and HANG the session.  bytes has its own %-engine, so capping str's
				alone just moved the hang -- test_format's testcommon exercises str,
				bytes AND bytearray with the same format string."
				(precision @env0:notNil @env0:and: [precision @env0:> 2147483647])
					ifTrue: [OverflowError ___signal___: 'precision too large']].
			"skip C length modifiers h l L (104 108 76)"
			[i @env0:<= n @env0:and: [ | c | c := fmt @env0:at: i.
				(c @env0:= 104) @env0:or: [(c @env0:= 108) @env0:or: [c @env0:= 76]] ]]
				@env0:whileTrue: [i := i @env0:+ 1].
			i @env0:> n ifTrue: [ValueError ___signal___: 'incomplete format'].
			conv := fmt @env0:at: i. i := i @env0:+ 1.
			conv @env0:= 37 ifTrue: [ out @env0:nextPut: 37 ]
			ifFalse: [
				"Unknown conversion: CPython names the character, its hex code and
				its 0-based index in the format string, and only this loop knows
				the index.  conv is at ``i - 1'' now that i has advanced."
				(bytes ___isBytesConversion___: conv) ifFalse: [
					ValueError ___signal___: ('unsupported format character '''
						@env0:, (String @env0:with: (Character @env0:codePoint: conv))
						@env0:, ''' (0x' @env0:, (conv @env0:printStringRadix: 16
							showRadix: false) @env0:asLowercase
						@env0:, ') at index ' @env0:, (i @env0:- 2) @env0:printString)].
				key @env0:notNil
					ifTrue: [
						"A keyed specifier needs a mapping, as in str's __mod__:."
						isMap ifFalse: [
							TypeError ___signal___: 'format requires a mapping'].
						value := args @env1:__getitem__: key]
					ifFalse: [value := nextArg @env0:value].
				self ___modEmit___: value conv: conv flags: flags width: width
					precision: precision into: out.
				checkStable @env0:value ]
		]
	].
	"Every positional argument must be consumed: ``b'no format' % 7'' is a
	TypeError, where Grail silently returned the format string.  Note the
	wording -- ``bytes formatting'', not str's ``string formatting'' -- and that
	a MAPPING right-hand side may leave keys, and itself, unreferenced."
	(isMap @env0:not @env0:and: [argIdx @env0:<= argSeq @env0:size]) ifTrue: [
		TypeError ___signal___:
			'not all arguments converted during bytes formatting'].
	content := out @env0:contents.
	result := self ___translateResultClass___ ___new___: content @env0:size.
	result @env0:replaceFrom: 1 to: content @env0:size with: content startingAt: 1.
	^ result

]

{ #category : 'Grail-Concatenation' }
ByteArray >> __mul__: count [
	"Repeat bytes count times"
	| n size result |
	n := count.

	"Validate count is an integer (an __index__ object counts, as in CPython;
	a float does not).  Anything else is the binary fallback's, as for str and
	list: the operand's __rmul__ answers first (``b'ab' * Obj()''), and
	CPython's TypeError names its type (``... non-int of type 'float''')."
	(n isKindOf: Integer) ifFalse: [
		(n ___hasIndexDunder___)
			ifTrue: [n := bytes ___coerceIndex___: n]
			ifFalse: [^ self ___binOpFallback___: n op: '*' reflected: #'__rmul__:']
	].
	"A count past sys.maxsize fits no index -- CPython's OverflowError, raised
	before it looks at the sign."
	n := n ___asRepeatCount___.

	"If count <= 0, return an empty object of the receiver's base type"
	(n @env0:<= 0) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	"b * 1 hands back the identical object when b is an EXACT bytes (CPython
	short-circuits the no-op repeat); a SUBCLASS instance (and any bytearray,
	which must stay mutable and distinct) still gets a fresh base-type object
	-- test_repeat_id_preserving checks both directions."
	(n @env0:= 1 and: [self @env0:class == ByteArray]) ifTrue: [^ self].

	size := self @env0:size.
	"CPython's two refusals, in its order: a RESULT whose length is past
	sys.maxsize is bytes' OverflowError (bytearray's is MemoryError,
	Objects/bytearrayobject.c:395), and one that fits but cannot be allocated is
	MemoryError -- here, past what a GemStone byte object holds -- rather than an
	uncatchable GemStone OutOfRange."
	(size @env0:* n) @env0:> 16r7FFFFFFFFFFFFFFF ifTrue: [
		(self isKindOf: bytearray) ifTrue: [MemoryError ___signal___: 'cannot allocate bytearray'].
		OverflowError ___signal___: 'repeated bytes are too long'
	].
	(size @env0:* n) @env0:> 1073741823 ifTrue: [
		MemoryError ___signal___: 'cannot allocate bytes object'
	].
	result := self ___translateResultClass___ ___new___: (size @env0:* n).
	result ___fillByRepeating___: self size: size.
	^ result

]

{ #category : 'Grail-Comparison' }
ByteArray >> __ne__: other [
	"Compare bytes for inequality: the bytes type's own comparison, never a
	subclass's __eq__ (___builtinEq___:), and a punt passed on for the
	reflected operand rather than negated."
	| result |
	result := self ___builtinEq___: other.
	(result @env0:== NotImplemented) ifTrue: [^ result].
	^ result @env0:not

]

{ #category : 'Grail-Buffer Protocol' }
ByteArray >> __release_buffer__: aView [
	"PEP 688: release aView, a view of the receiver's buffer, as
	wrap_releasebuffer does (Objects/typeobject.c): it must be a memoryview."

	(aView isKindOf: memoryview) ifFalse: [
		^ TypeError ___signal___: 'expected a memoryview object'].
	^ aView ___releasedBy___: self

]

{ #category : 'Grail-String Representation' }
ByteArray >> __repr__ [
	"Return the bytes representation, e.g. b'hello'."
	^ self ___reprBody___

]

{ #category : 'Grail-String Operations' }
ByteArray >> __rmod__: other [
	"``other % bytes'' -- CPython's bytes.__rmod__ always returns
	NotImplemented (it exists only so the binary-op protocol can fall through
	to the left operand's error), so ``object() % b'abc''' is a TypeError."

	^ NotImplemented

]

{ #category : 'Grail-Protocol Refusal' }
ByteArray >> __setitem__: index _: value [
	<grailProtocolRefusal>
	"bytes is immutable - raise TypeError"
	TypeError ___signal___: '''bytes'' object does not support item assignment'

]

{ #category : 'Grail-String Representation' }
ByteArray >> __str__ [
	"The bytes rendered as their repr is, b'...'.  Not SequenceableCollection's,
	which is marked <grailStandsForObjects> -- list's, tuple's and range's
	__str__ is object's in CPython -- while bytes and bytearray have a __str__
	of their own (bytes_str, which warns under -b), so ``bytes.__str__ is
	object.__str__'' stays False (#3230).  And not ``self __repr__'': bytes_str
	renders the bytes, so a subclass's __repr__ is not what str() shows
	(#3396).  bytearray's names the instance's class (bytearray >>
	___bytesRepr___)."

	^ self ___bytesRepr___

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> _decode: positional kw: kwargs [
	"Varargs form — handles ``bytes.decode()'' / ``bytes.decode(enc)''
	/ ``bytes.decode(enc, errors)'' / ``bytes.decode(errors='replace')''
	and the kwarg-only ``bytes.decode(encoding='latin1')''.  Werkzeug
	calls the kwarg-only form ``encode().decode(errors='replace')''
	for its WSGI encoding dance, which the fixed-arity selectors above
	don't catch."

	"Bound by Argument Clinic's rules (TypeError class >> ___argumentsOf___:...):
	an unknown keyword or a third argument used to be ignored."

	| values |
	values := TypeError @env0:___argumentsOf___: positional keywords: kwargs
		named: #('encoding' 'errors') positionalOnly: 0 required: 0 for: 'decode'.
	^ self
		decode: ((values @env0:at: 1) @env0:ifNil: ['utf-8'])
		_: ((values @env0:at: 2) @env0:ifNil: ['strict'])

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> _expandtabs: positional kw: kwargs [
	"Varargs form of expandtabs(tabsize=8) -- reached via the BoundMethod
	fallback (getattr(obj,'expandtabs')(...)), accepting tabsize positionally
	or as a keyword."

	| tabsize |
	positional @env0:size @env0:> 1 ifTrue: [
		TypeError ___signal___: ('expandtabs() takes at most 1 argument ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	tabsize := (positional @env0:size @env0:>= 1)
		@env0:ifTrue: [positional @env0:at: 1]
		@env0:ifFalse: [((kwargs @env0:isNil @env0:not) @env0:and: [kwargs @env0:includesKey: 'tabsize'])
			@env0:ifTrue: [kwargs @env0:at: 'tabsize'] @env0:ifFalse: [8]].
	^ self expandtabs: tabsize

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> _hex: positional kw: kwargs [
	"Varargs/keyword form: hex() / hex(sep) / hex(sep, bytes_per_sep) /
	hex(sep=..., bytes_per_sep=...)."
	| sep n |
	(positional @env0:size @env0:>= 1)
		ifTrue: [sep := positional @env0:at: 1]
		ifFalse: [
			(kwargs @env0:isNil @env0:not and: [kwargs @env0:includesKey: 'sep'])
				ifTrue: [sep := kwargs @env0:at: 'sep']
				ifFalse: [^ self hex]].
	n := (positional @env0:size @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [
			(kwargs @env0:isNil @env0:not and: [kwargs @env0:includesKey: 'bytes_per_sep'])
				ifTrue: [kwargs @env0:at: 'bytes_per_sep']
				ifFalse: [1]].
	^ self ___hexWithSep___: sep bytesPerSep: n

]

{ #category : 'Grail-Search Methods' }
ByteArray >> _replace: positional kw: kwargs [
	"Varargs form of replace(old, new, count=-1, /) -- reached via the
	BoundMethod fallback (getattr(obj,'replace')(...)) when the call has a
	keyword (the fixed-arity replace:_: / replace:_:_: fast paths take
	positionals only).  Every parameter is positional-only in CPython 3.14
	(Objects/clinic/bytesobject.c.h:791-792), so a keyword is refused, ``count''
	too: str.replace takes it by name, bytes.replace does not."

	| old new count |
	TypeError @env0:___refuseKeywordsIn___: kwargs for: self @env0:class @env0:___constructorName___ @env0:, '.replace'.
	positional @env0:size @env0:< 2 ifTrue: [
		TypeError ___signal___: ('replace() takes at least 2 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	positional @env0:size @env0:> 3 ifTrue: [
		TypeError ___signal___: ('replace() takes at most 3 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	old := positional @env0:at: 1.
	new := positional @env0:at: 2.
	count := (positional @env0:size @env0:>= 3)
		@env0:ifTrue: [positional @env0:at: 3]
		@env0:ifFalse: [-1].
	^ self replace: old _: new _: count

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> _rsplit: positional kw: kwargs [
	"Varargs form of rsplit(sep=None, maxsplit=-1) -- see _split:kw:."

	| sep maxsplit |
	positional @env0:size @env0:> 2 ifTrue: [
		TypeError ___signal___: ('rsplit() takes at most 2 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	sep := (positional @env0:size @env0:>= 1)
		@env0:ifTrue: [positional @env0:at: 1]
		@env0:ifFalse: [((kwargs @env0:isNil @env0:not) @env0:and: [kwargs @env0:includesKey: 'sep'])
			@env0:ifTrue: [kwargs @env0:at: 'sep'] @env0:ifFalse: [None]].
	maxsplit := (positional @env0:size @env0:>= 2)
		@env0:ifTrue: [positional @env0:at: 2]
		@env0:ifFalse: [((kwargs @env0:isNil @env0:not) @env0:and: [kwargs @env0:includesKey: 'maxsplit'])
			@env0:ifTrue: [kwargs @env0:at: 'maxsplit'] @env0:ifFalse: [-1]].
	^ self rsplit: sep _: maxsplit

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> _split: positional kw: kwargs [
	"Varargs form of split(sep=None, maxsplit=-1) -- reached via the
	BoundMethod fallback (getattr(obj,'split')(...)) when the fixed-arity
	fast path does not resolve.  sep=None splits on ASCII whitespace runs."

	| sep maxsplit |
	positional @env0:size @env0:> 2 ifTrue: [
		TypeError ___signal___: ('split() takes at most 2 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	sep := (positional @env0:size @env0:>= 1)
		@env0:ifTrue: [positional @env0:at: 1]
		@env0:ifFalse: [((kwargs @env0:isNil @env0:not) @env0:and: [kwargs @env0:includesKey: 'sep'])
			@env0:ifTrue: [kwargs @env0:at: 'sep'] @env0:ifFalse: [None]].
	maxsplit := (positional @env0:size @env0:>= 2)
		@env0:ifTrue: [positional @env0:at: 2]
		@env0:ifFalse: [((kwargs @env0:isNil @env0:not) @env0:and: [kwargs @env0:includesKey: 'maxsplit'])
			@env0:ifTrue: [kwargs @env0:at: 'maxsplit'] @env0:ifFalse: [-1]].
	^ self split: sep _: maxsplit

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> _splitlines: positional kw: kwargs [
	"Varargs form of splitlines(keepends=False) -- see _split:kw:."

	| keepends |
	positional @env0:size @env0:> 1 ifTrue: [
		TypeError ___signal___: ('splitlines() takes at most 1 argument ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	keepends := (positional @env0:size @env0:>= 1)
		@env0:ifTrue: [positional @env0:at: 1]
		@env0:ifFalse: [((kwargs @env0:isNil @env0:not) @env0:and: [kwargs @env0:includesKey: 'keepends'])
			@env0:ifTrue: [kwargs @env0:at: 'keepends'] @env0:ifFalse: [false]].
	^ self splitlines: keepends

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> _translate: positional kw: kwargs [
	"Varargs/keyword form: translate(table) / translate(table, delete) /
	translate(table, delete=...).  CPython makes ``delete'' keyword-passable,
	and test_bytes uses that spelling."

	| table delete |
	positional @env0:size @env0:< 1 ifTrue: [
		TypeError ___signal___:
			'translate() takes at least 1 argument (0 given)'].
	positional @env0:size @env0:> 2 ifTrue: [
		TypeError ___signal___: ('translate() takes at most 2 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	table := positional @env0:at: 1.
	delete := (positional @env0:size @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [
			((kwargs @env0:isNil @env0:not) and: [kwargs @env0:includesKey: 'delete'])
				ifTrue: [kwargs @env0:at: 'delete']
				ifFalse: [nil]].
	delete @env0:isNil ifTrue: [^ self translate: table].
	^ self translate: table _: delete

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> capitalize [
	"Return capitalized version (first byte uppercase, rest lowercase)"

	| result size firstByte |
	size := self @env0:size.
	(size == 0) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	result := self lower.

	"Capitalize first byte if it's a lowercase letter"
	firstByte := result @env0:at: 1.
	((firstByte @env0:>= 97) and: [
		firstByte @env0:<= 122
	]) ifTrue: [
		result @env0:at: 1 put: (firstByte @env0:- (32))
	].

	^ result

]

{ #category : 'Grail-Padding Methods' }
ByteArray >> center: width [
	"bytes.center(width) -- centered in a field of the given width, padded
	with spaces.  center(width, fillbyte) supplies a different fill."
	^ self ___bytesCenter___: width _: self ___spaceByteString___

]

{ #category : 'Grail-Padding Methods' }
ByteArray >> center: width _: fillchar [

	^ self ___bytesCenter___: width _: fillchar

]

{ #category : 'Grail-Search Methods' }
ByteArray >> count: rawSub [

	^ self ___bytesCount___: rawSub

]

{ #category : 'Grail-Search Methods' }
ByteArray >> count: sub _: start [
	"bytes.count(sub, start) -- bounded from start (0-based)."

	^ self ___bytesCount___: sub _: start _: self @env0:size

]

{ #category : 'Grail-Search Methods' }
ByteArray >> count: sub _: start _: end [

	^ self ___bytesCount___: sub _: start _: end

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> decode [
	"Decode bytes to string using UTF-8"
	^ self ___bytesDecode___: 'utf-8'

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> decode: encoding [

	^ self ___bytesDecode___: encoding

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> decode: encoding _: errors [

	^ self ___bytesDecode___: encoding _: errors

]

{ #category : 'Grail-Prefix/Suffix Methods' }
ByteArray >> endswith: suffix [

	^ self ___bytesEndswith___: suffix

]

{ #category : 'Grail-Prefix/Suffix Methods' }
ByteArray >> endswith: suffix _: start [
	"bytes.endswith(suffix, start)."
	^ self ___bytesEndswith___: suffix _: start _: self @env0:size

]

{ #category : 'Grail-Prefix/Suffix Methods' }
ByteArray >> endswith: suffix _: start _: end [

	^ self ___bytesEndswith___: suffix _: start _: end

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> expandtabs [
	"Expand tabs to spaces (default tabsize=8)"
	^ self ___bytesExpandtabs___: 8

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> expandtabs: tabsize [

	^ self ___bytesExpandtabs___: tabsize

]

{ #category : 'Grail-Search Methods' }
ByteArray >> find: rawSub [

	^ self ___bytesFind___: rawSub

]

{ #category : 'Grail-Search Methods' }
ByteArray >> find: sub _: start [
	"bytes.find(sub, start) -- first index >= start, else -1."
	^ self ___bytesFind___: sub _: start _: self @env0:size

]

{ #category : 'Grail-Search Methods' }
ByteArray >> find: sub _: start _: end [

	^ self ___bytesFind___: sub _: start _: end

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> hex [
	"Return the lowercase hex representation of the bytes (CPython
	bytes.hex() -- e.g. b'\xfe\x01'.hex() = 'fe01').  The kernel's primitive
	answers uppercase digits, in about a millisecond a megabyte; appending
	two digits a byte copied the string so far each time, so 128 KB took a
	second (#3006)."
	^ self @env0:asHexString @env0:asLowercase

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> hex: sep [
	"bytes.hex(sep) -- group the hex digits with a one-character separator
	(bytes_per_sep defaults to 1)."
	^ self ___hexWithSep___: sep bytesPerSep: 1

]

{ #category : 'Grail-Encoding/Decoding' }
ByteArray >> hex: sep _: bytesPerSep [
	"bytes.hex(sep, bytes_per_sep) -- a separator every ``bytes_per_sep''
	bytes, counting from the right (positive) or left (negative)."
	^ self ___hexWithSep___: sep bytesPerSep: bytesPerSep

]

{ #category : 'Grail-Search Methods' }
ByteArray >> index: sub [
	"Find first occurrence of sub, raise ValueError if not found"
	| result |
	result := self find: sub.
	(result == -1) ifTrue: [
		ValueError ___signal___: 'subsection not found'
	].
	^ result

]

{ #category : 'Grail-Search Methods' }
ByteArray >> index: sub _: start [
	"bytes.index(sub, start) -- like find, ValueError if absent."
	| r |
	r := self find: sub _: start.
	(r @env0:= -1) ifTrue: [ValueError ___signal___: 'subsection not found'].
	^ r

]

{ #category : 'Grail-Search Methods' }
ByteArray >> index: sub _: start _: end [
	"bytes.index(sub, start, end)."
	| r |
	r := self find: sub _: start _: end.
	(r @env0:= -1) ifTrue: [ValueError ___signal___: 'subsection not found'].
	^ r

]

{ #category : 'Grail-Testing Methods' }
ByteArray >> isalnum [
	"Check if all bytes are alphanumeric ASCII"
	| size |
	size := self @env0:size.

	"Empty bytes returns False"
	(size == 0) ifTrue: [
		^ false
	].

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Check if 0-9 (48-57), A-Z (65-90), or a-z (97-122)"
		((byte @env0:>= 48) and: [
			byte @env0:<= 57
		]) ifFalse: [
			((byte @env0:>= 65) and: [
				byte @env0:<= 90
			]) ifFalse: [
				((byte @env0:>= 97) and: [
					byte @env0:<= 122
				]) ifFalse: [
					^ false
				]
			]
		]
	].

	^ true

]

{ #category : 'Grail-Testing Methods' }
ByteArray >> isalpha [
	"Check if all bytes are alphabetic ASCII (A-Z, a-z)"
	| size |
	size := self @env0:size.

	"Empty bytes returns False"
	(size == 0) ifTrue: [
		^ false
	].

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Check if A-Z (65-90) or a-z (97-122)"
		((byte @env0:>= 65) and: [
			byte @env0:<= 90
		]) ifFalse: [
			((byte @env0:>= 97) and: [
				byte @env0:<= 122
			]) ifFalse: [
				^ false
			]
		]
	].

	^ true

]

{ #category : 'Grail-Testing Methods' }
ByteArray >> isascii [
	"Return True if the sequence is empty or all bytes are ASCII (0-127)"

	| size |
	size := self @env0:size.
	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"ASCII bytes are in the range 0-0x7F (0-127)"
		(byte @env0:> 127) ifTrue: [
			^ false
		]
	].
	^ true

]

{ #category : 'Grail-Testing Methods' }
ByteArray >> isdigit [
	"Check if all bytes are digits (0-9)"
	| size |
	size := self @env0:size.

	"Empty bytes returns False"
	(size == 0) ifTrue: [
		^ false
	].

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Check if 0-9 (48-57)"
		((byte @env0:>= 48) and: [
			byte @env0:<= 57
		]) ifFalse: [
			^ false
		]
	].

	^ true

]

{ #category : 'Grail-Testing Methods' }
ByteArray >> islower [
	"Check if all cased bytes are lowercase"
	| size hasCased |
	size := self @env0:size.
	hasCased := false.

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Check if uppercase (65-90)"
		((byte @env0:>= 65) and: [
			byte @env0:<= 90
		]) ifTrue: [
			^ false
		].
		"Check if lowercase (97-122)"
		((byte @env0:>= 97) and: [
			byte @env0:<= 122
		]) ifTrue: [
			hasCased := true
		]
	].

	^ hasCased

]

{ #category : 'Grail-Testing Methods' }
ByteArray >> isspace [
	"Check if all bytes are whitespace"
	| size |
	size := self @env0:size.

	"Empty bytes returns False"
	(size == 0) ifTrue: [
		^ false
	].

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Whitespace: space(32), tab(9), newline(10), carriage return(13), form feed(12), vertical tab(11)"
		((byte == 32) or: [
			(byte == 9) or: [
				(byte == 10) or: [
					(byte == 13) or: [
						(byte == 12) or: [
							byte == 11
						]
					]
				]
			]
		]) ifFalse: [
			^ false
		]
	].

	^ true

]

{ #category : 'Grail-Testing Methods' }
ByteArray >> istitle [
	"Check if bytes is titlecased"
	| size inWord hasCased |
	size := self @env0:size.
	inWord := false.
	hasCased := false.

	1 @env0:to: size do: [:i |
		| byte isUpper isLower |
		byte := self @env0:at: i.

		isUpper := (byte @env0:>= 65) and: [
			byte @env0:<= 90
		].
		isLower := (byte @env0:>= 97) and: [
			byte @env0:<= 122
		].

		(isUpper or: [isLower]) ifTrue: [
			inWord ifFalse: [
				"First letter of word must be uppercase"
				isLower ifTrue: [
					^ false
				].
				inWord := true.
				hasCased := true
			] ifTrue: [
				"Not first letter must be lowercase"
				isUpper ifTrue: [
					^ false
				]
			]
		] ifFalse: [
			inWord := false
		]
	].

	^ hasCased

]

{ #category : 'Grail-Testing Methods' }
ByteArray >> isupper [
	"Check if all cased bytes are uppercase"
	| size hasCased |
	size := self @env0:size.
	hasCased := false.

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Check if lowercase (97-122)"
		((byte @env0:>= 97) and: [
			byte @env0:<= 122
		]) ifTrue: [
			^ false
		].
		"Check if uppercase (65-90)"
		((byte @env0:>= 65) and: [
			byte @env0:<= 90
		]) ifTrue: [
			hasCased := true
		]
	].

	^ hasCased

]

{ #category : 'Grail-Sequence Methods' }
ByteArray >> join: iterable [
	"Join iterable of bytes with self as separator"
	| iterClass parts resolvedParts totalSize result offset seqlen |
	iterClass := iterable @env0:class.

	"list / tuple are used by index directly; any other Python iterable
	(generator, ClosingIterator, map, …) is materialized into a list via
	the __iter__/__next__ protocol so it can be indexed.  Only a truly
	non-iterable raises."
	parts := ((iterClass == list) or: [iterClass == tuple])
		ifTrue: [iterable]
		ifFalse: [
			(iterClass @env0:whichClassIncludesSelector: #'__iter__' environmentId: 1) notNil
				ifTrue: [
					"THE EXPORT IS HELD ACROSS THE MATERIALISATION, which is
					where the iterable's own code runs and so the only window
					in which it can mutate the separator.  Everything after
					this point reads a list that is already built."
					| release |
					release := self ___beginBufferExport___.
					[list __new__: iterable] @env0:ensure: [release @env0:value]]
				ifFalse: [TypeError ___signal___: 'can only join an iterable']].

	"Empty iterable -- still a NEW object of the receiver's base type
	(PEP 3137: a bytearray method must never hand back the receiver)."
	((parts @env0:size) == 0) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	"Every item must be bytes-like; CPython names the offending index/type
	rather than dying on a Character inside the copy loop below."
	"Any BUFFER, not just bytes -- ``b''''.join([memoryview(b''x'')])'' is legal
	 in CPython.  Resolved into a NEW Array rather than written back into
	 ``parts'': the iterable may be a tuple, and storing into one raises the
	 uncatchable ``Attempt to modify invariant object''.  The loops below read
	 the resolved array, so they see bytes whatever was passed."
	"An item's __buffer__ runs Python, which may mutate a list we index
	directly.  As CPython's stringlib join: read each item ONCE (a replaced
	slot still joins the buffer already taken) and re-check the length after
	each item -- indexing the stale length raised an uncatchable OffsetError
	(test_join_concurrent_buffer_mutation)."
	seqlen := parts @env0:size.
	resolvedParts := Array @env0:new: seqlen.
	1 @env0:to: seqlen do: [:i |
		| item resolved |
		item := parts @env0:at: i.
		resolved := bytes ___bufferOperand___: item.
		resolved @env0:isNil ifTrue: [
			TypeError ___signal___: ('sequence item ' @env0:, (i @env0:- 1) @env0:printString
				@env0:, ': expected a bytes-like object, '
				@env0:, (bytes ___pyTypeNameOf___: item) @env0:, ' found')].
		parts @env0:size @env0:= seqlen ifFalse: [
			RuntimeError ___signal___: 'sequence changed size during iteration'].
		resolvedParts @env0:at: i put: resolved].
	parts := resolvedParts.

	"Calculate total size"
	totalSize := 0.
	1 @env0:to: parts @env0:size do: [:i |
		| part |
		part := parts @env0:at: i.
		totalSize := totalSize @env0:+ part @env0:size.
		(i @env0:< parts @env0:size) ifTrue: [
			totalSize := totalSize @env0:+ self @env0:size
		]
	].

	"Build result -- always a fresh object of the receiver's base type."
	result := self ___translateResultClass___ ___new___: totalSize.
	offset := 0.

	1 @env0:to: parts @env0:size do: [:i |
		| part partSize |
		part := parts @env0:at: i.
		partSize := part @env0:size.

		"Copy part: one primitive copy, where a loop of at:put: cost ~38 ns a
		byte (#2974)."
		result @env0:replaceFrom: offset @env0:+ 1 to: offset @env0:+ partSize with: part startingAt: 1.
		offset := offset @env0:+ partSize.

		"Add separator (except after last part)"
		(i @env0:< parts @env0:size) ifTrue: [
			| sepSize |
			sepSize := self @env0:size.
			result @env0:replaceFrom: offset @env0:+ 1 to: offset @env0:+ sepSize with: self startingAt: 1.
			offset := offset @env0:+ sepSize
		]
	].

	^ result

]

{ #category : 'Grail-Padding Methods' }
ByteArray >> ljust: width [
	"bytes.ljust(width) -- left-justified in a field of the given width,
	padded with spaces.  ljust(width, fillbyte) supplies a different fill."
	^ self ___bytesLjust___: width _: self ___spaceByteString___

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> ljust: width _: fillchar [

	^ self ___bytesLjust___: width _: fillchar

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> lower [
	"Return lowercase version of bytes"

	| result size |
	size := self @env0:size.
	result := self ___translateResultClass___ ___new___: size.

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Convert uppercase ASCII (65-90) to lowercase (97-122)"
		((byte @env0:>= 65) and: [
			byte @env0:<= 90
		]) ifTrue: [
			byte := byte @env0:+ 32
		].
		result @env0:at: i put: byte
	].

	^ result

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> lstrip [
	"Remove leading whitespace bytes"
	| start size result newSize |
	size := self @env0:size.
	(size == 0) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	"Find first non-whitespace"
	start := 1.
	[(start @env0:<= size) and: [
		self ___isAsciiSpaceByte___: (self @env0:at: start)
	]] @env0:whileTrue: [
		start := start @env0:+ 1
	].

	"All whitespace"
	(start @env0:> size) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	"Extract substring"
	newSize := size @env0:- (start @env0:- 1).
	result := self ___translateResultClass___ ___new___: newSize.
	result @env0:replaceFrom: 1 to: newSize with: self startingAt: start.

	^ result

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> lstrip: chars [
	"``bytes.lstrip(chars)`` - drop leading bytes matching any byte
	in `chars`."

	| charsBytes size start result newSize |
	"None (or the no-arg form) strips ASCII whitespace; a non-bytes-like
	chars is a TypeError, matching CPython (a str/int is NOT accepted)."
	(chars @env0:== None) ifTrue: [^ self lstrip].
	charsBytes := bytes ___bufferOperand___: chars.
	charsBytes @env0:isNil ifTrue: [
		TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (chars @env1:__class__ @env1:__name__) @env0:, '''')].
	size := self @env0:size.
	start := 1.
	[(start @env0:<= size) @env0:and: [charsBytes @env0:includes: (self @env0:at: start)]]
		@env0:whileTrue: [start := start @env0:+ 1].
	newSize := size @env0:- start @env0:+ 1.
	result := self ___translateResultClass___ ___new___: newSize.
	result @env0:replaceFrom: 1 to: newSize with: self startingAt: start.
	^ result

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> partition: sep [
	"Partition bytes at first occurrence of sep, return tuple (before, sep, after)"
	| idx before after mySize sepSize afterSize |
	"sep must be a bytes-like object (an int/str is a TypeError) and non-empty."
	(sep isKindOf: ByteArray) ifFalse: [
		TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (sep @env1:__class__ @env1:__name__) @env0:, '''')].
	sep @env0:isEmpty ifTrue: [ValueError ___signal___: 'empty separator'].
	idx := self find: sep.

	"Not found: (self, empty, empty).  As in CPython's stringlib, an
	immutable receiver is answered ITSELF, a subclass instance included,
	and a bytearray answers a new bytearray (#2999)."
	(idx == -1) ifTrue: [
		^ tuple
			@env0:with: ((self isKindOf: bytearray) ifTrue: [bytearray ___copyBytesOf___: self] ifFalse: [self])
			with: self ___translateResultClass___ ___new___
			with: self ___translateResultClass___ ___new___
	].

	"Found - split at separator"
	mySize := self @env0:size.
	sepSize := sep @env0:size.

	"Before separator"
	before := self ___translateResultClass___ ___new___: idx.
	before @env0:replaceFrom: 1 to: idx with: self startingAt: 1.

	"After separator"
	afterSize := mySize @env0:- (idx @env0:+ sepSize).
	after := self ___translateResultClass___ ___new___: afterSize.
	after @env0:replaceFrom: 1 to: afterSize with: self startingAt: idx @env0:+ sepSize @env0:+ 1.

	"The separator is the argument itself for bytes, and a new bytearray for
	a bytearray, as CPython answers them (#2999)."
	^ tuple
		@env0:with: before
		with: ((self isKindOf: bytearray) ifTrue: [bytearray ___copyBytesOf___: sep] ifFalse: [sep])
		with: after

]

{ #category : 'Grail-Prefix/Suffix Methods' }
ByteArray >> removeprefix: prefix [
	"Remove prefix if present, otherwise return copy.  Unlike startswith,
	removeprefix accepts only a single bytes-like object -- NOT a tuple."
	| hasPrefix prefixSize mySize result |
	(prefix isKindOf: bytes) ifFalse: [
		TypeError ___signal___: ('removeprefix() argument must be a bytes-like object, not '
			@env0:, (prefix @env0:class @env0:name @env0:asString))].
	hasPrefix := self startswith: prefix.
	hasPrefix ifFalse: [
		^ self ___unchangedResult___
	].

	prefixSize := prefix @env0:size.
	mySize := self @env0:size.
	result := self ___translateResultClass___ ___new___: (mySize @env0:- prefixSize).

	result @env0:replaceFrom: 1 to: mySize @env0:- prefixSize with: self startingAt: prefixSize @env0:+ 1.

	^ result

]

{ #category : 'Grail-Prefix/Suffix Methods' }
ByteArray >> removesuffix: suffix [
	"Remove suffix if present, otherwise return copy.  Unlike endswith,
	removesuffix accepts only a single bytes-like object -- NOT a tuple."
	| hasSuffix suffixSize mySize result |
	(suffix isKindOf: bytes) ifFalse: [
		TypeError ___signal___: ('removesuffix() argument must be a bytes-like object, not '
			@env0:, (suffix @env0:class @env0:name @env0:asString))].
	hasSuffix := self endswith: suffix.
	hasSuffix ifFalse: [
		^ self ___unchangedResult___
	].

	suffixSize := suffix @env0:size.
	mySize := self @env0:size.
	result := self ___translateResultClass___ ___new___: (mySize @env0:- suffixSize).

	result @env0:replaceFrom: 1 to: mySize @env0:- suffixSize with: self startingAt: 1.

	^ result

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> replace: old _: new [

	^ self ___bytesReplace___: old _: new

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> replace: old _: new _: count [
	"bytes.replace(old, new, count) -- replace the first ``count''
	occurrences (count < 0 = all, count = 0 = none).  Splitting at the first
	``count'' separators then joining with ``new'' performs exactly ``count''
	replacements."
	| found |
	(count @env0:< 0) ifTrue: [^ self ___bytesReplace___: old _: new].
	(count @env0:= 0) ifTrue: [^ self ___unchangedResult___].
	(old isKindOf: bytes) ifFalse: [TypeError ___signal___: 'first argument must be bytes'].
	(new isKindOf: bytes) ifFalse: [TypeError ___signal___: 'second argument must be bytes'].
	"Empty old: interleave new at the first ``count'' gaps (count > 0 here)."
	(old @env0:size @env0:= 0) ifTrue: [^ self ___replaceEmptyOld___: new count: count].
	"Guard against a gigabyte-scale result: at most ``count'' replacements
	happen.  None at all answers the receiver unchanged, as in CPython."
	found := (self count: old) @env0:min: count.
	found == 0 ifTrue: [^ self ___unchangedResult___].
	self ___checkReplaceResultLen___:
		(self @env0:size @env0:+ (found @env0:* (new @env0:size @env0:- old @env0:size))).
	^ self ___asReceiverClass___: (new join: (self split: old _: count))

]

{ #category : 'Grail-Search Methods' }
ByteArray >> rfind: rawSub [
	"Find last occurrence of sub, return index or -1"
	| subSize mySize i sub |
	sub := self ___searchOperand___: rawSub.

	"sub must be bytes or integer"
	(sub isKindOf: Integer) ifTrue: [
		"Find last occurrence of a single byte value (range-checked)."
		self ___checkByteValue___: sub.
		mySize := self @env0:size.
		mySize @env0:to: 1 by: -1 do: [:idx |
			| byte |
			byte := self @env0:at: idx.
			(byte @env0:= sub) ifTrue: [
				^ idx @env0:- (1)  "Convert to 0-based"
			]
		].
		^ -1
	].

	"sub must be a bytes-like object (bytes / bytearray / subclasses)"
	(sub isKindOf: bytes) ifFalse: [
		TypeError ___signal___: 'argument should be bytes, bytearray or int'
	].

	subSize := sub @env0:size.
	mySize := self @env0:size.

	"Empty sub always returns size"
	(subSize == 0) ifTrue: [
		^ mySize
	].

	i := mySize @env0:- (subSize @env0:- 1).
	[i @env0:>= 1] @env0:whileTrue: [
		| match |
		match := true.
		1 @env0:to: subSize do: [:j |
			| myByte subByte |
			myByte := self @env0:at: (i @env0:+ (j @env0:- (1))).
			subByte := sub @env0:at: j.
			(myByte @env0:= subByte) ifFalse: [
				match := false
			]
		].
		match ifTrue: [
			^ i @env0:- (1)  "Convert to 0-based"
		].
		i := i @env0:- (1)
	].

	^ -1

]

{ #category : 'Grail-Search Methods' }
ByteArray >> rfind: sub _: start [
	^ self ___bytesRfind___: sub _: start _: self @env0:size

]

{ #category : 'Grail-Search Methods' }
ByteArray >> rfind: rawSub _: start _: end [

	^ self ___bytesRfind___: rawSub _: start _: end

]

{ #category : 'Grail-Search Methods' }
ByteArray >> rindex: sub [
	"Find last occurrence of sub, raise ValueError if not found"
	| result |
	result := self rfind: sub.
	(result == -1) ifTrue: [
		ValueError ___signal___: 'subsection not found'
	].
	^ result

]

{ #category : 'Grail-Search Methods' }
ByteArray >> rindex: sub _: start [
	"bytes.rindex(sub, start) -- like rfind, ValueError if absent."
	| r |
	r := self rfind: sub _: start.
	(r @env0:= -1) ifTrue: [ValueError ___signal___: 'subsection not found'].
	^ r

]

{ #category : 'Grail-Search Methods' }
ByteArray >> rindex: sub _: start _: end [
	"bytes.rindex(sub, start, end)."
	| r |
	r := self rfind: sub _: start _: end.
	(r @env0:= -1) ifTrue: [ValueError ___signal___: 'subsection not found'].
	^ r

]

{ #category : 'Grail-Padding Methods' }
ByteArray >> rjust: width [
	"bytes.rjust(width) -- right-justified in a field of the given width,
	padded with spaces.  rjust(width, fillbyte) supplies a different fill."
	^ self ___bytesRjust___: width _: self ___spaceByteString___

]

{ #category : 'Grail-Padding Methods' }
ByteArray >> rjust: width _: fillchar [

	^ self ___bytesRjust___: width _: fillchar

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> rpartition: sep [
	"Partition bytes at last occurrence of sep, return tuple (before, sep, after)"
	| idx before after mySize sepSize afterSize|
	"sep must be a bytes-like object (an int/str is a TypeError) and non-empty."
	(sep isKindOf: ByteArray) ifFalse: [
		TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (sep @env1:__class__ @env1:__name__) @env0:, '''')].
	sep @env0:isEmpty ifTrue: [ValueError ___signal___: 'empty separator'].
	idx := self rfind: sep.

	"Not found: (empty, empty, self), the receiver itself when it is
	immutable, as partition: answers it."
	(idx == -1) ifTrue: [
		^ tuple
			@env0:with: self ___translateResultClass___ ___new___
			with: self ___translateResultClass___ ___new___
			with: ((self isKindOf: bytearray) ifTrue: [bytearray ___copyBytesOf___: self] ifFalse: [self])
	].

	"Found - split at separator"
	mySize := self @env0:size.
	sepSize := sep @env0:size.

	"Before separator"
	before := self ___translateResultClass___ ___new___: idx.
	before @env0:replaceFrom: 1 to: idx with: self startingAt: 1.

	"After separator"
	afterSize := mySize @env0:- (idx @env0:+ sepSize).
	after := self ___translateResultClass___ ___new___: afterSize.
	after @env0:replaceFrom: 1 to: afterSize with: self startingAt: idx @env0:+ sepSize @env0:+ 1.

	^ tuple
		@env0:with: before
		with: ((self isKindOf: bytearray) ifTrue: [bytearray ___copyBytesOf___: sep] ifFalse: [sep])
		with: after

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> rsplit [
	"bytes.rsplit() -- with no separator, identical to split()."
	^ self ___splitWhitespace___

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> rsplit: sep [
	"bytes.rsplit(sep) -- unlimited split, scanning from the RIGHT.  Not the
	same as split(): with an overlapping separator the two disagree
	(b'abbbc'.rsplit(b'bb') is [b'ab', b'c'], split() gives [b'a', b'bc'])."
	^ self ___bytesRsplit___: sep _: -1

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> rsplit: rawSep _: maxsplit [

	^ self ___bytesRsplit___: rawSep _: maxsplit

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> rstrip [
	"Remove trailing whitespace bytes"
	| end size result |
	size := self @env0:size.
	(size == 0) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	"Find last non-whitespace"
	end := size.
	[(end @env0:>= 1) and: [
		self ___isAsciiSpaceByte___: (self @env0:at: end)
	]] @env0:whileTrue: [
		end := end @env0:- (1)
	].

	"All whitespace"
	(end @env0:< 1) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	"Extract substring"
	result := self ___translateResultClass___ ___new___: end.
	result @env0:replaceFrom: 1 to: end with: self startingAt: 1.

	^ result

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> rstrip: chars [
	"``bytes.rstrip(chars)`` - drop trailing bytes matching any byte
	in `chars`.  itsdangerous uses this with the b'=' padding from
	base64.urlsafe_b64encode."

	| charsBytes size end result |
	"None (or the no-arg form) strips ASCII whitespace; a non-bytes-like
	chars is a TypeError, matching CPython (a str/int is NOT accepted)."
	(chars @env0:== None) ifTrue: [^ self rstrip].
	charsBytes := bytes ___bufferOperand___: chars.
	charsBytes @env0:isNil ifTrue: [
		TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (chars @env1:__class__ @env1:__name__) @env0:, '''')].
	size := self @env0:size.
	end := size.
	[(end @env0:>= 1) @env0:and: [charsBytes @env0:includes: (self @env0:at: end)]]
		@env0:whileTrue: [end := end @env0:- 1].
	"Even a no-op strip yields a NEW object of the BASE type: CPython only
	returns the receiver for an exact-bytes receiver, and string_tests'
	checkequal asserts a subclass never gets itself back."
	result := self ___translateResultClass___ ___new___: end.
	result @env0:replaceFrom: 1 to: end with: self startingAt: 1.
	^ result

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> split [
	"bytes.split() -- split on runs of ASCII whitespace."
	^ self ___splitWhitespace___

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> split: rawSep [

	^ self ___bytesSplit___: rawSep

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> split: rawSep _: maxsplit [
	"Split bytes by separator with maximum number of splits.  A None separator
	splits on runs of ASCII whitespace (honoring maxsplit)."
	| sepClass sepSize mySize sep |
	(rawSep @env0:== None) ifTrue: [^ self ___splitWhitespace___: maxsplit].
	sep := self ___searchOperand___: rawSep.
	sepClass := sep @env0:class.

	"sep must be a bytes-like object (bytes / bytearray / subclasses); an int
	gets CPython's message, which names its type."
	(sep isKindOf: bytes) ifFalse: [
		TypeError ___signal___: ('a bytes-like object is required, not '''
			@env0:, (bytes ___pyTypeNameOf___: rawSep) @env0:, '''')
	].

	sepSize := sep @env0:size.
	mySize := self @env0:size.

	"Empty separator not allowed"
	(sepSize == 0) ifTrue: [
		ValueError ___signal___: 'empty separator'
	].
	^ self ___splitAtSep___: sep max: maxsplit

]

{ #category : 'Grail-Splitting Methods' }
ByteArray >> splitlines [
	"bytes.splitlines() -- the lines, without their LF / CR / CR LF breaks."
	^ self ___splitLinesKeeping___: false

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> splitlines: keepends [
	"bytes.splitlines(keepends) -- split at LF / CR / CR LF boundaries; when
	keepends is truthy the boundary bytes are retained in each line."
	^ self ___splitLinesKeeping___: keepends ___isTruthy___

]

{ #category : 'Grail-Prefix/Suffix Methods' }
ByteArray >> startswith: prefix [

	^ self ___bytesStartswith___: prefix

]

{ #category : 'Grail-Prefix/Suffix Methods' }
ByteArray >> startswith: prefix _: start [
	"bytes.startswith(prefix, start)."
	^ self ___bytesStartswith___: prefix _: start _: self @env0:size

]

{ #category : 'Grail-Prefix/Suffix Methods' }
ByteArray >> startswith: prefix _: start _: end [

	^ self ___bytesStartswith___: prefix _: start _: end

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> strip [
	"Remove leading and trailing whitespace bytes"
	| start end size result newSize |

	size := self @env0:size.
	(size == 0) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	"Find first non-whitespace"
	start := 1.
	[(start @env0:<= size) and: [
		self ___isAsciiSpaceByte___: (self @env0:at: start)
	]] @env0:whileTrue: [
		start := start @env0:+ 1
	].

	"All whitespace"
	(start @env0:> size) ifTrue: [
		^ self ___translateResultClass___ ___new___
	].

	"Find last non-whitespace"
	end := size.
	[(end @env0:>= start) and: [
		self ___isAsciiSpaceByte___: (self @env0:at: end)
	]] @env0:whileTrue: [
		end := end @env0:- (1)
	].

	"Extract substring"
	newSize := end @env0:- (start @env0:- 1).
	result := self ___translateResultClass___ ___new___: newSize.
	result @env0:replaceFrom: 1 to: newSize with: self startingAt: start.

	^ result

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> strip: chars [
	"``bytes.strip(chars)`` - drop leading + trailing bytes matching
	any byte in `chars`."

	^ (self lstrip: chars) rstrip: chars

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> swapcase [
	"Return bytes with case swapped"
	| result size |
	size := self @env0:size.
	result := self ___translateResultClass___ ___new___: size.

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Uppercase to lowercase"
		((byte @env0:>= 65) and: [
			byte @env0:<= 90
		]) ifTrue: [
			byte := byte @env0:+ 32
		] ifFalse: [
			"Lowercase to uppercase"
			((byte @env0:>= 97) and: [
				byte @env0:<= 122
			]) ifTrue: [
				byte := byte @env0:- (32)
			]
		].
		result @env0:at: i put: byte
	].

	^ result

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> title [
	"Return titlecased bytes (first letter of each word capitalized)"
	| result size inWord |
	size := self @env0:size.
	result := self ___translateResultClass___ ___new___: size.
	inWord := false.

	1 @env0:to: size do: [:i |
		| byte isAlpha |
		byte := self @env0:at: i.

		"Check if alphabetic"
		isAlpha := ((byte @env0:>= 65) and: [
			byte @env0:<= 90
		]) or: [
			(byte @env0:>= 97) and: [
				byte @env0:<= 122
			]
		].

		isAlpha ifTrue: [
			inWord ifFalse: [
				"First letter of word - capitalize"
				((byte @env0:>= 97) and: [
					byte @env0:<= 122
				]) ifTrue: [
					byte := byte @env0:- (32)
				].
				inWord := true
			] ifTrue: [
				"Not first letter - lowercase"
				((byte @env0:>= 65) and: [
					byte @env0:<= 90
				]) ifTrue: [
					byte := byte @env0:+ 32
				]
			]
		] ifFalse: [
			inWord := false
		].

		result @env0:at: i put: byte
	].

	^ result

]

{ #category : 'Grail-Translation Methods' }
ByteArray >> translate: table [
	"Translate bytes using a 256-entry table (None = identity copy).  The
	result is the receiver's own base type (bytes -> bytes, bytearray ->
	bytearray), as in CPython."
	| map tableSize mySize result |
	(table @env0:== None) ifTrue: [^ self ___translateResultClass___ ___copyBytesOf___: self].
	"Any buffer, as CPython's converter reads one."
	map := ByteArray ___bytesOfBuffer___: table.
	tableSize := map @env0:size.
	mySize := self @env0:size.

	"Table must be 256 bytes"
	(tableSize == 256) ifFalse: [
		ValueError ___signal___: 'translation table must be 256 characters long'
	].

	result := self ___translateResultClass___ ___new___: mySize.

	1 @env0:to: mySize do: [:i |
		| byte newByte |
		byte := self @env0:at: i.
		newByte := map @env0:at: (byte @env0:+ 1).
		result @env0:at: i put: newByte
	].

	^ result

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> translate: table _: delete [
	"bytes.translate(table, delete) -- map each byte through the 256-entry
	table (None = identity) and drop every byte present in ``delete''."
	| mySize kept tableIsNone map deleted result |
	mySize := self @env0:size.
	tableIsNone := table @env0:== None.
	"Both are any buffer, as CPython's converter reads one."
	tableIsNone ifFalse: [
		map := ByteArray ___bytesOfBuffer___: table.
		(map @env0:size @env0:= 256) ifFalse: [
			ValueError ___signal___: 'translation table must be 256 characters long']].
	"``delete'' is positional-only and must be bytes-like; None is a TypeError
	(CPython: b'x'.translate(None, None) raises), not an identity copy."
	deleted := ByteArray ___bytesOfBuffer___: delete.
	kept := AppendStream @env0:on: ByteArray @env0:new.
	1 @env0:to: mySize do: [:i | | byte |
		byte := self @env0:at: i.
		(deleted @env0:includes: byte) ifFalse: [
			kept @env0:nextPut: (tableIsNone ifTrue: [byte] ifFalse: [map @env0:at: byte @env0:+ 1])]].
	kept := kept @env0:contents.
	result := self ___translateResultClass___ ___new___: kept @env0:size.
	result @env0:replaceFrom: 1 to: kept @env0:size with: kept startingAt: 1.
	^ result

]

{ #category : 'Grail-String-like Methods' }
ByteArray >> upper [
	"Return uppercase version of bytes"

	| result size |
	size := self @env0:size.
	result := self ___translateResultClass___ ___new___: size.

	1 @env0:to: size do: [:i |
		| byte |
		byte := self @env0:at: i.
		"Convert lowercase ASCII (97-122) to uppercase (65-90)"
		((byte @env0:>= 97) and: [
			byte @env0:<= 122
		]) ifTrue: [
			byte := byte @env0:- (32)
		].
		result @env0:at: i put: byte
	].

	^ result

]

{ #category : 'Grail-Padding Methods' }
ByteArray >> zfill: width [
	"Pad bytes with zeros on the left to fill width.  A leading ASCII sign
	(``+'' / ``-'') stays in front of the zero fill (b'+1'.zfill(4) -> b'+01',
	not b'0+1')."
	| mySize result padding hasSign |
	mySize := self @env0:size.

	"If already wide enough, return copy"
	(width @env0:<= mySize) ifTrue: [
		^ self ___unchangedResult___
	].

	padding := width @env0:- (mySize).
	result := self ___translateResultClass___ ___new___: width.

	hasSign := (mySize @env0:> 0) and: [
		| b | b := self @env0:at: 1. (b == 43) or: [b == 45]].
	hasSign ifTrue: [
		"Sign first, then the zero fill, then the digits after the sign."
		result @env0:at: 1 put: (self @env0:at: 1).
		result ___fillWith___: 48 from: 2 to: padding @env0:+ 1.
		result @env0:replaceFrom: padding @env0:+ 2 to: width with: self startingAt: 2
	] ifFalse: [
		result ___fillWith___: 48 "ASCII '0'" from: 1 to: padding.
		result @env0:replaceFrom: padding @env0:+ 1 to: width with: self startingAt: 1
	].

	^ result

]
