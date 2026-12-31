Extension { #name : 'bytearray' }

{ #category : 'Grail-Constructors' }
bytearray class >> ___coerceByteValue___: obj [
	"An item of a bytearray (_getbytevalue): through __index__, and with
	``byte must be'' for one out of range, where bytes() says ``bytes''."

	| v |
	v := (obj isKindOf: Integer) ifTrue: [obj] ifFalse: [obj ___asIndex___].
	((v @env0:< 0) or: [v @env0:> 255]) ifTrue: [
		ValueError ___signal___: 'byte must be in range(0, 256)'].
	^ v

]

{ #category : 'Grail-Introspection' }
bytearray class >> __doc__ [
	"``bytearray.__doc__'' -- CPython's constructor docstring (bytes supplies
	its own; without either, the class-side lookup fell through to
	object>>__doc__)."

	^ 'bytearray(iterable_of_ints) -> bytearray
bytearray(string, encoding[, errors]) -> bytearray
bytearray(bytes_or_buffer) -> mutable copy of bytes_or_buffer
bytearray(int) -> bytes array of size given by the parameter initialized with null bytes
bytearray() -> empty bytes array

Construct a mutable bytearray object from:
  - an iterable yielding integers in range(256)
  - a text string encoded using the specified encoding
  - a bytes or a buffer object
  - any object implementing the buffer API.
  - an integer
'

]

{ #category : 'Grail-Constructors' }
bytearray class >> __new__ [
	"bytearray() — create empty bytearray. Receiver is the class."

	^ self ___new___

]

{ #category : 'Grail-Private' }
bytearray >> ___bytesFind___: rawSub _: start _: end [
	"find(sub, start, end) → first index in [start, end) where ``sub``
	matches, or -1.  Single-int ``sub`` searches for that byte value;
	a sequence ``sub`` searches for the contiguous run."

	| size lo hi subSize sub |
	sub := self ___searchOperand___: rawSub.
	size := self @env0:size.
	"CPython bound handling (bytearray overrides find; bytes inherits the rest
	of the search family and normalizes there): None == the default bound, and
	a negative index counts from the end (size + i, floored at 0)."
	lo := start. hi := end.
	(lo @env0:== None) ifTrue: [lo := 0].
	(hi @env0:== None) ifTrue: [hi := size].
	"Through __index__ before the env-0 comparisons below, which on anything
	else are an uncatchable error (a str bound, or an object with __index__)."
	lo := lo ___asSliceIndex___. hi := hi ___asSliceIndex___.
	lo @env0:< 0 ifTrue: [lo := (size @env0:+ lo) @env0:max: 0].
	hi @env0:< 0 ifTrue: [hi := (size @env0:+ hi) @env0:max: 0].
	"Clamp only hi to size: a start past the end must miss (an empty sub
	included), so leave lo unclamped and let the ``lo > hi'' guards reject it."
	hi := hi @env0:min: size.
	"Single byte value (range-checked): linear scan."
	(sub isKindOf: Integer) ifTrue: [
		self ___checkByteValue___: sub.
		lo @env0:+ 1 @env0:to: hi do: [:i |
			(self @env0:at: i) @env0:= sub ifTrue: [
				^ i @env0:- 1
			]
		].
		^ -1
	].
	"Sub-sequence: O(n*m) scan.  ``sub`` is itself a bytes /
	bytearray / sequence of ints."
	subSize := sub @env0:size.
	"Empty sub matches at lo, but only if lo is within the window (a start
	past the end -- lo > hi -- misses)."
	subSize @env0:= 0 ifTrue: [^ lo @env0:<= hi ifTrue: [lo] ifFalse: [-1]].
	subSize @env0:> (hi @env0:- lo) ifTrue: [^ -1].
	lo @env0:+ 1 @env0:to: hi @env0:- subSize @env0:+ 1 do: [:i |
		| match |
		match := true.
		1 @env0:to: subSize do: [:j |
			(self @env0:at: i @env0:+ j @env0:- 1) @env0:= (sub @env0:at: j) ifFalse: [
				match := false
			]
		].
		match ifTrue: [^ i @env0:- 1]
	].
	^ -1

]

{ #category : 'Grail-Sequence Protocol' }
bytearray >> ___bytesFrom: value [
	"Materialize the right-hand side of a bytearray slice assignment as a NEW
	ByteArray of validated bytes.  Accepted: any bytes-like object (bytes /
	bytearray / subclasses) and any iterable of ints (list / tuple / Array /
	range / generator).  A str is iterable but explicitly rejected, as in
	CPython, and so is any non-iterable (an int, a float), with CPython
	3.14's message.  Elements of a non-bytes source go through __index__ so
	a non-int element is a TypeError and an out-of-range one a ValueError.

	Always a copy, never the value itself: ``b[8:] = b'' (the Lambert
	Meertens trap, test_setslice_trap) moves the receiver's bytes while
	reading these.  A bytes-like value is copied whole, by one primitive
	copy: its bytes need no check, and going through them one at a time was
	most of a slice store's cost (#2954)."

	| cls src out |
	cls := value @env0:class.
	(value isKindOf: CharacterCollection) ifTrue: [
		TypeError ___signal___:
			'can assign only bytes, buffers, or iterables of ints in range(0, 256)'].
	"Before the buffer test, which bytes passes too: ___bytesOfBuffer___:
	answers a bytes or bytearray itself, not a copy."
	(value isKindOf: bytes) ifTrue: [
		out := ByteArray @env0:new: value @env0:size.
		out @env0:size @env0:> 0 ifTrue: [
			out @env0:replaceFrom: 1 to: out @env0:size with: value startingAt: 1].
		^ out].
	"A buffer assigns its bytes (bytearray_setslice): an array.array was
	iterated by item.  ___bytesOfBuffer___: copies them out of the view."
	(self ___isBufferExporter___: value) ifTrue: [
		^ ByteArray ___bytesOfBuffer___: value].
	"A number is refused by kind, as extend: refuses it: a Float answers
	___respondsTo___: #'__getitem__' through the generic object fallbacks,
	so an int or a float reached list() and its ``not iterable''."
	(value isKindOf: Number) ifTrue: [
		TypeError ___signal___:
			'can assign only bytes, buffers, or iterables of ints in range(0, 256)'].
	src := ((cls == list) or: [(cls == tuple)
				or: [(cls == Array) or: [cls == Interval]]])
		ifTrue: [value]
		ifFalse: [
			((value ___respondsTo___: #'__iter__')
				or: [value ___respondsTo___: #'__getitem__'])
				ifTrue: [list __new__: value]
				ifFalse: [TypeError ___signal___:
					'can assign only bytes, buffers, or iterables of ints in range(0, 256)']].
	"Each element through __index__, with CPython's messages: its own type
	name for a non-int, and ``byte must be'' for one out of range
	(_getbytevalue; only the bytes() constructor says ``bytes'', which is
	what ___coerceByteValue___: says)."
	out := ByteArray @env0:new: src @env0:size.
	1 @env0:to: out @env0:size do: [:i | | v |
		v := bytes ___coerceIndex___: (src @env0:at: i).
		((v @env0:< 0) or: [v @env0:> 255]) ifTrue: [
			ValueError ___signal___: 'byte must be in range(0, 256)'].
		out @env0:at: i put: v].
	^ out

]

{ #category : 'Grail-String Representation' }
bytearray >> ___bytesRepr___ [
	"What str() and repr() of a bytearray render: the bytes wrapped in the
	RECEIVER's class name, so a subclass's is MySubclass(b'...'), as CPython's
	bytearray_repr writes it, whatever the subclass's __repr__ says.  That
	routine also always backslash-escapes an apostrophe, hence the
	___reprBody___: true.  Inherited bytes>>___bytesRepr___ would drop the
	wrapper (so bytearray(b'') printed as b'')."

	| name |
	name := [(self @env1:__class__ @env1:__name__) @env0:asString]
		@env0:on: Error do: [:ex | ex @env0:return: self @env0:class @env0:name @env0:asString].
	^ name @env0:, '(' @env0:, (self ___reprBody___: true) @env0:, ')'

]

{ #category : 'Grail-Sequence Protocol' }
bytearray >> ___delSliceItem: aSlice size: size [
	"del bytearray[i:j[:k]].  Step 1 removes the contiguous [lo, hi) run; an
	extended slice removes exactly the selected indices.  Either way the
	receiver is resized IN PLACE (identity preserved) via ``size:''.

	Step 1 moves the suffix down over the run with one primitive copy (a
	copy within the receiver is a memmove) and shrinks: time in proportion
	to the suffix, as CPython's memmove.  It went through an
	OrderedCollection of the whole array, prefix included (#2954), which
	made ``del b[:n]'' on a buffer that is read from the front -- asyncio's
	StreamReader does it on every read -- cost time in proportion to the
	buffer."

	| idxTuple lo hi st toRemove newVals i |
	idxTuple := aSlice indices: size.
	lo := idxTuple @env0:at: 1.
	hi := idxTuple @env0:at: 2.
	st := idxTuple @env0:at: 3.

	(st @env0:= 1) ifTrue: [
		"Backward slice (stop < start) deletes nothing: clamp so the kept
		suffix does not overlap the kept prefix."
		hi := hi @env0:max: lo.
		hi @env0:= lo ifTrue: [^ None].
		"Refused before anything moves: size: would refuse only after."
		self @env1:___refuseIfBufferExported___.
		hi @env0:< size ifTrue: [
			self @env0:replaceFrom: lo @env0:+ 1 to: size @env0:- (hi @env0:- lo)
				with: self startingAt: hi @env0:+ 1].
		self @env0:size: size @env0:- (hi @env0:- lo).
		^ None
	].

	"Extended slice: mark the selected 0-based indices, keep the rest."
	toRemove := Set @env0:new.
	i := lo.
	st @env0:> 0
		ifTrue: [[i @env0:< hi] @env0:whileTrue: [toRemove @env0:add: i. i := i @env0:+ st]]
		ifFalse: [[i @env0:> hi] @env0:whileTrue: [toRemove @env0:add: i. i := i @env0:+ st]].
	newVals := OrderedCollection @env0:new.
	1 @env0:to: size do: [:j |
		(toRemove @env0:includes: (j @env0:- 1)) ifFalse: [
			newVals @env0:add: (self @env0:at: j)]].
	self @env0:size: newVals @env0:size.
	1 @env0:to: newVals @env0:size do: [:j | self @env0:at: j put: (newVals @env0:at: j)].
	^ None

]

{ #category : 'Grail-Constructors' }
bytearray >> ___init__: positional kw: kwargs [
	"bytearray.__init__(self, *args, **kwargs) -- the varargs form, reached
	when a subclass forwards its own constructor arguments
	(``bytearray.__init__(me, source=b'abcd')'', test_init_override)."

	| args source encoding errors n |
	args := positional ifNil: [#()].
	n := args @env0:size.
	source := n @env0:>= 1 ifTrue: [args @env0:at: 1] ifFalse: [nil].
	encoding := n @env0:>= 2 ifTrue: [args @env0:at: 2] ifFalse: [nil].
	errors := n @env0:>= 3 ifTrue: [args @env0:at: 3] ifFalse: [nil].
	kwargs ifNotNil: [
		kwargs @env0:keysAndValuesDo: [:k :v | | key |
			key := k @env0:asString.
			key @env0:= 'source' ifTrue: [source := v]
			ifFalse: [key @env0:= 'encoding' ifTrue: [encoding := v]
			ifFalse: [key @env0:= 'errors' ifTrue: [errors := v]
			ifFalse: [TypeError ___signal___:
				('bytearray() got an unexpected keyword argument ''' @env0:, key @env0:, '''')]]]]].
	source ifNil: [^ self __init__].
	encoding ifNil: [^ self __init__: source].
	errors ifNil: [^ self __init__: source _: encoding].
	^ self __init__: source _: encoding _: errors

]

{ #category : 'Grail-Buffer Protocol' }
bytearray >> ___isBufferExporter___: anObject [
	"Does anObject export a buffer bytearray reads as its bytes -- a PEP 688
	__buffer__, or the tobytes an array.array or a memoryview answers?"

	^ (anObject ___respondsTo___: #'__buffer__:') or: [anObject ___respondsTo___: #tobytes]

]

{ #category : 'Grail-Sequence Protocol' }
bytearray >> ___setSliceItem: aSlice value: value size: size [
	"bytearray[i:j[:k]] = value.  For step 1 the length may change; the
	receiver is resized IN PLACE (identity preserved) via ``size:''.  For
	an extended slice (step != 1) the value length must equal the number
	of selected indices (CPython semantics).

	Step 1 stores the new bytes with one primitive copy and, when the length
	changes, moves the suffix once (a copy within the receiver is a
	memmove): time in proportion to the value and the suffix, as CPython's.
	It went through an OrderedCollection of the whole array, prefix and
	suffix, so a one-byte store into a 1 MB bytearray took 85 ms (#2954).

	The value is materialized after the slice's indices, and materializing
	it can run Python code (an element's __index__, an iterator) that
	resizes the receiver.  CPython then computes the slice again against
	the new size (bytearray_ass_subscript calls itself with the converted
	value), so the indices are recomputed when the size moved."

	| n idxTuple lo hi st vals indices i |
	n := size.
	idxTuple := aSlice indices: n.
	vals := self ___bytesFrom: value.
	(self @env0:size) @env0:= n ifFalse: [
		n := self @env0:size.
		idxTuple := aSlice indices: n].
	lo := idxTuple @env0:at: 1.
	hi := idxTuple @env0:at: 2.
	st := idxTuple @env0:at: 3.

	(st @env0:= 1) ifTrue: [
		| count delta |
		"A backward slice (stop < start) selects nothing: clamp the tail's
		start so the kept suffix does not overlap the kept prefix (CPython
		uses max(start, stop) as the effective stop for a step-1 slice)."
		hi := hi @env0:max: lo.
		count := vals @env0:size.
		delta := count @env0:- (hi @env0:- lo).
		"Refused before anything moves: size: would refuse only after.  The
		same length is no resize, and writes in place under an export."
		delta @env0:= 0 ifFalse: [self @env1:___refuseIfBufferExported___].
		"The suffix [hi+1, n] lands at hi+delta+1, after the new bytes:
		grow first when it moves up, shrink after when it moves down."
		delta @env0:> 0 ifTrue: [self @env0:size: n @env0:+ delta].
		(delta @env0:~= 0 and: [hi @env0:< n]) ifTrue: [
			self @env0:replaceFrom: hi @env0:+ delta @env0:+ 1 to: n @env0:+ delta
				with: self startingAt: hi @env0:+ 1].
		delta @env0:< 0 ifTrue: [self @env0:size: n @env0:+ delta].
		count @env0:> 0 ifTrue: [
			self @env0:replaceFrom: lo @env0:+ 1 to: lo @env0:+ count
				with: vals startingAt: 1].
		^ None
	].

	"Extended slice: collect the selected 0-based indices."
	indices := OrderedCollection @env0:new.
	i := lo.
	st @env0:> 0
		ifTrue: [[i @env0:< hi] @env0:whileTrue: [indices @env0:add: i. i := i @env0:+ st]]
		ifFalse: [[i @env0:> hi] @env0:whileTrue: [indices @env0:add: i. i := i @env0:+ st]].
	(vals @env0:size @env0:= indices @env0:size) ifFalse: [
		ValueError ___signal___: ('attempt to assign bytes of size '
			@env0:, vals @env0:size @env0:printString
			@env0:, ' to extended slice of size '
			@env0:, indices @env0:size @env0:printString)
	].
	1 @env0:to: indices @env0:size do: [:k |
		self @env0:at: ((indices @env0:at: k) @env0:+ 1) put: (vals @env0:at: k)].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> __alloc__ [
	"bytearray.__alloc__() -- CPython reports the allocated buffer size,
	which is always strictly greater than len() (it reserves the trailing
	NUL).  GemStone byte objects carry no separate capacity, so report the
	only value that is both honest and satisfies the documented invariant."

	^ self @env0:size @env0:+ 1

]

{ #category : 'Grail-Type' }
bytearray >> __class__ [
	"Return the Python type -- the receiver's ACTUAL class, so a
	``class MyBA(bytearray)'' instance reports MyBA while a plain
	bytearray still reports bytearray."
	^ self @env0:class

]

{ #category : 'Grail-Sequence Protocol' }
bytearray >> __delitem__: index [
	"Delete the byte at an index, or the bytes selected by a slice."

	| idx size |
	size := self @env0:size.

	"Slice deletion: del bytearray[i:j[:k]]."
	(index isKindOf: slice) ifTrue: [
		^ self ___delSliceItem: index size: size
	].

	idx := index.

	"Handle negative indices"
	(idx @env0:< 0) ifTrue: [
		idx := size @env0:+ idx
	].

	"Check bounds"
	((idx @env0:< 0) or: [
		idx @env0:>= size
	]) ifTrue: [
		IndexError ___signal___: 'bytearray index out of range'
	].

	"Remove (convert to 1-based)"
	self @env0:removeAtIndex: (idx @env0:+ 1).
	^ None

]

{ #category : 'Grail-Protocol Refusal' }
bytearray >> __getnewargs__ [
	<grailProtocolRefusal>
	"CPython's bytearray has no __getnewargs__ -- it reduces through
	__reduce_ex__ -- but Grail's bytearray is a ByteArray, which is bytes and
	answers one.  So this one is a refusal: no attribute, and the miss
	CPython raises."

	^ AttributeError ___signal___: '''bytearray'' object has no attribute ''__getnewargs__'''

]

{ #category : 'Grail-Hashing' }
bytearray >> __hash__ [
	"bytearray is mutable and therefore unhashable (matches CPython).
	bytes (the superclass) stays hashable."

	TypeError ___signal___: 'unhashable type: ''bytearray'''

]

{ #category : 'Grail-Concatenation' }
bytearray >> __iadd__: other [
	"In-place concatenation"

	"Can only concatenate in place with a bytes-like object (bytes / bytearray /
	subclasses).  Message uses the Python type NAMES (``can't concat str to
	bytearray''); appending the class OBJECT used to raise an uncatchable MNU."
	"Any buffer, as bytearray_iconcat takes one (Objects/bytearrayobject.c):
	``b += array.array('B', ...)'' was refused by name."
	((other isKindOf: bytes) or: [self ___isBufferExporter___: other]) ifFalse: [
		TypeError ___signal___: ('can''t concat '
			@env0:, (other @env1:__class__ @env1:__name__)
			@env0:, ' to '
			@env0:, (self @env1:__class__ @env1:__name__))
	].

	self extend: other.
	^ self

]

{ #category : 'Grail-Concatenation' }
bytearray >> __imul__: count [
	"In-place repetition"

	| n originalSize |
	n := count.

	"Validate count is an integer (an __index__ object counts; a float does not).
	Anything else declines, so ``b *= x'' becomes ``b * x'', whose fallback
	tries x's __rmul__ and raises CPython's TypeError naming x's type."
	(n isKindOf: Integer) ifFalse: [
		(n ___hasIndexDunder___)
			ifTrue: [n := bytes ___coerceIndex___: n]
			ifFalse: [^ NotImplemented]
	].
	"A count past sys.maxsize fits no index -- CPython's OverflowError, raised
	before it looks at the sign."
	n := n ___asRepeatCount___.

	"If count <= 1, nothing to do (or clear if <= 0)"
	(n @env0:<= 0) ifTrue: [
		self @env0:size: 0.
		^ self
	].

	(n == 1) ifTrue: [
		^ self
	].

	"A result whose length is past sys.maxsize, or that cannot be allocated, is
	CPython's MemoryError (Objects/bytearrayobject.c:431) -- NOT an extend loop
	that exhausts the gem's temporary object memory."
	(self @env0:size @env0:* n) @env0:> 1073741823 ifTrue: [
		MemoryError ___signal___: 'cannot allocate bytearray'
	].

	"Grow once, then fill by doubling from the receiver's own first
	originalSize bytes -- not a byte-by-byte copy and n-1 extends (#2968).
	size: refuses the resize under a live buffer export."
	originalSize := self @env0:size.
	self @env0:size: originalSize @env0:* n.
	self ___fillByRepeating___: self size: originalSize.

	^ self

]

{ #category : 'Grail-Constructors' }
bytearray >> __init__ [
	"bytearray() re-initialization: empty the receiver."

	self @env0:size: 0.
	^ None

]

{ #category : 'Grail-Constructors' }
bytearray >> __init__: source [
	"bytearray.__init__(source) re-initializes an EXISTING bytearray in
	place (CPython's bytearray_init).  test_bytes' test_init_alloc calls
	``b.__init__(generator)'' on a live object and watches it fill
	incrementally, so build straight onto the receiver rather than
	returning a fresh object."

	self @env0:size: 0.
	(source isKindOf: Integer) ifTrue: [
		source @env0:< 0 ifTrue: [ValueError ___signal___: 'negative count'].
		self @env0:size: source.
		1 @env0:to: source do: [:i | self @env0:at: i put: 0].
		^ None].
	(source isKindOf: CharacterCollection) ifTrue: [
		TypeError ___signal___: 'string argument without an encoding'].
	^ self extend: source

]

{ #category : 'Grail-Constructors' }
bytearray >> __init__: source _: encoding [
	"bytearray(str, encoding) re-initialization."

	| encoded |
	encoded := bytes __new__: source _: encoding.
	self @env0:size: 0.
	^ self extend: encoded

]

{ #category : 'Grail-Constructors' }
bytearray >> __init__: source _: encoding _: errors [
	"bytearray(str, encoding, errors) re-initialization."

	| encoded |
	encoded := bytes __new__: source _: encoding _: errors.
	self @env0:size: 0.
	^ self extend: encoded

]

{ #category : 'Grail-Sequence Protocol' }
bytearray >> __iter__ [
	"A bytearray is MUTABLE, so its iterator must latch exhaustion the way
	CPython's bytearray_iterator does -- once spent it stays spent even if the
	bytearray later grows.  list_iterator carries that flag (and round-trips
	it through pickle); the inherited tuple_iterator, built for immutable
	sequences, carries only a position and so revived itself after a resize."

	^ list_iterator ___on: self

]

{ #category : 'Grail-String Representation' }
bytearray >> __repr__ [
	"bytearray(b'...'), as str() renders it too (___bytesRepr___)."

	^ self ___bytesRepr___

]

{ #category : 'Grail-Sequence Protocol' }
bytearray >> __setitem__: index _: value [
	"Set the byte at an index, or assign to a slice (mutable)."
	| idx size val |

	"Slice assignment: bytearray[i:j[:k]] = bytes-like."
	(index isKindOf: slice) ifTrue: [
		^ self ___setSliceItem: index value: value size: self @env0:size
	].

	"A non-integer, non-slice subscript is CPython's ``bytearray indices must
	be integers or slices'' TypeError -- report that rather than the generic
	__index__ coercion message."
	((index isKindOf: Integer)
		or: [index ___hasIndexDunder___]) ifFalse: [
		TypeError ___signal___: ('bytearray indices must be integers or slices, not '
			@env0:, (bytes ___pyTypeNameOf___: index))].

	"Coerce the index via __index__ FIRST -- that may run Python code which
	reallocates/clears the receiver (gh-91153), so read size AFTERWARD and
	bounds-check against the current buffer."
	idx := bytes ___coerceIndex___: index.
	size := self @env0:size.
	(idx @env0:< 0) ifTrue: [idx := size @env0:+ idx].
	((idx @env0:< 0) or: [idx @env0:>= size]) ifTrue: [
		IndexError ___signal___: 'bytearray index out of range'
	].

	"Coerce + range-check the value via __index__ (CPython order: after the
	index bounds check)."
	val := bytearray ___coerceByteValue___: value.

	"Re-check bounds: coercing the value may have run __index__ that shrank
	self (gh-91153).  idx is already non-negative here, so only the upper
	bound can have been invalidated."
	(idx @env0:>= self @env0:size) ifTrue: [
		IndexError ___signal___: 'bytearray index out of range'
	].

	"Set value (convert to 1-based index)."
	self @env0:at: (idx @env0:+ 1) put: val.
	^ None

]

{ #category : 'Grail-String Representation' }
bytearray >> __str__ [
	"bytearray(b'...'), naming the instance's class, as CPython's bytearray_str
	renders it: not ``self __repr__'', so a subclass's __repr__ is not what
	str() shows (#3396)."

	^ self ___bytesRepr___

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> append: item [
	"bytearray.append(int) -- append one byte, returning None.  The argument
	goes through __index__ (so Indexable(65) appends 'A') and is range-checked,
	so a str/bytes argument is a TypeError and 256 is a ValueError."

	self @env0:add: (bytearray ___coerceByteValue___: item).
	^ None

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> clear [
	"Remove all bytes (CPython returns None)."

	self @env0:size: 0.
	^ None

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> copy [
	"Return a shallow copy"

	| result size |
	size := self @env0:size.
	result := bytearray ___new___: size.
	result @env0:replaceFrom: 1 to: size with: self startingAt: 1.
	^ result

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> extend: iterable [
	"Extend the bytearray with the bytes from any iterable of ints (CPython
	bytearray.extend).  Elements are coerced via __index__ and validated FIRST,
	so a bad element leaves the receiver unchanged."

	| vals coerced |

	"bytes / bytearray: copy by captured size (safe when extending with self)."
	(iterable isKindOf: bytes) ifTrue: [
		| size |
		size := iterable @env0:size.
		1 @env0:to: size do: [:i | self append: (iterable @env0:at: i)].
		^ None
	].

	"PEP 688 exporter (a class with __buffer__, pickle.PickleBuffer,
	memoryview).  CPython takes the buffer path BEFORE iterating, and such an
	object need not be iterable at all.  As bytearray_extend ->
	bytearray_setslice(self, n, n, obj): the insertion point is the size
	BEFORE __buffer__ runs, clamped to the size after, because __buffer__ may
	resize the receiver (test_setslice_reentrant_resize, gh-153578)."
	(iterable ___respondsTo___: #'__buffer__:') ifTrue: [
		| at data |
		at := self @env0:size.
		data := bytes ___exportBuffer___: iterable.
		"insertAll:at: refuses it under a live export (bytearray>>size:)."
		self @env0:insertAll: data at: (at @env0:min: self @env0:size) @env0:+ 1.
		^ None].

	"An array.array is a buffer too: CPython extends by its bytes, not by its
	items, which iterated as numbers 0..255 or failed beyond them (test_gzip
	test_write_array, test_issue44439)."
	(iterable ___respondsTo___: #tobytes) ifTrue: [
		^ self extend: (ByteArray ___bytesOfBuffer___: iterable)].

	"A str is iterable but not of integers -- CPython rejects it by name."
	(iterable isKindOf: CharacterCollection) ifTrue: [
		TypeError ___signal___: 'expected iterable of integers; got: ''str'''
	].

	"A non-iterable can't extend at all.  Numbers are checked by kind rather
	than by protocol: a Float answers ___respondsTo___: #'__getitem__' through
	the generic object fallbacks, so the protocol probe alone let ``extend(1.0)''
	reach list() and report list's ``'float' object is not iterable'' instead
	of CPython's extend-specific message."
	((iterable isKindOf: Number)
		or: [((iterable ___respondsTo___: #'__iter__')
			or: [iterable ___respondsTo___: #'__getitem__']) @env0:not]) ifTrue: [
		TypeError ___signal___: ('can''t extend bytearray with '
			@env0:, (bytes ___pyTypeNameOf___: iterable))
	].

	"Any other iterable (list/tuple/range/generator/iterator/__getitem__):
	materialize, coerce+validate EVERY element (__index__, 0..255) before
	touching the receiver, then append -- so a ValueError/TypeError midway
	leaves the bytearray unchanged."
	vals := list __new__: iterable.
	coerced := OrderedCollection @env0:new.
	1 @env0:to: vals @env0:size do: [:i |
		coerced @env0:add: (bytearray ___coerceByteValue___: (vals @env0:at: i))].
	coerced @env0:do: [:b | self append: b].
	^ None

]

{ #category : 'Grail-Search Methods' }
bytearray >> find: sub [
	"find(sub) → first index where sub occurs, or -1."

	^ self ___bytesFind___: sub _: 0 _: self @env0:size

]

{ #category : 'Grail-Search Methods' }
bytearray >> find: sub _: start [
	"find(sub, start) → first index >= start where sub occurs, or -1."

	^ self ___bytesFind___: sub _: start _: self @env0:size

]

{ #category : 'Grail-Search Methods' }
bytearray >> find: rawSub _: start _: end [

	^ self ___bytesFind___: rawSub _: start _: end

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> insert: index _: item [
	"bytearray.insert(i, byte) -- insert before index i, returning None.
	A negative index counts from the end (floored at 0) and an index past
	the end appends, matching CPython's list-style clamping."

	| idx size val |
	size := self @env0:size.
	idx := bytes ___coerceIndex___: index.
	val := bytearray ___coerceByteValue___: item.

	"Negative counts from the end; then clamp into [0, size]."
	(idx @env0:< 0) ifTrue: [idx := size @env0:+ idx].
	(idx @env0:< 0) ifTrue: [idx := 0].
	(idx @env0:> size) ifTrue: [idx := size].

	"Insert at position (convert to 1-based)"
	self @env0:insertAll: (ByteArray @env0:with: val) at: (idx @env0:+ 1).
	^ None

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> pop [
	"Remove and return last byte"

	| size |
	size := self @env0:size.

	(size == 0) ifTrue: [
		IndexError ___signal___: 'pop from empty bytearray'
	].

	^ self @env0:removeLast

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> pop: index [
	"Remove and return byte at index"

	| idx size byte |
	size := self @env0:size.
	"Coerced through __index__ (PEP 357): the negative test just below
	is an env-0 send, which on a Python object is an uncatchable
	MessageNotUnderstood rather than a TypeError a program can handle."
	idx := bytes ___coerceIndex___: index.

	"Handle negative indices"
	(idx @env0:< 0) ifTrue: [
		idx := size @env0:+ idx
	].

	"Check bounds"
	((idx @env0:< 0) or: [
		idx @env0:>= size
	]) ifTrue: [
		IndexError ___signal___: 'pop index out of range'
	].

	"Get byte and remove (convert to 1-based)"
	byte := self @env0:at: (idx @env0:+ 1).
	self @env0:removeAtIndex: (idx @env0:+ 1).
	^ byte

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> remove: value [
	"bytearray.remove(byte) -- delete the first occurrence, returning None.
	The argument is coerced through __index__ and range-checked first, so
	remove('e') / remove(b'e') is a TypeError and remove(400) a ValueError,
	as in CPython."

	| val size |
	val := bytearray ___coerceByteValue___: value.
	size := self @env0:size.

	1 @env0:to: size do: [:i |
		((self @env0:at: i) @env0:= val) ifTrue: [
			self @env0:removeAtIndex: i.
			^ None
		]
	].

	ValueError ___signal___: 'value not found in bytearray'

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> resize: size [
	"bytearray.resize(n) -- grow or shrink in place, zero-filling new bytes.
	Returns None.  A negative size is a ValueError; a size beyond what the
	object model can hold is a MemoryError (CPython raises the same for
	sys.maxsize)."

	| n old |
	n := bytes ___coerceIndex___: size.
	n @env0:< 0 ifTrue: [
		ValueError ___signal___: 'negative resize value'].
	"64-bit CPython accepts up to PY_SSIZE_T_MAX but cannot allocate it; a
	GemStone byte object is bounded well below that, so anything at that
	scale is the MemoryError CPython raises."
	n @env0:> 1073741823 ifTrue: [
		MemoryError ___signal___: 'cannot allocate bytearray'].
	old := self @env0:size.
	self @env0:size: n.
	"``size:'' leaves grown bytes zeroed on GemStone, but do not rely on it."
	old @env0:+ 1 @env0:to: n do: [:i | self @env0:at: i put: 0].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
bytearray >> reverse [
	"Reverse bytearray in place (CPython returns None)."

	| size |
	size := self @env0:size.

	1 @env0:to: (size @env0:// 2) do: [:i |
		| temp j |
		j := size @env0:- (i @env0:- 1).
		temp := self @env0:at: i.
		self @env0:at: i put: (self @env0:at: j).
		self @env0:at: j put: temp
	].
	^ None

]
