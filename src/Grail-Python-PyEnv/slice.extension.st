Extension { #name : 'slice' }

{ #category : 'Python-Initialization' }
slice class >> __new__ [
	"slice() with no arguments is a TypeError -- CPython requires at least the
	stop argument (slice expected at least 1 argument, got 0).  Without this
	0-arg entry the generic instantiation path built a slice with nil
	start/stop/step (test_slice test_constructor)."

	^ TypeError ___signal___: 'slice expected at least 1 argument, got 0'

]

{ #category : 'Python-Initialization' }
slice class >> __new__: stop [
	"slice(stop)  -> slice(None, stop, None)"

	^ slice @env0:___newStart: None stop: stop step: None

]

{ #category : 'Python-Initialization' }
slice class >> __new__: start _: stop [
	"slice(start, stop)  -> slice(start, stop, None)"

	^ slice @env0:___newStart: start stop: stop step: None

]

{ #category : 'Python-Initialization' }
slice class >> __new__: start _: stop _: step [
	"slice(start, stop, step)"

	^ slice @env0:___newStart: start stop: stop step: step

]

{ #category : 'Python-Comparison' }
slice >> ___bounds___ [
	"The (start, stop, step) tuple CPython's slice_richcompare packs for each
	side before handing the comparison to the tuples
	(Objects/sliceobject.c:578-622), so ordering two slices orders their
	bounds exactly as a tuple does: element by element, the first unequal pair
	deciding, and a pair that cannot be ordered (an int against None) raising
	the TypeError the tuple raises."

	^ tuple @env0:withAll: { self start. self stop. self step }

]

{ #category : 'Python-Methods' }
slice >> ___unpackedSlice___ [
	"This slice with every component already run through __index__ --
	CPython's PySlice_Unpack, the step BEFORE PySlice_AdjustIndices.

	A caller that normalises against its own length has to read that length
	AFTER the components' __index__ has run, because __index__ may resize the
	very sequence being sliced (gh-72050, gh-143200: ``def __index__(self):
	e[:] = []'').  ``aSlice indices: self size'' reads the size first, then
	runs __index__ inside indices:, and a list emptied in between was indexed
	with its old bounds -- an uncatchable OffsetError (test_xml_etree's
	BadElementTest).  So: ``(aSlice ___unpackedSlice___) indices: self size''.
	Answers self when there is nothing to run."

	| plain |
	plain := [:v | v @env0:isNil or: [v == None or: [v @env0:isKindOf: Integer]]].
	((plain value: self start) and: [(plain value: self stop)
		and: [plain value: self step]]) ifTrue: [^ self].
	^ slice @env0:___newStart: ((plain value: self start)
			ifTrue: [self start] ifFalse: [self start ___asSliceIndex___])
		stop: ((plain value: self stop)
			ifTrue: [self stop] ifFalse: [self stop ___asSliceIndex___])
		step: ((plain value: self step)
			ifTrue: [self step] ifFalse: [self step ___asSliceIndex___])

]

{ #category : 'Python-Comparison' }
slice >> __eq__: other [
	"Two slices are equal iff their (start, stop, step) tuples are
	equal under Python equality rules.

	The components must be compared with ___pyRichEqBool___ -- CPython's
	PyObject_RichCompareBool(x, y, Py_EQ), identity short-circuit included --
	not with ``=''.  This method compiles in env 1, so a bare ``self start =
	other start'' was an ENV-1 ``='' send to whatever the component is, and
	SmallInteger has no env-1 ``='': every slice comparison died with the
	UNCATCHABLE ``env-1 #'=' not understood by SmallInteger''.  It took out
	test_slice's test_cmp, test_deepcopy and test_setslice_without_getslice
	outright, and it is why slice equality could not be relied on at all.

	Using the rich comparison also makes non-int components (slice('a','b','c'))
	and custom __eq__ behave as Python requires, which a Smalltalk ``='' would
	not have done even in env 0."

	(other isKindOf: slice) ifFalse: [^ NotImplemented].
	^ ((self start ___pyRichEqBool___: other start)
		and: [self stop ___pyRichEqBool___: other stop])
		and: [self step ___pyRichEqBool___: other step]

]

{ #category : 'Python-Comparison' }
slice >> __ge__: other [
	"See __lt__."

	(other isKindOf: slice) ifFalse: [^ NotImplemented].
	(other @env0:== self) ifTrue: [^ true].
	^ self ___bounds___ __ge__: other ___bounds___

]

{ #category : 'Python-Comparison' }
slice >> __gt__: other [
	"See __lt__."

	(other isKindOf: slice) ifFalse: [^ NotImplemented].
	(other @env0:== self) ifTrue: [^ false].
	^ self ___bounds___ __gt__: other ___bounds___

]

{ #category : 'Python-Comparison' }
slice >> __hash__ [
	"CPython made slices hashable in 3.12 (gh-101264); before that slice set
	__hash__ = None.  Grail defined __eq__ without __hash__, so slices kept
	object's IDENTITY hash -- two equal slices hashed differently, and
	test_slice's test_hash saw exactly that:

	    self.assertEqual(hash(slice(5)), slice(5).__hash__())

	compares two SEPARATE slice objects, so it read as ``8915172 != 8915169'',
	a pair of consecutive identity hashes.

	Combines the three components' own Python hashes.  Sending __hash__ to each
	component is what propagates CPython's TypeError for an unhashable member
	(``hash(slice(1, 2, []))'' -- list.__hash__ raises), rather than needing a
	separate check; None and ints hash fine, so the common slices are cheap.

	The VALUE is not CPython's.  CPython mixes with the xxHash-derived constants
	it uses for tuples, and its slice hash is not even the hash of the
	equivalent tuple.  Nothing depends on the exact number: unlike complex,
	which must satisfy hash(complex(5)) == hash(5), a slice only ever compares
	equal to another slice, so there is no cross-type hash agreement to
	preserve -- only self-consistency with __eq__, which this has."

	| h |
	h := self start ___pyElementHash___.
	h := (h @env0:* 1000003) @env0:bitXor: (self stop ___pyElementHash___).
	h := (h @env0:* 1000003) @env0:bitXor: (self step ___pyElementHash___).
	^ h @env0:bitAnd: 16r3FFFFFFF

]

{ #category : 'Python-Comparison' }
slice >> __le__: other [
	"See __lt__."

	(other isKindOf: slice) ifFalse: [^ NotImplemented].
	(other @env0:== self) ifTrue: [^ true].
	^ self ___bounds___ __le__: other ___bounds___

]

{ #category : 'Python-Comparison' }
slice >> __lt__: other [
	"Slices are ordered: CPython's slice_richcompare answers every comparison
	by comparing the two (start, stop, step) tuples (see ___bounds___), so
	slice(1, 2) < slice(1, 3) is True and sorted() orders a list of slices.
	Grail had only __eq__, so <, <=, > and >= read object's, which answers
	NotImplemented, and every ordering raised TypeError.

	A non-slice answers NotImplemented, leaving the reflected operation and
	then the TypeError to the operator, as CPython does.  The same object on
	both sides is decided before the tuples are built, as CPython's shortcut
	does: equal, so <= and >= hold and < and > do not, even for a slice whose
	bounds do not equal themselves (a NaN)."

	(other isKindOf: slice) ifFalse: [^ NotImplemented].
	(other @env0:== self) ifTrue: [^ false].
	^ self ___bounds___ __lt__: other ___bounds___

]

{ #category : 'Python-Comparison' }
slice >> __ne__: other [
	"slice's own, as in CPython, where the one rich comparison answers all six
	operators; Grail read object's, which inverts __eq__ by the same rule.  A
	non-slice answers NotImplemented, as __eq__ does."

	| eq |
	eq := self __eq__: other.
	eq @env0:== NotImplemented ifTrue: [^ NotImplemented].
	^ eq @env0:not

]

{ #category : 'Grail-Pickling' }
slice >> __reduce__ [
	"``(type(self), (start, stop, step))'', as CPython's slice_reduce answers
	(Objects/sliceobject.c:563-567), so copy and pickle rebuild a slice from
	its bounds.  Grail's answered NotImplemented, and copy fell back to
	setting the bounds one by one -- which a slice refuses, since they are
	read-only members."

	^ tuple @env0:withAll: {
		self ___pyMetaclass___.
		tuple @env0:withAll: { self start. self stop. self step } }

]

{ #category : 'Python-Conversion' }
slice >> __repr__ [
	"Mirror CPython's slice repr: slice(<start>, <stop>, <step>)."

	| sep |
	sep := ', '.
	^ ('slice(' @env0:,
		(self start __repr__) @env0:, sep @env0:,
		(self stop __repr__) @env0:, sep @env0:,
		(self step __repr__)) @env0:, ')'

]

{ #category : 'Python-Conversion' }
slice >> __str__ [
	<grailStandsForObjects>
	^ self __repr__

]

{ #category : 'Python-Methods' }
slice >> indices: length [
	"slice.indices(length) -> (start, stop, step).
	Normalizes self against a sequence of the given length, returning a
	3-tuple that can drive a plain `for i in range(...)` loop.  Matches
	CPython's PySlice_GetIndicesEx semantics including negative-index
	wrap and bounds clamping."

	| st lo hi rawStart rawStop len |
	"start / stop / step may be any __index__ object (gh-91153 uses one whose
	__index__ mutates the sequence).  Coerce them here so the comparisons
	below see integers instead of dying on an uncatchable env-0 ``#< not
	understood'' DNU."
	"A subscript-created slice carries Smalltalk nil (not Python None) for an
	omitted bound (range>>__getitem__: now routes such slices here); treat nil
	as None so ``r[2:8]'' -- step omitted -- normalizes instead of trying to
	coerce nil to an integer."
	st := (self step @env0:isNil or: [self step @env0:= None]) ifTrue: [1] ifFalse: [self step ___asSliceIndex___].
	(st @env0:= 0) ifTrue: [
		ValueError ___signal___: 'slice step cannot be zero'
	].
	"length is coerced through __index__ too (a float length is a TypeError, a
	custom __index__ object is honored) and must be non-negative -- CPython's
	PySlice_GetIndicesEx raises ValueError for a negative length (test_slice
	test_indices)."
	len := bytes ___coerceIndex___: length.
	(len @env0:< 0) ifTrue: [
		ValueError ___signal___: 'length should not be negative'
	].
	rawStart := (self start @env0:isNil or: [self start @env0:= None]) ifTrue: [None] ifFalse: [self start ___asSliceIndex___].
	rawStop := (self stop @env0:isNil or: [self stop @env0:= None]) ifTrue: [None] ifFalse: [self stop ___asSliceIndex___].
	lo := rawStart @env0:= None
		ifTrue: [st @env0:> 0 ifTrue: [0] ifFalse: [len @env0:- 1]]
		ifFalse: [rawStart @env0:< 0
			ifTrue: [(len @env0:+ rawStart) @env0:max:
				(st @env0:> 0 ifTrue: [0] ifFalse: [-1])]
			ifFalse: [rawStart @env0:min:
				(st @env0:> 0 ifTrue: [len] ifFalse: [len @env0:- 1])]].
	hi := rawStop @env0:= None
		ifTrue: [st @env0:> 0 ifTrue: [len] ifFalse: [-1]]
		ifFalse: [rawStop @env0:< 0
			ifTrue: [(len @env0:+ rawStop) @env0:max:
				(st @env0:> 0 ifTrue: [0] ifFalse: [-1])]
			ifFalse: [rawStop @env0:min:
				(st @env0:> 0 ifTrue: [len] ifFalse: [len @env0:- 1])]].
	^ tuple @env0:with: lo with: hi with: st

]

{ #category : 'Python-Attribute Access' }
slice >> start [
	"None for an omitted bound -- see the section comment."

	| v |
	v := self @env0:dynamicInstVarAt: #start.
	v == nil ifTrue: [^ None].
	^ v

]

{ #category : 'Python-Attribute Access' }
slice >> step [
	"None for an omitted bound -- see the section comment."

	| v |
	v := self @env0:dynamicInstVarAt: #step.
	v == nil ifTrue: [^ None].
	^ v

]

{ #category : 'Python-Attribute Access' }
slice >> stop [
	"None for an omitted bound -- see the section comment."

	| v |
	v := self @env0:dynamicInstVarAt: #stop.
	v == nil ifTrue: [^ None].
	^ v

]
