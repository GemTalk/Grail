"https://docs.python.org/3/library/ast.html#ast.AST

Base class for AST nodes that include location information.

Instances of ast.expr and ast.stmt subclasses have lineno, col_offset,
end_lineno, and end_col_offset attributes. The lineno and end_lineno are
the first and last line numbers of source text span (1-indexed so the first
line is line 1) and the col_offset and end_col_offset are the corresponding
UTF-8 byte offsets of the first and last tokens that generated the node.

beginLine and endLine are one based.
position and endPosition are one based

"
Class {
	#name : 'AbstractLocationNode',
	#superclass : 'AbstractNode',
	#instVars : [
		'beginLine',
		'beginPosition',
		'endLine',
		'endPosition'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-AST export' }
AbstractLocationNode >> ___astByteOffsetBefore___: aPosition [
	"The UTF-8 length of the source text from the start of aPosition's line up
	to, not including, aPosition.  CPython counts columns in bytes -- ``é = 1''
	puts the ``='' at col_offset 3.  ``column'' counts bytes too, for the
	traceback positions; this one serves the ast fields."

	| source lineStart |
	(aPosition isNil or: [(self dynamicInstVarAt: #'___noColumns___') == true]) ifTrue: [^ nil].
	source := self sourceString.
	lineStart := aPosition > 1
		ifTrue: [(source indexOfLast: Character lf startingAt: aPosition - 1) + 1]
		ifFalse: [1].
	^ (source copyFrom: lineStart to: aPosition - 1) encodeAsUTF8 size

]

{ #category : 'Grail-AST export' }
AbstractLocationNode >> ___astColOffset___ [
	"CPython's col_offset: the UTF-8 BYTE offset of the node's first character
	within its line, from 0.  Nil when the node carries no columns."

	^ self ___astByteOffsetBefore___: beginPosition

]

{ #category : 'Grail-AST export' }
AbstractLocationNode >> ___astEndColOffset___ [
	"CPython's end_col_offset: the UTF-8 byte offset just past the node's last
	character, within the line that character is on."

	endPosition isNil ifTrue: [^ nil].
	^ self ___astByteOffsetBefore___: endPosition + 1

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___catchingFrame___ [
	"{ name. first line. qualified name }, for a def or a class: what the code
	object of its frame says of itself, for the one built where the frame
	catches an exception.  BaseException >> ___codeForMethod___:name:ip:aCode:
	then finds the def's own code object by it (#1771)."

	^ { self name asString.
		self ___decoratedFirstLine___ ifNil: [self beginLine].
		CallAst ___qualnameFor___: self name: self name asString }

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___curPosStoreAvailable___ [
	"Whether the code being emitted has a ``___curPos___'' temp to store into
	-- the guard the statement emitters apply -- and, for a class built inside
	an IR-compiled function, whether its helper declares one: it does not
	(ClassDefAst >> ___irHelperEmitContext___:do:).  A store with no temp to
	receive it is an undefined-symbol compile error."

	(SessionTemps current at: #'___grailIRHelperHasCurPos___' otherwise: nil)
		ifNotNil: [:___declared | ^ ___declared].
	^ CallAst functionBeingCompiled notNil or: [CallAst moduleBodyBeingCompiled]

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___decoratedFirstLine___ [
	"The line CPython starts a decorated def's code object at, its first
	decorator's, or nil when it has none (#1406)."

	^ self ___decoratorLineAt___: 1

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___decoratorLineAt___: anIndex [
	"The source line of decorator anIndex, or nil (#1406)."

	| node |
	node := self ___decoratorNodeAt___: anIndex.
	(node isNil or: [(node respondsTo: #beginLine) not]) ifTrue: [^ nil].
	^ node beginLine

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___decoratorNodeAt___: anIndex [
	"The expression node of decorator anIndex (1 = the outermost, first in the
	source) of this def or class, or nil when it is not known -- see
	PythonParser >> ___recordDecoratorLines___:on: (#1406)."

	| nodes |
	nodes := self dynamicInstVarAt: #decoratorNodes.
	(nodes isNil or: [anIndex > nodes size]) ifTrue: [^ nil].
	^ nodes at: anIndex

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___mapDecorator___: aNode on: aStream do: aBlock [
	"Evaluate aBlock, which emits a decorator's application, and record that
	text against the decorator's node in the method's position map (#1406).

	The map is where a frame's line comes from wherever there is no
	``___curPos___'' store to scan for -- a class built inside an
	IR-compiled function travels as a helper method whose frame reads
	only its map -- and elsewhere it answers the same line the store
	does.  The innermost recorded node containing the send wins, so a chain
	nests correctly: each decorator's range lies inside the next one out."

	| start |
	start := aStream position.
	aBlock value.
	(aNode notNil
		and: [(aStream isKindOf: PrettyWriteStream)
		and: [(aNode respondsTo: #___hasFullPositionSpan___)
		and: [aNode ___hasFullPositionSpan___
		and: [aNode ___hasFragmentPositions___ not]]]])
			ifTrue: [aStream mapPythonNode: aNode from: start + 1]

]

{ #category : 'Grail-line map' }
AbstractLocationNode >> ___mappedLine___: aLine in: aMap [
	"aLine of the unparse, as a line of the tree.  The map is the ast module's
	list, which is indexed by line number from 0 -- its first element stands
	for no line -- so line n is at n + 1 here.  A line past the map, or an
	entry the unparse had no statement line for, keeps its own number."

	| mapped |
	(aLine between: 1 and: aMap size - 1) ifFalse: [^ aLine].
	mapped := aMap at: aLine + 1.
	^ (mapped isKindOf: SmallInteger) ifTrue: [mapped] ifFalse: [aLine]

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___pyPositionLiteralArray [
	"Smalltalk source for a LITERAL 5-element PEP 657 position array covering
	THIS node -- { beginLine. colno. endLine. endColno. sourceLine } -- which is
	the shape BaseException>>___pushFrameFromPos___ already accepts alongside a
	bare beginLine Integer.  Storing one of these into ___curPos___ upgrades a
	line-only traceback frame to full column precision at the sites that care.

	A LITERAL (``#(...)'') rather than a brace array on purpose: every element
	is a compile-time constant, so the emitted store is a pointer assignment
	that allocates nothing.  That is what lets it sit inside a loop, exactly
	like the bare ``___curPos___ := <line>'' store it replaces (see
	AbstractNode>>___emitCurPosBefore:on:).

	``sourceLine'' is the RAW line including its indentation, because colno is
	ABSOLUTE and traceback.FrameSummary strips the text itself -- so the
	consumer's ``line[colno - indent : end_colno - indent]'' lines up.  It is
	guarded because it reads its ModuleAst's source, and a node parsed outside
	a module (PythonParser parse: leaves every parent nil) has no module to
	ask; a nil source line degrades the frame, it must not break codegen."

	| ws src |
	ws := WriteStream on: String new.
	ws nextPutAll: '#('; print: self ___tracebackBeginLine___; space.
	ws print: self ___tracebackColumn___ .
	ws space; print: self endLine ; space.
	ws print: self endColumn . 
	ws space.
	src := [self sourceLineNumbered: self ___tracebackBeginLine___]
		on: Error do: [:ex | nil].
	src isNil
		ifTrue: [ws nextPutAll: 'nil']
		ifFalse: [
			ws nextPut: $'.
			src do: [:c | c == $' ifTrue: [ws nextPut: $']. ws nextPut: c].
			ws nextPut: $'].
	ws nextPut: $).
	^ ws contents

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___rebasePositionsBy: dPos line: dLine [
	"Shift this node's own span from FIELD coordinates onto the MODULE's --
	see AbstractNode >> ___rebaseFragmentPositionsBy:line: for why.

	The memoized column/endColumn are dropped: they are derived by scanning the
	source back from beginPosition, so an answer computed before the shift
	describes the wrong file."

	beginPosition ifNotNil: [beginPosition := beginPosition + dPos].
	endPosition ifNotNil: [endPosition := endPosition + dPos].
	beginLine ifNotNil: [beginLine := beginLine + dLine].
	endLine ifNotNil: [endLine := endLine + dLine].
	self dynamicInstVarAt: #column put: nil.
	self dynamicInstVarAt: #endColumn put: nil.

]

{ #category : 'Grail-line map' }
AbstractLocationNode >> ___remapLines___: aMap [
	"Map this node's own lines first, then its children's.  Its columns are
	the unparse's, not the tree's, and the tree's are not known here: they
	become unknown (nil), as CPython reports a position it does not have,
	rather than wrong."

	self dynamicInstVarAt: #'___noColumns___' put: true.
	beginLine isNil ifFalse: [beginLine := self ___mappedLine___: beginLine in: aMap].
	endLine isNil ifFalse: [endLine := self ___mappedLine___: endLine in: aMap].
	^ super ___remapLines___: aMap

]

{ #category : 'Grail-accessors' }
AbstractLocationNode >> ___startAt___: aToken [
	"The node starts at aToken, before the first token it was parsed from: the
	``async'' of an ``async def'', ``async for'' or ``async with''."

	beginPosition := aToken position.
	beginLine := aToken line

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___tracebackBeginLine___ [
	"The line a traceback position for this node starts on: beginLine, except
	where CPython moves the start -- to an attribute's NAME when the attribute
	spans lines (AttributeAst, CallAst).  Read by every position this node
	gives a traceback: the ___curPos___ literal (___pyPositionLiteralArray),
	the text arm's map (PrettyWriteStream >> mapPythonNode:from:) and the IR
	arm's (PyMethodIRBuilder >> atNode:).  The end is never moved."

	^ self beginLine

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___tracebackColumn___ [
	"The column, in bytes, a traceback position for this node starts at:
	``column'', except where ___tracebackBeginLine___ moves the start."

	^ self column

]

{ #category : 'Grail-traceback' }
AbstractLocationNode >> ___utf8SizeOf___: aSource from: start to: stop [
	"The UTF-8 length of aSource's characters start..stop, 0 when the range is
	empty.  A Unicode7 holds only ASCII, whose length in bytes is its length
	in characters, so the common case copies nothing."

	stop < start ifTrue: [^ 0].
	(aSource isKindOf: Unicode7) ifTrue: [^ stop - start + 1].
	^ (aSource copyFrom: start to: stop) encodeAsUTF8 size

]

{ #category : 'Grail-accessors' }
AbstractLocationNode >> beginLine [

	^beginLine

]

{ #category : 'Grail-other' }
AbstractLocationNode >> beginLine: newValue [
	beginLine := newValue

]

{ #category : 'Grail-other' }
AbstractLocationNode >> beginPosition [
	^beginPosition

]

{ #category : 'Grail-other' }
AbstractLocationNode >> beginPosition: newValue [
	beginPosition := newValue

]

{ #category : 'Grail-accessors' }
AbstractLocationNode >> column [
  "The node's start column for a TRACEBACK, zero based, in UTF-8 BYTES.
  Every sender is building a PEP 657 position (the ___curPos___ literal, the
  position map, the IR builder, a comprehension's frame).

  Bytes, because that is what CPython's co_positions -- and so a frame's
  colno -- count, and what traceback's caret renderer converts from
  (_byte_offset_to_character_offset).  Counted in characters, a line holding
  ``é'' before the failing operation drew its carets one column early, and
  ``raise Exception('clé')'' drew a caret line under the whole statement
  where CPython draws none: the line's end in characters is short of its
  end in bytes, so the span did not look like the whole line.  An ASCII line
  is unchanged."
  | src prevEolPos lf col |
  (self dynamicInstVarAt: #'___noColumns___') == true ifTrue: [^ nil].
  (self dynamicInstVarAt: #column) ifNotNil:[:v | ^ v ].
  src := self sourceString .
  lf := Character lf .
  prevEolPos := src indexOfLast: lf startingAt: beginPosition .
  col := beginPosition - prevEolPos - 1.
  col := self ___utf8SizeOf___: src from: prevEolPos + 1 to: prevEolPos + col .
  self dynamicInstVarAt: #column put: col .
  ^ col  

]

{ #category : 'Grail-accessors' }
AbstractLocationNode >> endColumn [
  "The column just past the node's last character, in UTF-8 BYTES like
  ``column'' and for the same reason."
  | src prevEolPos lf col |
  (self dynamicInstVarAt: #'___noColumns___') == true ifTrue: [^ nil].
  endPosition ifNil:[ ^  self column ].
  (self dynamicInstVarAt: #endColumn) ifNotNil:[:v | ^ v ].
  src := self sourceString .
  lf := Character lf .
  prevEolPos := src indexOfLast: lf startingAt: endPosition .
  col := endPosition - prevEolPos .
  col := self ___utf8SizeOf___: src from: prevEolPos + 1 to: prevEolPos + col .
  self dynamicInstVarAt: #endColumn put: col .
  ^ col  

]

{ #category : 'Grail-other' }
AbstractLocationNode >> endLine [
	^endLine

]

{ #category : 'Grail-other' }
AbstractLocationNode >> endLine: newValue [
	endLine := newValue

]

{ #category : 'Grail-other' }
AbstractLocationNode >> endPosition [
	^endPosition

]

{ #category : 'Grail-other' }
AbstractLocationNode >> endPosition: newValue [
	endPosition := newValue

]

{ #category : 'Grail-accessors' }
AbstractLocationNode >> from: startToken to: endToken [
  "The LAST CHARACTER of the end token, not its first.  endColumn is derived
  from endPosition, and PEP 657 wants the column one PAST the span's last
  character -- which the 1-based index of that character already is.  Taking
  the token's start instead truncated every span ending in a name, a number or
  a string to that token's first character: ``bad + other'' underlined
  ``bad + o'', while ``foo(x)'' and ``a[i]'' were right because ``)'' and ``]''
  are one character long."
  beginPosition := startToken position .
  beginLine := startToken line .
  endPosition := endToken endPosition ifNil: [endToken position] .
  "The end token's LAST line, which is its first for every token but a
  triple-quoted string.  Taking the first paired an endPosition on a later line
  with an endLine on an earlier one, and the span came out ENDING BEFORE IT
  STARTED: an expression closing with a triple-quoted string spanning lines 7
  and 8 reported line 7, columns 11..7."
  endLine := endToken endLine ifNil: [endToken line] .

]

{ #category : 'Grail-accessors' }
AbstractLocationNode >> line [

	^beginLine

]

{ #category : 'Grail-accessors' }
AbstractLocationNode >> position [

	^beginPosition

]

{ #category : 'Grail-other' }
AbstractLocationNode >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $:;
		print: beginLine;
		yourself.

]

{ #category : 'Grail-other' }
AbstractLocationNode >> setPositionFrom: aNode [
  beginLine  := aNode beginLine .
  beginPosition := aNode beginPosition .
  endLine := aNode endLine .
  endPosition := aNode endPosition 

]

{ #category : 'Grail-other' }
AbstractLocationNode >> sourceLine [
	"The text of the line this node begins on."

	^ self sourceLineNumbered: beginLine

]

{ #category : 'Grail-other' }
AbstractLocationNode >> sourceLineNumbered: aLine [
	"The text of line aLine of this node's source -- the line a traceback
	position starts on, which is not always the node's first
	(___tracebackBeginLine___)."
	| i j string lf |
	"A line-mapped module's text is an unparse whose lines the node's numbers
	no longer refer to: no line is better than the wrong one."
	([self ___moduleAst___ ___isLineMapped___] on: Error do: [:ex | false]) ifTrue: [^ nil].
	string := self sourceString .
	i := 0.
  lf := Character lf .
	aLine - 1 timesRepeat: [
		i := string indexOf: lf startingAt: i + 1.
	].
	j := string indexOf: lf startingAt: i + 1.
	"The last line of a source with no trailing newline ends at the source's
	end, so the copy below stops at its last character, not one short (#1982)."
	j == 0 ifTrue: [j := string size + 1].
	^string copyFrom: i + 1 to: j - 1

]

{ #category : 'Grail-other' }
AbstractLocationNode >> sourceString [
  | src |
	"``source'' may be raw Bytes (Utf8 needs decoding) , Utf16, or already a
	CharacterCollection (Unicoded16/Unicode7, e.g. a module loaded from a decoded
	string) -- decodeToUnicode only exists on the former."
  src := self ___moduleAst___ source.
  src _isString ifFalse:[ src := src decodeToUnicode ].
  ^ src

]

{ #category : 'Grail-accessors' }
AbstractLocationNode >> token: aToken [
  "A node that IS one token: ConstantAst, NameAst, and the keyword statements.
  Its end is that token's end.

  Leaving the end nil cost these nodes their span entirely, not just its
  precision: ___pyPositionLiteralArray emits ``endLine'' into the position
  literal, the scan that reads it back wants four INTEGERS, and a nil there
  makes the whole literal unreadable.  So ``return undefined_name'' and
  ``x = undefined_name'' reported colno None and drew no caret line, where
  CPython underlines the name."
  beginPosition := aToken position .
  beginLine := aToken line .
  endPosition := aToken endPosition ifNil: [aToken position] .
  endLine := aToken endLine ifNil: [aToken line] .

]
