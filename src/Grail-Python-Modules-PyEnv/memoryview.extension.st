Extension { #name : 'memoryview' }

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___asksWritable___: someFlags [

	^ (someFlags @env0:bitAnd: 1) @env0:= 1

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___builtinExporters___ [
	"The classes whose __buffer__ and __release_buffer__ are the builtin
	ones, not a Python class's: bytes, bytearray and memoryview."

	^ { ByteArray. bytearray. memoryview }

]

{ #category : 'Grail-Buffer Protocol' }
memoryview class >> ___bytesExportedBy___: anExporter [
	"A copy of the bytes anExporter's own __buffer__ (PEP 688) exports, with the
	export released as soon as they are copied, as a C consumer that reads a
	``y*'' buffer releases it.  bytes(x), bytearray(x), b''.join, BytesIO.write
	and the rest used to take __buffer__'s view and drop it, so an exporter's
	__release_buffer__ never ran and an array.array, whose items live in a
	bytearray it exports, refused to resize until a collection found the view
	unreachable (#2815).

	The view asked for is PyBUF_SIMPLE's, as those consumers ask."

	| view |
	view := self ___overExported___: anExporter flags: 0.
	^ [view tobytes] @env0:ensure: [view release]

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___bytesOf___: anInteger size: aSize [
	"anInteger as aSize bytes, LITTLE-ENDIAN -- the native order on every
	platform Grail runs on, as ___unpackItem___:from:at: reads it -- and two's
	complement when it is negative."

	| v out |
	v := anInteger @env0:< 0
		ifTrue: [anInteger @env0:+ (1 @env0:bitShift: 8 @env0:* aSize)]
		ifFalse: [anInteger].
	out := ByteArray @env0:new: aSize.
	1 @env0:to: aSize do: [:k |
		out @env0:at: k put: ((v @env0:bitShift: 0 @env0:- (8 @env0:* (k @env0:- 1))) @env0:bitAnd: 255)].
	^ out

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___converting___: aBlock format: aNativeFormat [
	"aBlock's value, with the errors of a conversion in it answered as
	pack_single answers them (fix_error_int, Objects/memoryobject.c): a
	TypeError is ``invalid type for format'', a ValueError or an OverflowError
	``invalid value for format''.  Anything else -- raised by a __bool__ or a
	__float__ of the program's own -- passes through."

	| failure result |
	result := aBlock
		@env0:on: (TypeError @env0:, ValueError) @env0:, OverflowError
		do: [:ex |
			failure := (ex isKindOf: TypeError) ifTrue: [#type] ifFalse: [#value].
			ex @env0:return: nil].
	failure == #type ifTrue: [^ self ___invalidTypeFor___: aNativeFormat].
	failure == #value ifTrue: [^ self ___invalidValueFor___: aNativeFormat].
	^ result

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___definesPythonHook___: aSelector for: anObject [
	"Whether anObject's class has its own aSelector -- __buffer__: or
	__release_buffer__: -- rather than none or the builtin one: what makes
	CPython give a type its slot_bf_getbuffer or slot_bf_releasebuffer."

	^ (self ___hookMethod___: aSelector for: anObject) @env0:notNil

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___doubleFor___: value [
	"value as a double, as PyFloat_AsDouble takes it: a float, a bool, an int
	(an OverflowError beyond the double range), or an object with __float__
	or __index__; a TypeError for anything else."

	| f |
	(value isKindOf: Boolean) ifTrue: [^ value ifTrue: [1.0] ifFalse: [0.0]].
	(value isKindOf: Float) ifTrue: [^ value].
	(value isKindOf: Integer) ifTrue: [^ self ___doubleOfInteger___: value].
	(value ___respondsTo___: #'__float__') ifTrue: [
		f := value __float__.
		(f isKindOf: Float) ifFalse: [
			^ TypeError ___signal___: value ___pyTypeNameForError___ @env0:asString
				@env0:, '.__float__ returned non-float'].
		^ f].
	value ___hasIndexDunder___ ifTrue: [^ self ___doubleOfInteger___: value ___asIndex___].
	^ TypeError ___signal___: 'must be real number, not '
		@env0:, value ___pyTypeNameForError___ @env0:asString

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___doubleOfInteger___: anInteger [
	"anInteger as a double, and an OverflowError beyond the double range, as
	float(int) is."

	| f |
	f := anInteger @env0:asFloat.
	f @env0:abs @env0:= PlusInfinity ifTrue: [
		^ OverflowError ___signal___: 'int too large to convert to float'].
	^ f

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___floatBitsOf___: aFloat format: aNativeFormat [
	"aFloat's IEEE 754 bits for 'd', 'f' or 'e', through struct's encoders,
	which round to nearest even and keep a negative zero's sign.  A float
	beyond the range of 'f' is infinity, as C's double-to-float conversion in
	pack_single makes it; one beyond the range of 'e' is refused, as
	PyFloat_Pack2 refuses it, and ___converting___:format: makes that an
	invalid value for 'e'."

	| ch encoder |
	ch := aNativeFormat @env0:at: 1.
	encoder := struct instance.
	ch @env0:= $d ifTrue: [^ encoder _doubleToBits: aFloat].
	ch @env0:= $e ifTrue: [
		^ self ___converting___: [encoder _halfToBits: aFloat] format: aNativeFormat].
	^ [encoder _singleToBits: aFloat]
		@env0:on: OverflowError
		do: [:ex | ex @env0:return: (aFloat @env0:< 0 ifTrue: [16rFF800000] ifFalse: [16r7F800000])]

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___hookMethod___: aSelector for: anObject [
	"The method CPython's type lookup finds for aSelector -- __buffer__: or
	__release_buffer__: -- on anObject's class, or nil when that is none or the
	builtin one bytes, bytearray and memoryview carry.  The buffer protocol
	CALLS this method (performMethod:) rather than sending aSelector, because
	for a subclass of those three the send can find the wrong one.

	``class C(Releaser, bytearray)'' is the case.  Its MRO is C, Releaser,
	bytearray, so CPython runs Releaser's __release_buffer__.  But Grail's
	class merge only FILLS GAPS over a builtin storage base
	(importlib >> ___mergeSecondaryBases___:bases:resolved: says why), so
	Releaser's method was never copied onto C, and a send of
	``__release_buffer__:'' to a C reached bytearray's through the Smalltalk
	chain.  The release hook never ran (test_buffer
	test_multiple_inheritance_buffer_last).  So for such a subclass the MRO is
	walked as CPython walks it, up to the builtin base.

	Any other class keeps the Smalltalk lookup, which is exact for it: a merge
	over a non-builtin base copies a mixin's method onto the class, and a plain
	bytes, bytearray or memoryview answers nil without a walk."

	| cls implementor |
	cls := anObject @env0:class.
	(self ___builtinExporters___ @env0:includes: cls) ifTrue: [^ nil].
	((cls @env0:inheritsFrom: ByteArray) or: [cls @env0:inheritsFrom: memoryview])
		ifTrue: [^ self ___hookMethod___: aSelector inMroOf: cls].
	implementor := cls @env0:whichClassIncludesSelector: aSelector environmentId: 1.
	(implementor @env0:isNil
		or: [self ___builtinExporters___ @env0:includes: implementor]) ifTrue: [^ nil].
	^ implementor @env0:compiledMethodAt: aSelector environmentId: 1 otherwise: nil

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___hookMethod___: aSelector inMroOf: aClass [
	"The first definition of aSelector in aClass's MRO, or nil when the builtin
	base comes first.  A method the merge COPIED onto a class
	(Grail-MI-Inherited) is not that class's definition, so its origin is
	found where the MRO puts it instead."

	| mro |
	mro := [(Python @env0:at: #'importlib') @env0:___mroOf___: aClass]
		@env0:on: Error do: [:ex | ex @env0:return: #()].
	mro @env0:do: [:c | | m |
		(self ___builtinExporters___ @env0:includes: c) ifTrue: [^ nil].
		(c isKindOf: Behavior) ifTrue: [
			m := c @env0:compiledMethodAt: aSelector environmentId: 1 otherwise: nil.
			(m @env0:notNil and: [(c @env0:categoryOfSelector: aSelector environmentId: 1)
					@env0:~= #'Grail-MI-Inherited'])
				ifTrue: [^ m]]].
	^ nil

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___integerFor___: value [
	"value as an int, as PyNumber_Index takes it: an int, a bool or an object
	with __index__; a TypeError for anything else."

	(value isKindOf: Boolean) ifTrue: [^ value ifTrue: [1] ifFalse: [0]].
	(value isKindOf: Integer) ifTrue: [^ value].
	^ value ___asIndex___

]

{ #category : 'Grail-Error Messages' }
memoryview class >> ___invalidTypeFor___: aNativeFormat [
	^ TypeError ___signal___:
		'memoryview: invalid type for format ''' @env0:, aNativeFormat @env0:, ''''

]

{ #category : 'Grail-Error Messages' }
memoryview class >> ___invalidValueFor___: aNativeFormat [
	^ ValueError ___signal___:
		'memoryview: invalid value for format ''' @env0:, aNativeFormat @env0:, ''''

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___isByteFormat___: aNativeFormat [
	"Whether aNativeFormat -- ___nativeFormatOf___:'s answer, or nil -- is a
	byte format, 'B', 'b' or 'c': a cast must go to or from one
	(IS_BYTE_FORMAT, Objects/memoryobject.c), and only those hash."

	aNativeFormat == nil ifTrue: [^ false].
	^ 'bBc' @env0:includes: (aNativeFormat @env0:at: 1)

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___isReadOnly___: anObject [
	"Whether a view over anObject must refuse writes.

	Reported truthfully rather than always True: ``memoryview(bytearray).readonly''
	is False in CPython and code branches on it, and a flag that always said True
	would misdescribe the very views that can be written through.

	``isKindOf: bytearray'' is the test because Bytearray.gs declares
	``bytes subclass: 'bytearray''' -- a real Smalltalk class, so the mutable case
	is an identity question and not a string one.  The first version asked for a
	Python type NAME instead, which answered nil here and silently made every view
	read-only; the fixture's write_through check is what caught it.

	A source that is not a ByteArray at all is WRITABLE when it offers the
	byte-level write hook ``_grail_set_byte(i, v)'', which is how __setitem__
	reaches it (see there).  array.array was such a source until it became a
	port of arraymodule.c: its view is now the one its __buffer__ exports, over
	the bytearray that holds its items, and struct.pack_into into
	``memoryview(array('b', ...))'' -- the idiom test_struct's _test_pack_into is
	built on -- writes there."

	(anObject isKindOf: ByteArray) ifTrue: [^ (anObject isKindOf: bytearray) @env0:not].
	"A C extension's object says, in its buffer."
	anObject @env0:___foreignProxy___ @env0:notNil ifTrue: [
		^ ((((CPythonShim @env0:current) @env0:foreignBuffer: anObject @env0:___foreignProxy___ @env0:cPtr
			mode: 0 index: 0 value: 0) @env0:subStrings: ' ') @env0:at: 3) @env0:= '1'].
	^ (anObject ___respondsTo___: #'_grail_set_byte:_:') @env0:not

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___itemsizeFor___: fmt [
	"Bytes per item for a view's format.

	Every native single-character format, optionally prefixed with '@' (see
	___nativeFormatOf___:), and 'w', which array('w') exports and no view can
	index.  A format this does not know is a ValueError naming it --
	deliberately NOT a default of 1, which would silently reinterpret its
	items as bytes and answer numbers that look plausible."

	| s c |
	s := (fmt isKindOf: CharacterCollection) ifTrue: [fmt @env0:asString] ifFalse: [nil].
	s == nil ifTrue: [
		^ TypeError ___signal___: 'memoryview: format argument must be a string'].
	c := self ___nativeFormatOf___: s.
	c == nil ifFalse: [^ self ___itemsizeOfNative___: c].
	s @env0:= 'w' ifTrue: [^ 4].
	^ ValueError ___signal___: ('memoryview: unsupported format ' @env0:, s)

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___itemsizeOfNative___: aNativeFormat [
	"Bytes per item of a native format: C's sizes on the LP64 platforms Grail
	runs on.  'l' and 'L' are NATIVE longs, 8 bytes, as array('l').itemsize
	is: at 4, memoryview(array('l', [1, 2])) read [1, 0, 2, 0]."

	| ch |
	ch := aNativeFormat @env0:at: 1.
	('cbB?' @env0:includes: ch) ifTrue: [^ 1].
	('hHe' @env0:includes: ch) ifTrue: [^ 2].
	('iIf' @env0:includes: ch) ifTrue: [^ 4].
	^ 8

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___nativeFormatOf___: fmt [
	"The struct character of a native single-character format, as a String --
	'd' for 'd' and for '@d' -- or nil for any other format
	(get_native_fmtchar, Objects/memoryobject.c).  These are the formats a
	cast can make and an item can be read or written in.  Only the integer
	formats were known, so a byte buffer could not be viewed as doubles."

	| s |
	(fmt isKindOf: CharacterCollection) ifFalse: [^ nil].
	s := fmt @env0:asString.
	((s @env0:size @env0:= 2) and: [(s @env0:at: 1) @env0:= $@])
		ifTrue: [s := s @env0:copyFrom: 2 to: 2].
	s @env0:size @env0:= 1 ifFalse: [^ nil].
	('cbB?hHiIlLqQnNfdeP' @env0:includes: (s @env0:at: 1)) ifFalse: [^ nil].
	^ s

]

{ #category : 'Grail-Error Messages' }
memoryview class >> ___notThisObjectsBufferMessage [

	^ 'memoryview''s buffer is not this object'

]

{ #category : 'Grail-Error Messages' }
memoryview class >> ___notWritableMessage [

	^ 'Object is not writable.'

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___over___: anObject format: fmt [
	"A view over the WHOLE of anObject, reinterpreted as ``fmt'' items."

	| inst |
	inst := self @env0:new.
	inst @env0:dynamicInstVarAt: #'_obj' put: anObject.
	inst @env0:dynamicInstVarAt: #'_offset' put: 0.
	inst @env0:dynamicInstVarAt: #'_length' put: nil.
	"Deriving once VALIDATES: a non-buffer raises here rather than on the first
	 content read, where the traceback would name neither memoryview nor the
	 caller's object."
	^ self ___over___: anObject
		format: fmt
		offset: 0
		length: (inst ___sourceBytes___) @env0:size

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___over___: anObject format: fmt offset: anOffset length: aLength [
	"The shared constructor: a view over ``aLength'' bytes of anObject starting
	at byte ``anOffset'', reinterpreted as ``fmt'' items.

	Offset and length are what make a SLICE a real sub-view rather than a copy:
	``mv[1:3]'' answers another memoryview onto the same source object, so a
	write through either is visible through the other.  The first version had
	neither, and slicing raised ``memoryview: invalid slice key'' -- which cost
	four tests across test_int, test_float and test_hash, all of which slice a
	buffer to get an unaligned one."

	| inst itemsize |
	itemsize := self ___itemsizeFor___: fmt.
	(aLength @env0:\\ itemsize) @env0:= 0 ifFalse: [
		ValueError ___signal___:
			'memoryview: length is not a multiple of itemsize'].
	inst := self @env0:new.
	inst @env0:dynamicInstVarAt: #'_obj' put: anObject.
	inst @env0:dynamicInstVarAt: #'_offset' put: anOffset.
	inst @env0:dynamicInstVarAt: #'_length' put: aLength.
	"The stride in ITEMS between consecutive items of this view: 1 for every
	 view but a stepped slice (see ___sliceView___:).  ``_offset'' is always the
	 byte offset of ITEM 0, which for a negative step is the LAST item of the
	 source window, not the first."
	inst @env0:dynamicInstVarAt: #'_step' put: 1.
	inst @env0:dynamicInstVarAt: #'format' put: fmt.
	inst @env0:dynamicInstVarAt: #'itemsize' put: itemsize.
	inst @env0:dynamicInstVarAt: #'nbytes' put: aLength.
	inst @env0:dynamicInstVarAt: #'ndim' put: 1.
	inst @env0:dynamicInstVarAt: #'readonly' put: (self ___isReadOnly___: anObject).
	inst @env0:dynamicInstVarAt: #'shape'
		put: (tuple @env0:withAll: { aLength @env0:// itemsize }).
	"``obj'' is the EXPORTER -- the object whose memory this is -- and the
	contiguity flags are constant because every view here is 1-D with unit
	stride.  pickle reads all of them: save_picklebuffer refuses a
	non-contiguous buffer, and a zero-copy reconstructor tests ``m.obj''."
	inst @env0:dynamicInstVarAt: #'obj' put: anObject.
	inst @env0:dynamicInstVarAt: #'contiguous' put: true.
	inst @env0:dynamicInstVarAt: #'c_contiguous' put: true.
	inst @env0:dynamicInstVarAt: #'f_contiguous' put: true.
	inst @env0:dynamicInstVarAt: #'strides' put: (tuple @env0:withAll: { itemsize }).
	inst @env0:dynamicInstVarAt: #'suboffsets' put: (tuple @env0:withAll: #()).
	inst @env0:dynamicInstVarAt: #'_released' put: false.
	^ inst

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___overExported___: anExporter [
	"memoryview(x) for an x whose __buffer__ is its own, asked for as
	PyMemoryView_FromObject asks: with PyBUF_FULL_RO (284), read-only and with
	everything else a view may need.  It handed __buffer__ 0."

	^ self ___overExported___: anExporter flags: 284

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___overExported___: anExporter flags: someFlags [
	"The view x's own __buffer__ answers when handed someFlags, re-exported,
	remembering x and that view, so that releasing this one hands that same view
	to x's __release_buffer__ (the buffer wrapper of Objects/typeobject.c).  A
	WRITABLE request it answers with a read-only view is memory_getbuf's
	BufferError."

	| exported view |
	exported := anExporter @env0:with: someFlags
		performMethod: (self ___hookMethod___: #'__buffer__:' for: anExporter).
	(exported isKindOf: memoryview) ifFalse: [
		^ TypeError ___signal___: '__buffer__ returned non-memoryview object'].
	((self ___asksWritable___: someFlags) and: [(exported @env0:dynamicInstVarAt: #'readonly') == true]) ifTrue: [
		^ BufferError ___signal___: self ___underlyingNotWritableMessage].
	view := exported ___reexport___.
	view @env0:dynamicInstVarAt: #'_exporter' put: anExporter.
	view @env0:dynamicInstVarAt: #'_exported' put: exported.
	^ view

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___overForeign___: anObject [
	"A view over a C extension's object, through its buffer
	(CPythonShim>>foreignBuffer:mode:index:value:): its format, with a
	native-order prefix dropped, and its bytes, read again for every access so
	the view sees writes through the object.  One-dimensional, as every view
	here is; a buffer of more dimensions is refused rather than flattened."

	| parts fmt |
	parts := ((CPythonShim @env0:current) @env0:foreignBuffer: anObject @env0:___foreignProxy___ @env0:cPtr
		mode: 0 index: 0 value: 0) @env0:subStrings: ' '.
	(parts @env0:at: 4) @env0:asNumber @env0:> 1 ifTrue: [
		^ NotImplementedError ___signal___:
			'memoryview: a multi-dimensional buffer is not supported'].
	fmt := parts @env0:at: 1.
	((fmt @env0:size @env0:= 2) and: ['@=<' @env0:includes: (fmt @env0:at: 1)])
		ifTrue: [fmt := fmt @env0:copyFrom: 2 to: 2].
	^ self ___over___: anObject format: fmt

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___packItem___: value format: aNativeFormat [
	"The bytes an item of aNativeFormat holds for value, as CPython's
	pack_single writes them (Objects/memoryobject.c), little-endian.  An
	integer format takes an int, a bool or an object with __index__, within
	its range; 'f', 'd' and 'e' what float() takes; '?' any object, by its
	truth; 'c' a bytes of length 1.  The wrong kind of object is ``invalid
	type for format'', the right kind out of range ``invalid value for
	format''."

	| ch n range |
	ch := aNativeFormat @env0:at: 1.
	ch @env0:= $c ifTrue: [
		((value isKindOf: ByteArray) and: [(value isKindOf: bytearray) @env0:not]) ifFalse: [
			^ self ___invalidTypeFor___: aNativeFormat].
		value @env0:size @env0:= 1 ifFalse: [^ self ___invalidValueFor___: aNativeFormat].
		^ ByteArray @env0:with: (value @env0:at: 1)].
	ch @env0:= $? ifTrue: [
		^ ByteArray @env0:with:
			((self ___converting___: [value ___isTruthy___] format: aNativeFormat)
				ifTrue: [1]
				ifFalse: [0])].
	('fde' @env0:includes: ch) ifTrue: [
		^ self
			___bytesOf___: (self
				___floatBitsOf___: (self ___converting___: [self ___doubleFor___: value] format: aNativeFormat)
				format: aNativeFormat)
			size: (self ___itemsizeOfNative___: aNativeFormat)].
	n := self ___converting___: [self ___integerFor___: value] format: aNativeFormat.
	range := self ___rangeOf___: aNativeFormat.
	(n @env0:between: (range @env0:at: 1) and: (range @env0:at: 2)) ifFalse: [
		^ self ___invalidValueFor___: aNativeFormat].
	^ self ___bytesOf___: n size: (self ___itemsizeOfNative___: aNativeFormat)

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___rangeOf___: aNativeFormat [
	"{least. greatest} for an item of the integer format aNativeFormat.  'P'
	takes a signed or an unsigned pointer-sized value, as PyLong_AsVoidPtr
	does, and reads back unsigned."

	| ch bits |
	ch := aNativeFormat @env0:at: 1.
	bits := 8 @env0:* (self ___itemsizeOfNative___: aNativeFormat).
	ch @env0:= $P ifTrue: [
		^ { (1 @env0:bitShift: bits @env0:- 1) @env0:negated. (1 @env0:bitShift: bits) @env0:- 1 }].
	('bhilqn' @env0:includes: ch) ifTrue: [
		^ { (1 @env0:bitShift: bits @env0:- 1) @env0:negated. (1 @env0:bitShift: bits @env0:- 1) @env0:- 1 }].
	^ { 0. (1 @env0:bitShift: bits) @env0:- 1 }

]

{ #category : 'Grail-Error Messages' }
memoryview class >> ___restrictedMessage [

	^ 'cannot create new view on restricted memoryview'

]

{ #category : 'Grail-Error Messages' }
memoryview class >> ___underlyingNotWritableMessage [

	^ 'memoryview: underlying buffer is not writable'

]

{ #category : 'Grail-Item Formats' }
memoryview class >> ___unpackItem___: aNativeFormat from: someBytes at: aByteOffset [
	"The item of aNativeFormat at 0-based aByteOffset in someBytes, as
	CPython's unpack_single answers it: an int for the integer formats,
	unsigned for 'P'; a float for 'f', 'd' and 'e'; a bool for '?', True for
	any byte but 0; and a bytes of length 1 for 'c', which read as an int.

	Native byte order, which on every platform Grail runs on is
	LITTLE-ENDIAN.  Signed formats are two's complement."

	| ch size raw limit |
	ch := aNativeFormat @env0:at: 1.
	ch @env0:= $c ifTrue: [^ ByteArray @env0:with: (someBytes @env0:at: aByteOffset @env0:+ 1)].
	ch @env0:= $? ifTrue: [^ (someBytes @env0:at: aByteOffset @env0:+ 1) @env0:~= 0].
	size := self ___itemsizeOfNative___: aNativeFormat.
	('fde' @env0:includes: ch) ifTrue: [
		^ struct instance _unpackFloatOfSize: size bytes: someBytes offset: aByteOffset order: #little].
	raw := 0.
	"Little-endian: byte j contributes bits 8*j.  ByteArray is 1-based."
	0 @env0:to: size @env0:- 1 do: [:j |
		raw := raw @env0:+ ((someBytes @env0:at: aByteOffset @env0:+ j @env0:+ 1) @env0:bitShift: 8 @env0:* j)].
	('bhilqn' @env0:includes: ch) ifTrue: [
		limit := 1 @env0:bitShift: (8 @env0:* size) @env0:- 1.
		raw @env0:>= limit ifTrue: [^ raw @env0:- (limit @env0:* 2)]].
	^ raw

]

{ #category : 'Grail-Buffer Protocol' }
memoryview class >> ___withWritableExportOf___: anExporter ifReadOnly: aRefusal do: aBlock [
	"aBlock's value for the view anExporter's own __buffer__ (PEP 688) answers
	when asked for a WRITABLE buffer, released when aBlock is done, as a C
	consumer's ``w*'' conversion gets its Py_buffer and PyBuffer_Release lets it
	go -- so anExporter's __release_buffer__ runs.  An array.array is the
	exporter that needs it: it holds its items in a bytearray it exports, and
	until the export is released it refuses to resize (#2815).

	A refused export -- a read-only view, or a BufferError __buffer__ raises
	itself -- answers aRefusal's value instead: the w* conversion clears the
	error and raises its own TypeError naming the argument, as
	_PyArg_BadArgument does.  Every other exception propagates."

	| view |
	view := [self ___overExported___: anExporter flags: 1]
		@env0:on: BufferError do: [:ex | ex @env0:return: nil].
	view @env0:isNil ifTrue: [^ aRefusal @env0:value].
	^ [aBlock @env0:value: view] @env0:ensure: [view release]

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___withWritableWindowOf: aBuffer ifNone: aRefusal do: aBlock [
	"aBlock's value for the { target. byte offset. byte length } a read into
	aBuffer must write: the w* conversion of os.readinto, FileIO.readinto and
	socket.recv_into.  An exporter of its own, array.array among them, is
	written through the view its __buffer__ answers, held until aBlock is done
	and then released (#2815); anything else through ___writableWindowOf:ifNone:.
	A buffer that cannot be written answers aRefusal's value, which raises
	the caller's TypeError."

	(self ___definesPythonHook___: #'__buffer__:' for: aBuffer) ifTrue: [
		^ self
			___withWritableExportOf___: aBuffer
			ifReadOnly: aRefusal
			do: [:view | aBlock @env0:value: (self ___writableWindowOf: view ifNone: aRefusal)]].
	^ aBlock @env0:value: (self ___writableWindowOf: aBuffer ifNone: aRefusal)

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> ___writableWindowOf: aBuffer ifNone: aRefusal [
	"{ target. byte offset. byte length } -- where a read into aBuffer must
	write: a bytearray, a writable contiguous memoryview, or a C extension's
	object, through a view over it (the test BytesIO >> ___capacityOf: makes);
	aRefusal's value for anything else.  An exporter of its own is not handled
	here: ___withWritableWindowOf:ifNone:do: holds its export for the read."

	(aBuffer @env0:isKindOf: memoryview) ifTrue: [^ aBuffer ___writableWindowIfNone: aRefusal].
	(aBuffer @env0:isKindOf: bytearray) ifTrue: [^ { aBuffer. 0. aBuffer @env0:size }].
	(aBuffer ___respondsTo___: #'_grail_set_byte:_:') ifTrue: [
		^ (memoryview __new__: aBuffer) ___writableWindowIfNone: aRefusal].
	^ aRefusal @env0:value

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> __from_flags: positional kw: keywords [

	"``memoryview._from_flags(object, flags)'' with either argument by name,
	bound and refused as Argument Clinic binds them."

	| arguments |

	arguments := TypeError @env0:___argumentsOf___: (positional @env0:ifNil: [#()])
		keywords: keywords
		named: #('object' 'flags')
		positionalOnly: 0
		required: 2
		for: '_from_flags'.
	^ self _from_flags: (arguments @env0:at: 1) _: (arguments @env0:at: 2)

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> __new__ [
	"``memoryview()'' answered a view of nothing."

	^ self _new: #() kw: nil

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> __new__: anObject [
	"``memoryview(obj)''.

	The format follows the SOURCE: CPython answers 'B' for a bytes-like object
	and the array's own typecode for an array.array, so ``memoryview(array('h',
	...)).format'' is 'h'.  Reading it off the source is what makes
	``.cast('B')'' a reinterpretation rather than a no-op."

	| fmt view |
	"``memoryview(mv)'' is a NEW view onto the SAME memory -- same source, same
	window, same format, and read-only if mv is -- not a view over mv's bytes
	rendered afresh, which is what the ``tobytes'' fallback below would make of
	it (a copy, with ``obj'' naming the view instead of the exporter)."
	(anObject isKindOf: memoryview) ifTrue: [^ anObject ___reexport___].
	"A C extension's object exports its buffer in C (bf_getbuffer):
	memoryview(ndarray) raised ``a bytes-like object is required''."
	anObject @env0:___foreignProxy___ @env0:notNil ifTrue: [
		^ self ___overForeign___: anObject].
	"PEP 688: a Python class exports a buffer by defining ``__buffer__'', which
	answers a memoryview.  pickle.PickleBuffer is one -- ``memoryview(pb).obj''
	has to be the object the buffer wraps, which is how test.picklecommon's
	zero-copy reconstructors tell a view of their own instance from a copy.  So
	is a bytearray subclass that defines its own (test_buffer
	test_inheritance_releasebuffer)."
	(self ___definesPythonHook___: #'__buffer__:' for: anObject) ifTrue: [
		^ self ___overExported___: anObject].
	fmt := [| tc |
		tc := anObject @env1:___pyAttrLoad___: #'typecode'.
		((tc isKindOf: CharacterCollection) and: [tc @env0:size @env0:= 1])
			ifTrue: [tc @env0:asString]
			ifFalse: ['B']]
		@env0:on: AbstractException do: [:ex |
			BaseException @env0:___passStackOverflow___: ex.
			ex @env0:return: 'B'].
	view := self ___over___: anObject format: fmt.
	"An exporter whose only Python hook is __release_buffer__ is still told
	when the view is released -- see release."
	(self ___definesPythonHook___: #'__release_buffer__:' for: anObject) ifTrue: [
		view @env0:dynamicInstVarAt: #'_exporter' put: anObject].
	^ view

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> _from_flags: anObject _: someFlags [

	"memoryview._from_flags(object, flags) (Objects/memoryobject.c:1023-1036): a
	view over object asked for with exactly these PyBUF_* flags, as
	PyMemoryView_FromObjectAndFlags asks.  A __buffer__ of object's own is handed
	them, and a builtin buffer that is read-only refuses WRITABLE as its
	bf_getbuffer does (PyBuffer_FillInfo).  test_buffer test_buffer_flags."

	| flags view |

	flags := (os instance) ___asCInt: someFlags.
	(self ___definesPythonHook___: #'__buffer__:' for: anObject) ifTrue: [
		^ self ___overExported___: anObject flags: flags].
	view := self __new__: anObject.
	((self ___asksWritable___: flags) and: [(view @env0:dynamicInstVarAt: #'readonly') == true]) ifTrue: [
		view release.
		^ BufferError ___signal___: ((anObject isKindOf: memoryview)
			ifTrue: [self ___underlyingNotWritableMessage]
			ifFalse: [self ___notWritableMessage])].
	^ view

]

{ #category : 'Grail-Instance Creation' }
memoryview class >> _new: positional kw: keywords [
	"``memoryview(object=b)'' -- its one parameter is nameable in CPython
	(Objects/memoryobject.c memoryview_impl), and a keyword call used to reach
	the generic refusal, which said it took no keyword at all."

	| arguments |
	arguments := TypeError @env0:___argumentsOf___: positional keywords: keywords
		named: #('object') positionalOnly: 0 required: 1 for: 'memoryview'.
	^ self __new__: (arguments @env0:at: 1)

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___assignSlice___: aSlice from: value [
	"``mv[a:b] = data'' on a 1-D view: data's bytes copied onto the items the
	slice names, which must be as many items of the same format
	(copy_single, Objects/memoryobject.c).  data is any buffer -- bytes, a
	bytearray, an array, another view -- and is read whole before the write,
	so a view of the same memory that overlaps the slice copies what it held.

	The structures are compared as CPython compares them, so bytes go only
	into a 'B' view.  Copied byte by byte into a wider view, a byte had
	become an item, and an item too wide for a byte was refused."

	| target source ours bytes |
	target := self ___sliceView___: aSlice.
	"A bound's __index__ may have released this view."
	self ___checkReleased___.
	(value isKindOf: memoryview)
		ifTrue: [source := value]
		ifFalse: [
			source := [memoryview __new__: value] @env0:on: TypeError do: [:ex | ex @env0:return: nil].
			source == nil ifTrue: [
				^ TypeError ___signal___: 'a bytes-like object is required, not '''
					@env0:, value ___pyTypeNameForError___ @env0:asString @env0:, ''''].
			ours := source].
	bytes := [(target ___hasStructureOf___: source) ifTrue: [source tobytes] ifFalse: [nil]]
		@env0:ensure: [ours == nil ifFalse: [ours release]].
	bytes == nil ifTrue: [
		^ ValueError ___signal___: 'memoryview assignment: lvalue and rvalue have different structures'].
	target ___storeViewBytes___: bytes.
	^ None

]

{ #category : 'Grail-Private' }
memoryview >> ___byteFor___: value [
	"The byte ``mv[i] = value'' stores in this one-byte view, checked as
	CPython's pack_single checks it (Objects/memoryobject.c): an int -- or an
	object with __index__ -- in the format's range, 0 to 255 for 'B' and -128
	to 127 for 'b', whose item is stored as its two's complement; and for 'c'
	a bytes of length 1.  Anything else is ``invalid type'', a TypeError, and
	an int out of range ``invalid value'', a ValueError.  Every format used to
	be checked as 'B', so ``memoryview(array('b', ...))[0] = -5'' was refused,
	and a str was a ValueError."

	| fmt v |
	fmt := (self @env0:dynamicInstVarAt: #'format') @env0:asString.
	fmt @env0:= 'c' ifTrue: [
		(value isKindOf: bytes) ifFalse: [
			^ TypeError ___signal___: 'memoryview: invalid type for format ''c'''].
		value @env0:size @env0:= 1 ifFalse: [
			^ ValueError ___signal___: 'memoryview: invalid value for format ''c'''].
		^ value @env0:at: 1].
	v := (value isKindOf: Integer)
		ifTrue: [value]
		ifFalse: [value ___hasIndexDunder___ ifTrue: [value ___asIndex___] ifFalse: [nil]].
	v @env0:isNil ifTrue: [
		^ TypeError ___signal___: 'memoryview: invalid type for format ''' @env0:, fmt @env0:, ''''].
	fmt @env0:= 'b' ifTrue: [
		(v @env0:between: -128 and: 127) ifFalse: [
			^ ValueError ___signal___: 'memoryview: invalid value for format ''b'''].
		^ v @env0:bitAnd: 255].
	(v @env0:between: 0 and: 255) ifFalse: [
		^ ValueError ___signal___: 'memoryview: invalid value for format ''' @env0:, fmt @env0:, ''''].
	^ v

]

{ #category : 'Grail-Conversion' }
memoryview >> ___checkCastTo___: fmt [
	"CPython's refusals of ``mv.cast(fmt)'', in its order and words
	(memory_cast and cast_to_1D, Objects/memoryobject.c): fmt must be a str
	naming a native single-character format, optionally prefixed with '@';
	the cast must be to or from a byte format; and this view's bytes must
	make whole items.  Only the last was checked, so ``cast('<d')'' and a
	cast from 'i' to 'd' made views CPython refuses."

	| dest |
	(fmt isKindOf: CharacterCollection) ifFalse: [
		^ TypeError ___signal___: 'cast() argument ''format'' must be str, not '
			@env0:, fmt ___pyTypeNameForError___ @env0:asString].
	dest := memoryview ___nativeFormatOf___: fmt.
	dest == nil ifTrue: [
		^ ValueError ___signal___: 'memoryview: destination format must be a native single character format prefixed with an optional ''@'''].
	((memoryview ___isByteFormat___: dest)
		or: [memoryview ___isByteFormat___: (memoryview ___nativeFormatOf___: (self @env0:dynamicInstVarAt: #'format'))])
			ifFalse: [^ TypeError ___signal___: 'memoryview: cannot cast between two non-byte formats'].
	((self @env0:dynamicInstVarAt: #'nbytes') @env0:\\ (memoryview ___itemsizeOfNative___: dest)) @env0:= 0
		ifFalse: [^ TypeError ___signal___: 'memoryview: length is not a multiple of itemsize']

]

{ #category : 'Grail-Private' }
memoryview >> ___checkReleased___ [
	"A released view refuses every operation, as CPython's does."

	((self @env0:dynamicInstVarAt: #'_released') @env0:= true) ifTrue: [
		ValueError ___signal___: 'operation forbidden on released memoryview object']

]

{ #category : 'Grail-Private' }
memoryview >> ___checkRestricted___ [
	"The view a __release_buffer__ is handed while its buffer is being
	released makes no other view of it, as CPython's restricted views do not."

	((self @env0:dynamicInstVarAt: #'_restricted') @env0:= true) ifTrue: [
		^ ValueError ___signal___: memoryview ___restrictedMessage]

]

{ #category : 'Grail-Lifetime' }
memoryview >> ___dropExportForWith___ [
	"End the export ___holdExportForWith___ took, if it took one."

	| drop |
	drop := self @env0:dynamicInstVarAt: #'_withExport'.
	drop @env0:isNil ifTrue: [^ self].
	self @env0:dynamicInstVarAt: #'_withExport' put: nil.
	drop @env0:value.
	^ self

]

{ #category : 'Grail-Lifetime' }
memoryview >> ___exports [
	"How many calls are reading this view's memory now (___whileExported:)."

	^ (self @env0:dynamicInstVarAt: #'_exports') ifNil: [0]

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___flatIndexOf___: aTuple [
	"The item, counted in C order, that a tuple of one index per dimension
	names (ptr_from_tuple, Objects/memoryobject.c): fewer indices would be a
	sub-view, which CPython has not implemented; more are a TypeError; and
	an index past its dimension is an IndexError naming the dimension."

	| dims flat |
	dims := (self @env0:dynamicInstVarAt: #'shape') @env0:asArray.
	aTuple @env0:size @env0:< dims @env0:size ifTrue: [
		^ NotImplementedError ___signal___: 'sub-views are not implemented'].
	aTuple @env0:size @env0:> dims @env0:size ifTrue: [
		^ TypeError ___signal___: 'cannot index ' @env0:, dims @env0:size @env0:printString
			@env0:, '-dimension view with ' @env0:, aTuple @env0:size @env0:printString @env0:, '-element tuple'].
	flat := 0.
	1 @env0:to: dims @env0:size do: [:k | | i n |
		n := dims @env0:at: k.
		i := memoryview ___integerFor___: (aTuple @env0:at: k).
		i @env0:< 0 ifTrue: [i := i @env0:+ n].
		(i @env0:between: 0 and: n @env0:- 1) ifFalse: [
			^ IndexError ___signal___: 'index out of bounds on dimension ' @env0:, k @env0:printString].
		flat := (flat @env0:* n) @env0:+ i].
	^ flat

]

{ #category : 'Grail-Conversion' }
memoryview >> ___fortranOrder___: bytes dims: dims itemSize: item [
	"bytes, items in C order by dims, with the items in Fortran's order."

	| result count strides index at |
	count := dims @env0:inject: 1 into: [:product :each | product @env0:* each].
	strides := Array @env0:new: dims @env0:size.
	at := 1.
	dims @env0:size @env0:to: 1 @env0:by: -1 do: [:i |
		strides @env0:at: i put: at.
		at := at @env0:* (dims @env0:at: i)].
	result := ByteArray @env0:new: bytes @env0:size.
	0 @env0:to: count @env0:- 1 do: [:n |
		index := n.
		at := 0.
		1 @env0:to: dims @env0:size do: [:i |
			at := at @env0:+ ((index @env0:\\ (dims @env0:at: i)) @env0:* (strides @env0:at: i)).
			index := index @env0:// (dims @env0:at: i)].
		result
			@env0:replaceFrom: n @env0:* item @env0:+ 1 to: n @env0:+ 1 @env0:* item
			with: bytes startingAt: at @env0:* item @env0:+ 1].
	^ result

]

{ #category : 'Grail-Comparison' }
memoryview >> ___hasStructureOf___: aView [
	"Whether aView's items are this view's: the same format, an '@' prefix
	aside, the same item size and the same shape (equiv_structure,
	Objects/memoryobject.c).  A slice is assigned only from such a view."

	| strip |
	strip := [:fmt | | s |
		s := fmt @env0:asString.
		((s @env0:size @env0:> 0) and: [(s @env0:at: 1) @env0:= $@])
			ifTrue: [s @env0:copyFrom: 2 to: s @env0:size]
			ifFalse: [s]].
	^ ((strip @env0:value: (self @env0:dynamicInstVarAt: #'format'))
			@env0:= (strip @env0:value: (aView @env0:dynamicInstVarAt: #'format')))
		and: [((self @env0:dynamicInstVarAt: #'itemsize') @env0:= (aView @env0:dynamicInstVarAt: #'itemsize'))
		and: [(self @env0:dynamicInstVarAt: #'shape') @env0:asArray
			@env0:= (aView @env0:dynamicInstVarAt: #'shape') @env0:asArray]]

]

{ #category : 'Grail-Conversion' }
memoryview >> ___hexing: aBlock [
	"aBlock's value for this view's bytes.  A separator is asked for its
	length, which may be Python's and try to release this view: that is
	refused over contiguous memory, which CPython formats in place, and
	allowed over any other, which it copies first (memoryview_hex_impl,
	Objects/memoryobject.c)."

	| viewed |
	viewed := self tobytes.
	^ ((self @env0:dynamicInstVarAt: #'c_contiguous') @env0:= true)
		ifTrue: [self ___whileExported: [aBlock @env0:value: viewed]]
		ifFalse: [aBlock @env0:value: viewed]

]

{ #category : 'Grail-Lifetime' }
memoryview >> ___holdExportForWith___ [
	"Mark the bytearray under this view as exported until the view is
	released, so that resizing it meanwhile raises BufferError, as CPython's
	does.

	ONLY FOR A VIEW ENTERED BY ``with''.  CPython refuses the resize for any
	live view, but liveness there is a refcount, and Grail cannot tell a view
	still in use from one already dropped -- bytearray>>size: says why
	registering every view would break asyncio.  A ``with'' is the exception:
	it holds the view until __exit__ releases it, so the view is alive for
	exactly as long as the export is, and nothing CPython allows is refused
	(test_buffer test_release_buffer_with_exception_set).

	NOT INSIDE A GENERATOR OR COROUTINE BODY, which runs on a process of its
	own (PythonGenerator >> _forkBody stamps it).  Such a body can be
	abandoned in the middle of its ``with'': ``break'' out of a for loop over
	a generator that yields slices of a view leaves it suspended, CPython's
	refcount closes it on the spot, and Grail's GC only later.  An export held
	there would refuse resizes CPython allows until that collection, so the
	view goes unregistered, as every view did before.

	Only a bytearray is registered: it is the one source whose resizes check
	(ByteArray >> ___refuseIfBufferExported___)."

	| source |
	(self @env0:dynamicInstVarAt: #'_withExport') @env0:isNil ifFalse: [^ self].
	source := self @env0:dynamicInstVarAt: #'_obj'.
	(source isKindOf: bytearray) ifFalse: [^ self].
	((GsProcess @env0:current) @env0:environmentAt: #'GrailPyGenerator' ifAbsent: [nil])
		@env0:isNil ifFalse: [^ self].
	self @env0:dynamicInstVarAt: #'_withExport' put: source ___beginBufferExport___.
	^ self

]

{ #category : 'Grail-Private' }
memoryview >> ___inheritReadOnlyFrom___: aView [
	"A view derived from aView -- a slice or a cast -- is exactly as writable
	as aView.  ___over___: reads the flag off the SOURCE, which is wrong both
	ways: a slice of ``memoryview(bytearray).toreadonly()'' accepted writes,
	and a slice of BytesIO.getbuffer()'s view refused them.  It is of the
	same object, too, which for an array is not the one that holds the bytes."

	self @env0:dynamicInstVarAt: #'readonly'
		put: (aView @env0:dynamicInstVarAt: #'readonly').
	self @env0:dynamicInstVarAt: #'obj'
		put: (aView @env0:dynamicInstVarAt: #'obj').
	^ self

]

{ #category : 'Grail-Private' }
memoryview >> ___isContiguous___ [
	"True unless this is a stepped slice.  CPython's ``contiguous''; the
	operations that need raw contiguous memory -- a bulk write, cast,
	struct.pack_into -- refuse a view for which this is false."

	^ self ___step___ @env0:= 1

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___isIndexKey___: aKey [
	"Whether aKey indexes as one int would (PyIndex_Check): an int, a bool,
	or an object with __index__."

	(aKey isKindOf: Integer) ifTrue: [^ true].
	(aKey isKindOf: Boolean) ifTrue: [^ true].
	^ aKey ___hasIndexDunder___

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___isMultiIndexKey___: aKey [
	"Whether aKey is a tuple of indices (is_multiindex)."

	(aKey isKindOf: tuple) ifFalse: [^ false].
	^ aKey @env0:allSatisfy: [:each | self ___isIndexKey___: each]

]

{ #category : 'Grail-Private' }
memoryview >> ___itemAt___: index [
	"Item ``index'' (0-based, in C order for a view of more dimensions),
	decoded per the view's format (memoryview class >>
	___unpackItem___:from:at:)."

	^ memoryview
		___unpackItem___: self ___nativeFormat___
		from: self ___viewBytes___
		at: index @env0:* (self @env0:dynamicInstVarAt: #'itemsize')

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___itemAtIndices___: aKey [
	"``mv[i, j]'' on a view that is not 1-D, or ``mv[(i,)]'' on one that is:
	the item a full tuple of indices names, counted in C order.  A single
	index or a slice would be a sub-view, which CPython has not implemented
	for N-D either, and the refusals are its own (memory_subscript,
	Objects/memoryobject.c)."

	| item |
	(self ___isIndexKey___: aKey) ifTrue: [
		^ NotImplementedError ___signal___: 'multi-dimensional sub-views are not implemented'].
	(self ___isMultiIndexKey___: aKey) ifTrue: [
		item := self ___flatIndexOf___: aKey.
		"An __index__ may have released the view."
		self ___checkReleased___.
		^ self ___itemAt___: item].
	((aKey isKindOf: slice)
		or: [(aKey isKindOf: tuple) and: [aKey @env0:allSatisfy: [:each | each isKindOf: slice]]])
			ifTrue: [^ NotImplementedError ___signal___: 'multi-dimensional slicing is not implemented'].
	^ TypeError ___signal___: 'memoryview: invalid slice key'

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___itemIndexOf___: aKey [
	"The 0-based item an index names in a 1-D view, counted from the end when
	negative; an IndexError past either end."

	| n i |
	n := self __len__.
	i := memoryview ___integerFor___: aKey.
	i @env0:< 0 ifTrue: [i := i @env0:+ n].
	(i @env0:< 0 @env0:or: [i @env0:>= n]) ifTrue: [
		^ IndexError ___signal___: 'index out of bounds on dimension 1'].
	^ i

]

{ #category : 'Grail-Conversion' }
memoryview >> ___itemsOfShape___: dims from: aFirstItem [
	"The items from flat item aFirstItem on, nested by dims: a list of lists for
	an N-D view, and the item itself for no dimensions at all."

	| inner count |
	dims @env0:isEmpty ifTrue: [^ self ___itemAt___: aFirstItem].
	inner := dims @env0:copyFrom: 2 to: dims @env0:size.
	count := inner @env0:inject: 1 into: [:product :each | product @env0:* each].
	^ list @env0:withAll: ((0 @env0:to: (dims @env0:at: 1) @env0:- 1) @env0:collect: [:i |
		self ___itemsOfShape___: inner from: aFirstItem @env0:+ (i @env0:* count)])

]

{ #category : 'Grail-Comparison' }
memoryview >> ___itemValuesOfBuffer___: anObject [
	"The item values of anObject's buffer, as a list -- or nil when it exports
	none, and so is no operand of a memoryview comparison.  A str and a number
	are refused outright, which is most of what a comparison is ever handed."

	((anObject isKindOf: CharacterCollection) or: [anObject isKindOf: Number]) ifTrue: [^ nil].
	(anObject isKindOf: memoryview) ifTrue: [
		((anObject @env0:dynamicInstVarAt: #'_released') @env0:= true) ifTrue: [^ nil].
		^ anObject tolist].
	^ [(memoryview __new__: anObject) tolist]
		@env0:on: TypeError
		do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Lifetime' }
memoryview >> ___keepExportWhileReachable___ [
	"This view stays an export of the bytearray under it while it is
	unreleased and anything reaches it, as every view is in CPython.  Two
	callers: a Python __release_buffer__ that returned without releasing
	the view it was handed, which may have stored it (test_buffer
	test_release_saves_reference_no_subclassing), and _pyio.BytesIO's
	getbuffer (grail._export_while_reachable).  Whether anything still
	reaches it is decided at the bytearray's next resize, by a mark-sweep
	(ByteArray >> ___isHeldByAKeptView___:), so a view merely dropped costs
	one collection at that resize and nothing after.

	Only a bytearray: it is the one source whose resizes check."

	| source |
	(self @env0:dynamicInstVarAt: #'_released') @env0:= true ifTrue: [^ self].
	source := self @env0:dynamicInstVarAt: #'_obj'.
	(source isKindOf: bytearray) ifFalse: [^ self].
	source ___keepExportWhileReachable___: self.
	^ self

]

{ #category : 'Grail-Private' }
memoryview >> ___nativeFormat___ [
	"This view's format as a native struct character (memoryview class >>
	___nativeFormatOf___:), for reading or writing an item.  A view may carry
	another format -- array('w') exports 'w', a C extension anything -- and
	its items are CPython's NotImplementedError: ``format X not supported''
	for another single character, ``unsupported format X'' for a longer
	format (unpack_single and adjust_fmt, Objects/memoryobject.c)."

	| fmt c |
	fmt := (self @env0:dynamicInstVarAt: #'format') @env0:asString.
	c := memoryview ___nativeFormatOf___: fmt.
	c == nil ifFalse: [^ c].
	((fmt @env0:size @env0:= 2) and: [(fmt @env0:at: 1) @env0:= $@])
		ifTrue: [fmt := fmt @env0:copyFrom: 2 to: 2].
	fmt @env0:size @env0:= 1 ifTrue: [
		^ NotImplementedError ___signal___: 'memoryview: format ' @env0:, fmt @env0:, ' not supported'].
	^ NotImplementedError ___signal___: 'memoryview: unsupported format ' @env0:, fmt

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___normaliseDownBound___: value default: aDefault length: n [
	"A slice bound for a NEGATIVE step, as CPython's PySlice_AdjustIndices
	clamps it: absent means the default, negative counts from the end, and the
	result lies in -1..n-1 -- -1 standing for ``before the first item''."

	| v |
	((value == nil) @env0:or: [value == None]) ifTrue: [^ aDefault].
	v := value ___asSliceIndex___.
	v @env0:< 0 ifTrue: [v := v @env0:+ n].
	v @env0:< 0 ifTrue: [^ -1].
	v @env0:>= n ifTrue: [^ n @env0:- 1].
	^ v

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___normaliseSliceBound___: value default: aDefault length: n [
	"Python slice-bound rules: absent means the default, negative counts from the
	end, and both ends clamp into 0..n."

	| v |
	((value == nil) @env0:or: [value == None]) ifTrue: [^ aDefault].
	v := value ___asSliceIndex___.
	v @env0:< 0 ifTrue: [v := v @env0:+ n].
	v @env0:< 0 ifTrue: [^ 0].
	v @env0:> n ifTrue: [^ n].
	^ v

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___pack: value intoItem: anIndex [
	"Store value, packed in this view's format, as item anIndex.  The index's
	own __index__, or the value's conversion, may have released the view."

	| packed |
	self ___checkReleased___.
	packed := memoryview ___packItem___: value format: self ___nativeFormat___.
	self ___checkReleased___.
	self ___storeItem___: anIndex bytes: packed startingAt: 1.
	^ None

]

{ #category : 'Grail-Instance Creation' }
memoryview >> ___reexport___ [
	"A new view onto exactly this view's memory: same exporter, window, format
	and writability.  What ``memoryview(self)'' answers."

	| view |
	self ___checkReleased___.
	self ___checkRestricted___.
	view := memoryview
		___over___: (self @env0:dynamicInstVarAt: #'_obj')
		format: (self @env0:dynamicInstVarAt: #'format')
		offset: (self @env0:dynamicInstVarAt: #'_offset')
		length: (self @env0:dynamicInstVarAt: #'_length').
	view ___inheritReadOnlyFrom___: self.
	"The STRIDE too: re-exporting ``memoryview(b)[::2]'' answered a
	unit-stride view of the same window -- different bytes, and contiguous.
	And the SHAPE: base64's input check takes ``memoryview(s).ndim'' to refuse
	an N-D view, which a 1-D re-export let through."
	view := view ___setStep___: self ___step___.
	(self @env0:dynamicInstVarAt: #'ndim') @env0:= 1 ifFalse: [
		^ view ___shapedAs___: (self @env0:dynamicInstVarAt: #'shape') @env0:asArray].
	^ view

]

{ #category : 'Grail-Lifetime' }
memoryview >> ___releasedBy___: anExporter [
	"anExporter's builtin __release_buffer__(self), as wrap_releasebuffer
	runs it: a view already released is ignored, one over something else is
	refused, and anything else is released."

	((self @env0:dynamicInstVarAt: #'_released') @env0:= true) ifTrue: [^ None].
	(self @env0:dynamicInstVarAt: #'_obj') == anExporter ifFalse: [
		^ ValueError ___signal___: memoryview ___notThisObjectsBufferMessage].
	^ self release

]

{ #category : 'Grail-Lifetime' }
memoryview >> ___restrictedView___ [
	"A view onto this view's memory that makes no other view of it -- what a
	__release_buffer__ is handed when the exporter's __buffer__ is the builtin
	one."

	| view |
	view := self ___reexport___.
	view @env0:dynamicInstVarAt: #'_restricted' put: true.
	^ view

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___setStep___: anInteger [
	"Record the item stride of a stepped slice, and answer the view.

	The published geometry follows it: ``strides'' is the byte stride, and the
	view is contiguous -- all three flags, it being 1-D -- exactly when CPython's
	init_flags says so, one item or a stride of one item.  ___over___ set them
	for a unit-stride view, and left as they were a stepped view claimed to be
	contiguous, so pickle's save_picklebuffer took ``memoryview(b)[::2]'' for
	raw memory (test_pickle's test_non_continuous_buffer)."

	| itemsize count contiguous |
	self @env0:dynamicInstVarAt: #'_step' put: anInteger.
	itemsize := self @env0:dynamicInstVarAt: #'itemsize'.
	count := (self @env0:dynamicInstVarAt: #'_length') @env0:// itemsize.
	contiguous := count @env0:= 1 or: [anInteger @env0:= 1].
	self @env0:dynamicInstVarAt: #'strides'
		put: (tuple @env0:withAll: { anInteger @env0:* itemsize }).
	self @env0:dynamicInstVarAt: #'contiguous' put: contiguous.
	self @env0:dynamicInstVarAt: #'c_contiguous' put: contiguous.
	self @env0:dynamicInstVarAt: #'f_contiguous' put: contiguous.
	^ self

]

{ #category : 'Grail-Conversion' }
memoryview >> ___shapedAs___: dims [
	"This view given the C-contiguous shape dims, its strides counted from the
	last dimension.  Only a 1-D or a 0-D view is also F-contiguous."

	| strides stride |
	strides := Array @env0:new: dims @env0:size.
	stride := self @env0:dynamicInstVarAt: #'itemsize'.
	dims @env0:size @env0:to: 1 by: -1 do: [:i |
		strides @env0:at: i put: stride.
		stride := stride @env0:* (dims @env0:at: i)].
	self @env0:dynamicInstVarAt: #'shape' put: (tuple @env0:withAll: dims).
	self @env0:dynamicInstVarAt: #'strides' put: (tuple @env0:withAll: strides).
	self @env0:dynamicInstVarAt: #'ndim' put: dims @env0:size.
	self @env0:dynamicInstVarAt: #'f_contiguous' put: dims @env0:size @env0:<= 1.
	^ self

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> ___sliceView___: aSlice [
	"``mv[start:stop:step]'' as a sub-view over the same source object.

	A STEPPED slice is a real view too, as CPython's is: ``_step'' carries the
	stride, reads gather through it and a write lands on the right byte of the
	source.  It used to raise NotImplementedError, which is not what CPython
	does and not what code catches -- test_struct's _test_pack_into builds
	``writable_buf[::2]'' and ``[::-1]'' as ARGUMENTS, expecting the view to
	exist and pack_into to refuse it with TypeError because it is not
	contiguous, and the NotImplementedError escaped from the argument list.

	The bounds follow CPython's slice.indices: a negative step counts down
	from the end, and the result's _offset is the byte offset of its FIRST
	item in view order.  Slicing a stepped view composes the strides.

	A bound's __index__ may release this view: the slice is then still one of
	the memory it was over, as in CPython, so this view is read before them."

	| n start stop step itemsize count oldStep obj format offset readonly viewed view |
	n := self __len__.
	itemsize := self @env0:dynamicInstVarAt: #'itemsize'.
	obj := self @env0:dynamicInstVarAt: #'_obj'.
	format := self @env0:dynamicInstVarAt: #'format'.
	offset := self @env0:dynamicInstVarAt: #'_offset'.
	readonly := self @env0:dynamicInstVarAt: #'readonly'.
	viewed := self @env0:dynamicInstVarAt: #'obj'.
	oldStep := self ___step___.
	"``step'' / ``start'' / ``stop'' are read through slice's own ACCESSORS, not
	 through ___pyAttrLoad___.  An attribute load on a slice built by codegen
	 answers a BoundMethod wrapping the accessor rather than the value -- the
	 unary-method branch of the load, since the slot is not a dynamic instVar on
	 that object -- so every ``mv[1:3]'' saw a step of ``aBoundMethod''."
	step := aSlice @env1:step.
	((step == nil) @env0:or: [step == None])
		ifTrue: [step := 1]
		ifFalse: [step := step ___asSliceIndex___].
	step @env0:= 0 ifTrue: [ValueError ___signal___: 'slice step cannot be zero'].
	step @env0:> 0
		ifTrue: [
			start := self ___normaliseSliceBound___: (aSlice @env1:start) default: 0 length: n.
			stop := self ___normaliseSliceBound___: (aSlice @env1:stop) default: n length: n.
			count := stop @env0:> start
				ifTrue: [((stop @env0:- start) @env0:- 1) @env0:// step @env0:+ 1]
				ifFalse: [0]]
		ifFalse: [
			start := self ___normaliseDownBound___: (aSlice @env1:start) default: n @env0:- 1 length: n.
			stop := self ___normaliseDownBound___: (aSlice @env1:stop) default: -1 length: n.
			count := start @env0:> stop
				ifTrue: [((start @env0:- stop) @env0:- 1) @env0:// step @env0:negated @env0:+ 1]
				ifFalse: [0]].
	view := memoryview
		___over___: obj
		format: format
		offset: offset
			@env0:+ (count @env0:= 0
				ifTrue: [0]
				ifFalse: [start @env0:* oldStep @env0:* itemsize])
		length: count @env0:* itemsize.
	view ___setStep___: oldStep @env0:* step.
	"Of the same object as this view, and as writable (___inheritReadOnlyFrom___:)."
	view @env0:dynamicInstVarAt: #'readonly' put: readonly.
	view @env0:dynamicInstVarAt: #'obj' put: viewed.
	^ view

]

{ #category : 'Grail-Private' }
memoryview >> ___sourceBytes___ [
	"The source's bytes, RE-DERIVED on every call.

	This is what makes the object a view: a write through the source (or through
	this view's own __setitem__) is visible to the next read, because nothing is
	cached between them.  Answers the live ByteArray for a ByteArray source, so a
	caller that mutates it mutates the source -- every public reader below copies
	before handing anything out."

	| o |
	self ___checkReleased___.
	o := self @env0:dynamicInstVarAt: #'_obj'.
	(o isKindOf: ByteArray) ifTrue: [^ o].
	"A C extension's object: its buffer's bytes, asked of C each time."
	o @env0:___foreignProxy___ @env0:notNil ifTrue: [
		^ (CPythonShim @env0:current) @env0:foreignBuffer: o @env0:___foreignProxy___ @env0:cPtr
			mode: 1 index: 0 value: 0].
	"Anything else that can render itself as bytes."
	^ [o @env1:tobytes]
		@env0:on: AbstractException
		do: [:ex |
			ex @env0:return:
				(TypeError ___signal___:
					'memoryview: a bytes-like object is required, not '''
						@env0:, (bytes ___pyTypeNameOf___: o) @env0:asString @env0:, '''')]

]

{ #category : 'Grail-Private' }
memoryview >> ___step___ [
	"The item stride, 1 for a contiguous view.  Guarded: a view built before
	the slot existed has none."

	^ ([self @env0:dynamicInstVarAt: #'_step'] @env0:on: AbstractException
		do: [:ex | ex @env0:return: nil]) ifNil: [1]

]

{ #category : 'Grail-Private' }
memoryview >> ___storeByte___: aByte at: anIndex [
	"Store aByte, 0 to 255, as item anIndex of this one-byte view, through to
	the SOURCE, offset by this view's window -- writing into ___viewBytes___
	would write into the copy a sliced view answers, and the source would never
	see it.

	A source that is not a ByteArray renders its bytes as a COPY (tobytes), so
	writing there would be lost; it takes the write itself, through the hook
	___isReadOnly___: checked for.  The hook's index is a byte offset into the
	whole source, which it maps onto its own items."

	| at bytes |
	"A stepped view's item i sits ``step'' items apart; itemsize is 1 here."
	at := (self @env0:dynamicInstVarAt: #'_offset') @env0:+ (anIndex @env0:* self ___step___).
	bytes := self @env0:dynamicInstVarAt: #'_obj'.
	(bytes isKindOf: ByteArray) ifFalse: [
		bytes @env1:_grail_set_byte: at _: aByte.
		^ self].
	self ___sourceBytes___ @env0:at: at @env0:+ 1 put: aByte

]

{ #category : 'Grail-Private' }
memoryview >> ___storeItem___: anIndex bytes: someBytes startingAt: aFirst [
	"Write itemsize bytes of someBytes, from aFirst on, as item anIndex
	(0-based, in view order) of this view -- into the SOURCE, at the item's
	own bytes.  Writing into ___viewBytes___ would write into the copy a
	sliced or stepped view answers, and the source would never see it.

	A source that is not a ByteArray renders its bytes as a COPY (tobytes),
	so writing there would be lost; it takes each byte itself, through the
	hook ___isReadOnly___: checked for, whose index is a byte offset into
	the whole source."

	| itemsize at obj |
	itemsize := self @env0:dynamicInstVarAt: #'itemsize'.
	"Each item sits ``step'' items from the one before it, and _offset is
	item 0's byte offset."
	at := (self @env0:dynamicInstVarAt: #'_offset')
		@env0:+ (anIndex @env0:* self ___step___ @env0:* itemsize).
	obj := self @env0:dynamicInstVarAt: #'_obj'.
	(obj isKindOf: ByteArray) ifFalse: [
		0 @env0:to: itemsize @env0:- 1 do: [:j |
			obj @env1:_grail_set_byte: at @env0:+ j _: (someBytes @env0:at: aFirst @env0:+ j)].
		^ self].
	self ___sourceBytes___
		@env0:replaceFrom: at @env0:+ 1
		to: at @env0:+ itemsize
		with: someBytes
		startingAt: aFirst

]

{ #category : 'Grail-Private' }
memoryview >> ___storeViewBytes___: someBytes [
	"Write someBytes -- this view's nbytes, in view order -- onto the
	source's bytes under this view: at once for a contiguous view of a
	ByteArray, item by item for a stepped view or for a source that takes
	each write through its own hook (___storeItem___:bytes:startingAt:)."

	| obj off itemsize |
	obj := self @env0:dynamicInstVarAt: #'_obj'.
	((obj isKindOf: ByteArray) and: [self ___step___ @env0:= 1]) ifTrue: [
		off := self @env0:dynamicInstVarAt: #'_offset'.
		someBytes @env0:isEmpty ifFalse: [
			self ___sourceBytes___
				@env0:replaceFrom: off @env0:+ 1
				to: off @env0:+ someBytes @env0:size
				with: someBytes
				startingAt: 1].
		^ self].
	itemsize := self @env0:dynamicInstVarAt: #'itemsize'.
	0 @env0:to: (someBytes @env0:size @env0:// itemsize) @env0:- 1 do: [:k |
		self ___storeItem___: k bytes: someBytes startingAt: (k @env0:* itemsize) @env0:+ 1]

]

{ #category : 'Grail-Lifetime' }
memoryview >> ___tellExporterOfRelease___: anExporter [
	"Call anExporter's own __release_buffer__ with the view its __buffer__
	answered, or with a restricted view of the buffer that is released
	afterwards.  What it raises is not the caller's, as an unraisable
	exception is not in CPython.  A builtin __release_buffer__ is not called:
	CPython has no Python hook to run then.

	WHICH view goes is CPython's rule (Objects/typeobject.c).  The view
	__buffer__ answered goes when it is over SOMETHING ELSE -- the buffer
	wrapper hands it on.  When it is over anExporter itself, which is what
	``super().__buffer__(flags)'' answers, the wrapper calls no Python at all:
	that view is dropped, and anExporter's own release then runs its hook
	(slot_bf_releasebuffer) with a restricted view, released afterwards.  So a
	hook that keeps its argument keeps a released view, and
	``c.buffer.tobytes()'' raises ValueError (test_buffer
	test_multiple_inheritance_buffer_last).

	The view handed on is NOT released here: CPython's wrapper only drops its
	reference, so a hook that stores the view keeps the buffer under it
	exported until the view is released or dies.  For a bytearray that is
	modelled (___keepExportWhileReachable___); a hook that releases the view
	registers nothing."

	| hook exported given |
	hook := memoryview ___hookMethod___: #'__release_buffer__:' for: anExporter.
	exported := self @env0:dynamicInstVarAt: #'_exported'.
	"The wrapper's reference to that view ends with this release."
	self @env0:dynamicInstVarAt: #'_exported' put: nil.
	hook @env0:isNil ifTrue: [^ self].
	given := (exported @env0:notNil
			and: [(exported @env0:dynamicInstVarAt: #'_obj') ~~ anExporter])
		ifTrue: [exported]
		ifFalse: [self ___restrictedView___].
	self @env0:dynamicInstVarAt: #'_releasing' put: true.
	[anExporter @env0:with: given performMethod: hook]
		@env0:on: Exception
		do: [:ex | ex @env0:return: nil].
	given == exported
		ifTrue: [given ___keepExportWhileReachable___]
		ifFalse: [given release]

]

{ #category : 'Grail-Private' }
memoryview >> ___viewBytes___ [
	"The bytes THIS view covers -- the source's, narrowed to offset..length.

	Every public reader goes through here rather than ___sourceBytes___, so a
	sliced view reads only its own window while still re-deriving from the live
	source on each call."

	| all off len step itemsize out |
	all := self ___sourceBytes___.
	off := self @env0:dynamicInstVarAt: #'_offset'.
	len := self @env0:dynamicInstVarAt: #'_length'.
	step := self ___step___.
	step @env0:= 1 ifFalse: [
		"A STEPPED view: gather its items, in view order, out of the source."
		itemsize := self @env0:dynamicInstVarAt: #'itemsize'.
		out := ByteArray @env0:new: len.
		0 @env0:to: (len @env0:// itemsize) @env0:- 1 do: [:k |
			| from |
			from := off @env0:+ (k @env0:* step @env0:* itemsize).
			1 @env0:to: itemsize do: [:j |
				out @env0:at: (k @env0:* itemsize) @env0:+ j
					put: (all @env0:at: from @env0:+ j)]].
		^ out].
	(off @env0:= 0 and: [len @env0:= all @env0:size]) ifTrue: [^ all].
	^ all @env0:copyFrom: off @env0:+ 1 to: off @env0:+ len

]

{ #category : 'Grail-Lifetime' }
memoryview >> ___whileExported: aBlock [
	"aBlock's value, during which release() of this view is a BufferError:
	hash() and hex() call out to Python while they read its memory."

	self @env0:dynamicInstVarAt: #'_exports' put: self ___exports @env0:+ 1.
	^ aBlock @env0:ensure: [
		self @env0:dynamicInstVarAt: #'_exports' put: self ___exports @env0:- 1]

]

{ #category : 'Grail-Private' }
memoryview >> ___writableWindow___ [
	"___writableWindowIfNone:, refused as os.readinto's second argument."

	^ self ___writableWindowIfNone: [
		TypeError ___signal___: (os ___readWriteBufferMessageFor: 2 given: self)]

]

{ #category : 'Grail-Private' }
memoryview >> ___writableWindowIfNone: aBlock [
	"{ target. byte offset. byte length } for a caller that writes into this
	view's memory in bulk with replaceFrom:to:with:startingAt: -- os.readinto,
	which _pyio.FileIO reads through, and FileIO.readinto -- or aBlock's value
	for a read-only or non-contiguous view.  The target is the LIVE source,
	never the copy ___viewBytes___ answers for a slice, so the write lands where
	the view points."

	| bytes |
	"A released view has no buffer to ask for: an argument that is not one."
	((self @env0:dynamicInstVarAt: #'_released') @env0:= true) ifTrue: [^ aBlock @env0:value].
	bytes := self ___sourceBytes___.
	(((self @env0:dynamicInstVarAt: #'readonly') @env0:= true)
		@env0:or: [self ___isContiguous___ @env0:not])
		ifTrue: [^ aBlock @env0:value].
	"A source that is not a ByteArray -- a C extension's object -- renders its
	bytes here as a COPY, so a bulk write into them would vanish.  Such a view is
	written through a 'B' view over the same bytes, which takes the bulk write
	one byte at a time (memoryview >> replaceFrom:to:with:startingAt:)."
	((self @env0:dynamicInstVarAt: #'_obj') isKindOf: ByteArray) ifFalse: [
		^ { self cast: 'B'. 0. self @env0:dynamicInstVarAt: #'_length' }].
	^ { bytes.
		self @env0:dynamicInstVarAt: #'_offset'.
		self @env0:dynamicInstVarAt: #'_length' }

]

{ #category : 'Grail-Conversion' }
memoryview >> __buffer__: flags [
	"PEP 688's buffer protocol -- how Grail's bytes methods ask an arbitrary
	object for its bytes.

	This is the RIGHT hook rather than teaching each caller about memoryview:
	``bytes>>___searchOperand___:'' already probes ``__buffer__:'' before giving
	up, so implementing it makes split/rsplit/find/membership and every other
	buffer-taking method accept a view without touching any of them.  Those
	methods were passing a memoryview only because ``memoryview(x)'' used to BE
	x; making the type real is what exposed that they had no buffer path for it.

	``flags'' is accepted and ignored: it selects contiguity and writability
	requirements in CPython, and this view is always 1-D contiguous.

	A new view onto the same memory, as PEP 688 says __buffer__ answers.  It
	answered the bytes, which every caller in Grail converted back from; the
	one that did not now takes a view too (ByteArray >> ___searchOperand___:)."

	self ___checkReleased___.
	self ___checkRestricted___.
	^ self ___reexport___

]

{ #category : 'Grail-Conversion' }
memoryview >> __bytes__ [
	"``bytes(mv)''."

	^ self tobytes

]

{ #category : 'Grail-Introspection' }
memoryview >> __class_getitem__: item [
	"``memoryview[int]'' -- a types.GenericAlias, as CPython's memoryview
	answers through its own __class_getitem__.  Grail answered the class
	unchanged.  Run with the CLASS as receiver by Metaclass3 >>
	___grailClassGetitemDispatch___:, as set's is."

	^ (Python @env0:at: #'PyGenericAlias') ___fromSubscript___: item origin: self

]

{ #category : 'Grail-Lifetime' }
memoryview >> __enter__ [
	"``with memoryview(b) as mv:'' -- the view itself, which keeps b from
	being resized until it is released (___holdExportForWith___)."

	self ___checkReleased___.
	self ___holdExportForWith___.
	^ self

]

{ #category : 'Grail-Comparison' }
memoryview >> __eq__: other [
	"CPython compares a memoryview with anything that exports a buffer by the
	VALUES its items unpack to, each in its own format (memory_richcompare,
	Objects/memoryobject.c): ``memoryview(b'abc') == array('h', [97, 98, 99])''
	is True.  Anything else is NotImplemented, so the comparison goes on to the
	other operand and then to identity.  It answered a send of a selector that
	does not exist, which ended the session: ``memoryview(b'x') == 'x'''.

	A released view equals only itself, as in CPython."

	| theirs |
	((self @env0:dynamicInstVarAt: #'_released') @env0:= true) ifTrue: [^ self == other].
	theirs := self ___itemValuesOfBuffer___: other.
	theirs == nil ifTrue: [^ NotImplemented].
	^ self tolist __eq__: theirs

]

{ #category : 'Grail-Lifetime' }
memoryview >> __exit__: excType _: excValue _: excTb [
	"Leaving the ``with'' releases the view, as CPython does."

	self release.
	^ None

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> __getitem__: index [
	"``mv[i]'' -- the item VALUE, decoded per the view's format: an int for
	every integer format, including 'B', a float for 'f', 'd' and 'e', a bool
	for '?' and a bytes of length 1 for 'c'.

	Note ``memoryview(b'abc')[0]'' is 97, not b'a': indexing a memoryview answers
	the item VALUE, unlike indexing bytes.  The index may be a bool or an
	object with __index__, or a tuple of one index per dimension, as CPython
	takes them (memory_subscript, Objects/memoryobject.c)."

	| item |
	self ___checkReleased___.
	"A view that is not 1-D (memoryview.cast(fmt, shape)) answers an item for a
	full tuple of indices and refuses the rest, in CPython's words."
	(self @env0:dynamicInstVarAt: #'ndim') @env0:= 1 ifFalse: [^ self ___itemAtIndices___: index].
	"A SLICE answers another memoryview onto the same source -- not a copy, and
	 not bytes.  ``mv[1:3]'' is how test_int/test_float/test_hash build an
	 UNALIGNED buffer to check that readers cope with one, so a slice that copied
	 would still pass those tests while breaking the write-through they rely on
	 elsewhere."
	(index isKindOf: slice) ifTrue: [
		self ___checkRestricted___.
		^ self ___sliceView___: index].
	(self ___isIndexKey___: index) ifTrue: [
		item := self ___itemIndexOf___: index.
		"An __index__ may have released the view."
		self ___checkReleased___.
		^ self ___itemAt___: item].
	^ self ___itemAtIndices___: index

]

{ #category : 'Grail-Comparison' }
memoryview >> __hash__ [
	"CPython hashes a READONLY view by its bytes, so ``hash(memoryview(b)) ==
	hash(b)'', and REFUSES a writable one -- hashing something that can change
	under you is the bug the refusal exists to prevent.  Only the byte formats
	hash, whose bytes are their items (memory_hash, Objects/memoryobject.c).

	Without this the default identity hash applied, so
	``hash(memoryview(b''''))'' answered an address instead of hash(b'''').

	The hash is kept, and a released view that was hashed still answers it."

	| kept obj exporter |
	kept := self @env0:dynamicInstVarAt: #'_hash'.
	kept @env0:isNil ifFalse: [^ kept].
	self ___checkReleased___.
	((self @env0:dynamicInstVarAt: #'readonly') @env0:= true) ifFalse: [
		^ ValueError ___signal___: 'cannot hash writable memoryview object'].
	(memoryview ___isByteFormat___: (memoryview ___nativeFormatOf___: (self @env0:dynamicInstVarAt: #'format')))
		ifFalse: [^ ValueError ___signal___: 'memoryview: hashing is restricted to formats ''B'', ''b'' or ''c'''].
	"What it views has to be hashable too, and may be Python's, which may try
	to release this view.  One whose __buffer__ handed out some other object's
	memory is viewed through a wrapper in CPython, and that is hashable."
	obj := self @env0:dynamicInstVarAt: #'obj'.
	exporter := self @env0:dynamicInstVarAt: #'_exporter'.
	(obj @env0:class == ByteArray
		or: [exporter @env0:notNil and: [exporter ~~ obj]]) ifFalse: [
		self ___whileExported: [(builtins instance) hash: obj]].
	kept := (self tobytes) @env1:__hash__.
	self @env0:dynamicInstVarAt: #'_hash' put: kept.
	^ kept

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> __iter__ [
	"Iterating a memoryview yields its ITEMS."

	| out |
	self ___checkReleased___.
	out := OrderedCollection @env0:new.
	0 @env0:to: self __len__ @env0:- 1 do: [:i | out @env0:add: (self ___itemAt___: i)].
	^ (list @env0:withAll: out @env0:asArray) @env1:__iter__

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> __len__ [
	"The number of ITEMS, not of bytes -- ``len(memoryview(b'abcd').cast('h'))''
	is 2 in CPython."

	self ___checkReleased___.
	"N-D, its first dimension; 0-D, CPython's refusal."
	(self @env0:dynamicInstVarAt: #'ndim') @env0:= 0 ifTrue: [
		^ TypeError ___signal___: '0-dim memory has no length'].
	(self @env0:dynamicInstVarAt: #'ndim') @env0:> 1 ifTrue: [
		^ (self @env0:dynamicInstVarAt: #'shape') @env0:at: 1].
	^ (self @env0:dynamicInstVarAt: #'nbytes')
		@env0:// (self @env0:dynamicInstVarAt: #'itemsize')

]

{ #category : 'Grail-Comparison' }
memoryview >> __ne__: other [
	| r |
	r := self __eq__: other.
	(r isKindOf: Boolean) ifFalse: [^ r].
	^ r @env0:not

]

{ #category : 'Grail-Pickle Support' }
memoryview >> __reduce__ [
	"A view can be neither copied nor pickled.  The words are those of
	object.__reduce__, which copyreg._reduce_ex gives."

	^ TypeError ___signal___: 'cannot pickle ''memoryview'' object'

]

{ #category : 'Grail-Pickle Support' }
memoryview >> __reduce_ex__: protocol [
	"From protocol 2 on, object's reduction is C's and words its refusal
	otherwise (object_getstate_default, Objects/typeobject.c)."

	protocol @env0:< 2 ifTrue: [^ self __reduce__].
	^ TypeError ___signal___: 'cannot pickle memoryview objects'

]

{ #category : 'Grail-Printing' }
memoryview >> __repr__ [
	"``<memory at 0x...>'', as CPython prints it.

	``printStringRadix:'' is the selector, NOT ``printString:'' -- the first
	version used the latter and every repr died with ``a SmallInteger does not
	understand #printString:''.  That is worse than it sounds: repr runs while
	Grail is FORMATTING A TypeError MESSAGE about a memoryview, so a broken repr
	replaced a clean Python TypeError with a Smalltalk MessageNotUnderstood in
	three unrelated modules (test_int, test_float, test_re).  A type's repr is
	on the error path, so it has to work before anything else does.

	A released view still reprs -- CPython prints ``<released memory at 0x...>''
	rather than raising, because a debugger printing a released view must not be
	the thing that fails."

	| addr |
	addr := (self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase.
	((self @env0:dynamicInstVarAt: #'_released') @env0:= true) ifTrue: [
		^ ('<released memory at 0x' @env0:, addr @env0:, '>') @env0:asUnicodeString].
	^ ('<memory at 0x' @env0:, addr @env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> __setitem__: index _: value [
	"``mv[i] = v'' -- write THROUGH to the source, which is the other half of
	being a view.

	In every native format: the value is packed as CPython's pack_single
	packs it (memoryview class >> ___packItem___:format:) and lands on the
	item's bytes in the source.  Only the byte formats could be assigned,
	so ``memoryview(b).cast('i')[0] = 5'' raised NotImplementedError.  A
	view of more dimensions takes a tuple of one index per dimension, and
	every other key is refused in CPython's order and words (memory_ass_sub,
	Objects/memoryobject.c).  An index or a value whose own method releases
	the view is refused before anything is written."

	| ndim |
	self ___checkReleased___.
	((self @env0:dynamicInstVarAt: #'readonly') @env0:= true) ifTrue: [
		^ TypeError ___signal___: 'cannot modify read-only memory'].
	ndim := self @env0:dynamicInstVarAt: #'ndim'.
	"``mv[a:b] = data'' -- ssl's recv_into reads into ``view[:n]''."
	(index isKindOf: slice) ifTrue: [
		ndim @env0:= 1 ifFalse: [
			^ NotImplementedError ___signal___: 'memoryview slice assignments are currently restricted to ndim = 1'].
		^ self ___assignSlice___: index from: value].
	(self ___isIndexKey___: index) ifTrue: [
		ndim @env0:> 1 ifTrue: [^ NotImplementedError ___signal___: 'sub-views are not implemented'].
		^ self ___pack: value intoItem: (self ___itemIndexOf___: index)].
	(self ___isMultiIndexKey___: index) ifTrue: [
		^ self ___pack: value intoItem: (self ___flatIndexOf___: index)].
	((index isKindOf: tuple) and: [index @env0:allSatisfy: [:each | each isKindOf: slice]]) ifTrue: [
		^ NotImplementedError ___signal___: 'memoryview slice assignments are currently restricted to ndim = 1'].
	^ TypeError ___signal___: 'memoryview: invalid slice key'

]

{ #category : 'Grail-Conversion' }
memoryview >> _cast: positional kw: keywords [
	"``mv.cast(format, shape)'' with either argument by name: both are nameable
	in CPython (Objects/memoryobject.c memoryview_cast_impl), and a keyword call
	reached the generic refusal, which said cast() took no keyword arguments at
	all (test_gzip test_write_memoryview casts with shape=)."

	| arguments |
	arguments := TypeError @env0:___argumentsOf___: positional keywords: keywords
		named: #('format' 'shape') positionalOnly: 0 required: 1 for: 'cast'.
	(arguments @env0:at: 2) @env0:isNil ifTrue: [^ self cast: (arguments @env0:at: 1)].
	^ self cast: (arguments @env0:at: 1) _: (arguments @env0:at: 2)

]

{ #category : 'Grail-Conversion' }
memoryview >> _hex: positional kw: keywords [

	"``mv.hex(sep=':', bytes_per_sep=2)'': bytes.hex's keywords, on this view's
	bytes (see hex:_:)."

	^ self ___hexing: [:bytes | bytes @env1:_hex: positional kw: keywords]

]

{ #category : 'Grail-Conversion' }
memoryview >> _tobytes: positional kw: keywords [
	"``mv.tobytes(order='F')''."

	| arguments |
	arguments := TypeError @env0:___argumentsOf___: positional keywords: keywords
		named: #('order') positionalOnly: 0 required: 0 for: 'tobytes'.
	(arguments @env0:at: 1) @env0:isNil ifTrue: [^ self tobytes].
	^ self tobytes: (arguments @env0:at: 1)

]

{ #category : 'Grail-Attributes' }
memoryview >> c_contiguous [
	"memoryview.c_contiguous, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'c_contiguous'

]

{ #category : 'Grail-Conversion' }
memoryview >> cast: fmt [
	"``mv.cast(fmt)'' -- reinterpret the SAME bytes as a different item type.

	This is the method wave.py reaches for, and the reason the whole class
	exists.  It views the ORIGINAL source object, so a cast of a cast is still a
	view of the thing the first memoryview was made from.  The format is any
	native single-character one (___checkCastTo___:)."

	self ___checkReleased___.
	self ___checkRestricted___.
	self ___isContiguous___ ifFalse: [
		TypeError ___signal___: 'memoryview: casts are restricted to C-contiguous views'].
	self ___checkCastTo___: fmt.
	"This view's WINDOW and writability, not the whole source's: a cast of
	 ``mv[1:3]'' covers those two bytes, and a cast of a read-only view (or of
	 a writable one over bytes, as BytesIO.getbuffer answers) keeps its flag."
	^ (memoryview
		___over___: (self @env0:dynamicInstVarAt: #'_obj')
		format: fmt
		offset: (self @env0:dynamicInstVarAt: #'_offset')
		length: (self @env0:dynamicInstVarAt: #'_length'))
			___inheritReadOnlyFrom___: self

]

{ #category : 'Grail-Conversion' }
memoryview >> cast: fmt _: aShape [
	"``mv.cast(fmt, shape)'' -- a cast that also gives the view a SHAPE:
	``memoryview(b'123456').cast('B', (2, 3))'' is two rows of three.  The
	bytes do not move, so the view is C-contiguous and tobytes() is unchanged;
	len() is the first dimension, tolist() nests, and an item is indexed by a
	tuple.  CPython's restrictions, in its order and words (memory_cast,
	Objects/memoryobject.c): only a 1-D view casts to N-D, and the shape's
	product times the item size must be the buffer's size."

	| dims view |
	self ___checkReleased___.
	self ___checkRestricted___.
	((aShape isKindOf: tuple) or: [aShape isKindOf: list]) ifFalse: [
		^ TypeError ___signal___: 'shape must be a list or a tuple'].
	(self @env0:dynamicInstVarAt: #'ndim') @env0:= 1 ifFalse: [
		^ TypeError ___signal___: 'memoryview: cast must be 1D -> ND or ND -> 1D'].
	dims := aShape @env0:asArray.
	(dims @env0:allSatisfy: [:each | (each @env0:isKindOf: Integer) and: [each @env0:> 0]]) ifFalse: [
		^ ValueError ___signal___: 'memoryview.cast(): elements of shape must be integers > 0'].
	view := self cast: fmt.
	(dims @env0:inject: (view @env0:dynamicInstVarAt: #'itemsize') into: [:product :each | product @env0:* each])
		@env0:= (view @env0:dynamicInstVarAt: #'nbytes') ifFalse: [
			^ TypeError ___signal___: 'memoryview: product(shape) * itemsize != buffer size'].
	^ view ___shapedAs___: dims

]

{ #category : 'Grail-Attributes' }
memoryview >> contiguous [
	"memoryview.contiguous, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'contiguous'

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> count: aValue [
	"memoryview.count(value), new in 3.14: how many items equal aValue,
	identity first and then ==, item before value
	(Objects/memoryobject.c:2787-2818, memoryview_count_impl)."

	| count |
	self ___checkReleased___.
	count := 0.
	0 @env0:to: self __len__ @env0:- 1 do: [:index |
		((self ___itemAt___: index) ___pyRichEqBool___: aValue) ifTrue: [count := count @env0:+ 1]].
	^ count

]

{ #category : 'Grail-Attributes' }
memoryview >> f_contiguous [
	"memoryview.f_contiguous, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'f_contiguous'

]

{ #category : 'Grail-Attributes' }
memoryview >> format [
	"memoryview.format, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'format'

]

{ #category : 'Grail-Conversion' }
memoryview >> hex [
	"``mv.hex()'' -- CPython's memoryview has it, exactly as bytes does."

	^ (self tobytes) @env1:hex

]

{ #category : 'Grail-Conversion' }
memoryview >> hex: sep [

	"``mv.hex(':')'' (see hex:_:)."

	^ self ___hexing: [:bytes | bytes @env1:hex: sep]

]

{ #category : 'Grail-Conversion' }
memoryview >> hex: sep _: bytesPerSep [

	"``mv.hex(':', 2)''.  CPython's memoryview.hex takes bytes.hex's separator
	and group size (memoryview_hex_impl, Objects/memoryobject.c:2338) and
	formats the view's bytes as a bytes object's are formatted; only the
	zero-argument form existed here."

	^ self ___hexing: [:bytes | bytes @env1:hex: sep _: bytesPerSep]

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> index: aValue [
	^ self index: aValue _: 0 _: SmallInteger @env0:maximumValue

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> index: aValue _: aStart [
	^ self index: aValue _: aStart _: SmallInteger @env0:maximumValue

]

{ #category : 'Grail-Sequence Protocol' }
memoryview >> index: aValue _: aStart _: aStop [
	"memoryview.index(value, start=0, stop=sys.maxsize), new in 3.14: the
	first index in [start, stop) whose item equals aValue, the bounds clamped
	as a slice's are; ValueError when there is none.  Only for one dimension
	(Objects/memoryobject.c:2840-2903, memoryview_index_impl)."

	| ndim n start stop |
	self ___checkReleased___.
	ndim := self @env0:dynamicInstVarAt: #'ndim'.
	ndim @env0:= 0 ifTrue: [^ TypeError ___signal___: 'invalid lookup on 0-dim memory'].
	ndim @env0:= 1 ifFalse: [
		^ NotImplementedError ___signal___: 'multi-dimensional lookup is not implemented'].
	n := self __len__.
	start := aStart ___asRequiredSliceIndex___.
	stop := aStop ___asRequiredSliceIndex___.
	start @env0:< 0 ifTrue: [start := start @env0:+ n @env0:max: 0].
	stop @env0:< 0 ifTrue: [stop := stop @env0:+ n @env0:max: 0].
	stop := stop @env0:min: n.
	start := start @env0:min: stop.
	start @env0:to: stop @env0:- 1 do: [:index |
		((self ___itemAt___: index) ___pyRichEqBool___: aValue) ifTrue: [^ index]].
	^ ValueError ___signal___: 'memoryview.index(x): x not found'

]

{ #category : 'Grail-Attributes' }
memoryview >> itemsize [
	"memoryview.itemsize, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'itemsize'

]

{ #category : 'Grail-Attributes' }
memoryview >> nbytes [
	"memoryview.nbytes, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'nbytes'

]

{ #category : 'Grail-Attributes' }
memoryview >> ndim [
	"memoryview.ndim, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'ndim'

]

{ #category : 'Grail-Attributes' }
memoryview >> obj [
	"memoryview.obj, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'obj'

]

{ #category : 'Grail-Attributes' }
memoryview >> readonly [
	"memoryview.readonly, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'readonly'

]

{ #category : 'Grail-Lifetime' }
memoryview >> release [
	"``mv.release()'' -- drop the view.  Every later operation raises
	ValueError, which is how CPython reports use after release.

	A view over a Python exporter tells it first, as releasebuffer_call_python
	does (Objects/typeobject.c): the view the exporter's __buffer__ answered
	goes to its __release_buffer__, or, when only __release_buffer__ is
	Python's, a restricted view of the buffer -- one that refuses to make
	another view of it -- released afterwards.  A release already under way
	is not started again, so a __release_buffer__ that releases its view
	(bytearray's does) does not come back here.

	Refused while hash() or hex() runs Python code over this view
	(___whileExported:)."

	| exporter exports |
	((self @env0:dynamicInstVarAt: #'_released') @env0:= true
		@env0:or: [(self @env0:dynamicInstVarAt: #'_releasing') @env0:= true]) ifTrue: [^ None].
	exports := self ___exports.
	exports @env0:> 0 ifTrue: [
		^ BufferError ___signal___: 'memoryview has ' @env0:, exports @env0:printString
			@env0:, ' exported buffer' @env0:, (exports @env0:= 1 ifTrue: [''] ifFalse: ['s'])].
	"Before the hook, as CPython's bytearray drops its export count before
	slot_bf_releasebuffer runs the Python one."
	self ___dropExportForWith___.
	exporter := self @env0:dynamicInstVarAt: #'_exporter'.
	exporter @env0:isNil ifFalse: [self ___tellExporterOfRelease___: exporter].
	self @env0:dynamicInstVarAt: #'_released' put: true.
	"Its attributes go, so that reading one reaches the accessor, which
	refuses (memory_obj_get and the rest check in CPython)."
	(memoryview @env0:___pythonValueAttrs___) @env0:do: [:each |
		self @env0:dynamicInstVarAt: each put: _remoteNil].
	^ None

]

{ #category : 'Grail-Attributes' }
memoryview >> shape [
	"memoryview.shape, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'shape'

]

{ #category : 'Grail-Attributes' }
memoryview >> strides [
	"memoryview.strides, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'strides'

]

{ #category : 'Grail-Attributes' }
memoryview >> suboffsets [
	"memoryview.suboffsets, a getset in CPython.  A view stores it, and an
	instance read answers what is stored; this method is what a read off
	the type and its __dict__ find, and answer the getset_descriptor for
	(UnboundMethod class >> ___builtinDataDescriptorSpecs___).  A released
	view stores it no longer, so a read of one comes here and is refused."

	self ___checkReleased___.
	^ self @env0:dynamicInstVarAt: #'suboffsets'

]

{ #category : 'Grail-Conversion' }
memoryview >> tobytes [
	"``mv.tobytes()'' -- a COPY of the viewed bytes, as CPython's is.

	``ByteArray withAll:'' rather than ``copy'': Grail's bytes IS ByteArray and
	its bytearray is a SUBCLASS of it, so copying the source preserved the
	subclass and ``bytes(memoryview(bytearray(b'hi')))'' answered
	``bytearray(b'hi')'' -- mutable, and the wrong type.  CPython's tobytes always
	answers immutable bytes whatever the source was."

	^ ByteArray @env0:withAll: (self ___viewBytes___)

]

{ #category : 'Grail-Conversion' }
memoryview >> tobytes: order [
	"``mv.tobytes(order)'': 'C', 'F' or 'A', and None for 'C'.  Fortran's order
	has the first index change fastest.  Every N-D view here is C-contiguous
	(___isContiguous___), so 'A', the order the memory has, is 'C'."

	| bytes item dims |
	bytes := self tobytes.
	(order == None or: [(order @env0:= 'C') or: [order @env0:= 'A']]) ifTrue: [^ bytes].
	(order @env0:isKindOf: CharacterCollection) ifFalse: [
		TypeError ___signal___: ('tobytes() argument ''order'' must be str or None, not '
			@env0:, order @env0:class @env1:__name__)].
	(order @env0:= 'F') ifFalse: [
		ValueError ___signal___: 'order must be ''C'', ''F'' or ''A'''].
	dims := (self @env0:dynamicInstVarAt: #'shape') @env0:asArray.
	dims @env0:size @env0:< 2 ifTrue: [^ bytes].
	item := self @env0:dynamicInstVarAt: #'itemsize'.
	^ self ___fortranOrder___: bytes dims: dims itemSize: item

]

{ #category : 'Grail-Conversion' }
memoryview >> tolist [
	"``mv.tolist()'' -- the items as a Python list."

	self ___checkReleased___.
	"Nested by the shape for an N-D view, and the one item for a 0-D one."
	^ self
		___itemsOfShape___: (self @env0:dynamicInstVarAt: #'shape') @env0:asArray
		from: 0

]

{ #category : 'Grail-Conversion' }
memoryview >> toreadonly [
	"``mv.toreadonly()'' -- a read-only view onto the same memory.  pickle's
	READONLY_BUFFER opcode applies it to an out-of-band buffer."

	| view |
	view := self ___reexport___.
	view @env0:dynamicInstVarAt: #'readonly' put: true.
	^ view

]
