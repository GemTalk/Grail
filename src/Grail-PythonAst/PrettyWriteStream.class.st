Class {
	#name : 'PrettyWriteStream',
	#superclass : 'AppendStream',
	#instVars : [
		'indentCount',
		'methodStart',
		'positionMap'
	],
	#category : 'Grail-Tools'
}

{ #category : 'Grail-other' }
PrettyWriteStream >> ___atLineStart [
	"True iff the last character written was a linefeed — i.e. the next write
	begins a new line and must be indented.

	O(1): reads the write position and the backing collection's last element
	directly.  The previous form ``self contents notEmpty and: [self contents
	last == Character lf]'' copied the ENTIRE buffer twice per write
	(WriteStream>>contents is a copyFrom:1:to:position), making every
	nextPut:/nextPutAll: O(output-size) and whole-module codegen O(output^2)
	-- the dominant cost when transpiling large modules.  This is exactly
	equivalent: contents notEmpty == position > 0, and contents last ==
	collection at: position."

	"Lf class variable, not ``Character lf'': this is consulted on EVERY
	nextPut:/nextPutAll: of every method Grail emits, and ``Character lf'' is a
	real message send, not a literal.  With the same constant in
	PythonTokenizer>>advance it came to ~2-4% of the whole SUnit suite's
	samples.  Cached lazily rather than in a constructor because this class
	inherits WriteStream's several instance-creation paths."

	^ self position > 0 and: [(collection at: self position) == Lf ]

]

{ #category : 'Grail-other' }
PrettyWriteStream >> decreaseIndent [

	indentCount := indentCount - 1.

]

{ #category : 'Grail-other' }
PrettyWriteStream >> increaseIndent [

	indentCount := indentCount + 1.

]

{ #category : 'Grail-position map' }
PrettyWriteStream >> mapCommentFrom: firstIndex to: lastIndex shiftedBy: anInteger [
	"The trailing map COMMENT for the entries recorded so far whose SmallIntegers
	run from firstIndex to lastIndex of the flat map (both multiples of six
	apart, 1-based), with every Smalltalk offset moved by anInteger -- and,
	unlike mapCommentShiftedBy:, the map is KEPT.  Answers an empty String when
	the range holds no entry.

	For a caller that compiles SLICES of one emit as separate methods: a module
	body's statements are written once into one stream and then grouped into
	several methods (ModuleBodySeam, P4.1), so each method takes the entries of
	its own statements and shifts them from the stream's origin to its own."

	^ self mapCommentSegments: { { firstIndex. lastIndex. anInteger } }

]

{ #category : 'Grail-position map' }
PrettyWriteStream >> mapCommentSegments: someSegments [
	"mapCommentFrom:to:shiftedBy: over SEVERAL ranges of the map, in order, each
	{ firstIndex. lastIndex. shift } with a shift of its own, written as ONE
	comment.  For a method assembled from pieces of the stream that were not
	written next to each other: P4.2 writes a statement whose IR build failed
	after the rest (ModuleBodySeam), so the method that holds it in source order
	takes its text and its entries from two places.  Answers an empty String
	when no range holds an entry."

	| out any |
	positionMap isNil ifTrue: [^ ''].
	out := WriteStream on: String new.
	out nextPut: Character lf.
	out nextPutAll: '"___GRAILPOS___'.
	any := false.
	someSegments do: [:seg |
		| shift |
		shift := seg at: 3.
		(seg at: 1) to: (seg at: 2) by: 6 do: [:i |
			any := true.
			out nextPut: $ .
			out nextPutAll: ((positionMap at: i) + shift) printString.
			out nextPut: $ .
			out nextPutAll: ((positionMap at: i + 1) + shift) printString.
			2 to: 5 do: [:k |
				out nextPut: $ .
				out nextPutAll: (positionMap at: i + k) printString]]].
	any ifFalse: [^ ''].
	out nextPutAll: ' "'.
	^ out contents

]

{ #category : 'Grail-position map' }
PrettyWriteStream >> mapCommentShiftedBy: anInteger [
	"The map for the method that ends here, as the trailing Smalltalk COMMENT
	that carries it into the compiled method -- and forget it.  Answers an empty
	String when nothing was recorded.

	A TRAILING COMMENT, so it rides along with ``sourceString'' -- which a
	traceback already has in hand -- and needs no second compile target and no
	second lookup.  It is written after all code, so it shifts no offset it
	describes, and holds digits and spaces only, so nothing in it can close the
	comment early.

	Six numbers per entry: the Smalltalk start and end offsets, then the Python
	beginLine, column, endLine and endColumn.  A reader resolves an ip by taking
	the SMALLEST entry whose Smalltalk range contains the step-point offset --
	the innermost Python node the send belongs to, which is what CPython blames.

	SHIFTED for the one caller that edits the source AFTER the generator has
	finished with it: a property deleter has its leading selector rewritten to a
	longer one, which moves every offset the map describes."

	| comment |
	comment := self mapCommentFrom: 1 to: self positionMapSize shiftedBy: anInteger.
	positionMap := nil.
	^ comment

]

{ #category : 'Grail-position map' }
PrettyWriteStream >> mapPythonNode: aNode from: startPosition [
	"Note that aNode's generated text runs from startPosition to here.

	THE POINT OF THE WHOLE TABLE.  GemStone already knows, for any ip, the
	SMALLTALK source offset of the send in flight -- ``_previousStepPointForIp:''
	then ``_sourceOffsetsAt:'' -- and that offset lands on the SELECTOR of the
	send that raised.  What is missing is the other half of the journey,
	Smalltalk offset -> PYTHON node, and that is only knowable here, while the
	emitter still holds both.

	SKIPPED WHEN THE TEXT CANNOT CONTAIN A SEND.  A map entry earns its place
	only if a step point can land inside it, and a node that emitted a bare
	identifier -- a local variable read, ``self'', ``nil'' -- emitted no send at
	all, so nothing can ever be attributed to it.  Measured over five stdlib
	modules, that is 21% of all entries and 21% of the bytes, discarded with no
	loss of precision: the test is a superset, so every entry that could have
	won is still there.

	FLAT, six SmallIntegers appended to one collection rather than a six-element
	Array per node.  Measured on a zipfile.py import, the per-node Array cost
	+915 KB of PEAK temp object space -- transient garbage, but peak is exactly
	what AlmostOutOfMemory watches, and it was enough to error a memory-tight
	test.  SmallIntegers are immediate, so this allocates once per METHOD."

	| endPosition |
	endPosition := self position.
	(self sendFreeFrom: startPosition to: endPosition) ifTrue: [^ self].
	positionMap isNil ifTrue: [positionMap := OrderedCollection new].
	positionMap
		add: startPosition - methodStart;
		add: endPosition - methodStart;
		add: aNode ___tracebackBeginLine___;
		add: aNode ___tracebackColumn___;
		add: aNode endLine;
		add: aNode endColumn

]

{ #category : 'Grail-position map' }
PrettyWriteStream >> markStartOfMethod [
	"Everything written from here is one compiled method, and the map records
	offsets relative to this point.

	CALLED BY WHOEVER COMPILES, not by the generator that emits.  A def's body
	generator serves two masters -- it builds a whole METHOD for a top-level or
	class-body def, and it emits a nested def as a BLOCK into its parent's
	stream -- so it is the wrong place to decide that a method has begun or
	ended.  Getting that wrong planted a module body's map mid-source with 900
	KB of further code written after it."

	methodStart := self position.
	positionMap := nil

]

{ #category : 'Grail-other' }
PrettyWriteStream >> nextPut: aChar [
	"Add tabs if we are at the beginning of a line."

	self ___atLineStart ifTrue: [
		indentCount timesRepeat: [self tab].
	].
	super nextPut: aChar.

]

{ #category : 'Grail-other' }
PrettyWriteStream >> nextPutAll: aString [
	"Add tabs if we are at the beginning of a line."

	self ___atLineStart ifTrue: [
		indentCount timesRepeat: [self tab].
	].
	super nextPutAll: aString.

]

{ #category : 'Grail-other' }
PrettyWriteStream >> on: aCollection [
	"override to initialize `indentCount`"

	super on: aCollection.
	indentCount := 0.
	"An unmarked stream still works: it maps from its own start, and a map
	nobody asks for is simply dropped with the stream.  NamedExprAst builds a
	throwaway stream for its right-hand side and never compiles it."
	methodStart := 0.

]

{ #category : 'Grail-position map' }
PrettyWriteStream >> positionMapSize [
	"How many SmallIntegers the map holds so far -- six per entry.  A caller
	that slices one emit into several methods records this before and after
	each piece (see mapCommentFrom:to:shiftedBy:)."

	^ positionMap isNil ifTrue: [0] ifFalse: [positionMap size]

]

{ #category : 'Grail-position map' }
PrettyWriteStream >> sendFreeFrom: startPosition to: endPosition [
	"Is the text just written incapable of holding a message send?

	True only for a run of identifier characters, which is the one emission
	with no selector in it.  Anything else -- a space, a colon, a bracket --
	answers false, so the test never discards an entry a step point could fall
	inside.  Reads the backing collection directly, as ___atLineStart does:
	``self contents'' would copy the whole buffer on every node."

	startPosition to: endPosition do: [:i |
		| c |
		c := collection at: i.
		(c isLetter or: [c isDigit or: [c == $_]]) ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-other' }
PrettyWriteStream >> tab [
	"Adds a tab to the output stream, but avoids our #'nextPut:' method which calls this method (and would otherwise create an infinite recursion)."

	super nextPut: Tab.

]

{ #category : 'Grail-position map' }
PrettyWriteStream >> writeMapAsComment [
	"Append the map for the method that ends here, and forget it.

	Written with ``super'', bypassing this class's own indentation: the map is
	not source, and a tab inside it would stop the reader's digit walk."

	super nextPutAll: (self mapCommentShiftedBy: 0)

]
