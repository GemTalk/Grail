Extension { #name : 'SequenceableCollection' }

{ #category : 'Grail-Sequence Operations' }
SequenceableCollection >> ___builtinRepeat___: n [
	"``n * self'' as CPython's reflected multiply has it for a builtin
	sequence: the builtin type's own repeat (its sq_repeat), never a Python
	subclass's __mul__.  With ``class M(str): def __mul__ ...'', ``3 * M('b')''
	is 'bbb' and ``M('b') * 3'' is M's -- the forward and reflected halves are
	different slots.  Forwarding to ``self __mul__:'' ran M.__mul__ for both
	(#1552).

	Runs the __mul__ of the nearest class above the Python-defined ones, so a
	plain builtin value (the common case) is just the send.

	A count that is not an int DECLINES.  This is the reflected half, reached
	from the binary fallback of the LEFT operand's __mul__, and that __mul__
	is itself a sequence's whenever the count is one: ``[1] * 'x''' ran
	list.__mul__, whose fallback asked str.__rmul__, which sent str.__mul__
	the list, whose fallback asked list.__rmul__ ... until RecursionError.
	CPython never consults a builtin sequence's repeat as a reflected
	multiply at all; it raises ``can't multiply sequence by non-int of type
	'str''' once both numeric slots decline, which is the message the
	fallback gives when this answers NotImplemented.  Fixture:
	tests/python/sequence_repeat_operands.py."

	| cls |
	n ___isRepeatCount___ ifFalse: [^ NotImplemented].
	cls := self @env0:class.
	(cls @env0:includesSelector: #'___pyDefinedClass___' environmentId: 1)
		ifFalse: [^ self __mul__: n].
	[cls := cls @env0:superclass.
	 cls @env0:includesSelector: #'___pyDefinedClass___' environmentId: 1] whileTrue.
	^ self @env0:with: n performMethod:
		((cls @env0:whichClassIncludesSelector: #'__mul__:' environmentId: 1)
			@env0:compiledMethodAt: #'__mul__:' environmentId: 1)

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> ___cmpRecursionGuard___: aBlock [
	"Evaluate aBlock -- a sequence-comparison body that may recurse into
	nested or mutually-recursive elements -- converting a GemStone
	AlmostOutOfStack notification into CPython's catchable RecursionError.
	Comparing cyclic containers (test_richcmp test_recursion: two lists that
	contain each other) otherwise overflows the Smalltalk stack with an
	uncatchable notification that escapes Python try/except.  Every recursive
	level installs a guard; the innermost fires and signals RecursionError,
	which then unwinds past the outer guards (they trap only AlmostOutOfStack)
	to the comparison's caller.  Scoped to sequence comparison -- scalar
	comparisons (int/float/str) never reach here, so the hot path is
	untouched."

	^ aBlock @env0:on: (AlmostOutOfStack @env0:, AlmostOutOfStackError) do: [:ex |
		RecursionError ___signal___: 'maximum recursion depth exceeded in comparison']

]

{ #category : 'Grail-Sequence Protocol' }
SequenceableCollection >> ___getslice___: lower _: upper _: step [
	"Return a slice of self. lower/upper/step are integers or None for
	defaults. Negative indices count from the end and are clamped to the
	collection. Step must be non-zero; negative step yields a reverse
	slice. Empty slices return an empty copy of the same species.

	This is the runtime target for Python `self[lower:upper:step]`
	expressions emitted by SubscriptAst when its slice is a SliceAst."

	| size lo hi st result i lwr upr builtin |
	"The subscript slice passes the Python None singleton (not Smalltalk nil)
	for an unset bound/step; normalise so the ifNil: defaults fire instead of
	comparing None with an integer (a[2:4] has step None -- test_list's
	test_getslice / test_subscript)."
	lwr := lower ___asIndexOrNil___.
	upr := upper ___asIndexOrNil___.
	st := ((step @env0:== None) or: [step @env0:isNil]) ifTrue: [1] ifFalse: [step ___asSliceIndex___].
	lwr := (lwr @env0:== None) ifTrue: [nil] ifFalse: [lwr].
	upr := (upr @env0:== None) ifTrue: [nil] ifFalse: [upr].
	"The size AFTER the bounds' __index__ has run: it may resize self
	(gh-72050; see slice >> ___unpackedSlice___)."
	size := self @env0:size.
	"Each bound is FETCHED through __index__ (PEP 357): a slice literal keeps
	whatever objects the source wrote, so ``seq[o:o2]'' with __index__ objects
	used to reach the env-0 arithmetic below and die on an uncatchable
	``does not understand #<'' (test_index's test_slice / test_slice_bug7532
	across every sequence type).  A non-index bound raises the catchable
	TypeError from ___asIndex___, which is what test_error asserts."
	st @env0:= 0 ifTrue: [ValueError ___signal___: 'slice step cannot be zero'].

	"Normalize lower"
	lo := lwr
		ifNil: [st @env0:> 0 ifTrue: [0] ifFalse: [size @env0:- 1]]
		ifNotNil: [lwr @env0:< 0
			ifTrue: [(size @env0:+ lwr) @env0:max:
				(st @env0:> 0 ifTrue: [0] ifFalse: [-1])]
			ifFalse: [lwr @env0:min:
				(st @env0:> 0 ifTrue: [size] ifFalse: [size @env0:- 1])]].

	"Normalize upper"
	hi := upr
		ifNil: [st @env0:> 0 ifTrue: [size] ifFalse: [-1]]
		ifNotNil: [upr @env0:< 0
			ifTrue: [(size @env0:+ upr) @env0:max:
				(st @env0:> 0 ifTrue: [0] ifFalse: [-1])]
			ifFalse: [upr @env0:min:
				(st @env0:> 0 ifTrue: [size] ifFalse: [size @env0:- 1])]].

	"Walk lo, lo+st, lo+2st, ... while the index is on the correct side
	of hi for the step direction. Result is an instance of the same
	species (OrderedCollection for lists, String for strings, ...)."
	"A SUBCLASS's slice is an instance of the BUILT-IN it derives from, not of
	the subclass: CPython's ``L([1, 2])[:1]'' is a list, ``S('ab')[1:]'' a str,
	``B(b'ab')[:1]'' bytes -- only __getitem__ overrides make it otherwise.
	``species'' is the receiver's own class for all three, so the slice came
	back as the subclass, and a str subclass's __eq__ then answered for it:
	ElementPath's ``path[-1:] == '/''' ran a test path's mutating __eq__ on a
	fragment with none of its attributes (test_xml_etree BadElementPathTest).
	Walk past the Python-defined classes to the first built-in and build one
	of those (no Python class derives from a kernel class whose species is
	not itself); a built-in receiver keeps its species and costs one
	method-dictionary probe."
	builtin := self @env0:class.
	[builtin @env0:includesSelector: #'___pyDefinedClass___' environmentId: 1]
		whileTrue: [builtin := builtin @env0:superclass].
	result := (builtin @env0:== self @env0:class
		ifTrue: [self @env0:species]
		ifFalse: [builtin]) @env0:new.
	"A contiguous slice of a built-in is one block copy.  copyFrom:to: answers
	the same species the loop below builds (Unicode7, Unicode16, ByteArray,
	OrderedCollection, Array; a Symbol's is String), and it is the difference
	between 0.5us and 400us for x[16000:] of 32000 (#1385) -- the loop made
	every ``buf[i:]'' in a scanner quadratic (#1214).  A subclass still walks,
	since its slice must be an instance of the built-in it derives from."
	(st @env0:= 1 and: [builtin @env0:== self @env0:class]) ifTrue: [
		lo @env0:>= hi ifTrue: [^ result].
		^ self @env0:copyFrom: lo @env0:+ 1 to: hi].
	i := lo.
	st @env0:> 0
		ifTrue: [[i @env0:< hi] whileTrue: [
			result @env0:add: (self @env0:at: i @env0:+ 1).
			i := i @env0:+ st]]
		ifFalse: [[i @env0:> hi] whileTrue: [
			result @env0:add: (self @env0:at: i @env0:+ 1).
			i := i @env0:+ st]].
	^ result

]

{ #category : 'Grail-Private' }
SequenceableCollection >> ___isListSubclassInstance___ [
	"Am I an instance of a Python subclass of list?  Not of one of deque or of
	another of Grail's own classes that are built on OrderedCollection."

	| cls |
	cls := self @env0:class.
	(cls == OrderedCollection or: [(cls @env0:inheritsFrom: OrderedCollection) not])
		ifTrue: [^ false].
	[cls ___grailIsPythonClass___] @env0:whileTrue: [cls := cls @env0:superclass].
	^ cls == OrderedCollection

]

{ #category : 'Grail-Private' }
SequenceableCollection >> ___plainCopy___ [
	"What an operation that makes a new sequence starts from.  A list subclass
	gets a list, without the attributes of the object: ``L([1]) + [2]'',
	``L([1]) * 2'' and ``L([1]).copy()'' are lists in CPython, whose list code
	never asks for the type of its operand."

	^ self ___isListSubclassInstance___
		ifTrue: [OrderedCollection @env0:withAll: self]
		ifFalse: [self @env0:copy]

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> ___pyElement___: a eq: b [
	"PyObject_RichCompareBool(a, b, Py_EQ) for two elements of sequences being
	compared, with fast lanes for what lists hold most, each answering what
	___pyRichEqBool___: would:
	  - identity;
	  - two SmallIntegers, equal only when identical;
	  - two exact floats of one kernel class (SmallDouble or Float), by
	    Smalltalk ``='', which is float.__eq__'s rule once identity has been
	    checked: a NaN is unequal to everything, and 0.0 = -0.0;
	  - two exact strs, by code point -- str.__eq__'s rule -- through the
	    kernel primitive (a str subclass may override __eq__, so it is not
	    exact and takes the general route);
	  - two exact lists, or two exact tuples, whose __eq__ is this walk:
	    straight into it.  Every walk runs inside __eq__:'s recursion guard,
	    so a cyclic pair still ends in RecursionError.
	Anything else takes ___pyRichEqBool___:, the element's own __eq__ and
	then the reflected one (#3291)."

	| c |
	a @env0:== b ifTrue: [^ true].
	c := a @env0:class.
	c == b @env0:class ifTrue: [
		c == SmallInteger ifTrue: [^ false].
		(c == SmallDouble or: [c == Float]) ifTrue: [^ a @env0:= b].
		"The kernel string classes, as CharacterCollection >> ___isExactPyStr___
		names them."
		(c == String or: [c == Unicode7 or: [c == Unicode16 or: [c == Unicode32 or: [c == Symbol]]]])
			ifTrue: [^ (a @env0:codePointCompareTo: b) @env0:== 0].
		(c == OrderedCollection or: [c == tuple])
			ifTrue: [^ a ___pyEqElementsCurrentSizes___: b]].
	"Two exact strs of different representations (an ASCII String and a
	Unicode16, say) compare by code point too."
	((a @env0:isKindOf: CharacterCollection) and: [(b @env0:isKindOf: CharacterCollection)
		and: [a @env0:___isExactPyStr___ and: [b @env0:___isExactPyStr___]]])
			ifTrue: [^ (a @env0:codePointCompareTo: b) @env0:== 0].
	^ a ___pyRichEqBool___: b

]

{ #category : 'Grail-Other' }
SequenceableCollection >> ___pyEqElementsCurrentSizes___: other [
	"Element-wise == matching CPython's list_richcompare(Py_EQ): walk while
	the index is within the CURRENT size of BOTH sequences, re-reading sizes
	each step because an element's __eq__ may resize either sequence
	mid-comparison (bpo-38588: __eq__ clears the operands).  Once the shorter
	end is reached -- or an unequal element is found while still in bounds --
	equality is decided by the CURRENT sizes.  So two lists that each get
	cleared during the first element compare end up 0-length and compare
	EQUAL, exactly as CPython does."

	| i |
	"CPython list_richcompare fast path: for ==, sequences of different length
	are unequal -- decide by length up front, before comparing any element.
	Besides matching CPython, this stops == of mutually-recursive containers
	whose lengths already differ from recursing into the cyclic elements
	(test_richcmp test_recursion: `[b] == [a, 17]`, lengths 1 vs 2, must be
	False -- not a RecursionError).  Sizes are equal here iff no element
	__eq__ has run yet, so this cannot mask the bpo-38588 mid-compare
	resize case (which starts from equal lengths)."
	(self @env0:size @env0:~= other @env0:size) ifTrue: [^ false].
	i := 0.
	[(i @env0:< self @env0:size) and: [i @env0:< other @env0:size]] @env0:whileTrue: [
		"Full rich equality (identity, element.__eq__, then reflected) -- like
		CPython's PyObject_RichCompareBool.  The reflected call matters for
		bpo-38588: BOTH operands' __eq__ run, so both lists get cleared.
		___pyElement___:eq: settles the common kinds without that dispatch."
		(self ___pyElement___: (self @env0:at: i @env0:+ 1) eq: (other @env0:at: i @env0:+ 1)) ifFalse: [
			"Unequal at i.  If a mutating __eq__ shrank a sequence past i,
			CPython re-reads the sizes and treats it as reaching the end
			(compare sizes); otherwise the elements genuinely differ."
			((i @env0:< self @env0:size) and: [i @env0:< other @env0:size])
				ifTrue: [^ false]
				ifFalse: [^ self @env0:size @env0:= other @env0:size]].
		i := i @env0:+ 1].
	^ self @env0:size @env0:= other @env0:size

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> ___pyFirstDifferenceWith___: other [
	"The index of the first pair of elements that are not equal, which the
	ordering operators then compare with the operator itself; nil when either
	sequence ends first, and the sizes decide.  This is how CPython's
	list_richcompare and tuple_richcompare find it: each pair by
	PyObject_RichCompareBool(v, w, Py_EQ) -- identity, then the element's
	__eq__ and the reflected one -- which ___pyElement___:eq: answers.  A
	Smalltalk ``='' found it before (#3397): a NaN was never equal to itself,
	so (nan,) <= (nan,) was False, and an element whose __eq__ answers True
	was ordered anyway, so (Same(), 1) < (Same(), 2) raised TypeError; CPython
	answers True to both.

	An element's __eq__ may resize either list, so the sizes are read again
	after every pair that reached ___pyElement___:eq:, as CPython reads them
	at every step, and once more after an unequal pair: a pair no longer
	inside both counts as reaching the end.  Two identical elements, or two
	SmallIntegers, run no Python code and are settled here without a send:
	sorting tuples would otherwise pay for one on every comparison."

	| i n a b |
	n := self @env0:size @env0:min: other @env0:size.
	i := 1.
	[i @env0:<= n] @env0:whileTrue: [
		a := self @env0:at: i.
		b := other @env0:at: i.
		a @env0:== b ifFalse: [
			(a @env0:class == SmallInteger and: [b @env0:class == SmallInteger])
				ifTrue: [^ i].
			(self ___pyElement___: a eq: b) ifFalse: [
				^ ((i @env0:<= self @env0:size) and: [i @env0:<= other @env0:size])
					ifTrue: [i]
					ifFalse: [nil]].
			n := self @env0:size @env0:min: other @env0:size].
		i := i @env0:+ 1].
	^ nil

]

{ #category : 'Grail-Sequence Methods' }
SequenceableCollection >> ___pyIndex___: value from: pStart to: pStop [
	"Shared index() scan.  pStart/pStop are Python indices (negative allowed,
	slice-style clamped to [0, size]); compare each element in the half-open
	range by rich equality and answer the first 0-based match, else raise
	ValueError.  Size is re-read each step so an __eq__ mutating the sequence
	cannot walk off the end (list_tests test_index EvilCmp).  A miss names
	the receiver's kind, as CPython's list.index and tuple.index do."

	| n lo hi i |
	n := self @env0:size.
	"Coerced through __index__ (PEP 357) before the slice-style clamping
	below, which is env-0 arithmetic and on a Python object is an
	uncatchable MessageNotUnderstood.  One coercion here serves list.index
	and tuple.index at all three arities, which is why the arity methods
	above pass their arguments through untouched."
	lo := pStart ___asRequiredSliceIndex___.  hi := pStop ___asRequiredSliceIndex___.
	(lo @env0:< 0) ifTrue: [lo := lo @env0:+ n.  (lo @env0:< 0) ifTrue: [lo := 0]].
	(lo @env0:> n) ifTrue: [lo := n].
	(hi @env0:< 0) ifTrue: [hi := hi @env0:+ n.  (hi @env0:< 0) ifTrue: [hi := 0]].
	(hi @env0:> n) ifTrue: [hi := n].
	i := lo.
	[(i @env0:< hi) and: [i @env0:< self @env0:size]] @env0:whileTrue: [
		((self @env0:at: i @env0:+ 1) ___pyRichEqBool___: value) ifTrue: [^ i].
		i := i @env0:+ 1].
	^ ValueError ___signal___: ((self isKindOf: tuple)
		ifTrue: ['tuple.index(x): x not in tuple']
		ifFalse: ['list.index(x): x not in list'])

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> ___sameSequenceKindAs___: other [
	"True when self and other are the same ordered Python sequence kind
	(so lexicographic comparison applies): both tuples, both lists
	(OrderedCollection or exact plain Array), or both bytes-like."

	| selfList otherList |
	((self isKindOf: tuple) and: [other isKindOf: tuple])
		ifTrue: [^ true].
	((self isKindOf: ByteArray) and: [other isKindOf: ByteArray])
		ifTrue: [^ true].
	"Plain Array (EXACT class) is Grail's ambiguous sequence carrier:
	*args captures, splat results, and legacy subStrings products all
	materialize as Arrays whether CPython would have a tuple or a list.
	Until varargs capture produces real tuples, a plain Array
	interoperates with BOTH kinds -- django's URL resolver concatenates
	an *args Array with a converters tuple on every resolve.  The
	strict pairs (OrderedCollection vs tuple) still raise."
	(self @env0:class == Array or: [other @env0:class == Array])
		ifTrue: [^ true].
	selfList := self isKindOf: OrderedCollection.
	otherList := other isKindOf: OrderedCollection.
	^ selfList and: [otherList]

]

{ #category : 'Grail-Sequence Operations' }
SequenceableCollection >> __add__: other [
	"Concatenate two sequences. Returns a new sequence of the same type.
	Python only concatenates like kinds: list+tuple / list+int raise the
	catchable TypeError (previously [1] + (1,) silently concatenated)."

	| result |
	(self ___sameSequenceKindAs___: other) ifFalse: [
		^ self ___binOpFallback___: other op: '+' reflected: #'__radd__:'].

	result := self ___plainCopy___.
	result @env0:addAll: other.
	^ result

]

{ #category : 'Grail-Sequence Protocol' }
SequenceableCollection >> __contains__: item [
	"Return True if item is in the sequence.  CPython compares each element
	with the target via rich equality (identity first, then element.__eq__,
	then reflected), in order -- NOT Smalltalk `includes:` (`=`), which
	misses custom __eq__ (ALWAYS_EQ in [1]) and ignores comparison order /
	side effects (seq_tests test_contains_fake / test_contains_order).  Size
	is re-read each step so an __eq__ that mutates the sequence stays safe."

	| i |
	i := 1.
	[i @env0:<= self @env0:size] @env0:whileTrue: [
		((self @env0:at: i) ___pyRichEqBool___: item) ifTrue: [^ true].
		i := i @env0:+ 1].
	^ false

]

{ #category : 'Grail-Other' }
SequenceableCollection >> __doc__ [

	"An instance's docstring is its type's, as in CPython, where an instance
	finds ``__doc__'' in its type's dict: builtin types answer CPython's
	text (Object >> ___builtinTypeDocstring___), and an instance of a Python
	subclass answers its own class's docstring or None.  This answered
	``Base class for sequences'' for every str, bytes and range, a text
	CPython does not have."

	^ self ___docstringOfClass___: self __class__

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> __eq__: other [
	"Return True if sequences are equal (same type, same length, same elements)."

	| myClass otherClass |
	"Cyclic-container guard: the element-wise recursion overflows the
	Smalltalk stack on mutually-recursive lists; convert that to
	RecursionError (test_richcmp)."
	^ self ___cmpRecursionGuard___: [
	myClass := self @env0:class.
	otherClass := other @env0:class.

	"Same class: element-wise env-1 __eq__, as every other branch.  This
	used to trust a TRUE from Smalltalk's structural = first, but that
	compares the elements with Smalltalk =, which is not Python's ==: a
	String is = to a ByteArray with the same bytes, and to a canonically
	equivalent string under Unicode comparison, and it never runs an
	element's own __eq__.  So ``['a'] == [b'a']'',
	``['\xe9'] == ['e\u0301']'' and ``[MyList([1])] == [MyList([1])]''
	(whose __eq__ answers False) were all True (#3291)."
	myClass == otherClass ifTrue: [^ self ___pyEqElementsCurrentSizes___: other].

	"Cross-class LIST comparison: plain Array and OrderedCollection both
	surrogate Python ``list'' (historically str.split returned Arrays;
	splat/varargs still produce them), and Python compares lists by
	content.  tuple is an Array SUBCLASS and a distinct Python type, so
	the Array side uses an exact-class check -- [1] == (1,) stays False.
	Elements compare through env-1 __eq__ so Python semantics (nested
	lists, None, cross-class strings) hold."
	((myClass == Array or: [self isKindOf: OrderedCollection])
		and: [otherClass == Array or: [other isKindOf: OrderedCollection]])
		ifTrue: [^ self ___pyEqElementsCurrentSizes___: other].
	"Cross-class TUPLE comparison: a base tuple and a tuple subclass (or two
	subclasses) with equal elements are == (Python ignores subclass for tuple
	equality -- test_tuple test_mul's ``subclass * 1 == subclass'').  tuple is
	an Array SUBCLASS, so a plain Array (list) is NOT isKindOf: tuple and
	``[1] == (1,)'' stays False via the list branch above / the fall-through."
	((self isKindOf: tuple) and: [other isKindOf: tuple])
		ifTrue: [^ self ___pyEqElementsCurrentSizes___: other].
	"CPython: ``list.__eq__''/``tuple.__eq__'' return NotImplemented for an
	operand that is not the same kind of sequence, so the ``=='' operator then
	consults the REFLECTED ``other.__eq__(self)''.  Return the internal
	NotImplemented sentinel (not False) so ___cmpEq___/___cmpNe___ do that --
	e.g. ``[..] == UserList([..])'' defers to UserList.__eq__ and is True
	(test_bisect.test_vsBuiltinSort).  A non-PythonInstance operand (a tuple vs
	list, an int, a str) has no reflected __eq__ that applies, so ___eqValue___
	falls back to identity and the result stays False -- ``[1] == (1,)'' etc.
	are unchanged."
	^ NotImplemented ]

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> __ge__: other [
	"Lexicographic comparison: self >= other.  GemStone
	SequenceableCollection doesn't expose ``>=`` directly, so
	implement Python's element-by-element rule explicitly:
	compare prefix elements until one differs, then the result is
	the elements' comparison; if the prefix is identical the
	longer (or equal-length) sequence wins."

	| i |
	"Ordering is defined only within the same Python sequence kind:
	tuple-vs-tuple, list-vs-list (OrderedCollection / plain Array both
	surrogate list), bytes-vs-bytes.  Anything else -- including
	tuple-vs-list and range (Interval), which CPython leaves
	unorderable -- takes the reflected-op / TypeError fallback instead
	of silently comparing sizes."
	^ self ___cmpRecursionGuard___: [
	(self ___sameSequenceKindAs___: other)
		ifFalse: [^ self ___cmpFallback___: other op: '>=' reflected: #'__le__:'].
	i := self ___pyFirstDifferenceWith___: other.
	i @env0:isNil ifTrue: [^ self @env0:size @env0:>= other @env0:size].
	^ (self @env0:at: i) ___cmpGe___: (other @env0:at: i) ]

]

{ #category : 'Grail-Sequence Protocol' }
SequenceableCollection >> __getitem__: index [
	"Return the item at the given index.
	Supports negative indices (counting from end) and slice
	subscripts (``xs[i:j:k]`` — codegen now passes a real
	``slice`` instance instead of three separate bounds, so
	receivers that want list-style slicing dispatch here)."

	| size idx |
	(index isKindOf: slice) ifTrue: [
		^ self ___getslice___: index start
			_: index stop
			_: index step
	].
	"Non-integer, non-slice index: catchable TypeError (CPython message
	shape) instead of an uncatchable env-0 comparison DNU on the index."
	((index isKindOf: Integer)
		or: [index ___hasIndexDunder___]) ifFalse: [
		| seqName |
		"CPython names the sequence type: 'list indices must be integers or
		slices, not str' (list_tests test_getitem_error).  list is a raw
		OrderedCollection, tuple is Array/its subclass."
		seqName := (self @env0:isKindOf: OrderedCollection)
			ifTrue: ['list']
			ifFalse: [(self @env0:isKindOf: Array) ifTrue: ['tuple']
				ifFalse: [self @env0:class @env0:name @env0:asString]].
		"PYTHON type name, through ___pyTypeNameForError___: ``index class name''
		is the GEMSTONE class backing the value, so this message read ``not
		Unicode7'' for a str key, ``not SmallDouble'' for a float and ``not
		ByteArray'' for bytes, where CPython says str / float / bytes.  Bytes.gs
		and Bytearray.gs already named the type properly; these sites did not."
		TypeError ___signal___: (seqName @env0:, ' indices must be integers or slices, not '
			@env0:, (index ___pyTypeNameForError___))].
	"FETCH the index (PEP 357) -- probing for __index__ above only established
	that the object is index-LIKE; the arithmetic below needs its value, and
	sending env-0 #< to the object itself is an uncatchable DNU.  __index__ may
	run Python code that resizes self, so read the size afterward."
	idx := index ___asIndex___.
	size := self @env0:size.

	"Handle negative indices"
	(idx @env0:< 0) ifTrue: [
		idx := size @env0:+ idx
	].

	"Check bounds (Python uses 0-based indexing)"
	((idx @env0:< 0) or: [
		idx @env0:>= size
	]) ifTrue: [
		"Named for the type, as the TypeError above is: a tuple is an Array, and
		CPython says ``tuple index out of range'' (test_pickle's
		test_bad_newobj_args matches the message __newobj__'s args[0] raises)."
		IndexError ___signal___: ((self @env0:isKindOf: Array)
			ifTrue: ['tuple index out of range']
			ifFalse: ['list index out of range'])
	].

	"Convert to 1-based Smalltalk index"
	^ self @env0:at: (idx @env0:+ 1)

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> __gt__: other [
	| i |
	"Ordering is defined only within the same Python sequence kind:
	tuple-vs-tuple, list-vs-list (OrderedCollection / plain Array both
	surrogate list), bytes-vs-bytes.  Anything else -- including
	tuple-vs-list and range (Interval), which CPython leaves
	unorderable -- takes the reflected-op / TypeError fallback instead
	of silently comparing sizes."
	^ self ___cmpRecursionGuard___: [
	(self ___sameSequenceKindAs___: other)
		ifFalse: [^ self ___cmpFallback___: other op: '>' reflected: #'__lt__:'].
	i := self ___pyFirstDifferenceWith___: other.
	i @env0:isNil ifTrue: [^ self @env0:size @env0:> other @env0:size].
	^ (self @env0:at: i) ___cmpGt___: (other @env0:at: i) ]

]

{ #category : 'Grail-Sequence Protocol' }
SequenceableCollection >> __iter__ [
	"Return an iterator over the sequence.  Subclasses such as
	OrderedCollection and tuple override this with a class-specific
	iterator; concrete subclasses without an override (e.g. plain
	Array, which is what Interval>>___getslice___ returns) fall through
	to a generic tuple_iterator wrapping the receiver."

	^ tuple_iterator ___on: self

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> __le__: other [
	| i |
	"Ordering is defined only within the same Python sequence kind:
	tuple-vs-tuple, list-vs-list (OrderedCollection / plain Array both
	surrogate list), bytes-vs-bytes.  Anything else -- including
	tuple-vs-list and range (Interval), which CPython leaves
	unorderable -- takes the reflected-op / TypeError fallback instead
	of silently comparing sizes."
	^ self ___cmpRecursionGuard___: [
	(self ___sameSequenceKindAs___: other)
		ifFalse: [^ self ___cmpFallback___: other op: '<=' reflected: #'__ge__:'].
	i := self ___pyFirstDifferenceWith___: other.
	i @env0:isNil ifTrue: [^ self @env0:size @env0:<= other @env0:size].
	^ (self @env0:at: i) ___cmpLe___: (other @env0:at: i) ]

]

{ #category : 'Grail-Sequence Protocol' }
SequenceableCollection >> __len__ [
	"Return the length of the sequence."

	^ self @env0:size

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> __lt__: other [
	| i |
	"Ordering is defined only within the same Python sequence kind:
	tuple-vs-tuple, list-vs-list (OrderedCollection / plain Array both
	surrogate list), bytes-vs-bytes.  Anything else -- including
	tuple-vs-list and range (Interval), which CPython leaves
	unorderable -- takes the reflected-op / TypeError fallback instead
	of silently comparing sizes."
	^ self ___cmpRecursionGuard___: [
	(self ___sameSequenceKindAs___: other)
		ifFalse: [^ self ___cmpFallback___: other op: '<' reflected: #'__gt__:'].
	i := self ___pyFirstDifferenceWith___: other.
	i @env0:isNil ifTrue: [^ self @env0:size @env0:< other @env0:size].
	^ (self @env0:at: i) ___cmpLt___: (other @env0:at: i) ]

]

{ #category : 'Grail-Sequence Operations' }
SequenceableCollection >> __mul__: n [
	"Repeat the sequence n times. Returns a new sequence."

	| result count |
	n ___isRepeatCount___ ifFalse: [
		^ self ___binOpFallback___: n op: '*' reflected: #'__rmul__:'].
	"Fetch the count via __index__ (see __getitem__:) -- the probe above only
	proved n is index-LIKE, and the arithmetic below cannot run on the object
	itself (uncatchable ``does not understand'' DNU).  A method argument cannot
	be assigned in Smalltalk, hence the temp."
	count := n ___asRepeatCount___.
	result := (self ___isListSubclassInstance___
		ifTrue: [OrderedCollection] ifFalse: [self @env0:species]) ___new___.
	(count @env0:<= 0) ifTrue: [
		^ result
	].
	"seq * sys.maxsize must raise, not exhaust the gem's temporary
	object memory (test_list_resize_overflow kills the session
	otherwise)."
	(self @env0:size @env0:* count) @env0:> 50000000 ifTrue: [
		MemoryError ___signal___: 'repeated sequence would exhaust memory'].

	count @env0:timesRepeat: [result @env0:addAll: self].
	^ result

]

{ #category : 'Grail-Comparison' }
SequenceableCollection >> __ne__: other [
	"Return True if sequences are not equal.  Mirror __eq__:'s NotImplemented
	fall-through: when __eq__: punts (a non-sequence operand), return the
	sentinel so the ``!='' operator (___cmpNe___) tries the reflected
	comparison rather than negating a non-Boolean.  The comparison is the
	sequence type's own, never a subclass's __eq__ (___builtinEq___:)."

	| eqr |
	eqr := self ___builtinEq___: other.
	(eqr @env0:== NotImplemented) ifTrue: [^ eqr].
	^ eqr @env0:not

]

{ #category : 'Grail-String Representation' }
SequenceableCollection >> __repr__ [
	"Return a string representation of the sequence.
	Subclasses override to provide list vs tuple formatting."

	| stream |
	stream := AppendStream @env0:on: (Unicode7 ___new___).
	stream @env0:nextPut: $[.

	self @env0:do: [:each |
			| reprStr |
			reprStr := each __repr__ @env0:___reprResult___.
			stream @env0:nextPutAll: reprStr
		] separatedBy: [stream @env0:nextPutAll: ', '].

	stream @env0:nextPut: $].
	^ stream @env0:contents

]

{ #category : 'Grail-Sequence Operations' }
SequenceableCollection >> __rmul__: n [
	"Reverse multiply: n * sequence -- the BUILTIN repeat, even for a Python
	subclass that overrides __mul__ (___builtinRepeat___:)."

	^ self ___builtinRepeat___: n

]

{ #category : 'Grail-String Representation' }
SequenceableCollection >> __str__ [
	<grailStandsForObjects>
	"Return a string representation. Same as __repr__ for sequences."

	^ self __repr__

]

{ #category : 'Grail-Sequence Methods' }
SequenceableCollection >> count: value [
	"Return the number of times value appears in the sequence, comparing by
	Python rich equality (see __contains__), not Smalltalk `=` -- so custom
	__eq__ is honored (seq_tests test_count: [0,1,2]*3 count ALWAYS_EQ == 9)."

	| count i |
	count := 0.
	i := 1.
	[i @env0:<= self @env0:size] @env0:whileTrue: [
		((self @env0:at: i) ___pyRichEqBool___: value) ifTrue: [count := count @env0:+ 1].
		i := i @env0:+ 1].
	^ count

]

{ #category : 'Grail-Sequence Methods' }
SequenceableCollection >> index: value [
	"list.index(value): first index of value (Python rich equality),
	ValueError if absent."

	^ self ___pyIndex___: value from: 0 to: self @env0:size

]

{ #category : 'Grail-Sequence Methods' }
SequenceableCollection >> index: value _: start [
	"list.index(value, start): search from Python index `start`."

	^ self ___pyIndex___: value from: start to: self @env0:size

]

{ #category : 'Grail-Sequence Methods' }
SequenceableCollection >> index: value _: start _: stop [
	"list.index(value, start, stop): search the Python half-open range
	[start, stop)."

	^ self ___pyIndex___: value from: start to: stop

]
