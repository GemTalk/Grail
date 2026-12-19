"A ``# type: ...'' comment the tokenizer read, when type comments were asked
for (``ast.parse(..., type_comments=True)'', PyCF_TYPE_COMMENTS).

CPython's lexer makes such a comment a TYPE_COMMENT token, and its grammar
accepts one in five places only: after an assignment's value, after the colon
of a ``for'', ``with'' or ``def'' header, on a line of its own just inside a
``def'', and after a parameter.  Anywhere else it is ``invalid syntax''.

Grail's tokenizer keeps it out of the token stream and records it here
instead, with the token that FOLLOWS it (nextToken): a grammar position is
then ``the comment directly before this token''.  The parser claims the
comment at the place that accepts it (PythonParser >> ___claimTypeCommentBefore___:)
and refuses any it never claimed (PythonParser >> ___refuseStrayTypeComments___).

text is what follows the ``type:'' and its blanks, to the end of the line.
position and endPosition are its span in the source, endPosition one past the
last character, as an error located over it wants them.  ownLine is true when
nothing but blanks precede the comment on its line.
"
Class {
	#name : 'PythonTypeComment',
	#superclass : 'Object',
	#instVars : [
		'text',
		'line',
		'position',
		'endPosition',
		'ownLine',
		'nextToken',
		'claimed'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-instance creation' }
PythonTypeComment class >> text: aString line: aLine position: aPosition endPosition: anEnd ownLine: aBoolean nextIndex: anIndex [
	"nextIndex is where the token after the comment will be in the tokenizer's
	list; resolveNextTokenIn: turns it into that token once there is one."

	^ self basicNew
		___text: aString line: aLine position: aPosition endPosition: anEnd
			ownLine: aBoolean nextIndex: anIndex

]

{ #category : 'Grail-private' }
PythonTypeComment >> ___text: aString line: aLine position: aPosition endPosition: anEnd ownLine: aBoolean nextIndex: anIndex [

	text := aString.
	line := aLine.
	position := aPosition.
	endPosition := anEnd.
	ownLine := aBoolean.
	nextToken := anIndex.
	claimed := false

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> claim [
	"Some grammar position has accepted this comment."

	claimed := true

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> endPosition [

	^ endPosition

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> isClaimed [

	^ claimed

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> isOwnLine [

	^ ownLine

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> line [

	^ line

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> nextToken [

	^ nextToken

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> position [

	^ position

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> resolveNextTokenIn: aTokenList [
	"The token after this comment, now that aTokenList holds it.  A comment on
	a line of its own is followed by the NEWLINE Grail's tokenizer emits for
	that line, and by one more for each further comment line, where CPython's
	lexer emits at most one; none of them is a token CPython's grammar sees
	between the comment and what follows, so the first token that is not a
	NEWLINE is the one the comment precedes -- the INDENT of a def's body, for
	the comment that types the def."

	| index |
	index := nextToken.
	ownLine ifTrue: [
		[(aTokenList at: index) type == #NEWLINE] whileTrue: [index := index + 1]].
	nextToken := aTokenList at: index

]

{ #category : 'Grail-accessing' }
PythonTypeComment >> text [

	^ text

]
