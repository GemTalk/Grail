"A recursive descent parser for Python source code.

Takes a Python source string and produces an AST (Abstract Syntax Tree)
composed of the existing AST node classes (ModuleAst, ExprAst, BinOpAst, etc.).

Usage:
  PythonParser parse: 'x = 1 + 2'
  => returns a ModuleAst

Hierarchy:
Object
  PythonParser(source tokens position)

"
Class {
	#name : 'PythonParser',
	#superclass : 'Object',
	#instVars : [
		'source',
		'tokens',
		'position',
		'variableStack',
		'classNesting',
		'writeStack',
		'blockingStack',
		'nonlocalStack',
		'globalStack',
		'inCompTarget',
		'underscoreDefCount',
		'underscoreCurrentName',
		'underscoreScopeStack',
		'readStack',
		'walrusAllowed',
		'headWalrus',
		'walrusReadPast',
		'walrusRefusalReads',
		'mangleClassStack',
		'blockHeader',
		'barryAsFlufl',
		'evalInput',
		'funcTypeInput',
		'tabErrorPosition',
		'futureImports',
		'hasDeclarations',
		'expressionHead',
		'expressionHeadNode',
		'openExpressions',
		'specFieldStarts',
		'fstringNesting',
		'endsAtSpecColon',
		'lastCompoundStmt',
		'lastTypeParamScope',
		'numberRefusal',
		'unclosedBrackets',
		'defersUnclosedBracket',
		'tokenizerError',
		'sourceTokens',
		'furthestRead',
		'expressionHeadNamed',
		'primaryEnd',
		'emptySubscripts',
		'singleInput',
		'typeComments',
		'typeIgnores',
		'typeCommentCursor',
		'futureAnnotations',
		'unevaluatedAnnotationDepth',
		'childFreeStack',
		'bareNotIndex',
		'casePatterns',
		'typeNameToken',
		'expressionStarts',
		'memoizedStarts',
		'memoizedOperand',
		'starErrors',
		'targetsStart',
		'laterErrors'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-parsing' }
PythonParser class >> ___byteOffsetOf___: anOffset onLine: aLineno in: aSource [
	"CPython's column for the 1-based character offset anOffset of line aLineno
	of aSource: 1-based too, and in UTF-8 bytes.  A column past the line's end
	counts one byte each, and one that is no column (0, -1) stands."

	| start end before |
	anOffset < 2 ifTrue: [^ anOffset].
	start := self ___indexIn___: aSource line: aLineno offset: 1.
	end := start + anOffset - 2.
	before := start > aSource size
		ifTrue: ['']
		ifFalse: [aSource copyFrom: start to: (end min: aSource size)].
	^ before encodeAsUTF8 size + (anOffset - 1 - before size) + 1

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___charactersIn___: aLineText beforeByte: aByteOffset [
	"CPython's _PyPegen_byte_offset_to_character_offset: how many characters
	the first aByteOffset UTF-8 bytes of aLineText hold, one cut in two
	counted whole.  It reads one byte past the line's end at most."

	| bytes chars |
	aByteOffset < 1 ifTrue: [^ aByteOffset].
	bytes := aByteOffset.
	chars := 0.
	[bytes > 0 and: [chars < aLineText size]] whileTrue: [ | code |
		chars := chars + 1.
		code := (aLineText at: chars) codePoint.
		bytes := bytes - (code < 16r80 ifTrue: [1] ifFalse: [
			code < 16r800 ifTrue: [2] ifFalse: [code < 16r10000 ifTrue: [3] ifFalse: [4]]])].
	^ bytes > 0 ifTrue: [chars + 1] ifFalse: [chars]

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___endOfInputLocationIn___: aSource offset: anOffset endOffset: anEndOffset [
	"The (filename, lineno, offset, text, end_lineno, end_offset) of an error
	at a token the END of aSource supplies, not its text: the NEWLINE ending
	eval or single input that has no newline of its own, or the ENDMARKER.
	CPython's tokenizer gives such a token no column (col_offset -1:
	Parser/pegen.c, initialize_token), so its line is the last one the
	tokenizer read -- a blank or comment line counts, and no input at all is
	line 0 -- and its text is that line as read, with its newline if it has
	one: ``exec('@d\n\n')'' is on line 2, '\n'.

	The offsets are not the token's but what the macro that raises the error
	makes of a column of -1, so the caller gives them (PythonParser >>
	___signalAtEndOfInput___:message:offset:endOffset:)."

	| lineNo text loc locTuple |
	(aSource isNil or: [aSource isEmpty])
		ifTrue: [lineNo := 0. text := '']
		ifFalse: [
			loc := self ___sourceLocationIn___: aSource at: aSource size.
			lineNo := loc @env0:at: 1.
			text := loc @env0:at: 3].
	locTuple := Array @env0:new: 6.
	locTuple @env0:at: 1 put: '<string>'.
	locTuple @env0:at: 2 put: lineNo.
	locTuple @env0:at: 3 put: anOffset.
	locTuple @env0:at: 4 put: text.
	locTuple @env0:at: 5 put: lineNo.
	locTuple @env0:at: 6 put: anEndOffset.
	^ locTuple

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___endOfLinePositionIn___: aSource at: aPosition [
	"The index one PAST the last character of the line containing aPosition.

	An unindent mismatch is reported at END OF LINE by CPython -- offset 10 for a
	nine-character line -- so the caret sits after the statement rather than on
	the whitespace that was wrong."

	| size pos |
	aSource isNil ifTrue: [^ aPosition].
	size := aSource size.
	pos := aPosition.
	(pos isKindOf: Integer) ifFalse: [^ aPosition].
	pos < 1 ifTrue: [pos := 1].
	[(pos <= size) and: [((aSource at: pos) == Character lf) not]]
		whileTrue: [pos := pos + 1].
	^ pos

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___execInputText___: aText evalInput: isEvalInput [
	"aText as CPython's tokenizer reads it: exec input, and a module's source,
	end in a newline whether or not they do (Parser/tokenizer/helpers.c,
	translate_newlines: ``if (exec_input && c != '\n' && c != '\0')''), and
	eval and single input are read as given.  The newline is real text: a
	SyntaxError's text is the line it is on, so one on the last line of
	``exec('a b')'' reads 'a b\n' -- test_eof test_line_continuation_EOF,
	``'(' was never closed'', ``unexpected indent'' -- where Grail answered
	'a b'.

	Single input is marked by compile() for its parse, as the filename is
	(#'GrailSingleInput'), because it reaches the parser as a module parse."

	(isEvalInput == true
		or: [(SessionTemps current at: #'GrailSingleInput' otherwise: false) == true])
			ifTrue: [^ aText].
	(aText isEmpty or: [aText last == Character lf]) ifTrue: [^ aText].
	^ aText , (String with: Character lf)

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___fillSyntaxErrorLocation___: anError source: aSource at: aPosition [
	"Give a location-less SyntaxError one, from a position in the source.

	WHY AT A BOUNDARY AND NOT AT THE RAISE SITES.  There are 42 of them across
	PythonParser, PythonTokenizer and AbstractNode, and they raise with
	``SyntaxError signal:'' -- a Smalltalk signal that carries a messageText and
	no Python location, which is why compile() and exec() answered a bare
	``SyntaxError: invalid syntax'' with no source block for a caret to sit
	under.  Several of those sites have no token in scope at all (''Unknown
	operator'', ''Expected comparison operator''), so there is no position to
	pass even if every one were rewritten.  Filling it in where the parse is
	entered covers all of them, including the ones that could not have been
	fixed individually.

	IDEMPOTENT, and that is what makes it safe to layer over the sites that DO
	report a location: ___syntaxError___:at: builds its own, and a present
	lineno is left alone.  So a site can be given a precise location
	later without this having to change.

	end_lineno / end_offset are set, not left nil, and the reason is the
	renderer: with end_lineno unset a caret line underlines to the END of the
	line, which is right for a hand-built SyntaxError and wrong for a parse
	error -- CPython reports end_offset = offset + 1 for these and draws exactly
	one caret."

	| loc |
	anError isNil ifTrue: [^ anError].
	"A location already present wins; only an absent one is filled."
	[(anError @env0:dynamicInstVarAt: #'lineno') isNil ifFalse: [^ anError]]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	loc := self ___sourceLocationIn___: aSource at: aPosition.
	loc isNil ifTrue: [^ anError].
	[anError @env0:dynamicInstVarAt: #'filename' put: '<string>'.
	 anError @env0:dynamicInstVarAt: #'lineno' put: (loc @env0:at: 1).
	 anError @env0:dynamicInstVarAt: #'offset' put: (loc @env0:at: 2).
	 anError @env0:dynamicInstVarAt: #'text' put: (loc @env0:at: 3).
	 anError @env0:dynamicInstVarAt: #'end_lineno' put: (loc @env0:at: 1).
	 anError @env0:dynamicInstVarAt: #'end_offset' put: ((loc @env0:at: 2) + 1)]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ anError

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___futureFeatures___ [
	"The names a future statement may import (Include/cpython/compile.h:37-46)."

	^ #(#'nested_scopes' #'generators' #'division' #'absolute_import'
		#'with_statement' #'print_function' #'unicode_literals'
		#'barry_as_FLUFL' #'generator_stop' #'annotations')

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___indexIn___: aSource line: aLine offset: anOffset [
	"The 1-based character index of 1-based line aLine and offset anOffset in
	aSource -- the inverse of ___sourceLocationIn___:at:."

	| line lineStart |
	line := 1.
	lineStart := 1.
	[line < aLine and: [lineStart <= aSource size]] whileTrue: [
		(aSource at: lineStart) == Character lf ifTrue: [line := line + 1].
		lineStart := lineStart + 1].
	^ lineStart + anOffset - 1

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___lineStartPositionIn___: aSource at: aPosition [
	"The index of the FIRST character of the line containing aPosition.

	CPython reports ``unexpected indent'' at column 1, not at the column the
	indent reached -- and the column is load-bearing, because column 1 on an
	indented line makes the renderer's colno negative and so suppresses the
	caret line, which is the three-line render CPython produces."

	| size pos |
	aSource isNil ifTrue: [^ aPosition].
	(aPosition isKindOf: Integer) ifFalse: [^ aPosition].
	size := aSource size.
	pos := aPosition.
	pos > size ifTrue: [pos := size].
	pos < 1 ifTrue: [^ 1].
	[(pos > 1) and: [((aSource at: pos - 1) == Character lf) not]]
		whileTrue: [pos := pos - 1].
	^ pos

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___locationIn___: aSource from: aStart to: anEnd [
	"The (filename, lineno, offset, text, end_lineno, end_offset) of an error
	from the 1-based source index aStart to the EXCLUSIVE index anEnd, as
	___signal___:message:in:from:to: describes them, or nil when aStart is in
	no line of aSource."

	| loc endLoc locTuple endLine endOffset |
	loc := self ___sourceLocationIn___: aSource at: aStart.
	loc isNil ifTrue: [^ nil].
	anEnd isNil
		ifTrue: [endLine := loc @env0:at: 1. endOffset := loc @env0:at: 2]
		ifFalse: [
			"A range ending just past a NEWLINE ends on the newline's own line,
			one column after it -- CPython's NEWLINE token is one character
			wide.  Past the end of the source (the implicit newline at end of
			input) it counts on from the last column."
			(anEnd > (aSource size + 1))
				ifTrue: [
					endLoc := self ___sourceLocationIn___: aSource at: aSource size + 1.
					endLine := endLoc @env0:at: 1.
					endOffset := (endLoc @env0:at: 2) + (anEnd - aSource size - 1)]
				ifFalse: [
					((anEnd > 1) and: [(anEnd - 1) >= aStart
						and: [(aSource at: anEnd - 1) == Character lf]])
						ifTrue: [
							endLoc := self ___sourceLocationIn___: aSource at: anEnd - 1.
							endLine := endLoc @env0:at: 1.
							endOffset := (endLoc @env0:at: 2) + 1]
						ifFalse: [
							endLoc := self ___sourceLocationIn___: aSource at: anEnd.
							endLoc isNil
								ifTrue: [endLine := loc @env0:at: 1. endOffset := (loc @env0:at: 2) + 1]
								ifFalse: [endLine := endLoc @env0:at: 1. endOffset := endLoc @env0:at: 2]]]].
	locTuple := Array @env0:new: 6.
	locTuple @env0:at: 1 put: '<string>'.
	locTuple @env0:at: 2 put: (loc @env0:at: 1).
	locTuple @env0:at: 3 put: (loc @env0:at: 2).
	locTuple @env0:at: 4 put: (loc @env0:at: 3).
	locTuple @env0:at: 5 put: endLine.
	locTuple @env0:at: 6 put: endOffset.
	^ locTuple

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___locationIn___: aSource from: aStart upToTheEndOf: aLast [
	"The location, as ___locationIn___:from:to: answers one, of CPython's
	RAISE_SYNTAX_ERROR_STARTING_FROM: from aStart to where the tokenizer
	stands, after the token whose last character is at aLast."

	| loc endLoc |
	aLast > aSource size ifTrue: [^ self ___locationIn___: aSource from: aStart to: aLast].
	loc := self ___locationIn___: aSource from: aStart to: nil.
	endLoc := self ___sourceLocationIn___: aSource at: aLast.
	(loc isNil or: [endLoc isNil]) ifTrue: [^ loc].
	loc @env0:at: 5 put: (endLoc @env0:at: 1).
	loc @env0:at: 6 put: (endLoc @env0:at: 2).
	^ loc

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___parse___: aString with: parser [
	"aString parsed by parser, already told what kind of input it reads
	(parse:evalInput:, parseFuncTypeInput:): the module, or the SyntaxError
	located as parse:evalInput: describes."

	| given text fresh |
	given := PythonTokenizer translateNewlines: aString.
	fresh := parser copy.
	text := self ___execInputText___: given
		evalInput: (parser ___parsingEvalInput___ or: [parser ___parsingFuncTypeInput___]).
	^ [ | module |
		"A bracket the source leaves open is reported when CPython's parser
		would meet it, not before every parse error (___unclosedBracketPrecedes___:).
		Raised from in here, it is located and given its metadata below, as
		every other error is."
		module := [parser ___defersUnclosedBracket___: true; source: text; parseModule]
			on: SyntaxError
			do: [:ex |
				(parser ___tokenizerErrorPrecedes___: ex)
					ifTrue: [parser ___signalTokenizerError___].
				(parser ___unclosedBracketPrecedes___: ex)
					ifTrue: [parser ___signalUnclosedBracket___].
				parser ___signalLegacyOperandBefore___: ex.
				parser ___signalTypeAliasHintBefore___: ex.
				ex pass].
		module source: given.
		parser ___signalTokenizerError___.
		parser ___signalPendingTabError___.
		parser ___checkFutureImportsIn___: module.
		module]
		on: SyntaxError
		do: [:ex |
			(parser ___tabErrorPrecedes___: ex) ifTrue: [parser ___signalPendingTabError___].
			(parser ___numberRefusalPrecedes___: ex) ifTrue: [parser ___signalNumberRefusal___].
			self ___fillSyntaxErrorLocation___: ex
				source: text
				at: parser ___currentSourcePosition___.
			parser ___noteTextReadFor___: ex with: fresh.
			[ex dynamicInstVarAt: #'_metadata' put: parser ___syntaxErrorMetadata___]
				on: Error do: [:metadataError | metadataError return: nil].
			ex pass]

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___signal___: aClass message: aMessage in: aSource from: aStart to: anEnd [
	"Raise aClass located as CPython locates its parser errors: from the 1-based
	source index aStart to the EXCLUSIVE index anEnd, as lineno / offset /
	end_lineno / end_offset, all 1-based and in characters.  An anEnd of nil
	means a point (end_offset = offset, the shape CPython's tokenizer gives).

	Every located error the parser raises goes through here, so a position is
	worked out in one place: against the RAW line, leading indentation and
	non-ASCII characters included, which is what 3.14.8's gh-156894 fixed in
	CPython for errors that cover a range."

	^ self
		___signal___: aClass
		message: aMessage
		located: (self ___locationIn___: aSource from: aStart to: anEnd)

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___signal___: aClass message: aMessage in: aSource from: aStart upToTheEndOf: aLast [
	"Raise aClass from aStart to where CPython's tokenizer stands
	(___locationIn___:from:upToTheEndOf:).  The column there is the last
	character's own, in bytes, not the one after it (#'___endByte___')."

	| location line endByte |
	location := self ___locationIn___: aSource from: aStart upToTheEndOf: aLast.
	location ifNotNil: [
		line := location @env0:at: 5.
		endByte := (self ___byteOffsetOf___: (location @env0:at: 6) + 1 onLine: line in: aSource) - 1].
	^ [self ___signal___: aClass message: aMessage located: location]
		on: SyntaxError
		do: [:ex |
			ex dynamicInstVarAt: #'___endByte___' put: endByte.
			ex pass]

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___signal___: aClass message: aMessage located: aLocation [
	"Raise aClass at aLocation, as ___locationIn___:from:to: answers one, or
	with no location at all when it is nil."

	aLocation isNil ifTrue: [^ aClass signal: aMessage].
	^ aClass @env1:___signalNew___:
		(Array @env0:with: aMessage with: (tuple @env0:withAll: aLocation))
		kw: nil

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___signalLexical___: aClass message: aMessage in: aSource from: aStart to: anEnd [
	"___signal___:message:in:from:to: for an error CPython's LEXER reports,
	whose text is the line it is on WITHOUT its newline
	(Parser/lexer/lexer.c, _syntaxerror_range: strcspn(tok->line_start,
	'\n')): an unterminated string, an invalid character or literal, a
	bracket closed by the wrong one or by none, an f-string's own errors.
	The parser's errors, and the lexer's line continuation and unindent,
	which it hands the parser to report, keep the newline.  Grail kept it
	for all of them (test_fstring test_not_closing_quotes)."

	| location |
	location := self ___locationIn___: aSource from: aStart to: anEnd.
	location ifNotNil: [location @env0:at: 4 put: (self ___withoutNewline___: (location @env0:at: 4))].
	^ self ___signal___: aClass message: aMessage located: location

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___signalLocated___: aClass message: aMessage in: aSource at: aPosition endOffset: anEndOffset [
	"Raise aClass with a full Python location derived from a source position.

	aClass, not always SyntaxError, because an indentation problem is an
	IndentationError in CPython and the class is observable: test_bad_indentation
	asks for IndentationError specifically, and ``except IndentationError'' is a
	thing people write.

	anEndOffset is passed through LITERALLY rather than derived, because CPython
	uses it as a signal and not only as a span.  -1 means ``draw one caret'' for an
	unindent mismatch; 0 means the same for an unclosed bracket.  Both look like
	mistakes in the data and are what CPython reports; the renderer normalises
	them to offset + 1."

	^ self ___signalLocated___: aClass message: aMessage in: aSource at: aPosition
		endOffset: anEndOffset withoutNewline: false

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___signalLocated___: aClass message: aMessage in: aSource at: aPosition endOffset: anEndOffset withoutNewline: aBoolean [
	"___signalLocated___:message:in:at:endOffset:, with the line's text cut at
	its newline when aBoolean is true."

	| loc locTuple |
	loc := self ___sourceLocationIn___: aSource at: aPosition.
	loc isNil ifTrue: [^ aClass signal: aMessage].
	locTuple := Array @env0:new: 6.
	locTuple @env0:at: 1 put: '<string>'.
	locTuple @env0:at: 2 put: (loc @env0:at: 1).
	locTuple @env0:at: 3 put: (loc @env0:at: 2).
	locTuple @env0:at: 4 put: (aBoolean
		ifTrue: [self ___withoutNewline___: (loc @env0:at: 3)]
		ifFalse: [loc @env0:at: 3]).
	locTuple @env0:at: 5 put: (loc @env0:at: 1).
	locTuple @env0:at: 6 put: anEndOffset.
	^ aClass @env1:___signalNew___:
		(Array @env0:with: aMessage with: (tuple @env0:withAll: locTuple))
		kw: nil

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___signalUnclosedBracket___: aChar in: aSource at: aPosition [
	"CPython's message and CPython's location for a bracket that is never closed.

	Class-side and on the PARSER rather than the tokenizer because the location
	machinery lives here (___sourceLocationIn___:at:), and the tokenizer is filed
	after this class, so the send is a backward reference.

	end_offset is 0, which looks like a mistake and is exactly what CPython
	reports.  The renderer turns an end_offset that is 0 into offset + 1, so it
	draws one caret -- under the bracket.

	The text is the bracket's line without its newline when anything follows
	that line in the source, even a blank line or a comment: CPython's
	tokenizer has moved past the line by then, and takes the text from its
	own buffer, cut at the newline.  So ``y = (\nz\n'' has text 'y = ('.  On
	the source's last line the text is the line as usual, with its newline
	(#3347)."

	| index |
	index := aPosition.
	(aSource isNil or: [(index isKindOf: Integer) not]) ifFalse: [
		index := index max: 1.
		[index <= aSource size and: [(aSource at: index) ~~ Character lf]]
			whileTrue: [index := index + 1]].
	^ self ___signalLocated___: SyntaxError
		message: (String with: $') , aChar asString , (String with: $') , ' was never closed'
		in: aSource at: aPosition endOffset: 0
		withoutNewline: ((index isKindOf: Integer) and: [aSource notNil and: [index < aSource size]])

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___sourceLocationIn___: aSource at: aPosition [
	"{ lineno . offset . lineText } for a 1-based character index into aSource,
	or nil if it cannot be computed.

	CPython's shape, measured rather than assumed: lineno and offset are both
	1-BASED, offset counts from the start of the line against the RAW line
	(leading indentation included), and text is the line WITH its trailing
	newline.  For ``    return x!'' CPython reports offset 13 -- the ``!'' at
	column 13 of the indented line, not column 9 of the stripped one.

	The first site to report a location gave the raw source INDEX as the offset,
	with a comment that a real column ``would need a line-start table''.  This is
	that table, computed on demand: a syntax error is raised at most once per
	parse, so one scan of the source costs nothing worth optimising, and nothing
	needs to be maintained as the parser advances.

	A position one past the end is legal and common -- it is how CPython points
	at end-of-line for a statement that ran out of tokens (``x = 5 | 4 |''
	reports offset 12 against an 11-character line)."

	| pos size lineNo lineStart lineEnd |
	aSource isNil ifTrue: [^ nil].
	aPosition isNil ifTrue: [^ nil].
	(aPosition isKindOf: Integer) ifFalse: [^ nil].
	size := aSource size.
	pos := aPosition.
	pos < 1 ifTrue: [pos := 1].
	pos > (size + 1) ifTrue: [pos := size + 1].
	lineNo := 1.
	lineStart := 1.
	1 to: pos - 1 do: [:i |
		((aSource at: i) == Character lf) ifTrue: [
			lineNo := lineNo + 1.
			lineStart := i + 1]].
	lineEnd := lineStart.
	[(lineEnd <= size) and: [((aSource at: lineEnd) == Character lf) not]]
		whileTrue: [lineEnd := lineEnd + 1].
	^ Array @env0:with: lineNo
		with: pos - lineStart + 1
		with: (aSource copyFrom: lineStart to: (lineEnd min: size))

]

{ #category : 'Grail-parsing' }
PythonParser class >> ___withoutNewline___: aLineText [
	"aLineText without the newline that ends it, if it has one."

	(aLineText notNil and: [aLineText notEmpty and: [aLineText last == Character lf]])
		ifFalse: [^ aLineText].
	^ aLineText copyFrom: 1 to: aLineText size - 1

]

{ #category : 'Grail-parsing' }
PythonParser class >> integerFrom: digits radix: radix [
	"Convert digits (no prefix, no underscores) to an Integer in radix.
	Hand-rolled instead of ('16r' , digits) asInteger because a host
	extent (e.g. a GLASS image) may override CharacterCollection>>
	asInteger with Squeak semantics — 'first run of decimal digits in
	the string' — which returns the RADIX (16) for '16r3F'.  Pure
	codePoint arithmetic depends on no overridable String/Number
	protocol.  Used for 0x/0o/0b literals, \x and \u string escapes,
	and html's &#x...; entities."

	| value |
	value := 0.
	digits do: [:c |
		| cp dv |
		cp := c codePoint.
		dv := (cp >= 48 and: [cp <= 57]) ifTrue: [cp - 48] ifFalse: [
			(cp >= 65 and: [cp <= 90]) ifTrue: [cp - 55] ifFalse: [
			(cp >= 97 and: [cp <= 122]) ifTrue: [cp - 87] ifFalse: [-1]]].
		(dv < 0 or: [dv >= radix]) ifTrue: [
			SyntaxError signal: 'invalid digit ' , c asString , ' for radix ' , radix printString].
		value := value * radix + dv].
	^ value

]

{ #category : 'Grail-constants' }
PythonParser class >> maximumFieldNesting [

	"The format-spec level at which a replacement field is refused with
	f-string: expressions nested too deeply -- CPython's MAX_EXPR_NESTING
	(Parser/lexer/state.h:46), checked in Parser/lexer/lexer.c:1373 and 1484.
	So the three levels of f'{1:{2:{3}}}' are accepted and a fourth is not."

	^ 3

]

{ #category : 'Grail-constants' }
PythonParser class >> maximumFStringNesting [

	"How deep f-strings and t-strings may nest, one inside another's field:
	CPython's MAXFSTRINGLEVEL (Parser/lexer/state.h), checked in
	Parser/lexer/lexer.c when a string opens.  149 levels parse; the 150th is
	``too many nested f-strings or t-strings''."

	^ 150

]

{ #category : 'Grail-parsing' }
PythonParser class >> parse: aString [
	"Parse Python source into a ModuleAst.

	The handler is what gives a SyntaxError its location.  ``source:'' TOKENIZES,
	so a tokenizer error is raised inside this same protected block and gets the
	same treatment; both are enriched from wherever the failure was looking.
	``pass'' re-signals the very same exception object, so a Python ``except
	SyntaxError as e'' sees the instance the parser raised, now with its fields
	filled in."

	^ self parse: aString evalInput: false

]

{ #category : 'Grail-parsing' }
PythonParser class >> parse: aString evalInput: isEvalInput [
	"parse:, by CPython's eval rule when isEvalInput is true (parseEvalInput:).

	A TabError the tokenizer noted (PythonTokenizer >> handleIndentation:) is
	raised HERE, in the order CPython's lazy tokenizer would meet it: an error
	the parser finds before that line stands, and anything else -- an error at
	or after it, or a parse that succeeds -- is the TabError.

	A refused number (___numberOf___:) is the error whatever the parser said
	after it, as CPython's parser stops at one.  Grail's tries a parse here and
	there only to word another error, and drops what it raised: ``print N'' was
	a missing parenthesis.

	The source is read with universal newlines, as the tokenizer reads it, so
	that an error is located in the text its tokens' positions count
	(PythonParser >> source:), and exec input with the newline CPython ends it
	in (___execInputText___:evalInput:).  The module still records the text it
	was given: the newline is how the input is read, not part of it.

	Single input, which compile() marks for its parse (#'GrailSingleInput'),
	is parsed by CPython's interactive rule (___parseSingleInput___).  The
	parser takes the mark here, once, as it takes the eval rule: an inner
	parser (an f-string's) is made another way and never sees it."

	| parser |
	parser := self basicNew.
	parser ___evalInput___: isEvalInput.
	parser ___singleInput___: (isEvalInput ~~ true
		and: [(SessionTemps current at: #'GrailSingleInput' otherwise: false) == true]).
	^ self ___parse___: aString with: parser

]

{ #category : 'Grail-parsing' }
PythonParser class >> parseEvalInput: aString [
	"Parse eval() input or compile(..., 'eval') source by CPython's eval rule,
	``eval: expressions NEWLINE* ENDMARKER'' (___parseEvalInput___), into a
	ModuleAst whose body is the one expression.  The rule is this parser's
	own, so it reaches neither an inner parser (an f-string's) nor a parse
	made while a handler for this one's SyntaxError runs (ModuleAst class >>
	parseSource:allowTopLevelAwait:evalInput:)."

	^ self parse: aString evalInput: true

]

{ #category : 'Grail-parsing' }
PythonParser class >> parseFuncTypeInput: aString [
	"Parse compile(..., 'func_type', PyCF_ONLY_AST) source by CPython's
	func_type rule, ``'(' [type_expressions] ')' '->' expression NEWLINE*
	ENDMARKER'' (___parseFuncTypeInput___), into a ModuleAst whose body is
	the one FunctionTypeAst.  Like eval input, it is read without the
	newline CPython adds to exec input."

	^ self ___parse___: aString with: (self basicNew ___funcTypeInput___: true; yourself)

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___addHeaderToken: anIndex renaming: aDictionary reading: aName as: anOuterName into: out [
	"___addToken:renaming:into: for a token of a generic class's bases and
	keywords, where a READ of the class's own name aName is spelled anOuterName
	instead, when that is not nil (___rewriteTypeParamStatement___).  Only a
	read: an attribute after a dot and a keyword's name before its ``='' are
	not the class's name."

	| token |
	token := tokens at: anIndex.
	(anOuterName notNil and: [token isName and: [token value asString = aName
		and: [(anIndex > 1 and: [(tokens at: anIndex - 1) isOp: '.']) not
		and: [(anIndex < tokens size and: [(tokens at: anIndex + 1) isOp: '=']) not]]]])
			ifTrue: [^ self ___synth: anOuterName like: token into: out].
	self ___addToken: anIndex renaming: aDictionary into: out

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___addToken: anIndex renaming: aDictionary into: out [
	"Append the token at anIndex -- or, for a NAME aDictionary renames, its new
	spelling, placed where the token was."

	| token |
	token := tokens at: anIndex.
	(token isName and: [aDictionary includesKey: token value asString])
		ifTrue: [self ___synth: (aDictionary at: token value asString) like: token into: out]
		ifFalse: [out add: token]

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___anExpressionParsesAt___: anIndex [
	"Does any run of tokens from anIndex parse as an expression?  A PEG rule
	takes a prefix, so ``b +'' does, as ``b'', and ``(1 +) b'' does not.  An
	expression that is no lambda parses when its first atom does, after the
	``not'', the signs and the ``await'' before it, whatever follows; and a
	lambda when its parameters and its body do.  A lookahead only."

	| index body |
	((tokens at: anIndex) isKeyword: 'lambda') ifTrue: [
		body := self ___lookAheadAt___: anIndex + 1 do: [
			[(self atOp: ':') ifFalse: [self parseFunctionParametersUntil: ':'].
			 self expect: #OP value: ':'.
			 position]
				on: SyntaxError, Error do: [:ex | ex return: nil]].
		^ body notNil and: [self ___anExpressionParsesAt___: body]].
	index := anIndex.
	[(tokens at: index) isKeyword: 'not'] whileTrue: [index := index + 1].
	[#('-' '+' '~') anySatisfy: [:each | (tokens at: index) isOp: each]]
		whileTrue: [index := index + 1].
	((tokens at: index) isKeyword: 'await') ifTrue: [index := index + 1].
	^ self ___lookAheadAt___: index do: [
		[self parseAtom. true] on: SyntaxError, Error do: [:ex | ex return: false]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___argumentsReadComprehensionAt___: anIndex [
	"Does CPython's error pass read to the end of the input from the ``for''
	or ``async'' at anIndex, where the first pass failed after an argument
	directly in a call's or a class's argument list?  invalid_arguments parses
	the arguments, then a comprehension's clauses after them (``a=args
	b=for_if_clauses'', ``a=NAME '=' expression for_if_clauses''), and
	primary genexp a starred argument's (invalid_comprehension): ``f(**a
	for'', ``class C(x=b for'', ``f(*b for''.  A tuple, a with's items and a
	def's parameters read none (``(a, b for'')."

	(anIndex <= tokens size
		and: [((tokens at: anIndex) isKeyword: 'for')
			or: [(tokens at: anIndex) isKeyword: 'async']]) ifFalse: [^ false].
	(self ___isDirectlyInArgumentsAt___: anIndex) ifFalse: [^ false].
	^ self ___comprehensionClausesReadToTheEndAt___: anIndex

]

{ #category : 'Grail-parsing' }
PythonParser >> ___atCompoundStatement___ [
	"Whether the statement at the parse position is a compound one: the
	dispatch parseStatement makes, asked before it parses rather than after,
	because the single-input checks (___parseSingleInput___) differ for the two
	and a compound statement whose body is on its header line ends at a NEWLINE
	exactly as a simple one does."

	| tok |
	tok := self peek.
	tok isNil ifTrue: [^ false].
	(#('if' 'while' 'for' 'def' 'class' 'try' 'with' 'async')
		anySatisfy: [:each | tok isKeyword: each]) ifTrue: [^ true].
	(tok isOp: '@') ifTrue: [^ true].
	^ self atMatchStatement

]

{ #category : 'Grail-parsing' }
PythonParser >> ___atComprehensionClause___ [
	"Does a ``for'' or an ``async for'' clause open at the cursor?"

	^ (self atKeyword: 'for') or: [self atKeyword: 'async']

]

{ #category : 'Grail-parsing' }
PythonParser >> ___atEvalInputEnd___ [
	"Whether eval input has nothing left but newlines and its end marker.  A
	NEWLINE can only trail it -- inside brackets the tokenizer emits none --
	so ``1,'' ends at the comma rather than parsing the NEWLINE after it."

	^ self peek isNil or: [self peek isEndMarker or: [self peek isNewline]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___atFieldEnd___ [
	"At the ``)'' that closes the source of a field with a bare lambda, which
	Grail wrote: CPython has the field's ``!'', ``:'' or ``}'' there."

	^ endsAtSpecColon == true and: [self peek position = source size]

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___atWithTargetEnd___ [
	"Whether a with item's target may end here: CPython's with_item ends it
	with the lookahead &(',' | ')' | ':')."

	^ (self atOp: ',') or: [(self atOp: ')') or: [self atOp: ':']]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___balancedJoinOf: pieces from: startTok [
	"The pieces of an f-string joined by ``+'', as a BALANCED tree: the same
	additions in the same left-to-right order, but log2(n) deep where a left
	fold is n deep.  Every pass over the tree -- validation, both codegen arms
	-- recurses through it, and test_fstring's test_many_expressions joins 256
	f-strings of 255 fields: some 130,000 pieces, which a left fold turned into
	a RecursionError."

	| middle |
	pieces size = 1 ifTrue: [^ pieces first].
	middle := pieces size // 2.
	^ BinOpAst new
		left: (self ___balancedJoinOf: (pieces copyFrom: 1 to: middle) from: startTok);
		op: (AddAst new from: startTok to: startTok; yourself);
		right: (self ___balancedJoinOf: (pieces copyFrom: middle + 1 to: pieces size) from: startTok);
		from: startTok to: self lastToken;
		___beAnFStringJoin___;
		yourself

]

{ #category : 'Grail-parsing' }
PythonParser >> ___beginsExpressionWithName___: anIndex [
	"Is the token at anIndex a name that an expression CPython's error pass
	parses begins with, as invalid_legacy_expression's name does: at the
	start of a statement, or where an expression is due
	(___expressionIsDueAt___:)?"

	| prev |
	(tokens at: anIndex) isName ifFalse: [^ false].
	anIndex = 1 ifTrue: [^ true].
	prev := tokens at: anIndex - 1.
	(#(#NEWLINE #INDENT #DEDENT) includes: prev type) ifTrue: [^ true].
	(prev isOp: ';') ifTrue: [^ true].
	^ self ___expressionIsDueAt___: anIndex

]

{ #category : 'Grail-parsing' }
PythonParser >> ___bitwiseOrReadsToTheEndFrom___: anIndex [
	"Does the operand CPython's error pass parses from the token at anIndex as
	a bitwise_or, with the error rules on, read to the end of the input?  As
	what follows the ``='' in invalid_named_expression (``if x = 1 (''): no
	rule of its own parses the expression beside it, but one after a primary
	still reads past a ``{'' (___readsPastBraceAt___:, ``if x = 1 {'').  A
	``not'' or a ``lambda'' is no bitwise_or, and nothing is read past it
	(``(x = not b'', #3502)."

	| stop |
	stop := self ___endOfParseBy___: #parseBitwiseOr from: anIndex withErrorRules: true.
	furthestRead >= tokens size ifTrue: [^ true].
	^ stop notNil and: [self ___readsPastBraceAt___: stop]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___bodyRangeAfterColon___: colon [
	"{first. last. end} token indexes of the block a header's colon opens: an
	indented body, after however many NEWLINE tokens (a comment line is one),
	from its first statement to the token before its DEDENT, which is end; or
	a one-line body, through its NEWLINE, which is end.  nil when there is
	none."

	| indent dedent end |
	indent := colon + 1.
	[indent <= tokens size and: [(tokens at: indent) isNewline]]
		whileTrue: [indent := indent + 1].
	(indent > (colon + 1) and: [indent <= tokens size
		and: [(tokens at: indent) type == #INDENT]])
		ifTrue: [
			dedent := self ___indexOfMatchingDedent___: indent.
			dedent isNil ifTrue: [^ nil].
			^ Array with: indent + 1 with: dedent - 1 with: dedent].
	end := colon + 1.
	[end <= tokens size and: [(tokens at: end) isNewline not]] whileTrue: [end := end + 1].
	end > tokens size ifTrue: [^ nil].
	^ Array with: colon + 1 with: end with: end

]

{ #category : 'Grail-parsing' }
PythonParser >> ___bracketLevelAt___: anIndex [
	"How many brackets are open before token anIndex -- CPython's token level."

	| level |
	level := 0.
	1 to: anIndex - 1 do: [:index | | token |
		token := tokens at: index.
		token type == #OP ifTrue: [
			(#('(' '[' '{') includes: token value) ifTrue: [level := level + 1].
			(#(')' ']' '}') includes: token value) ifTrue: [level := level - 1]]].
	^ level

]

{ #category : 'Grail-parsing' }
PythonParser >> ___bracketOpensNameList___: anIndex [
	"Does the bracket at anIndex open a list of names or patterns rather than
	of expressions: a def's parameters or type parameters, a class's type
	parameters, an import's names, or any bracket in a case's patterns
	(___inCasePattern___:)?"

	(self ___inCasePattern___: anIndex) ifTrue: [^ true].
	(anIndex > 2 and: [(tokens at: anIndex - 2) isKeyword: 'def']) ifTrue: [^ true].
	(anIndex > 2 and: [((tokens at: anIndex) isOp: '[')
		and: [(tokens at: anIndex - 2) isKeyword: 'class']])
			ifTrue: [^ true].
	^ anIndex > 1 and: [(tokens at: anIndex - 1) isKeyword: 'import']

]

{ #category : 'Grail-parsing' }
PythonParser >> ___bracketStepAt___: anIndex [
	"What the token at anIndex adds to the bracket depth: 1 when it opens a
	bracket, -1 when it closes one, else 0."

	| tok |
	tok := tokens at: anIndex.
	(#('(' '[' '{') anySatisfy: [:k | tok isOp: k]) ifTrue: [^ 1].
	(#(')' ']' '}') anySatisfy: [:k | tok isOp: k]) ifTrue: [^ -1].
	^ 0

]

{ #category : 'Grail-target validation' }
PythonParser >> ___canBeAnnotated___: expr [
	"Can expr have an annotation?  CPython's assignment rule reads one only
	after a name, a parenthesized single target, an attribute or a
	subscript; the parentheses are gone from the tree."

	^ (expr isKindOf: NameAst) or: [(expr isKindOf: AttributeAst)
		or: [expr isKindOf: SubscriptAst]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___canStartExpression___: aTok [
	"Could an expression begin at aTok?  For the errors that depend on what
	follows: a missing comma, a statement where an expression was due."

	aTok isNil ifTrue: [^ false].
	(#(#NAME #NUMBER #STRING #FSTRING #BYTES #TSTRING) includes: aTok type) ifTrue: [^ true].
	(aTok type == #KEYWORD) ifTrue: [
		^ #('None' 'True' 'False' 'lambda' 'await' 'not') anySatisfy: [:k | aTok isKeyword: k]].
	(aTok type == #OP) ifTrue: [
		^ #('(' '[' '{' '-' '+' '~' '...') anySatisfy: [:k | aTok isOp: k]].
	^ false

]

{ #category : 'Grail-target validation' }
PythonParser >> ___checkAnnotationTarget___: expr [
	"CPython's invalid_assignment rules for an annotated target: only a name,
	an attribute or a subscript can be annotated."

	((expr isKindOf: TupleAst) and: [(self ___isParenthesizedTuple___: expr) not])
		ifTrue: [^ self ___syntaxError___: 'only single target (not tuple) can be annotated'
			node: expr elts first].
	((expr isKindOf: TupleAst) or: [expr isKindOf: ListAst]) ifTrue: [
		^ self ___syntaxError___: 'only single target (not ' , (self ___exprName___: expr)
			, ') can be annotated' node: expr].
	(self ___canBeAnnotated___: expr) ifFalse: [
		^ self ___syntaxError___: 'illegal target for annotation' node: expr]

]

{ #category : 'Grail-parsing - arguments' }
PythonParser >> ___checkArgumentsAfterGenerator___ [
	"The parser is at the comma after a generator expression that is a call's
	first argument.  Raise the error of its own that the arguments after the
	comma have, if any (parseCallArgList:)."

	self advance.
	[self parseCallArgList: true]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			ex return: nil]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkBareLambdaStar___ [
	"After a ``*'' among a lambda's parameters: CPython's
	invalid_lambda_star_etc, a bare one that no parameter follows, ``'*' (':' |
	',' (':' | '**'))''.  The error is at the last of those, where a def's is at
	the star."

	| last |
	last := position.
	((tokens at: last) isOp: ',') ifTrue: [last := last + 1].
	(((tokens at: last) isOp: ':') or: [last > position and: [(tokens at: last) isOp: '**']])
		ifTrue: [^ self ___syntaxError___: 'named arguments must follow bare *' at: (tokens at: last)]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___checkedFStringConversionIn___: aFieldText at: anIndex token: aTok fieldAt: aFieldStart [
	"The conversion the ``!'' at anIndex opens, checked as CPython checks it
	(Parser/action_helpers.c:966-987): a NAME written right after the ``!'',
	which is one of s, r and a, and then the field's ``:'' or ``}''.  Answer
	the index past that NAME.  Grail took the first letter alone, so
	``f'{3!ss}''' formatted with !s (test_fstring test_conversions)."

	| nameEnd next |
	nameEnd := PythonTokenizer ___identifierEndIn___: aFieldText from: anIndex + 1.
	nameEnd = (anIndex + 1) ifTrue: [
		^ self ___signalNoFStringConversionIn___: aFieldText at: anIndex token: aTok fieldAt: aFieldStart].
	(nameEnd = (anIndex + 2) and: ['sra' includesValue: (aFieldText at: anIndex + 1)]) ifFalse: [
		^ self
			___fstringError___: 'invalid conversion character ''' , (aFieldText copyFrom: anIndex + 1 to: nameEnd - 1)
				, ''': expected ''s'', ''r'', or ''a'''
			token: aTok fieldAt: aFieldStart from: anIndex + 1 to: nameEnd].
	next := PythonTokenizer ___indexAfterWhitespaceIn___: aFieldText from: nameEnd.
	(next > aFieldText size or: [':}' includesValue: (aFieldText at: next)]) ifFalse: [
		^ self ___fstringError___: 'expecting '':'' or ''}''' token: aTok fieldAt: aFieldStart index: next].
	^ nameEnd

]

{ #category : 'Grail-target validation' }
PythonParser >> ___checkEqualsAfterFirstTarget___: first [
	"The parser is at the ``='' after a statement's first assignment target, of
	a statement that fails.  CPython's error pass reads the target as named
	expressions, so its last element before an ``='' gets
	invalid_named_expression's error (___checkStrayEquals___:).  A comma
	before the ``='' ends the last one: ``x, = a or b = 1''."

	| last |
	last := ((first isKindOf: TupleAst) and: [(self ___isParenthesizedTuple___: first) not])
		ifTrue: [(self lastToken isOp: ',') ifTrue: [^ self]. first elts last]
		ifFalse: [first].
	self ___checkStrayEquals___: last

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkFeaturesOf___: aFutureImport [
	"future_check_features (Python/future.c:8-62): each name a future
	statement imports has to be a feature, and ``braces'' has an answer of its
	own.  Located at the name, ``as'' clause included."

	aFutureImport names do: [:alias |
		alias name == #'braces' ifTrue: [
			^ self ___syntaxError___: 'not a chance' node: alias].
		(PythonParser ___futureFeatures___ includes: alias name) ifFalse: [
			^ self ___syntaxError___: 'future feature ' , alias name , ' is not defined'
				node: alias]]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___checkFieldExpressionStart___: anExpressionText token: aTok field: aFieldStart index: anIndex [
	"CPython's refusal for a replacement field whose expression cannot start
	the way it does (invalid_replacement_field, Grammar/python.gram), raised
	before the field is parsed -- Grail parses it wrapped in parentheses, where
	it would fail with the parenthesis's own message: no expression starts with
	``**''."

	(anExpressionText beginsWith: '**') ifTrue: [
		^ self ___fstringError___: 'expecting a valid expression after ''{'''
			token: aTok fieldAt: aFieldStart from: anIndex to: anIndex + 2]

]

{ #category : 'Grail-target validation' }
PythonParser >> ___checkFirstAssignTarget___: first [
	"Raise CPython's SyntaxError for a statement's FIRST assignment target,
	which cannot be assigned to.  The parser is at the ``='' after it.

	The FIRST target is also what CPython's invalid_named_expression sees:
	when its last element is a bitwise_or followed by ``='' and a bitwise_or,
	the message names that element and adds ``here. Maybe you meant '=='
	instead of '='?'' -- or, for a plain name, suggests ``=='' or ``:=''.
	Not when another ``='' follows the right-hand side: that is a chained
	assignment, and it gets the plain message, as every later target does
	(setStoreCtx:)."

	| bad |
	self ___checkEqualsAfterFirstTarget___: first.
	bad := self ___invalidTarget___: first kind: #star.
	bad isNil ifFalse: [
		^ self ___syntaxError___: 'cannot assign to ' , (self ___exprName___: bad)
			node: bad]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkFutureImportsIn___: aModule [
	"CPython's two checks of future statements, made once the whole module has
	parsed, so that a syntax error anywhere in it is reported first.  The
	leading future statements' features come first (Python/future.c), then any
	``from __future__ import'' outside that block, at any depth, is misplaced
	(Python/symtable.c:1813-1829, check_import_from).  Grail compiled every one
	of them: an unknown feature, ``braces'' and a late import alike
	(test_exceptions testSyntaxErrorOffset, test_future).

	The late import is the symbol table's error, so an earlier one of its own,
	``await a'' at module level, is the one reported, and ast.parse answers
	the tree: it is noted for after the parse (___noteError___:from:to:by:)."

	| leading |
	leading := aModule ___leadingFutureImports___.
	leading do: [:statement | self ___checkFeaturesOf___: statement].
	futureImports do: [:statement |
		(leading includesIdentical: statement) ifFalse: [
			self ___noteError___: 'from __future__ imports must occur at the beginning of the file'
				from: statement to: statement by: #future.
			aModule laterErrors: laterErrors.
			^ self]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkImportTarget___ [
	"After ``as'': a name, ending the alias.  Anything else is CPython's
	invalid_dotted_as_name -- ``cannot use literal as import target'' -- when
	it is an expression, and invalid syntax when it is not."

	| tok nxt expr |
	tok := self peek.
	nxt := position + 1 <= tokens size ifTrue: [tokens at: position + 1] ifFalse: [nil].
	(tok notNil and: [tok type == #NAME and: [nxt isNil or: [(nxt isOp: ',')
		or: [(nxt isOp: ')') or: [(nxt isOp: ';') or: [nxt type == #NEWLINE
		or: [nxt type == #ENDMARKER]]]]]]]) ifTrue: [^ self].
	expr := [self parseExpression] on: SyntaxError do: [:ex | ex return: nil].
	expr isNil ifTrue: [^ self ___invalidSyntaxAt___: tok].
	^ self ___syntaxError___: 'cannot use ' , (self ___exprName___: expr) , ' as import target'
		node: expr

]

{ #category : 'Grail-validation' }
PythonParser >> ___checkNamedExprsIn___: node scopes: scopes [
	"PEP 572's restrictions on assignment expressions in a comprehension, by
	the walk CPython's symbol table makes (Python/symtable.c,
	symtable_handle_comprehension and symtable_handle_namedexpr), so the first
	error it meets is the one raised.

	scopes holds the scopes node is in, innermost last, each an Array:

	1. #comprehension, #class, or #function for any other;
	2. a comprehension's names, each with its flags (___noteName___:flag:scope:);
	3. whether a for-clause's target is being visited (ste_comp_iter_target);
	4. how many iterables of a comprehension node is in (ste_comp_iter_expr),
	   which a scope takes on from the one around it.

	A comprehension's outermost iterable is evaluated in the scope around it,
	and so are a lambda's defaults.  A walrus in a target is met while the
	target is: ``[a for (b := c)[1] in z]'' (#3725)."

	| scope inner |
	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self ___checkNamedExprsIn___: each scopes: scopes].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	scope := scopes last.
	(node isKindOf: NameAst) ifTrue: [
		^ self ___noteName___: node flag: ((node ctx isKindOf: LoadAst) ifTrue: [0] ifFalse: [2]) scope: scope].
	(node isKindOf: NamedExprAst) ifTrue: [
		(scope at: 4) > 0 ifTrue: [
			^ self ___noteError___:
				'assignment expression cannot be used in a comprehension iterable expression'
				from: node to: node by: #comprehension].
		((scope at: 1) == #comprehension and: [node target isKindOf: NameAst])
			ifTrue: [self ___checkNamedExprTarget___: node target scopes: scopes].
		self ___checkNamedExprsIn___: node value scopes: scopes.
		^ self ___checkNamedExprsIn___: node target scopes: scopes].
	(node isKindOf: LambdaAst) ifTrue: [
		self ___checkNamedExprsIn___: node args scopes: scopes.
		scopes addLast: { #function. nil. false. scope at: 4 }.
		self ___checkNamedExprsIn___: node body scopes: scopes.
		scopes removeLast.
		^ self].
	(self ___comprehensionGeneratorsOf___: node) ifNotNil: [:gens |
		scope at: 4 put: (scope at: 4) + 1.
		self ___checkNamedExprsIn___: gens first iter scopes: scopes.
		scope at: 4 put: (scope at: 4) - 1.
		inner := { #comprehension. KeyValueDictionary new. false. scope at: 4 }.
		scopes addLast: inner.
		gens doWithIndex: [:gen :index |
			inner at: 3 put: true.
			self ___checkNamedExprsIn___: gen target scopes: scopes.
			inner at: 3 put: false.
			index = 1 ifFalse: [
				inner at: 4 put: (inner at: 4) + 1.
				self ___checkNamedExprsIn___: gen iter scopes: scopes.
				inner at: 4 put: (inner at: 4) - 1].
			self ___checkNamedExprsIn___: gen ifs scopes: scopes].
		(node isKindOf: DictCompAst)
			ifTrue: [self ___checkNamedExprsIn___: { node value. node key } scopes: scopes]
			ifFalse: [self ___checkNamedExprsIn___: node elt scopes: scopes].
		scopes removeLast.
		^ self].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self ___checkNamedExprsIn___: (node instVarAt: i) scopes: scopes]]

]

{ #category : 'Grail-validation' }
PythonParser >> ___checkNamedExprTarget___: aName scopes: scopes [
	"An assignment expression in a comprehension binds aName in the nearest
	scope that is none.  Refuse it where a comprehension on the way iterates
	over that name, or that scope is a class body, and note the name as bound
	outside the comprehension it is written in
	(symtable_extend_namedexpr_scope)."

	scopes reverseDo: [:scope |
		(scope at: 1) == #comprehension ifFalse: [
			(scope at: 1) == #class ifTrue: [
				^ self ___noteError___:
					'assignment expression within a comprehension cannot be used in a class body'
					from: aName to: aName by: #comprehension].
			^ self ___noteName___: aName flag: 4 scope: scopes last].
		"Matched by the MANGLED id, which is what CPython binds, and reported in
		the WRITTEN spelling, which is what it quotes (NameAst >> writtenId)."
		(((scope at: 2) at: aName id otherwise: 0) bitAnd: 3) = 3 ifTrue: [
			^ self ___noteError___:
				'assignment expression cannot rebind comprehension iteration variable '''
					, aName writtenId asString , ''''
				from: aName to: aName by: #comprehension]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkStrayEquals___: anExpr [
	"An ``='' where a test ends: CPython's invalid_named_expression.  After a
	bare name it suggests ``=='' or ``:='', drawn over ``name = value''; after
	another expression, ``(name)'' among them, it says that expression cannot
	be assigned to here."

	| rhs |
	(self atOp: '=') ifFalse: [^ self].
	((self ___isBitwiseOrLevel___: anExpr)
		and: [(self ___startsWithExcludedAtom___: anExpr) not]) ifFalse: [^ self].
	rhs := self ___rhsAfterEqualsIsBitwiseOr___.
	rhs isNil ifTrue: [^ self].
	((anExpr isKindOf: NameAst) and: [(self ___isParenthesized___: anExpr) not]) ifTrue: [
		^ self ___syntaxError___:
			'invalid syntax. Maybe you meant ''=='' or '':='' instead of ''=''?'
			from: anExpr to: rhs].
	^ self ___syntaxError___: 'cannot assign to ' , (self ___exprName___: anExpr)
		, ' here. Maybe you meant ''=='' instead of ''=''?' node: anExpr

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkStrayLambda___: aToken in: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart [
	"A lambda after a name, ``f'{a lambda: 1}''': CPython tries a Python 2
	statement there (invalid_legacy_expression), whatever the name is, so the
	lambda's own error comes first.  The source before it is blanked to parse
	it in place."

	| text parser |
	text := aWrappedSource copy.
	2 to: aToken position - 1 do: [:i |
		(text at: i) == Character lf ifFalse: [text at: i put: Character space]].
	parser := PythonParser basicNew source: text.
	parser ___endsAtSpecColon___: true.
	[parser parseExpression] on: SyntaxError do: [:error |
		(self ___messageOf___: error) = self ___unparenthesizedLambdaMessage___ ifTrue: [
			^ self ___signalFieldError___: error in: text token: aTok field: aFieldStart at: anExpressionStart].
		error return: nil]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___checkStringRunFrom___: anIndex [
	"CPython's refusals of adjacent string literals whose kinds cannot be
	concatenated, in its order.  Bytes beside a str or an f-string is refused
	where CPython's parser stands when it notices -- the token after them
	(Parser/action_helpers.c:1894-1899) -- and a t-string beside any other
	literal, over the two that meet (Grammar/python.gram:1554-1558).  Grail
	ended the literal at the first change of kind, so the next one was
	``invalid syntax'' (test_fstring test_compile_time_concat_errors)."

	| first boundary next |
	first := tokens at: anIndex.
	boundary := anIndex.
	[boundary <= tokens size
		and: [(tokens at: boundary) isAnyString
		and: [(tokens at: boundary) isTString = first isTString]]]
			whileTrue: [boundary := boundary + 1].
	next := boundary <= tokens size ifTrue: [tokens at: boundary] ifFalse: [tokens last].
	(first isTString not and: [self ___stringsMixBytesFrom___: anIndex to: boundary - 1]) ifTrue: [
		^ self ___signalBytesMixAt___: next].
	(boundary <= tokens size and: [next isAnyString]) ifTrue: [
		^ self ___syntaxError___: 'cannot mix t-string literals with string or bytes literals'
			from: (tokens at: boundary - 1) to: next]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkTypeAliasValueAt___: anIndex params: lb [
	"A generic type alias from token anIndex, the one after its type parameters:
	``= V'' and the statement's end.  V is compiled as an argument of a call
	(___rewriteTypeParamStatement___), where other things may follow it, so it
	is checked here, as written: ``type A[T] = 5 5'' was said to lack a comma,
	and ``type A[T]'' to be unsupported.  lb is the list's bracket."

	[self ___lookAheadAt___: anIndex do: [
		| tok |
		(self matchOp: '=') ifFalse: [
			^ self ___syntaxError___: 'invalid syntax' at: self peek].
		self ___parseUnstarred___.
		tok := self peek.
		(tok isNewline or: [tok isEndMarker or: [tok isOp: ';']]) ifFalse: [
			^ self ___invalidSyntaxAt___: tok]]]
		on: SyntaxError
		do: [:ex | self ___signalTypeParamError___: ex at: lb]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkTypeParams___: params [
	"What CPython refuses in a type parameter list its grammar admits: the same
	name twice, in its symbol table, and a parameter without a default after one
	with a default, in its code generator (Python/codegen.c:1259-1297).  Both
	are noted for after the parse (___noteError___:from:to:by:).  Each
	error covers the parameter.  params is as ___typeParamsAt___: answers it."

	| names sawDefault |
	names := IdentitySet new.
	params do: [:p |
		| name |
		name := (p at: 2) asSymbol.
		(names includes: name) ifTrue: [
			self ___noteError___: 'duplicate type parameter ''' , name asString , ''''
				from: (tokens at: (p at: 6) first) to: (tokens at: (p at: 6) last) by: #symbolTable].
		names add: name].
	sawDefault := false.
	params do: [:p |
		(p at: 5) notNil
			ifTrue: [sawDefault := true]
			ifFalse: [
				sawDefault ifTrue: [
					^ self ___noteError___: 'non-default type parameter ''' , (p at: 2)
							, ''' follows default type parameter'
						from: (tokens at: (p at: 6) first) to: (tokens at: (p at: 6) last) by: #compiler]]]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___checkUnparenthesizedComprehension___: aMessage [
	"A ``for'' standing where a display's CLOSER was expected means the element
	list before it was written UNPARENTHESISED:

	    [i := 0, j := 1 for i, j in [(1, 2), (3, 4)]]

	CPython has two messages for that, MEASURED against 3.14.6 rather than
	guessed, because they do not follow the shape you would expect: a LIST or
	SET display gets the specialised hint, while a DICT display and a
	parenthesised form get plain ``invalid syntax''.  Grail reported its own
	``Expected OP ']' but got KEYWORD 'for''', which no CPython test can match
	(test_named_expressions test_named_expression_invalid_17).

	Callers pass the message their display uses, so the choice stays beside the
	measurement rather than being re-derived here."

	((self atKeyword: 'for') or: [self atKeyword: 'async']) ifTrue: [
		^ self ___invalidSyntaxAt___: self peek]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___checkUnparenthesizedComprehension___: aMessage elements: anArray [
	"The list and set form.  CPython's invalid_comprehension draws the hint over
	the items that should have been parenthesised, or over a single item and
	its comma, ``[b, for x in y]''.  It reads the clauses first, so an error in
	them is reported instead (``[a, b for x]'': 'in' expected after for-loop
	variables), and clauses that do not parse are plain invalid syntax at the
	``for'', where the parse without the error rules stopped.  With those rules
	off it reads no further than that: ``z{1: [b, c for'' is invalid syntax at
	the ``{'', not the open bracket."

	self ___atComprehensionClause___ ifFalse: [^ self].
	self ___errorRulesAreOff___ ifTrue: [^ self ___invalidSyntaxAt___: self peek].
	([self ___lookAheadAt___: position do: [self ___readComprehensionClauses___].
	  true] on: SyntaxError do: [:ex |
		(self ___messageOf___: ex) = 'invalid syntax'
			ifTrue: [ex return: false]
			ifFalse: [ex pass]]) ifFalse: [
				^ self ___invalidSyntaxAt___: self peek].
	^ self ___syntaxError___: aMessage
		from: anArray first
		to: (anArray size = 1 ifTrue: [self lastToken] ifFalse: [anArray last])

]

{ #category : 'Grail-type comments' }
PythonParser >> ___claimDefTypeComment___ [
	"The type comment of the def whose header's colon was just read, or nil.
	CPython's func_type_comment takes one on the header's own line, or one on a
	line of its own directly before the body (NEWLINE TYPE_COMMENT &(NEWLINE
	INDENT)), blank and comment lines between them aside.  Both is
	invalid_double_type_comments: ``Cannot have two type comments on def'', at
	the body's indentation.  Two or more on lines of their own match neither,
	and are left for the body's IndentationError
	(___refuseTypeCommentsBeforeBody___:header:)."

	| sameLine k indent ownLine |
	typeComments isNil ifTrue: [^ nil].
	sameLine := self ___claimHeaderTypeComment___.
	k := position.
	[k <= tokens size and: [(tokens at: k) type == #NEWLINE]] whileTrue: [k := k + 1].
	(k > position and: [k <= tokens size and: [(tokens at: k) type == #INDENT]])
		ifFalse: [^ sameLine].
	indent := tokens at: k.
	ownLine := typeComments select: [:each |
		each isClaimed not and: [each isOwnLine and: [each nextToken == indent]]].
	ownLine size = 1 ifFalse: [^ sameLine].
	sameLine isNil ifFalse: [
		^ self ___raise___: SyntaxError
			message: 'Cannot have two type comments on def'
			atIndent: indent].
	ownLine first claim.
	^ ownLine first text

]

{ #category : 'Grail-type comments' }
PythonParser >> ___claimHeaderTypeComment___ [
	"The type comment directly after the colon of a ``for'', ``with'' or
	``def'' header, claimed, or nil.  Taken, it makes a body that is not
	indented CPython's plain ``expected an indented block'' (invalid_block):
	the header's own rule, which names it, wants the colon followed by
	NEWLINE, not by a TYPE_COMMENT (___indentedBlockMessage___:)."

	| text |
	text := self ___claimTypeCommentBefore___: self peek.
	(text notNil and: [blockHeader notNil]) ifTrue: [
		blockHeader := blockHeader copyWith: #typeComment].
	^ text

]

{ #category : 'Grail-type comments' }
PythonParser >> ___claimTypeCommentBefore___: aToken [
	"The text of the type comment directly before aToken, claimed for the node
	being built -- an assignment, a ``for'' or ``with'' header, a parameter --
	or nil when there is none (PythonTypeComment)."

	typeComments isNil ifTrue: [^ nil].
	typeComments do: [:each |
		(each isClaimed not and: [each nextToken == aToken]) ifTrue: [
			each claim.
			^ each text]].
	^ nil

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___classHeaderAfter___: rb reads: aName [
	"Whether the bases and keywords of a generic class whose type parameters
	close at rb read the class's own name aName: a NAME that is neither an
	attribute after a dot nor a keyword's name before its ``=''
	(___rewriteTypeParamStatement___, #2441)."

	| open close |
	open := rb + 1.
	(open <= tokens size and: [(tokens at: open) isOp: '(']) ifFalse: [^ false].
	close := self ___indexOfClose___: open.
	close isNil ifTrue: [^ false].
	open + 1 to: close - 1 do: [:k |
		| t |
		t := tokens at: k.
		(t isName and: [t value asString = aName
			and: [((tokens at: k - 1) isOp: '.') not
			and: [((tokens at: k + 1) isOp: '=') not]]]) ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___clauseInAfter___: anIndex [
	"The index of the ``in'' after the target of the comprehension clause whose
	``for'' is at anIndex, or nil when the clause's bracket closes first."

	| depth index tok |
	depth := 0.
	index := anIndex + 1.
	[index < tokens size] whileTrue: [
		tok := tokens at: index.
		(#('(' '[' '{') anySatisfy: [:k | tok isOp: k]) ifTrue: [depth := depth + 1].
		(#(')' ']' '}') anySatisfy: [:k | tok isOp: k]) ifTrue: [
			depth = 0 ifTrue: [^ nil].
			depth := depth - 1].
		depth = 0 ifTrue: [
			(tok isKeyword: 'in') ifTrue: [^ index].
			tok type == #NEWLINE ifTrue: [^ nil]].
		index := index + 1].
	^ nil

]

{ #category : 'Grail-validation' }
PythonParser >> ___collectBoundNamesIn___: node into: aCollection [
	"Names BOUND by a for-clause target, as their NameAsts, in source order.

	Only NameAsts in STORE context count, which is what distinguishes the
	names a target binds from the ones it merely reads: in
	``for a, (*b, c[d+e::f(g)], h.i) in j'' the target binds a and b, while c,
	d, e, f, g and h are loads inside a subscript or attribute and bind
	nothing.  setStoreCtx: marks exactly the bound ones, recursing through
	tuples, lists and starred targets and no further."

	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self ___collectBoundNamesIn___: each into: aCollection].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	((node isKindOf: NameAst) and: [node ctx isKindOf: StoreAst]) ifTrue: [
		aCollection add: node].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self ___collectBoundNamesIn___: (node instVarAt: i) into: aCollection]]

]

{ #category : 'Grail-validation' }
PythonParser >> ___collectNamedExprsIn___: node into: aColl [
	"Every NamedExprAst under node, including inside lambdas and nested
	comprehensions -- both are positions CPython still rejects."

	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self ___collectNamedExprsIn___: each into: aColl].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	(node isKindOf: NamedExprAst) ifTrue: [aColl add: node].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self ___collectNamedExprsIn___: (node instVarAt: i) into: aColl]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___comprehensionClausesReadToTheEndAt___: anIndex [
	"Does a comprehension's clause, from the ``for'' or ``async'' at anIndex,
	read to the end of the input as CPython's error pass parses it?
	for_if_clause reads its target, and past the cut after ``in'' only
	disjunctions, the iterable and one after each ``if'', then any clause
	that follows, and a ``{'' after one of them opens a comprehension
	(___readsPastBraceAt___:: ``[*b for x in y {'').  Without an ``in'',
	invalid_for_target reads the target as expressions, with the error rules
	on.  So ``a[b for x in'' is the bracket and ``a[b for x in y z'' invalid
	syntax."

	| index stop |
	(anIndex >= 1 and: [anIndex < tokens size]) ifFalse: [^ false].
	index := anIndex.
	((tokens at: index) isKeyword: 'async') ifTrue: [
		(self ___readsToTheEndAt___: index + 1) ifTrue: [^ true].
		((tokens at: index + 1) isKeyword: 'for') ifFalse: [^ false].
		index := index + 1].
	((tokens at: index) isKeyword: 'for') ifFalse: [^ false].
	(self ___readsToTheEndAt___: index + 1) ifTrue: [^ true].
	stop := self ___clauseInAfter___: index.
	stop isNil ifTrue: [^ self ___readsToTheEndFrom___: index + 1 withErrorRules: true].
	[(self ___readsToTheEndAt___: stop + 1) ifTrue: [^ true].
	 stop := self ___endOfDisjunctionFrom___: stop + 1.
	 furthestRead >= tokens size ifTrue: [^ true].
	 (stop notNil and: [self ___readsPastBraceAt___: stop]) ifTrue: [^ true].
	 stop notNil and: [(tokens at: stop) isKeyword: 'if']] whileTrue.
	^ stop notNil and: [self ___comprehensionClausesReadToTheEndAt___: stop]

]

{ #category : 'Grail-validation' }
PythonParser >> ___comprehensionElementsOf___: node [
	"The element expression(s) of a comprehension: a dict comprehension has
	two, the others one."

	(node isKindOf: DictCompAst) ifTrue: [^ { node key. node value }].
	^ { node elt }

]

{ #category : 'Grail-validation' }
PythonParser >> ___comprehensionGeneratorsOf___: node [
	"The generators of a comprehension node, or nil if node is not one.  All
	four comprehension forms carry them under the same instVar name."

	((node isKindOf: ListCompAst) or: [(node isKindOf: SetCompAst)
		or: [(node isKindOf: DictCompAst) or: [node isKindOf: GeneratorExpAst]]])
		ifFalse: [^ nil].
	^ node generators

]

{ #category : 'Grail-parsing' }
PythonParser >> ___conditionalReadsToTheEndFrom___: anIndex [
	"Does CPython's error pass read to the end of the input from the token at
	anIndex, where an expression it parses with the error rules on does not
	parse in Grail, because a conditional in it has no else (``[*a if b {'')?
	invalid_expression (Grammar/python.gram) parses the conditional's
	condition, a disjunction with the error rules on, so past a ``{'' after
	it (___readsPastBraceAt___:), and after an ``else'' the expression it is
	given, in turn (``[*a if b else c if d {'').

	The ``if'' is the one the disjunction at anIndex ends at, in a lambda's
	body or a walrus's value as well.  Where none parses there, at the ``:'' of
	``(b: c if d'', the rule reads nothing (#3979).  A pass, break or continue
	may stand before the ``if'' instead.  Where no ``if'' follows, what the
	search read does not count."

	| index stop furthest |
	index := anIndex.
	furthest := furthestRead.
	(index < tokens size and: [(tokens at: index) isName and: [((tokens at: index + 1) isOp: ':=')
		and: [(index > 1 and: [(tokens at: index - 1) isOp: '*']) not]]])
			ifTrue: [index := index + 2].
	[index < tokens size and: [(tokens at: index) isKeyword: 'lambda']] whileTrue: [
		[index < tokens size and: [((tokens at: index) isOp: ':') not]]
			whileTrue: [index := index + 1].
		index := index + 1].
	index := (index < tokens size
		and: [#('pass' 'break' 'continue') anySatisfy: [:k | (tokens at: index) isKeyword: k]])
			ifTrue: [index + 1]
			ifFalse: [self ___endOfParseBy___: #parseDisjunction from: index withErrorRules: true].
	(index notNil and: [index < tokens size and: [(tokens at: index) isKeyword: 'if']])
		ifFalse: [
			furthestRead := furthest.
			^ false].
	stop := self ___endOfExpressionFrom___: index + 1.
	furthestRead >= tokens size ifTrue: [^ true].
	stop isNil ifTrue: [^ false].
	(self ___readsPastBraceAt___: stop) ifTrue: [^ true].
	^ ((tokens at: stop) isKeyword: 'else')
		and: [self ___readsToTheEndFrom___: stop + 1 withErrorRules: true]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___currentSourcePosition___ [
	"Where the parser is looking, as an index into ``source''.

	The token at ``position'' is the one a raise almost always refers to: the
	parser signals on the token it could not accept, before consuming it.  Past
	the end of the token list -- ``unexpected end of input'' -- the answer is one
	past the source, which is exactly how CPython points at end-of-line."

	| tok |
	(tokens isNil or: [position isNil]) ifTrue: [^ nil].
	(position >= 1 and: [position <= tokens size]) ifTrue: [
		tok := tokens at: position.
		(tok notNil and: [tok position notNil]) ifTrue: [^ tok position]].
	"Off the end: fall back to the last token that had a position, then to EOF."
	position - 1 to: 1 by: -1 do: [:i |
		tok := tokens at: i.
		(tok notNil and: [tok position notNil]) ifTrue: [^ tok position]].
	^ source isNil ifTrue: [nil] ifFalse: [source size + 1]

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___declarativeDecoratorSymbolFor: aDecoratorNode [
	"Normalize a dotted property/staticmethod/classmethod decorator --
	``@enum.property'' (types.DynamicClassAttribute, how enum member
	properties are written), ``@builtins.property'', ``@bltns.property'' -- to
	the bare declarative symbol (#property etc.), so it re-classes the def
	exactly like the plain ``@property'' form.  Without this the def stayed a
	plain method and ``member.surface_gravity'' returned the getter itself, so
	e.g. round(member.surface_gravity, 2) sent #* to a BoundMethod and leaked a
	raw Smalltalk error.  Restricted to those known module bases and the three
	declarative names, so an unrelated dotted decorator (``@abc.abstractproperty'',
	``@functools.cached_property'', a user's ``@obj.property'') is unaffected --
	it is returned unchanged for the normal runtime-decorator path."

	((aDecoratorNode isKindOf: AttributeAst)
		and: [(aDecoratorNode value isKindOf: NameAst)
		and: [(#('enum' 'builtins' 'bltns') includes: aDecoratorNode value id asString)
		and: [#('property' 'staticmethod' 'classmethod') includes: aDecoratorNode attr asString]]])
			ifTrue: [^ aDecoratorNode attr asSymbol].
	^ aDecoratorNode

]

{ #category : 'Grail-parsing - names' }
PythonParser >> ___declaredSpellingOf___: aSymbol global: isGlobal [
	"The name a ``global'' (isGlobal) or ``nonlocal'' statement declares,
	spelled as the mentions of it are.  ``_'' is renamed at every mention
	(underscoreReadName; it is no Smalltalk identifier), and a declaration
	that kept the raw ``_'' matched none of them: ``global _; _ = 9'' bound a
	local and left the module's ``_'' alone, and ``nonlocal _'' was the
	SyntaxError ``no binding for nonlocal '_' found''.  The statement's
	writtenNames keep the raw spelling for messages.

	A global ``_'' is the MODULE's, spelled as it was where the outermost
	enclosing def opened (pushScope); a nonlocal one is the enclosing
	scope's, which this scope still reads.  Either way it becomes this
	scope's spelling of ``_'' from here on."

	| spelling |
	aSymbol = #'_' ifFalse: [^ aSymbol].
	spelling := (isGlobal and: [underscoreScopeStack notEmpty])
		ifTrue: [underscoreScopeStack first ifNil: [#'___unused___']]
		ifFalse: [self underscoreReadName].
	^ underscoreCurrentName := spelling

]

{ #category : 'Grail-parsing - names' }
PythonParser >> ___declareParameters___: args [
	"Declare a def's or lambda's parameters in the scope just opened
	(pushScope), so the body reads them as locals rather than the enclosing
	or builtin binding of the same name -- ``def parse(str, ...)''.  Each
	through declareVariable:, not declareWrite:, so they are no body writes.

	A parameter ``_'' is spelled ``___unused___''
	(parseSingleParamWithAnnotations:starred:), and that is now what a read of
	``_'' in the body means.  The scope opened with the ENCLOSING spelling,
	which is numbered after a ``def _'' or ``class _'' there
	(underscoreDefName), and declareVariable: leaves it alone, so the body read
	the enclosing ``_'' instead of its own argument (#2973)."

	| names |
	names := OrderedCollection new.
	args posonlyargs do: [:a | names add: a name asSymbol].
	args args do: [:a | names add: a name asSymbol].
	args kwonlyargs do: [:a | names add: a name asSymbol].
	args vararg ifNotNil: [names add: args vararg name asSymbol].
	args kwarg ifNotNil: [names add: args kwarg name asSymbol].
	names do: [:n | self declareVariable: n].
	(names includes: #'___unused___') ifTrue: [underscoreCurrentName := #'___unused___']

]

{ #category : 'Grail-parsing' }
PythonParser >> ___defersUnclosedBracket___: aBoolean [
	"Whether this parse reports a bracket left open at the end of the source
	itself, when CPython's parser would meet it (___unclosedBracketPrecedes___:),
	rather than having the tokenizer signal it before any parse.  The
	top-level parse asks (PythonParser class >> ___parse___:with:); an inner
	parser, an f-string field's, keeps the tokenizer's error."

	defersUnclosedBracket := aBoolean

]

{ #category : 'Grail-parsing' }
PythonParser >> ___emitParameters: segments withDefaultsAs: aPrefix like: ref into: out [
	"A def's parameter list, segment by segment, with the n-th default replaced
	by the name aPrefix , n , '___' -- the scope function's parameter that
	carries it in (___rewriteGenericFunctionAt___:typeParams:decorators:)."

	| n |
	n := 0.
	segments do: [:seg |
		| at |
		at := self ___topLevelEqualsIn___: seg.
		at isNil
			ifTrue: [seg do: [:k | out add: (tokens at: k)]]
			ifFalse: [
				n := n + 1.
				(seg copyFrom: 1 to: at) do: [:k | out add: (tokens at: k)].
				self ___synth: aPrefix , n printString , '___' like: ref into: out].
		self ___synth: ',' like: ref into: out]

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___emitTypeParam: p like: ref into: out renaming: aDictionary [
	"``T = ___typing___._grail_type_param(kind, 'T', bound, constraints,
	default)'', each of the last three a lambda over its tokens or None.  A
	TypeVarTuple default written ``= *X'' is CPython's ``next(iter(X))''.

	aDictionary maps a parameter's name to the spelling its scope binds, and
	every NAME the bound and default tokens hold is read through it: a generic
	class's private parameter is bound mangled (___rewriteTypeParamStatement___)
	while the TypeVar keeps the name as written.

	The target spans the parameter as written -- ``*Ts'', ``T: int = str'' --
	where the rest sits at ref: that span is CPython's type_param node, which
	is where ``def f[__debug__]()'' is refused (ModuleAst >>
	___validateForbiddenNamesIn___: meets this store first)."

	| seg span |
	seg := p at: 6.
	span := (PythonToken type: #NAME value: '' line: (tokens at: seg first) line
			position: (tokens at: seg first) position)
		endPosition: (tokens at: seg last) endPosition;
		endLine: (tokens at: seg last) endLine;
		yourself.
	self ___synthType: #NAME value: (aDictionary at: (p at: 2) ifAbsent: [p at: 2])
		like: span into: out.
	self ___synth: ' = ___typing___._grail_type_param(' , (p at: 1) printString
			, ', ''' , (p at: 2) , ''''
		like: ref into: out.
	3 to: 5 do: [:n |
		| range |
		range := p at: n.
		self ___synth: ',' like: ref into: out.
		range isNil
			ifTrue: [self ___synth: 'None' like: ref into: out]
			ifFalse: [
				(n = 5 and: [(tokens at: range first) isOp: '*'])
					ifTrue: [
						self ___synth: 'lambda: next(iter(' like: ref into: out.
						range allButFirst do: [:k |
							self ___addToken: k renaming: aDictionary into: out].
						self ___synth: '))' like: ref into: out]
					ifFalse: [
						self ___synth: 'lambda:' like: ref into: out.
						range do: [:k | self ___addToken: k renaming: aDictionary into: out]]]].
	self ___synth: ')' like: ref into: out.
	self ___synthType: #NEWLINE like: ref into: out

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___endCasePatternAt___: anIndex [
	"End the case pattern being parsed at the token at anIndex, an ``as''
	target the parse refused (___refuseAsTargetAt___:).  From there on is
	invalid_as_pattern's expression, which CPython's error pass parses as an
	expression, so the rules for one apply (___inCasePattern___:)."

	| range |
	(casePatterns isNil or: [casePatterns isEmpty or: [tokens ~~ sourceTokens]])
		ifTrue: [^ self].
	range := casePatterns last.
	((range at: 1) <= anIndex and: [(range at: 2) isNil])
		ifTrue: [range at: 2 put: anIndex]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfAnnotationAfter___: anIndex past: aPosition [
	"The source index of the token after the annotation of the target whose
	first token is at anIndex and that reads on to source index aPosition:
	CPython reads the longest expression after the colon."

	| index depth end |
	index := anIndex.
	[index < tokens size and: [(tokens at: index) position < aPosition]]
		whileTrue: [index := index + 1].
	depth := 0.
	[index >= tokens size ifTrue: [^ aPosition].
	 depth <= 0 and: [(tokens at: index) isOp: ':']] whileFalse: [
		(#('(' '[' '{') anySatisfy: [:each | (tokens at: index) isOp: each])
			ifTrue: [depth := depth + 1].
		(#(')' ']' '}') anySatisfy: [:each | (tokens at: index) isOp: each])
			ifTrue: [depth := depth - 1].
		index := index + 1].
	end := self ___endOfExpressionFrom___: index + 1.
	^ (tokens at: (end ifNil: [index + 1])) position

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfDisjunctionFrom___: anIndex [
	"The index of the token after a disjunction parsed from the token at
	anIndex, as for_if_clause parses its iterable and its conditions, or nil
	when none parses there (___endOfParseBy___:from:withErrorRules:)."

	^ self ___endOfParseBy___: #parseDisjunction from: anIndex withErrorRules: true

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfExpressionFrom___: anIndex [
	"___endOfExpressionFrom___:withErrorRules:, as CPython's error pass parses
	everywhere but in the expression beside another (expression_without_invalid)."

	^ self ___endOfExpressionFrom___: anIndex withErrorRules: true

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfExpressionFrom___: anIndex withErrorRules: aBoolean [
	"The index of the token after an expression parsed from the token at
	anIndex, or nil when none parses there (___endOfParseBy___:from:withErrorRules:)."

	^ self ___endOfParseBy___: #parseExpression from: anIndex withErrorRules: aBoolean

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfFStringStart___: aTok [
	"One past the last character of the prefix and the opening quote of the
	f-string or t-string aTok, CPython's FSTRING_START token, or nil when aTok
	is none, or not written in the source."

	| index quote |
	(aTok notNil and: [(aTok isFString or: [aTok isTString]) and: [aTok position notNil]])
		ifFalse: [^ nil].
	index := aTok position.
	[index <= source size and: [(source at: index) isLetter]] whileTrue: [index := index + 1].
	index > source size ifTrue: [^ nil].
	quote := source at: index.
	(#(39 34) includes: quote codePoint) ifFalse: [^ nil].
	^ (index + 2 <= source size
		and: [(source at: index + 1) == quote and: [(source at: index + 2) == quote]])
			ifTrue: [index + 3]
			ifFalse: [index + 1]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfInputColumn___ [
	"Where CPython's tokenizer stands in the last line at the end of the input
	(p->tok->cur - p->tok->line_start, in characters): the line's length,
	its newline included.  An error raised at the last token read, when the
	end of the input supplied that token, is placed here
	(Parser/pegen_errors.c, _PyPegen_raise_error)."

	(source isNil or: [source isEmpty]) ifTrue: [^ 0].
	^ (PythonParser ___sourceLocationIn___: source at: source size) @env0:at: 2

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfLegacyArgumentFrom___: anIndex [
	"The last token of what follows a Python-2 ``print'' or ``exec'', starting
	at token anIndex, when it parses, else nil.  A lookahead: the cursor is
	restored.

	CPython's invalid_legacy_expression needs ``b=star_expressions''
	(Grammar/python.gram:1226), and a PEG rule accepts the longest prefix that
	parses: ``print f(**)'' draws the message over ``print f'', while ``print
	{1:(foo.)}'' -- whose first atom fails whole, so no prefix parses -- is
	plain invalid syntax at the brace (test_grammar's
	test_former_statements_refer_to_builtins).  So when the whole run fails
	with plain ``invalid syntax'' the prefix tried is ___parseLeadingAtom___'s.

	An error CPython names inside b comes first, because its second pass
	meets it while parsing b: ``print y if c'' is the conditional with no
	else, and ``f(print y z)'' the missing comma between y and z, which the
	parse of b leaves for ___signalMissingCommaBefore___: to name.  So a more
	specific error from the parse of b is passed on, not traded for a prefix
	(#3176).
	CPython parses b so after any name, so ___signalOperandErrorBefore___:
	calls this for the error alone.

	The recorded head is cleared while b is read and put back after.  Cleared,
	because a b that fails reaches ___invalidSyntaxAt___: at its first token
	with the print head still recorded before it, and ___signalLegacyCallBefore___:
	would read b again, without end: ``f(print lambda)''.  Put back, because
	the rules tried after this one read the head before the token they were
	given, not one b recorded.

	Before this rule, invalid_expression parses ``a=disjunction
	b=expression_without_invalid'' at the name, where it opens there
	(___invalidExpressionOpensAt___:).  That reads the operand with the error
	rules off and memoizes the expressions inside it, so none of their own
	errors is raised here (memoizedStarts): ``foo a if b else c {b: }'' is
	plain invalid syntax at the ``a'', and ``foo c {b: }'' the
	dictionary's error (#3605).  The operand itself was read so too, so no
	error in the braces after it is raised (___signalBraceErrorBefore___:):
	``foo a {b} {c d}'' is plain invalid syntax.  Nor is an error of a
	starred item in its subscripts and calls (memoizedOperand)."

	| saved head headNode named memoized operand |
	saved := position.
	memoized := memoizedStarts.
	operand := memoizedOperand.
	(self ___invalidExpressionOpensAt___: anIndex - 1) ifTrue: [
		memoizedOperand := anIndex.
		memoizedStarts := (memoized ifNil: [OrderedCollection new])
			, ((self ___startsReadFrom___: anIndex sideBySide: false)
				reject: [:each | each = anIndex])].
	head := expressionHead.
	headNode := expressionHeadNode.
	named := expressionHeadNamed.
	^ [position := anIndex.
		expressionHead := 1 to: 0.
		expressionHeadNode := nil.
		expressionHeadNamed := false.
		"star_expressions takes no walrus: ``(print a, b := 1)'' ends at the b."
		[self ___signalStringInterruptionAfter___: anIndex.
		 self ___withWalrus___: #leave do: [self parseStarExpressions].
		 self ___signalStringInterruptionBefore___: self peek.
		 self ___signalDictionaryErrorBefore___: self peek.
		 self ___signalLegacyCallBefore___: self peek.
		 self ___signalMissingCommaBefore___: self peek.
		 self ___signalOperandErrorBefore___: self peek.
		 self lastToken]
			on: SyntaxError do: [:ex |
				(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
				"The longest run of operands that parses: ``print a, a +'' has
				``a, a'', and ``print a, **b'' the ``a,'' (#3503)."
				ex return: (self ___endOfLongestRunFrom___: anIndex
					before: (self ___tokenIndexOfError___: ex) + 1
					parsing: [self ___withWalrus___: #leave do: [self parseStarExpressions]])]]
		ensure: [
			position := saved.
			memoizedStarts := memoized.
			memoizedOperand := operand.
			expressionHead := head.
			expressionHeadNode := headNode.
			expressionHeadNamed := named]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfLongestRunFrom___: start before: stop parsing: aBlock [
	"The last token of the longest run of tokens from start, short of stop,
	that aBlock parses whole, or nil when none does.  A PEG rule takes the
	longest prefix that parses, where Grail's parse raises at the first token
	it cannot take, so each run is parsed on its own, ended by the input's
	last token.  A run that ends inside a bracket does not parse, and is not
	tried: the tokenizer never hands the parser one, and in nested brackets
	they are nearly all of them (#3759).  An error path only: the tokens and
	the cursor are restored."

	| original saved depth ends |
	original := tokens.
	saved := position.
	depth := 0.
	ends := OrderedCollection new.
	start to: ((stop - 1) min: (original size - 1)) do: [:k | | each |
		each := original at: k.
		(#('(' '[' '{') anySatisfy: [:op | each isOp: op]) ifTrue: [depth := depth + 1].
		(#(')' ']' '}') anySatisfy: [:op | each isOp: op]) ifTrue: [depth := depth - 1].
		depth = 0 ifTrue: [ends add: k]].
	^ [ends reverseDo: [:last |
			tokens := (original copyFrom: 1 to: last) copyWith: original last.
			position := start.
			([aBlock value. position = (last + 1)]
				on: SyntaxError, Error do: [:ex |
						(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
						ex return: false])
					ifTrue: [^ original at: last]].
		nil]
			ensure: [
				tokens := original.
				position := saved]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfNextExpression___ [
	"The last token of the expression at the cursor, or the token there when
	none parses: the end of a range CPython draws over a construct that runs
	on past the error.  A lookahead for the location only."

	| saved |
	saved := position.
	^ [[self parseExpression. self lastToken]
		on: SyntaxError do: [:ex | ex return: (tokens at: saved)]]
		ensure: [position := saved]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfNotOperandFrom___: start binary: isBinary before: stop [
	"The last token of the longest run of tokens from start, short of stop,
	that parses whole as the operand of a ``not'' after an operator
	(___parseNotOperand___:), or nil when none does.  A PEG rule takes the
	longest prefix that parses, where Grail's parse raises at the first
	token it cannot take, so each run is parsed on its own, ended by the
	input's last token.  A run can end inside a bracket, which the tokenizer
	never hands the parser, so any error at all means the run does not
	parse.  An error path only."

	| original saved |
	original := tokens.
	saved := position.
	^ [((stop - 1) min: (original size - 1)) to: start by: -1 do: [:last |
			tokens := (original copyFrom: 1 to: last) copyWith: original last.
			position := start.
			([self ___parseNotOperand___: isBinary. position = (last + 1)]
				on: SyntaxError, Error do: [:ex |
						(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
						ex return: false])
					ifTrue: [^ original at: last]].
		nil]
			ensure: [
				tokens := original.
				position := saved]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfParseBy___: aSelector from: anIndex withErrorRules: aBoolean [
	"The index of the token after what the parse aSelector reads from the
	token at anIndex, or nil when it fails there.  Nothing parsed counts
	(___lookAheadAt___:do:), but the tokens it read do (___noteRead___).

	With aBoolean it is parsed as CPython's error pass parses it, so where it
	fails at a token one of that pass's rules reads on from, what the rule
	reads counts too: a pass, break or continue that an expression was due at
	(``if x = 1 (pass'', ___statementReadsToTheEndAt___:), and a ``for''
	inside it that a comprehension rule reads (``if x = 1 (*b for'',
	___readsComprehensionAt___:within:).  And a walrus whose target is not a
	name is read past, as invalid_named_expression reads it
	(___refuseWalrusTarget___:at:, walrusRefusalReads).  Without aBoolean no
	rule reads past it, so the parse stops at the ``:='' (#3255).  The
	parser's own parse is the error pass's, which reads past it."

	| stop failedAt |
	anIndex > tokens size ifTrue: [^ nil].
	(self ___canStartExpression___: (tokens at: anIndex)) ifFalse: [^ nil].
	stop := self ___lookAheadAt___: anIndex do: [
		walrusRefusalReads := aBoolean.
		([self perform: aSelector. true]
			on: SyntaxError, Error do: [:ex | failedAt := position. ex return: false])
				ifTrue: [position] ifFalse: [nil]].
	(stop isNil and: [aBoolean and: [failedAt notNil
		and: [(self ___statementReadsToTheEndAt___: failedAt)
			or: [self ___readsComprehensionAt___: failedAt within: anIndex]]]])
			ifTrue: [furthestRead := tokens size].
	^ stop

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endOfStatementBeforeIfFrom___: anIndex [
	"The index of the token where the rule for a pass, break or continue at
	anIndex stops, when it does not apply (___signalStatementBeforeIfAt___:):
	the first that is not the ``if'', the condition, the ``else'' or a
	statement that it looks for."

	| next stop |
	next := anIndex + 1.
	((tokens at: next) isKeyword: 'if') ifFalse: [^ next].
	stop := self ___endOfParseBy___: #parseDisjunction from: next + 1 withErrorRules: true.
	stop isNil ifTrue: [^ next + 1].
	^ ((tokens at: stop) isKeyword: 'else') ifTrue: [stop + 1] ifFalse: [stop]

]

{ #category : 'Grail-type comments' }
PythonParser >> ___endParameter___: anArg before: endOp [
	"___endParameterBefore___:, claiming the type comment of the def parameter
	anArg just read.  CPython's grammar takes one after the parameter's comma,
	or after the parameter itself when the parameter list ends there, with
	the closing parenthesis next; before anything else -- the comma, on the
	next line -- it is ``invalid syntax'' at that token.  A lambda's parameters
	(endOp ``:'') take none."

	| text |
	(typeComments isNil or: [endOp ~= ')']) ifTrue: [^ self ___endParameterBefore___: endOp].
	(typeComments anySatisfy: [:each | each isClaimed not and: [each nextToken == self peek]])
		ifTrue: [
			"CPython's param took the comment, and its lookahead for the
			parenthesis failed on this token: the error is here."
			(self atOp: ')') ifFalse: [
				^ self ___raise___: SyntaxError message: 'invalid syntax'
					from: self peek to: self peek].
			^ anArg type_comment: (self ___claimTypeCommentBefore___: self peek)].
	self ___endParameterBefore___: endOp.
	(self lastToken isOp: ',') ifFalse: [^ self].
	text := self ___claimTypeCommentBefore___: self peek.
	text isNil ifFalse: [anArg type_comment: text]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endParameterBefore___: endOp [
	"One entry of a parameter list has been read: a parameter, ``*'' or ``/''.
	A comma follows it, or endOp, which ends the list.  The comma used to be
	taken when it was there and not missed when it was not, so ``lambda x y: 1''
	and ``def f(*a b): pass'' compiled.

	After a default or an annotation the error can be CPython's hint about the
	comma instead (___signalMissingCommaBefore___:)."

	| next |
	(self matchOp: ',') ifTrue: [^ self].
	next := self peek.
	(next notNil and: [next isOp: endOp]) ifTrue: [^ self].
	^ self ___invalidSyntaxAt___: next

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endsAtSpecColon___: aBoolean [
	"The source is a replacement field's expression in parentheses with the
	``:'' of its format spec after it, for the lambda that would own it
	(#parseLambda)."

	endsAtSpecColon := aBoolean

]

{ #category : 'Grail-parsing' }
PythonParser >> ___endsExpression___: aTok [
	"Could an expression end at aTok, so that another one after it is two
	side by side, as CPython's error rules read them?"

	aTok isNil ifTrue: [^ false].
	(#(#NAME #NUMBER #STRING #FSTRING #BYTES #TSTRING) includes: aTok type) ifTrue: [^ true].
	(aTok type == #KEYWORD) ifTrue: [
		^ #('None' 'True' 'False') anySatisfy: [:k | aTok isKeyword: k]].
	(aTok type == #OP) ifTrue: [
		^ #(')' ']' '}' '...') anySatisfy: [:k | aTok isOp: k]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___errorPassReadsToTheEndFrom___: anIndex message: aString [
	"Would CPython's error pass read to the end of the input, where its first
	pass failed at the token at anIndex with the error aString?  The rules
	___unclosedBracketPrecedes___: lists, followed.

	An error with a message of its own starts at anIndex, and a rule of the
	error pass raised it.  That rule may read on (___ruleReadsToTheEndFrom___:
	message:), and the rules this follows for plain invalid syntax read on
	from where the parse stopped, the furthest token it read: ``x = a if b
	{'' is the bracket, ``x = a if b f('' the missing else.  The arguments
	after a generator expression end at a second one's ``for'', which nothing
	reads past (``f(a for a in b, c for c in d'', #3501)."

	| other own stopped at |
	"Where the parse stopped, before the rules below are followed: what they
	look at in turn is not read by the parse (``print a, (b = pass'', #3528)."
	stopped := anIndex max: furthestRead.
	"Raised as soon as the operand parses, so what follows is not read."
	aString = 'cannot use a starred expression in a dictionary value' ifTrue: [^ false].
	aString = 'invalid syntax. Perhaps you forgot a comma?' ifTrue: [
		other := self ___endOfExpressionFrom___: anIndex withErrorRules: false.
		^ furthestRead >= tokens size
			or: [other notNil
				and: [self ___readsToTheEndFrom___: other withErrorRules: false]]].
	(aString = 'invalid syntax. Maybe you meant ''=='' or '':='' instead of ''=''?'
		and: [anIndex < tokens size and: [(tokens at: anIndex + 1) isOp: '=']])
			ifTrue: [
				(self ___bitwiseOrReadsToTheEndFrom___: anIndex + 2) ifTrue: [^ true].
				"Only a call's rules parse an expression there, and a comprehension
				after it: ``(x=1 or ('' reads no further than the 1 (#3502)."
				(self ___isDirectlyInArgumentsAt___: anIndex) ifFalse: [^ false].
				other := self ___endOfExpressionFrom___: anIndex + 2.
				^ other notNil and: [self ___argumentsReadComprehensionAt___: other]].
	own := (#('invalid syntax' 'expected '':''' 'expected ''(''') includes: aString) not.
	(own and: [self ___ruleReadsToTheEndFrom___: anIndex message: aString])
		ifTrue: [^ true].
	at := own ifTrue: [stopped] ifFalse: [anIndex].
	((own or: [aString = 'invalid syntax'])
		and: [(primaryEnd = at and: [self ___readsPastBraceAt___: at])
			or: [(self ___starredOperandReadsToTheEndBefore___: at)
			or: [(self ___statementReadsToTheEndAt___: at)
			or: [(self ___subscriptAsListReadsToTheEndBefore___: at)
			or: [aString ~= 'Generator expression must be parenthesized'
				and: [self ___argumentsReadComprehensionAt___: at]]]]]])
				ifTrue: [^ true].
	^ self ___errorRulesReadToTheEndAfter___: at

]

{ #category : 'Grail-parsing' }
PythonParser >> ___errorRecordOf___: aSyntaxError [
	"What raises aSyntaxError again once its stack is gone: {class. message.
	location}, for ___signal___:message:located:."

	^ { aSyntaxError class. self ___messageOf___: aSyntaxError.
		(aSyntaxError dynamicInstVarAt: #'lineno') isNil ifTrue: [nil] ifFalse: [
			#(#'filename' #'lineno' #'offset' #'text' #'end_lineno' #'end_offset')
				collect: [:each | aSyntaxError dynamicInstVarAt: each]] }

]

{ #category : 'Grail-parsing' }
PythonParser >> ___errorRulesAreOff___ [
	"Is the parser reading an expression as CPython's
	expression_without_invalid does, with the error rules off?  Either to
	see how far that rule reads (___endOfParseBy___:from:withErrorRules:), or
	to replay the string rule's reading (expressionStarts).  A rule that ran
	then would read tokens CPython does not: ``x = a b {*c for d in e'' is
	invalid syntax at the ``b'', not the open brace."

	^ expressionStarts notNil or: [walrusRefusalReads == false]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___errorRulesReadToTheEndAfter___: anIndex [
	"Would CPython's error pass read to the end of the input from the token
	at anIndex, where a parse failed with plain invalid syntax or a forced
	colon?  Its rules parse on past a failure only after an expression, from
	the end of its head disjunction (Grammar/python.gram): the head
	parseTernary recorded last (expressionHead), as for the missing comma
	(___signalMissingCommaBefore___:).

	- invalid_expression parses the expression side by side with the head
	  (``x = 1 2 (''), and through invalid_legacy_expression, when the head is
	  a single name, the ones after that as well (``a b c {''), and the
	  items after a comma (___legacyOperandReadsToTheEndFrom___:memoized:);
	- invalid_named_expression parses what follows an ``='' where a named
	  expression stands, as the head records (expressionHeadNamed): ``if x =
	  ('' is the bracket, and ``assert x = 1 ('' invalid syntax.  Only after
	  a head that rule takes, a bitwise_or that opens with none of the atoms
	  it excludes: ``if True = ('' and ``if not x = ('' are invalid syntax
	  (#3502);
	  assignment_expression what follows a ``:='', with the error rules on
	  (``x := 1 {''), and invalid_named_expression after any other target,
	  but only where CPython reads a walrus at all, as parseExpression
	  records (walrusReadPast): ``x = x := ('' and ``f(a.b := ('' are
	  invalid syntax (#3255);
	- invalid_with_item parses the target after ``as'' as an expression, with
	  the error rules on (``with a as b {'');
	- primary parses a call with a generator expression after the head's
	  last primary, which the error pass parses afresh: a ``{'' right after
	  the head is read past (___readsPastBraceAt___:), as for ``match a
	  {[y.z := 1'', whose head the match subject's reading recorded.  The
	  operand after it is memoized (___readsToTheEndFrom___:withErrorRules:memoized:).

	The head is right before anIndex when the parse failed after it, or
	before an ``as'' and the target the parse failed in or after.  It is past
	anIndex when Grail tried a reading that went further, as CPython's
	match_stmt does with ``match x {'': there the rules apply after it."

	| head next legacy memo |
	head := expressionHead.
	head isEmpty ifTrue: [^ false].
	next := head last + 1.
	(next < anIndex and: [next < tokens size and: [(tokens at: next) isKeyword: 'as']])
		ifTrue: [^ self ___readsToTheEndFrom___: next + 1 withErrorRules: true].
	(next >= anIndex and: [next <= tokens size]) ifFalse: [^ false].
	(expressionHeadNamed == true and: [(tokens at: next) isOp: '=']) ifTrue: [
		^ (self ___isBitwiseOrLevel___: expressionHeadNode)
			and: [(self ___startsWithExcludedAtomAt___: head first) not
			and: [self ___bitwiseOrReadsToTheEndFrom___: next + 1]]].
	((tokens at: next) isOp: ':=') ifTrue: [
		^ walrusReadPast = next
			and: [self ___readsToTheEndFrom___: next + 1 withErrorRules: true]].
	(self ___readsPastBraceAt___: next) ifTrue: [^ true].
	legacy := head size = 1 and: [expressionHeadNode isKindOf: NameAst].
	memo := self ___invalidExpressionOpensAt___: head first.
	(legacy and: [((tokens at: next) isOp: '(') not]) ifTrue: [
		^ self ___legacyOperandReadsToTheEndFrom___: next memoized: memo].
	^ self ___readsToTheEndFrom___: next withErrorRules: legacy memoized: memo

]

{ #category : 'Grail-parsing' }
PythonParser >> ___evalInput___: aBoolean [
	"Parse by CPython's eval rule rather than as a module (PythonParser class
	>> parseEvalInput:)."

	evalInput := aBoolean

]

{ #category : 'Grail-parsing' }
PythonParser >> ___excludesMissingCommaAt___: aHead node: aNode [
	"Whether the head disjunction aNode, spanning the token indices aHead, is
	one CPython's missing-comma rule leaves alone: one opening with a soft
	keyword or with a NAME followed by a string, and the legacy print or exec.

	The first two are a lookahead on TOKENS (``!(NAME STRING | SOFT_KEYWORD)''),
	so a group, whose first token is ``('', is never one of them.  The third is
	a test of the NODE (Parser/action_helpers.c, _PyPegen_check_legacy_stmt),
	and a group's node is its contents: ``f((print) y)'' is left alone, and
	is plain invalid syntax at ``y'' (#3128)."

	| first |
	first := tokens at: aHead first.
	(self ___invalidExpressionOpensAt___: aHead first) ifFalse: [^ true].
	aNode isNil ifTrue: [
		^ aHead size = 1 and: [first isName and: [#('print' 'exec') includes: first value]]].
	^ (aNode isKindOf: NameAst) and: [#('print' 'exec') includes: aNode id asString]

]

{ #category : 'Grail-token access' }
PythonParser >> ___expectColon___: aHeaderName header: aHeaderTok forced: aBoolean [
	"Consume the colon ending a compound statement's header, or raise what
	CPython's grammar raises.  Where the colon is a FORCED token (else'',
	try'', finally'', a def), any other token is expected ':''.  Elsewhere
	(if'', while'', for'', with'', class'', except'', match'',
	case'') that message is for a header that ENDS where the colon should be
	-- invalid_if_stmt and its siblings match NEWLINE there -- and anything
	else is plain invalid syntax''.

	Also records the header for the block that follows, so a missing indent
	can name it."

	| tok |
	tok := self peek.
	(tok notNil and: [tok isOp: ':']) ifTrue: [
		blockHeader := Array with: aHeaderName
			with: (aHeaderTok isNil ifTrue: [tok line] ifFalse: [aHeaderTok line]).
		^ self advance].
	"A forced token is a known location; invalid_if_stmt and its siblings
	raise at the last token read, which differs where the end of the input
	supplied the NEWLINE: ``def f()'' as single input is (1, 0, 'def f()', 1,
	0), ``if x'' is (1, 4, 'if x', 1, -1)."
	aBoolean ifTrue: [^ self ___syntaxError___: 'expected '':''' at: tok].
	(tok notNil and: [tok type == #NEWLINE]) ifTrue: [
		^ self ___syntaxErrorAtLastToken___: 'expected '':''' at: tok].
	^ self ___invalidSyntaxAt___: tok

]

{ #category : 'Grail-parsing' }
PythonParser >> ___expectDictColonAfter___: aKey [
	"The ``:'' after a dictionary key, or CPython's invalid_kvpair, whatever
	else follows the key (#3272).  After a statement's walrus (headWalrus) only
	the error pass reads the dictionary, so an error of its own that follows
	the key comes first: ``a := {1: 2, a b}'' is the missing comma."

	(self atOp: ':') ifTrue: [^ self advance].
	headWalrus isNil ifFalse: [
		[self ___invalidSyntaxAt___: self peek] on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			ex return: nil]].
	^ self ___signalDictKeyWithoutColon___: aKey endPosition

]

{ #category : 'Grail-token access' }
PythonParser >> ___expectForced___: aValue [
	"A forced token (&&'(''' in CPython's grammar): any other token is
	expected '(''' at that token."

	| tok |
	tok := self peek.
	(tok notNil and: [tok isOp: aValue]) ifTrue: [^ self advance].
	^ self ___syntaxError___: 'expected ''' , aValue , '''' at: tok

]

{ #category : 'Grail-token access' }
PythonParser >> ___expectIndentedBlock___ [
	"Consume the INDENT that opens a block, or raise CPython's
	IndentationError naming the header the block belongs to: expected an
	indented block after 'if' statement on line 1'', at the token that should
	have been indented.  ___expectColon___:header:forced: recorded the header."

	| tok header |
	header := blockHeader.
	blockHeader := nil.
	tok := self peek.
	self ___refuseTypeCommentsBeforeBody___: tok header: header.
	(tok notNil and: [tok type == #INDENT]) ifTrue: [^ self advance].
	^ self ___raiseIndentedBlockExpected___: (self ___indentedBlockMessage___: header) at: tok

]

{ #category : 'Grail-parsing' }
PythonParser >> ___expectIndentedBodyAfter___: colon header: aHeaderName line: aLine [
	"The PEP 695 rewrites read a generic def's or class's body by token
	index, not through parseBlock, so ___expectIndentedBlock___ never sees
	it: a header whose colon ends the line, over a next line that is not
	indented, was taken for a one-line body.  Raise CPython's
	IndentationError for it, at the token that should have been indented."

	| next |
	(colon + 1 <= tokens size and: [(tokens at: colon + 1) isNewline]) ifFalse: [^ self].
	next := colon + 1.
	[next <= tokens size and: [(tokens at: next) isNewline]] whileTrue: [next := next + 1].
	(next <= tokens size and: [(tokens at: next) type == #INDENT]) ifTrue: [^ self].
	next := next <= tokens size ifTrue: [tokens at: next] ifFalse: [nil].
	^ self
		___raiseIndentedBlockExpected___: 'expected an indented block after ' , aHeaderName
			, ' on line ' , aLine printString
		at: next

]

{ #category : 'Grail-parsing' }
PythonParser >> ___expressionIsDueAt___: anIndex [
	"Would CPython's error pass parse an expression from the token at anIndex?
	It does after an opening bracket, a comma, a colon, an equals sign or a
	walrus, and after for (invalid_for_target), else, yield and as; but not in
	a list of names, as a def's parameters, a class's or def's type
	parameters, an import's names and a lambda's parameters are.  After an
	operator, or a keyword whose operand is narrower, it parses none
	(``(a + pass'', ``[a for a in pass'').  After a single name it does,
	through invalid_legacy_expression, as ___errorRulesReadToTheEndAfter___:
	follows.  In a case's patterns it parses none either, a mapping value or
	a keyword pattern included (``case {1: pass'', ``case e(a=pass'',
	___inCasePattern___:).  What follows an ``as'' the parse refused as a
	target is invalid_as_pattern's expression, no longer the pattern
	(___endCasePatternAt___:), and where its innermost bracket is the
	pattern's, an expression is due whatever that bracket is: ``case [y as
	pass'' and ``case [y as z.w if w else pass'' are the bracket."

	| prev opener |
	anIndex < 2 ifTrue: [^ false].
	prev := tokens at: anIndex - 1.
	(self ___inCasePattern___: anIndex) ifTrue: [^ false].
	(#(':' ':=') anySatisfy: [:k | prev isOp: k]) ifTrue: [^ true].
	"After an ``='' a keyword argument's value, a parameter's default or an
	assignment's value is an expression.  In any other bracket it is the slip
	invalid_named_expression looks for, whose operand is a bitwise_or:
	``print a, (b = pass'' reads nothing after the pass (#3528)."
	(prev isOp: '=') ifTrue: [
		opener := self ___innermostOpenerAt___: anIndex - 1.
		^ opener isNil or: [(self ___bracketOpensNameList___: opener)
			or: [self ___isDirectlyInArgumentsAt___: anIndex - 1]]].
	((#('(' '[' '{' ',') anySatisfy: [:k | prev isOp: k])
		or: [#('for' 'else' 'yield' 'as') anySatisfy: [:k | prev isKeyword: k]])
			ifFalse: [^ false].
	opener := self ___innermostOpenerAt___: anIndex - 1.
	opener isNil ifTrue: [^ true].
	(self ___inCasePattern___: opener) ifTrue: [^ true].
	(self ___bracketOpensNameList___: opener) ifTrue: [^ false].
	^ ((prev isOp: ',')
		and: [self ___isLambdaParameterSeparator___: anIndex - 1 within: opener]) not

]

{ #category : 'Grail-parsing' }
PythonParser >> ___expressionPrefixFrom___: start before: stop [
	"Whether some run of tokens from start, short of stop, parses whole as an
	expression: whether CPython's ``expression'' matches there, taking the
	longest prefix that parses, where Grail's parse of the same tokens raises
	at the first one it cannot take.  A ``:='' ends the run, as after a
	``*'' (___invalidStarExpressionIn___:).  A lookahead on the way to an
	error: nothing it parses counts."

	^ self ___lookAheadAt___: start do: [
		(self ___endOfLongestRunFrom___: start before: stop parsing: [
			self ___withWalrus___: #leave do: [self parseExpression]]) notNil]

]

{ #category : 'Grail-target validation' }
PythonParser >> ___exprName___: aNode [
	"CPython's _PyPegen_get_expr_name: the noun its SyntaxErrors use for an
	expression -- ``cannot assign to function call'', ``cannot delete
	conditional expression''."

	"An f-string or t-string is built as a call (___fformat___, the templatelib
	constructor), so its token says what it was."
	(self ___tokenIndexAt___: aNode position) > 0 ifTrue: [
		| tok |
		tok := tokens at: (self ___tokenIndexAt___: aNode position).
		(tok type == #FSTRING and: [tok endPosition = aNode endPosition])
			ifTrue: [^ 'f-string expression'].
		(tok type == #TSTRING and: [tok endPosition = aNode endPosition])
			ifTrue: [^ 't-string expression']].
	(aNode isKindOf: AttributeAst) ifTrue: [^ 'attribute'].
	(aNode isKindOf: SubscriptAst) ifTrue: [^ 'subscript'].
	(aNode isKindOf: StarredAst) ifTrue: [^ 'starred'].
	(aNode isKindOf: NameAst) ifTrue: [^ 'name'].
	(aNode isKindOf: ListAst) ifTrue: [^ 'list'].
	(aNode isKindOf: TupleAst) ifTrue: [^ 'tuple'].
	(aNode isKindOf: LambdaAst) ifTrue: [^ 'lambda'].
	(aNode isKindOf: CallAst) ifTrue: [^ 'function call'].
	((aNode isKindOf: BoolOpAst) or: [(aNode isKindOf: BinOpAst)
		or: [aNode isKindOf: UnaryOpAst]]) ifTrue: [^ 'expression'].
	(aNode isKindOf: GeneratorExpAst) ifTrue: [^ 'generator expression'].
	((aNode isKindOf: YieldAst) or: [aNode isKindOf: YieldFromAst])
		ifTrue: [^ 'yield expression'].
	(aNode isKindOf: AwaitAst) ifTrue: [^ 'await expression'].
	(aNode isKindOf: ListCompAst) ifTrue: [^ 'list comprehension'].
	(aNode isKindOf: SetCompAst) ifTrue: [^ 'set comprehension'].
	(aNode isKindOf: DictCompAst) ifTrue: [^ 'dict comprehension'].
	(aNode isKindOf: DictAst) ifTrue: [^ 'dict literal'].
	(aNode isKindOf: SetAst) ifTrue: [^ 'set display'].
	((aNode isKindOf: TemplateStrAst) or: [aNode isKindOf: TemplateStrTreeAst])
		ifTrue: [^ 't-string expression'].
	((aNode isKindOf: JoinedStrAst) or: [aNode isKindOf: FormattedValueAst])
		ifTrue: [^ 'f-string expression'].
	(aNode isKindOf: ConstantAst) ifTrue: [
		aNode value == nil ifTrue: [^ 'None'].
		aNode value == true ifTrue: [^ 'True'].
		aNode value == false ifTrue: [^ 'False'].
		aNode value == #'...' ifTrue: [^ 'ellipsis'].
		^ 'literal'].
	(aNode isKindOf: CompareAst) ifTrue: [^ 'comparison'].
	(aNode isKindOf: IfExpAst) ifTrue: [^ 'conditional expression'].
	(aNode isKindOf: NamedExprAst) ifTrue: [^ 'named expression'].
	^ 'expression'

]

{ #category : 'Grail-parsing - arguments' }
PythonParser >> ___failureOfArgumentClauses___ [
	"The index of the token that stopped the comprehension's clauses at the
	cursor, when not one of them parses; otherwise nil.  A lookahead only."

	| start |
	start := position.
	^ self ___lookAheadAt___: start do: [
		[self parseComprehensions. nil] on: SyntaxError do: [:ex | | index |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			index := self ___tokenIndexOfError___: ex.
			ex return: ((self ___endOfLongestRunFrom___: start before: index + 1
				parsing: [self parseComprehensions]) isNil
					ifTrue: [index] ifFalse: [nil])]]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fieldExpressionStartIn___: aFieldText from: anIndex [
	"The index of the first character at or after anIndex that is neither
	whitespace nor part of a comment: where a replacement field's expression
	starts, if it has one.  CPython names that character when it stands in
	for a missing expression, so ``f'''{\n# only a comment\n}''''' is ``valid
	expression required before '}''' on line 3."

	| index whitespace |
	"Python's whitespace, not every separator: a no-break space is an error of
	its own (``invalid non-printable character U+00A0'')."
	whitespace := String withAll: { Character space. Character tab. Character newPage. Character cr. Character lf }.
	index := anIndex.
	[index <= aFieldText size and: [(whitespace includesValue: (aFieldText at: index)) or: [(aFieldText at: index) == $#]]]
		whileTrue: [
			(aFieldText at: index) == $#
				ifTrue: [[index <= aFieldText size and: [(aFieldText at: index) ~~ Character lf]]
					whileTrue: [index := index + 1]]
				ifFalse: [index := index + 1]].
	^ index

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fieldIndexOf___: anError line: aLineName offset: anOffsetName in: aWrappedSource at: anExpressionStart [
	"The field index of the location anError carries in the fields named
	aLineName and anOffsetName -- a line and column of aWrappedSource, whose
	``('' stands one before anExpressionStart -- or nil when it has none."

	| lineNumber offset |
	lineNumber := anError dynamicInstVarAt: aLineName.
	offset := anError dynamicInstVarAt: anOffsetName.
	((lineNumber isKindOf: Integer) and: [offset isKindOf: Integer]) ifFalse: [^ nil].
	^ anExpressionStart - 2
		+ (PythonParser ___indexIn___: aWrappedSource line: lineNumber offset: offset)

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fieldOffset___: aFieldStart of: aTok [
	"What an index into the field of aTok, an f-string, that starts at
	aFieldStart takes to be an index into the source, or nil when the
	tokenizer recorded no start for it."

	| anchor |
	anchor := aTok fieldStarts ifNil: [nil] ifNotNil: [:fs |
		fs detect: [:a | (a at: 1) = aFieldStart] ifNone: [nil]].
	anchor isNil ifTrue: [^ nil].
	^ (anchor at: 2) - (anchor at: 1)

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fieldSyntaxError___: aMessage token: aTok fieldAt: aFieldStart from: aStartIndex to: anEndIndex [
	"A SyntaxError about an f-string (or t-string) field's text from
	aStartIndex to the EXCLUSIVE anEndIndex, nil for a point.  The text is
	verbatim source, so an index into it maps to the source through the
	field's recorded start."

	| offset |
	offset := self ___fieldOffset___: aFieldStart of: aTok.
	offset isNil ifTrue: [^ SyntaxError signal: aMessage].
	^ PythonParser ___signal___: SyntaxError
		message: aMessage
		in: source from: aStartIndex + offset to: (anEndIndex ifNotNil: [:end | end + offset])

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fieldTokensIn___: aWrappedSource [
	"The tokens of a replacement field's expression, tokenized in the
	parentheses aWrappedSource adds around it -- which are left out."

	| fieldTokens |
	aWrappedSource isEmpty ifTrue: [^ OrderedCollection new].
	fieldTokens := (PythonTokenizer on: aWrappedSource) tokenize asOrderedCollection.
	[fieldTokens notEmpty and: [(fieldTokens last isOp: ')') not]]
		whileTrue: [fieldTokens removeLast].
	fieldTokens removeLast.
	fieldTokens removeFirst.
	^ fieldTokens

]

{ #category : 'Grail-validation' }
PythonParser >> ___firstNamedExprIn___: node [
	"The first NamedExprAst under node, or nil."

	| found |
	found := OrderedCollection new.
	self ___collectNamedExprsIn___: node into: found.
	^ found isEmpty ifTrue: [nil] ifFalse: [found first]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___firstTokenOfStatementAt___: anIndex [
	"The first token of the statement the token at anIndex is in."

	| index |
	index := anIndex.
	[self ___opensStatementAt___: index] whileFalse: [index := index - 1].
	^ tokens at: index

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___formatSpecJoinedStrFor: formatSpec at: locTok [
	"A field's format spec for ast.parse: an f-string of its own, so a spec
	with a nested field goes through the same child parse compiled code uses,
	and a literal one is its text alone."

	(formatSpec includes: ${) ifTrue: [^ self ___fstringSpecExprFor: formatSpec at: locTok].
	^ JoinedStrAst new
		values: (formatSpec isEmpty
			ifTrue: [#()]
			ifFalse: [{ self ___fstringPartToAst: #literal -> formatSpec from: locTok }]);
		from: locTok to: locTok;
		yourself

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___formattedValueOf: exprAst conversion: conversionChar formatSpec: formatSpec at: locTok [
	"A field as ast.parse answers it: CPython's FormattedValue, with the
	conversion as its code point (-1 for none) and the spec as a JoinedStr of
	its own -- empty for ``{x:}'', and holding a nested field's FormattedValue
	for ``{x:{width}}''."

	^ FormattedValueAst new
		value: exprAst;
		conversion: (conversionChar isNil ifTrue: [-1] ifFalse: [conversionChar codePoint]);
		format_spec: (formatSpec isNil
			ifTrue: [nil]
			ifFalse: [self ___formatSpecJoinedStrFor: formatSpec at: locTok]);
		from: locTok to: locTok;
		yourself

]

{ #category : 'Grail-target validation' }
PythonParser >> ___forTargetPrefixFrom___: start parsing: aBlock [
	"The value of aBlock over the longest run of tokens from start that it
	parses, as a PEG rule would read them, or nil when there is none.  The
	cursor is left where the reading stopped: after the run, or at the token
	aBlock could not accept.  An error with a message of its own is raised.
	A bare ``not'' met on the way does not move the generic error
	(___secondPass___:)."

	| failedAt value |
	position := start.
	^ self ___secondPass___: [
		value := [aBlock value] on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			failedAt := position.
			ex return: nil].
		failedAt isNil ifFalse: [
			(self ___endOfLongestRunFrom___: start before: failedAt
				parsing: [value := aBlock value]) isNil ifTrue: [value := nil].
			position := failedAt].
		value]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringContentSpanOf___: aToken [
	"The source indexes of the first and last characters between aToken's
	quotes, the bounds of an f-string's literal text for the positions
	ast.parse gives its parts -- or nil where they cannot be read off the
	source, as for a format spec's synthetic token.  An empty triple-quoted
	string is six quotes, and ``f'''' is two, which is why the length is
	checked as well as the three characters."

	| first last quote quoteSize |
	(aToken isFormatSpec or: [aToken position isNil or: [aToken endPosition isNil]])
		ifTrue: [^ nil].
	first := aToken position.
	last := aToken endPosition min: source size.
	[first <= last and: [((source at: first) == $' or: [(source at: first) == $"]) not]]
		whileTrue: [first := first + 1].
	first > last ifTrue: [^ nil].
	quote := source at: first.
	quoteSize := (last - first + 1 >= 6
		and: [(source at: first + 1) == quote and: [(source at: first + 2) == quote]])
			ifTrue: [3]
			ifFalse: [1].
	^ { first + quoteSize. last - quoteSize }

]

{ #category : 'Grail-parsing' }
PythonParser >> ___fstringDebugEqualsIn___: text [
	"Index of the trailing ``='' that makes a replacement field the
	self-documenting ``f'{expr=}''' form, or 0 when there is none.

	Trailing whitespace may follow it -- ``f'{ a = }''' is legal and keeps
	that spacing in the emitted text.  An ``='' preceded by = ! < > : belongs
	to a comparison or a walrus instead, so f'{a==10}' is an ordinary field."

	| i prev newline |
	i := text size.
	"CPython 3.14.8's _strip_interpolation_debug_expr: whitespace, and an
	explicit line continuation (a backslash ending a line), may follow the
	``=''."
	[newline := false.
	 [i > 0 and: [(text at: i) isSeparator]] whileTrue: [
		((text at: i) == Character lf or: [(text at: i) == Character cr])
			ifTrue: [newline := true].
		i := i - 1].
	 newline and: [i > 0 and: [(text at: i) == $\]]]
		whileTrue: [i := i - 1].
	i == 0 ifTrue: [^ 0].
	(text at: i) == $= ifFalse: [^ 0].
	i == 1 ifTrue: [^ i].
	prev := text at: i - 1.
	((prev == $=) or: [(prev == $!) or: [(prev == $<)
		or: [(prev == $>) or: [prev == $:]]]]) ifTrue: [^ 0].
	^ i

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringError___: aMessage token: aTok field: aFieldStart tokenAt: aFieldToken at: anExpressionStart [
	"An f-string field error over aFieldToken, a token of the field's
	expression as tokenized in parentheses -- so one before anExpressionStart."

	^ self ___fstringError___: aMessage token: aTok fieldAt: aFieldStart
		from: anExpressionStart - 2 + aFieldToken position
		to: anExpressionStart - 1 + aFieldToken endPosition

]

{ #category : 'Grail-parsing' }
PythonParser >> ___fstringError___: aMessage token: aTok fieldAt: aFieldStart from: aStartIndex to: anEndIndex [
	"An f-string (or t-string) field error over the field's text from
	aStartIndex to the EXCLUSIVE anEndIndex, mapped to the source as a single
	index is."

	^ self
		___fieldSyntaxError___: aTok fieldErrorPrefix , aMessage
		token: aTok fieldAt: aFieldStart from: aStartIndex to: anEndIndex

]

{ #category : 'Grail-parsing' }
PythonParser >> ___fstringError___: aMessage token: aTok fieldAt: aFieldStart index: anIndex [
	"An f-string (or t-string) field error, at the character CPython names:
	the field's text is verbatim source, so an index into it maps to the
	source through the field's recorded start."

	^ self ___fstringError___: aMessage token: aTok fieldAt: aFieldStart
		from: anIndex to: anIndex + 1

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringLineAt___: anIndex from: aToken [
	"The line source index anIndex is on, counted from aToken's start, whose
	line is known.  An f-string's parts lie inside its tokens, so the count is
	as short as the token, where one from the top of the module is not."

	| line lf |
	line := aToken line.
	lf := Character lf.
	aToken position to: (anIndex min: source size + 1) - 1 do: [:i |
		(source at: i) == lf ifTrue: [line := line + 1]].
	^ line

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringNesting___ [
	"How many f-strings or t-strings enclose the source this parser reads: 0
	for a module, one more for each replacement field's child parse
	(parseFStringLiteral).  A format spec's parse is part of the same string
	and keeps its field's count (___fstringSpecExprFor:at:)."

	^ fstringNesting ifNil: [0]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringNesting___: anInteger [

	fstringNesting := anInteger

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringPartToAst: assoc from: startTok [
	"Turn a (#literal -> string) or (#expr -> exprAst) pair into the
	matching AST node — literals become a ConstantAst, expr-parts are
	already AST nodes ready for the BinOp chain."

	assoc key == #literal ifTrue: [
		^ ConstantAst new
			value: assoc value;
			kind: nil;
			from: startTok to: startTok ; yourself
	].
	^ assoc value

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringSpanFrom___: aStart to: anEnd in: aToken [
	"{ first index. last index. first line. end line } of a part of aToken.
	The end line is the one CPython's EXCLUSIVE end lies on, the line of the
	character after the last: a part ending in a newline ends at column 0 of
	the next line, as the text after the field in ``f'''{x}\n''''' does."

	^ { aStart.
		anEnd.
		self ___fstringLineAt___: aStart from: aToken.
		self ___fstringLineAt___: anEnd + 1 from: aToken }

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringSpecExprFor: spec at: locTok [
	"Build an AST expression for a format spec containing {expr}
	placeholders (``f'{x:{width}.{precision}}''').  The spec is read as an
	f-string of its own, by a child parser over one synthetic FSTRING token,
	so a nested field gets everything a field outside a spec gets: its
	expression parsed as if parenthesized (``{ 1}''), quotes that may hold a
	brace (``{3:{'}'}>10}''), its own conversion and spec (``{1 + 1:1d}''),
	and the debug form (``{y=}'').  The scan this replaced matched braces
	blindly and parsed the text bare, so test_fstring could not compile.
	The child's declared names are propagated, as for any field.

	The spec of a t-string's field parses as an f-string too -- an
	Interpolation's format_spec is a str -- but its errors name the t-string
	(PythonToken >> beTemplateSpec): ``t'{x:{;}}''' said ``f-string: expecting
	a valid expression after '{''' (test_tstring test_syntax_errors)."

	| innerParser specAst specToken |
	innerParser := PythonParser basicNew source: ''.
	innerParser ___mangleClassStack___: self ___mangleClassStack___ copy.
	innerParser ___fstringNesting___: self ___fstringNesting___.
	"The spec's fields, anchored in THIS source as the field scan recorded
	them, so the child's errors and nodes are located in it -- an error in
	``f'{10:{ }}''' had no location at all (eval reported ``None'')."
	innerParser ___sourceText___: source.
	specToken := PythonToken type: #FSTRING value: spec line: locTok line position: locTok position.
	specToken beFormatSpecOf: locTok.
	specToken formatSpecLevel >= self class maximumFieldNesting ifTrue: [
		^ self ___syntaxError___: locTok fieldErrorPrefix , 'expressions nested too deeply' at: locTok].
	locTok isInTemplateString ifTrue: [specToken beTemplateSpec].
	"The f-string ended inside the field this spec belongs to, so a field of
	the spec left open is that same open field, and its error is the one
	the f-string's own token reports."
	locTok openFieldAt ifNotNil: [:anOpenPosition |
		specToken openFieldAt: anOpenPosition inSpec: locTok isOpenInFormatSpec].
	(specFieldStarts at: spec otherwise: nil) ifNotNil: [:starts | specToken fieldStarts: starts].
	specAst := innerParser ___parseFStringLiteralToken___: specToken.
	self ___noteErrorsOf___: innerParser movedBy: 0.
	innerParser ___variableStack___ do: [:innerScope |
		innerScope do: [:varName | self declareVariable: varName]].
	^ specAst

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___fstringSpecFrom___: aSpecBuffer [
	"A field's format spec as the str it is, from what the scan gathered: a
	string, or -- when the f-string holds a lone surrogate (#2674) -- an Array
	of Characters and the Integer code points of its surrogates, which becomes
	a PyStrSurrogate if any surrogate is in the spec itself, and a plain
	string otherwise (PyStrSurrogate class >> ___fromCodePoints___:)."

	(aSpecBuffer isKindOf: Array) ifFalse: [^ aSpecBuffer].
	^ PyStrSurrogate ___fromCodePoints___: (aSpecBuffer collect: [:each |
		each isCharacter ifTrue: [each codePoint] ifFalse: [each]])

]

{ #category : 'Grail-parsing' }
PythonParser >> ___ftstringExprWithBlankComments___: text [
	"A replacement field's source with a blank for each character of its
	comments, for the field's own parse.  A string is passed whole: what looks
	like a comment in one is text, or, in a field of a nested f-string, left
	for the parse of that string, whose debug text depends on it."

	| out i |
	(text includes: $#) ifFalse: [^ text].
	out := nil.
	i := 1.
	[i <= text size] whileTrue: [ | ch |
		ch := text at: i.
		(ch == $' or: [ch == $"])
			ifTrue: [
				i := (PythonTokenizer ___endOfLiteralIn___: text at: i) ifNil: [^ out ifNil: [text]]]
			ifFalse: [
				ch == $#
					ifTrue: [
						out isNil ifTrue: [out := text copy].
						[i <= text size and: [(text at: i) ~~ Character lf]] whileTrue: [
							out at: i put: Character space.
							i := i + 1]]
					ifFalse: [i := i + 1]]].
	^ out ifNil: [text]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___ftstringExprWithoutComments___: text [
	"A replacement field's source with its comments removed -- CPython's
	set_ftstring_expr (Parser/lexer/lexer.c), which builds both the debug
	text of ``f'{x=}''' and a t-string Interpolation's expression.  A ``#''
	outside a string literal drops the rest of its line but not the newline;
	a backslash copies the next character unread, so an escaped quote neither
	opens nor closes a string.  Quote tracking is CPython's own: any quote
	opens, only the same quote closes, which is right for the valid string
	tokens a field can hold.  Answers ``text'' itself (the identical object)
	when there is no comment."

	| out i ch inString quote |
	(text includes: $#) ifFalse: [^ text].
	out := WriteStream on: Unicode7 new.
	inString := false.
	i := 1.
	[i <= text size] whileTrue: [
		ch := text at: i.
		ch == $\
			ifTrue: [
				out nextPut: ch.
				i := i + 1.
				i <= text size ifTrue: [out nextPut: (text at: i)]]
			ifFalse: [
				(ch == $" or: [ch == $'])
					ifTrue: [
						inString
							ifFalse: [inString := true. quote := ch]
							ifTrue: [ch == quote ifTrue: [inString := false]].
						out nextPut: ch]
					ifFalse: [
						(ch == $# and: [inString not])
							ifTrue: [
								[i <= text size and: [(text at: i) ~= Character lf]]
									whileTrue: [i := i + 1].
								i <= text size ifTrue: [out nextPut: Character lf]]
							ifFalse: [out nextPut: ch]]].
		i := i + 1].
	"A ``#'' inside a string literal removes nothing."
	^ out contents = text ifTrue: [text] ifFalse: [out contents]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___funcTypeInput___: aBoolean [
	"Parse by CPython's func_type rule rather than as a module (PythonParser
	class >> parseFuncTypeInput:)."

	funcTypeInput := aBoolean

]

{ #category : 'Grail-parsing' }
PythonParser >> ___furthestReadOf___: aParser [
	"How far a parse of aParser's tokens reads them (furthestRead), for a
	parse that did not record it.  The receiver is told what kind of input it
	reads and has parsed nothing."

	source := aParser ___source___.
	tokens := aParser ___sourceTokens___.
	sourceTokens := tokens.
	self ___startParse___.
	self ___noteReads___.
	[self parseModule] on: SyntaxError do: [:ex | ex return: nil].
	^ furthestRead

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___hasTopLevelLambda___: anExpressionText [
	"Whether anExpressionText, the text of a replacement field up to its
	format spec, has a lambda outside brackets -- not ``{(lambda: 1)}'', and not
	a name that merely starts with it, ``{lambdax}''.  Tokenized parenthesised,
	as the field is parsed, so a multi-line field has no NEWLINE tokens; text
	the tokenizer refuses answers false and is left to the parse to report."

	| fieldTokens depth |
	fieldTokens := [PythonTokenizer tokenize: '(' , anExpressionText , ')']
		on: SyntaxError do: [:ex | ex return: #()].
	depth := 0.
	2 to: fieldTokens size do: [:i |
		| token |
		token := fieldTokens at: i.
		((token isKeyword: 'lambda') and: [depth = 0]) ifTrue: [^ true].
		((token isOp: '(') or: [(token isOp: '[') or: [token isOp: '{']]) ifTrue: [depth := depth + 1].
		((token isOp: ')') or: [(token isOp: ']') or: [token isOp: '}']]) ifTrue: [depth := depth - 1]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___headerColonAfter___: anIndex [
	"The index of the ``:'' that ends a compound statement's header, searching
	after anIndex outside brackets -- past a def's ``-> R'' -- or nil at the
	end of the line."

	| end |
	end := anIndex.
	[end < tokens size and: [(tokens at: end + 1) isNewline not]]
		whileTrue: [end := end + 1].
	self ___topLevelFrom: anIndex + 1 to: end do: [:k |
		((tokens at: k) isOp: ':') ifTrue: [^ k]].
	^ nil

]

{ #category : 'Grail-token access' }
PythonParser >> ___hexPairs___: aString [
	"Two lowercase hex digits per UTF-8 byte."

	| out |
	out := WriteStream on: String new.
	aString encodeAsUTF8 asByteArray do: [:byte |
		out nextPut: ('0123456789abcdef' at: (byte bitShift: -4) + 1).
		out nextPut: ('0123456789abcdef' at: (byte bitAnd: 15) + 1)].
	^ out contents

]

{ #category : 'Grail-node construction' }
PythonParser >> ___illegalStoreTargetDesc___: anExpr [
	"Answer a CPython-style noun for anExpr when it can NEVER be an assignment
	(store) target, else nil.  Deliberately PERMISSIVE -- it flags only the
	comprehension / generator-expression forms (``{k: v for ...} = 5'' is
	``cannot assign to dict comprehension'', test_dictcomps
	test_illegal_assignment) and lets every other node through, so ordinary
	Name / Attribute / Subscript / tuple / list / starred targets are
	unaffected.  (The stricter augmented-assignment rule -- only a single
	simple target -- is enforced separately at the ``+='' parse site.)

	A CONSTANT is the other form that can never be a target: ``None = 1'',
	``with mock as None:'' and ``with mock as (foo, None, bar):'' are all
	SyntaxError in CPython, and Grail used to accept every one of them and
	emit code that silently did the wrong thing.  test_with's
	testAssignmentToNoneError / ...TupleOnlyContainingNone... /
	...TupleContainingNone... are three tests on exactly this.

	CPython appends ``here. Maybe you meant '==' instead of '='?'' when the
	target is a literal in an ``='' STATEMENT specifically; this hook is
	shared by every store context (with-as and for-targets get the bare
	message), so it emits the bare noun in all of them."

	(anExpr isKindOf: DictCompAst) ifTrue: [^ 'dict comprehension'].
	(anExpr isKindOf: ListCompAst) ifTrue: [^ 'list comprehension'].
	(anExpr isKindOf: SetCompAst) ifTrue: [^ 'set comprehension'].
	(anExpr isKindOf: GeneratorExpAst) ifTrue: [^ 'generator expression'].
	(anExpr isKindOf: ConstantAst) ifTrue: [
		"CPython names the three keyword constants; every other literal
		(number, string, ellipsis, ...) is just ``literal''."
		anExpr value == nil ifTrue: [^ 'None'].
		anExpr value == true ifTrue: [^ 'True'].
		anExpr value == false ifTrue: [^ 'False'].
		^ 'literal'].
	^ nil

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___inCasePattern___: anIndex [
	"Is the token at anIndex in a case's patterns (casePatterns): after the
	soft keyword ``case'' and before the end of the patterns, or anywhere
	after it if they never ended?  CPython parses those tokens as patterns in
	both passes and never as an expression, so none of invalid_expression's
	rules applies there.  A bracket is no subscript to read again as a list
	(``case [1 ('' is invalid syntax at the ``('', #3342), and a string is no
	expression to be interrupted (``case ['a' y 'b']:'',
	___signalStringInterruptionBefore___:)."

	casePatterns isNil ifTrue: [^ false].
	^ casePatterns anySatisfy: [:each |
		(each at: 1) <= anIndex
			and: [(each at: 2) isNil or: [anIndex < (each at: 2)]]]

]

{ #category : 'Grail-type comments' }
PythonParser >> ___indentedBlockMessage___: aHeader [
	"CPython's IndentationError for a block that is not indented, naming the
	header ___expectColon___:header:forced: recorded -- ``expected an indented
	block after 'if' statement on line 1'' -- or not, with no header or when a
	type comment followed its colon (___claimHeaderTypeComment___)."

	(aHeader isNil or: [aHeader size > 2]) ifTrue: [^ 'expected an indented block'].
	^ 'expected an indented block after ' , (aHeader at: 1)
		, ' on line ' , (aHeader at: 2) printString

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___indexOfClose___: openIndex [
	"The index of the bracket closing the one at openIndex, counting all three
	kinds, or nil."

	| depth |
	depth := 0.
	openIndex to: tokens size do: [:k |
		| t |
		t := tokens at: k.
		((t isOp: '(') or: [(t isOp: '[') or: [t isOp: '{']]) ifTrue: [depth := depth + 1].
		((t isOp: ')') or: [(t isOp: ']') or: [t isOp: '}']]) ifTrue: [
			depth := depth - 1.
			depth = 0 ifTrue: [^ k]]].
	^ nil

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___indexOfMatchingDedent___: indentIndex [
	| depth |
	depth := 0.
	indentIndex to: tokens size do: [:k |
		| t |
		t := tokens at: k.
		t type == #INDENT ifTrue: [depth := depth + 1].
		t type == #DEDENT ifTrue: [
			depth := depth - 1.
			depth = 0 ifTrue: [^ k]]].
	^ nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___innermostOpenerAt___: anIndex [
	"The index of the innermost bracket open at the token at anIndex -- that
	token's own when it opens one -- or nil when none is."

	| depth index tok |
	depth := 0.
	index := anIndex.
	[index >= 1] whileTrue: [
		tok := tokens at: index.
		(depth = 0 and: [tok type == #NEWLINE]) ifTrue: [^ nil].
		(#(')' ']' '}') anySatisfy: [:k | tok isOp: k]) ifTrue: [depth := depth + 1].
		(#('(' '[' '{') anySatisfy: [:k | tok isOp: k]) ifTrue: [
			depth = 0 ifTrue: [^ index].
			depth := depth - 1].
		index := index - 1].
	^ nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___inputEndsInCommentLine___ [
	"Whether the input's last line is only a comment, after any indentation,
	and has no newline of its own.  Exec input always ends in a newline
	(PythonParser class >> ___execInputText___:evalInput:); single input is
	read as given."

	| i c |
	(source isEmpty or: [source last == Character lf]) ifTrue: [^ false].
	i := source size.
	[i >= 1 and: [(source at: i) ~~ Character lf]] whileTrue: [i := i - 1].
	i := i + 1.
	[i <= source size and: [(c := source at: i) == Character space
		or: [c == Character tab or: [c codePoint == 12]]]]
			whileTrue: [i := i + 1].
	^ i <= source size and: [(source at: i) == $#]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___inputEndsInIndentedLine___ [
	"Whether the input's last line has no newline of its own and is only
	whitespace at a column past the left margin, counted as CPython's lexer
	counts it (PythonTokenizer >> readIndentation): a tab to the next multiple
	of eight, a form feed back to zero.  Such a line is indented, not blank,
	because the end of the input follows it (PythonTokenizer >> tokenizeLine);
	exec input always ends in a newline (PythonParser class >>
	___execInputText___:evalInput:), so only eval, single and func_type input
	can end this way."

	| i c col |
	(source isEmpty or: [source last == Character lf]) ifTrue: [^ false].
	i := source size.
	[i >= 1 and: [(source at: i) ~~ Character lf]] whileTrue: [i := i - 1].
	col := 0.
	[(i := i + 1) <= source size] whileTrue: [
		c := source at: i.
		c == Character space
			ifTrue: [col := col + 1]
			ifFalse: [
				c == Character tab
					ifTrue: [col := (col // 8 + 1) * 8]
					ifFalse: [
						c codePoint == 12
							ifTrue: [col := 0]
							ifFalse: [^ false]]]].
	^ col > 0
]

{ #category : 'Grail-parsing' }
PythonParser >> ___invalidComprehensionReadsToTheEndFrom___: anIndex [
	"Would invalid_comprehension (Grammar/python.gram), parsing from the ``['',
	``{'' or ``('' at anIndex, read to the end of the input?  After a ``[''
	or a ``{'' it parses the first item, then any after a comma, each with the
	error rules on and, unless starred, as a named expression (``if z{y.z :=
	1'' reads past the walrus, #3255), and a comprehension's clauses after a comma or a starred
	first item (``[*a {b, c'', ``x.a[b, c for'',
	___comprehensionClausesReadToTheEndAt___:).  After a ``('' only a starred
	first item and the clauses right after it (``f(*b for''; ``(*a, b for''
	is invalid syntax).  Grail's displays read no ``for'' there, so its parse
	stops at it."

	| index stop starred comma paren |
	(anIndex >= 1 and: [anIndex < tokens size]) ifFalse: [^ false].
	paren := (tokens at: anIndex) isOp: '('.
	(paren or: [((tokens at: anIndex) isOp: '[') or: [(tokens at: anIndex) isOp: '{']])
		ifFalse: [^ false].
	(paren and: [((tokens at: anIndex + 1) isOp: '*') not]) ifTrue: [^ false].
	index := anIndex + 1.
	comma := false.
	[index >= tokens size ifTrue: [^ true].
	 starred := (tokens at: index) isOp: '*'.
	 starred ifTrue: [
		index := index + 1.
		index >= tokens size ifTrue: [^ true]].
	 (starred not and: [self ___namedExpressionReadsToTheEndFrom___: index])
		ifTrue: [^ true].
	 (self ___readsToTheEndFrom___: index withErrorRules: true) ifTrue: [^ true].
	 stop := self ___endOfExpressionFrom___: index.
	 stop notNil and: [paren not and: [(tokens at: stop) isOp: ',']]]
		whileTrue: [
			index := stop + 1.
			comma := true].
	(stop notNil and: [comma or: [starred]]) ifFalse: [^ false].
	^ self ___comprehensionClausesReadToTheEndAt___: stop

]

{ #category : 'Grail-parsing' }
PythonParser >> ___invalidExpressionOpensAt___: anIndex [
	"Does invalid_expression's first alternative (Grammar/python.gram) parse
	from the token at anIndex?  It opens with a lookahead on tokens,
	``!(NAME STRING | SOFT_KEYWORD)'': not at a soft keyword, nor at a NAME a
	string follows, the shapes of a misspelt statement or string prefix.  An
	f-string or t-string is not a STRING token: the missing comma in
	``f(foo f's' b)'' starts at foo, and in ``f(foo 's' b)'' at the string."

	| first next |
	first := tokens at: anIndex.
	first isName ifFalse: [^ true].
	(#('_' 'match' 'case' 'type') includes: first value) ifTrue: [^ false].
	next := tokens at: anIndex + 1.
	^ (next isString or: [next isBytes]) not

]

{ #category : 'Grail-parsing' }
PythonParser >> ___invalidStarExpressionIn___: aBlock [
	"Evaluate aBlock, which parses the operand of a ``*'' standing where
	CPython's grammar has a starred_expression -- an argument, a subscript
	element, the first element of a bracketed display -- and answer the
	operand.

	When it fails with plain invalid syntax, the operand is read again as
	CPython reads it there, as an EXPRESSION.  One that parses --
	``[*not x]'', where a display's star takes only a bitwise_or -- keeps
	aBlock's own error, and a more specific error from either parse is the
	one raised.

	One that does not parse even so is ``Invalid star expression''
	(invalid_starred_expression, a bare ``*''), at the token that stopped it
	-- ``f(*)'', ``A[*:]'', ``[*(1:2)]'' -- but only when no PREFIX of it
	parses either.  CPython's ``'*' expression'' takes the longest prefix
	that does, so in ``f(*b +)'' it has matched ``*b'', and the error is the
	enclosing rule's: plain invalid syntax at the ``)'', which is aBlock's
	own (#3511).  After a ``pass'', ``break'' or ``continue'' it is at the
	token where invalid_expression stopped looking for an ``if'' and an
	``else'' (___endOfStatementBeforeIfFrom___:).  The second read happens only on the way to an error, so a valid operand is
	parsed once."

	| start error failed |
	start := position.
	error := [^ aBlock value] on: SyntaxError do: [:ex |
		(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
		failed := position.
		ex return: (self ___errorRecordOf___: ex)].
	"Read again from here, not from the handler: that runs on top of the
	failed parse, and with a ``*'' inside a ``*'' the stacks added up."
	(self ___starExpressionErrorAt___: start)
		ifNil: [position := failed]
		ifNotNil: [:found | error := found].
	^ PythonParser ___signal___: (error at: 1) message: (error at: 2) located: (error at: 3)

]

{ #category : 'Grail-parsing' }
PythonParser >> ___invalidSyntaxAt___: aTok [
	"CPython's generic error: ``invalid syntax'' at the token the parse could
	not accept, or past it where CPython had read further (___tokenReadPast___:).
	A tokenizer error later in the source is reported instead, as
	CPython's _PyPegen_tokenize_full_source_to_check_for_errors does -- and
	Grail's tokenizer has already run over the whole source, so nothing is
	left to report here."

	aTok isNil ifTrue: [^ SyntaxError signal: 'invalid syntax'].
	self ___refuseTypeCommentBefore___: aTok.
	(aTok type == #INDENT) ifTrue: [
		^ self ___raise___: IndentationError message: 'unexpected indent' atIndent: aTok].
	(aTok type == #DEDENT) ifTrue: [^ self ___signalUnexpectedUnindentAt___: aTok].
	self ___signalRuleErrorBefore___: aTok.
	^ self ___syntaxError___: 'invalid syntax' at: (self ___tokenReadPast___: aTok)

]

{ #category : 'Grail-target validation' }
PythonParser >> ___invalidTarget___: aNode kind: aKind [
	"CPython's _PyPegen_get_invalid_target: the first sub-expression of aNode
	that cannot be an assignment (aKind #star), for-loop (#for) or del (#del)
	target, or nil.  Names, attributes and subscripts are targets; tuples and
	lists are when all their elements are; a starred one is, except in del."

	| child |
	aNode isNil ifTrue: [^ nil].
	((aNode isKindOf: TupleAst) or: [aNode isKindOf: ListAst]) ifTrue: [
		aNode elts do: [:each |
			child := self ___invalidTarget___: each kind: aKind.
			child isNil ifFalse: [^ child]].
		^ nil].
	(aNode isKindOf: StarredAst) ifTrue: [
		aKind == #del ifTrue: [^ aNode].
		^ self ___invalidTarget___: aNode value kind: aKind].
	(aNode isKindOf: CompareAst) ifTrue: [
		"``for x in y'' read as an expression is the comparison ``x in y''.
		Any other comparison names no target at all: ``for i < (): pass'' is
		plain invalid syntax, not ``cannot assign to comparison''."
		aKind == #for ifTrue: [
			^ (aNode cmpopList first isKindOf: InAst)
				ifTrue: [self ___invalidTarget___: aNode left kind: aKind]
				ifFalse: [nil]].
		^ aNode].
	((aNode isKindOf: NameAst) or: [(aNode isKindOf: SubscriptAst)
		or: [aNode isKindOf: AttributeAst]]) ifTrue: [^ nil].
	^ aNode

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isAtomStart___: aTok [
	"Could an atom -- a name, a literal or a display -- begin at aTok?  What
	___canStartExpression___: allows, less the operators, ``lambda'',
	``await'' and ``not''."

	aTok isNil ifTrue: [^ false].
	(#(#NAME #NUMBER #STRING #FSTRING #BYTES #TSTRING) includes: aTok type) ifTrue: [^ true].
	(aTok type == #KEYWORD) ifTrue: [
		^ #('None' 'True' 'False') anySatisfy: [:k | aTok isKeyword: k]].
	(aTok type == #OP) ifTrue: [
		^ #('(' '[' '{' '...') anySatisfy: [:k | aTok isOp: k]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isAugmentedAssignment___: aTok [
	"Is aTok the operator of an augmented assignment?"

	^ #('+=' '-=' '*=' '/=' '//=' '%=' '@=' '&=' '|=' '^=' '>>=' '<<=' '**=')
		anySatisfy: [:each | aTok isOp: each]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___isBareGenerator___: anExpression in: aWrappedSource [
	"Whether anExpression, parsed from a replacement field's text in the
	parentheses aWrappedSource adds, is a generator only those parentheses
	made: a field is an annotated_rhs, so ``f'{x for x in y}''' is refused at
	the ``for'' (test_fstring), while ``f'{(x for x in y)}''' is a generator."

	| fieldTokens level |
	(anExpression isKindOf: GeneratorExpAst) ifFalse: [^ false].
	fieldTokens := self ___fieldTokensIn___: aWrappedSource.
	(fieldTokens first isOp: '(') ifFalse: [^ true].
	level := 0.
	fieldTokens doWithIndex: [:each :index |
		each type == #OP ifTrue: [
			(#('(' '[' '{') includes: each value) ifTrue: [level := level + 1].
			(#(')' ']' '}') includes: each value) ifTrue: [level := level - 1]].
		(level = 0 and: [index < fieldTokens size]) ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isBareStatementKeyword___: aTok [
	"Is aTok a pass, break or continue, a statement invalid_expression parses
	where an expression was due (___statementBeforeIfReadsToTheEndFrom___:)?"

	^ aTok notNil
		and: [(aTok isKeyword: 'pass')
		or: [(aTok isKeyword: 'break') or: [aTok isKeyword: 'continue']]]

]

{ #category : 'Grail-target validation' }
PythonParser >> ___isBitwiseOrLevel___: aNode [
	"Would CPython's bitwise_or rule have parsed exactly aNode?  Not when it is
	a comparison, a not, a boolean operation, a conditional, a lambda, a
	starred or named expression, or a yield -- unless it is parenthesised,
	which makes it an atom."

	(self ___isParenthesized___: aNode) ifTrue: [^ true].
	^ ((aNode isKindOf: CompareAst) or: [(aNode isKindOf: NotAst)
		or: [(aNode isKindOf: BoolOpAst) or: [(aNode isKindOf: IfExpAst)
		or: [(aNode isKindOf: LambdaAst) or: [(aNode isKindOf: StarredAst)
		or: [(aNode isKindOf: NamedExprAst) or: [(aNode isKindOf: YieldAst)
		or: [aNode isKindOf: YieldFromAst]]]]]]]]) not

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isBracketed___: anError in: aWrappedSource [
	"Does anError, of the child parse of aWrappedSource, start inside a bracket
	of the field's own -- one besides the parenthesis the field is parsed in?
	Not where a string opens the field: CPython's error pass does not read
	past it, so ``f'{''s'' + (x = 1)}''' is the stray ``+'' (#3690)."

	| start depth fieldTokens |
	start := PythonParser ___indexIn___: aWrappedSource
		line: (anError dynamicInstVarAt: #'lineno')
		offset: (anError dynamicInstVarAt: #'offset').
	depth := 0.
	fieldTokens := self ___fieldTokensIn___: aWrappedSource.
	(fieldTokens isEmpty or: [fieldTokens first isAnyString]) ifTrue: [^ false].
	fieldTokens do: [:each |
		each position >= start ifTrue: [^ depth > 0].
		(#('(' '[' '{') anySatisfy: [:op | each isOp: op]) ifTrue: [depth := depth + 1].
		(#(')' ']' '}') anySatisfy: [:op | each isOp: op]) ifTrue: [depth := depth - 1]].
	^ false

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___isCaptureTargetAt___: anIndex [
	"Does CPython's pattern_capture_target, ``!""_"" NAME !('.' | '(' |
	'=')'', take the token at anIndex?  So ``case y as z[1]:'' binds the z
	and then fails at the ``['', and ``case y as z = 1:'' does not bind it,
	but is invalid_as_pattern's ``cannot use name as pattern target''
	(#3385).  An ``=='' is not an ``=''."

	| tok next |
	anIndex > tokens size ifTrue: [^ false].
	tok := tokens at: anIndex.
	(tok isName and: [tok value asString ~= '_']) ifFalse: [^ false].
	anIndex + 1 > tokens size ifTrue: [^ true].
	next := tokens at: anIndex + 1.
	^ (#('.' '(' '=') anySatisfy: [:k | next isOp: k]) not

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isDictionaryError___: anError [
	"Is anError one a dictionary display raises about its own pairs?
	CPython's dict has the alternative ``'{' invalid_double_starred_kvpairs
	'}''.  Its parser generator tests whether the error rules are on only
	before an alternative that is a single invalid_ rule, so this one runs
	with the rules off as well (dict_rule, Parser/parser.c)."

	^ #('expression expected after dictionary key and '':'''
		'cannot use a starred expression in a dictionary value'
		''':'' expected after dictionary key')
			includes: (self ___messageOf___: anError)

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isDirectlyInArgumentsAt___: anIndex [
	"Is the token at anIndex directly in a call's or a class's argument list,
	in no other bracket inside it?"

	| opener |
	opener := self ___innermostOpenerAt___: anIndex - 1.
	^ opener notNil
		and: [((tokens at: opener) isOp: '(')
		and: [opener > 1
		and: [(self ___endsExpression___: (tokens at: opener - 1))
		and: [(self ___bracketOpensNameList___: opener) not]]]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isEndOfInputToken___: aTokOrNode [
	"Whether aTokOrNode is a token the end of the input supplies, not its text:
	the NEWLINE ending eval or single input that has no newline of its own, or
	the ENDMARKER.  Grail places both one past the last character; CPython
	gives them no column (col_offset -1, Parser/pegen.c, initialize_token),
	and how it then places an error at one depends on how the error is raised
	(___signalAtEndOfInput___:message:offset:endOffset:)."

	^ (aTokOrNode isKindOf: PythonToken)
		and: [(aTokOrNode type == #NEWLINE or: [aTokOrNode type == #ENDMARKER])
		and: [aTokOrNode position isNil or: [aTokOrNode position > source size]]]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___isExpression___: aWrappedSource [
	"Whether aWrappedSource -- part of a replacement field's text, in
	parentheses -- is an expression as a field takes one: all of it, and not a
	generator the parentheses made (CPython's annotated_rhs)."

	^ [| parser expression |
		parser := PythonParser basicNew source: aWrappedSource.
		parser ___mangleClassStack___: self ___mangleClassStack___ copy.
		expression := parser parseExpression.
		(parser peek isNil or: [parser peek isNewline or: [parser peek isEndMarker]])
			and: [(self ___isBareGenerator___: expression in: aWrappedSource) not]]
		on: SyntaxError do: [:ex | ex return: false]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isInsideAToken___: aSyntaxError [
	"Whether aSyntaxError is located inside a token, not at the start of one:
	in a field of an f-string, which is one token here."

	| lineno offset index |
	lineno := aSyntaxError dynamicInstVarAt: #'lineno'.
	offset := aSyntaxError dynamicInstVarAt: #'offset'.
	((lineno isKindOf: Integer) and: [(offset isKindOf: Integer) and: [offset > 0]])
		ifFalse: [^ false].
	index := PythonParser ___indexIn___: source line: lineno offset: offset.
	^ tokens anySatisfy: [:tok |
		tok position notNil and: [tok endPosition notNil
			and: [tok position < index and: [index <= tok endPosition]]]]

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___isKeywordArgument___: aSegment [
	"``name=value'' or ``**mapping'' -- the class arguments that must follow
	every base, so the generic base goes before the first of them."

	| t |
	t := tokens at: aSegment first.
	(t isOp: '**') ifTrue: [^ true].
	^ aSegment size > 1 and: [t isName and: [(tokens at: (aSegment at: 2)) isOp: '=']]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isLambdaParameterSeparator___: anIndex within: anOpener [
	"Is the comma at anIndex one between a lambda's parameters: is a lambda
	open at it inside the bracket at anOpener, with no colon of its own yet
	(``f(lambda x, pass'')?"

	| depth index tok |
	depth := 0.
	index := anIndex - 1.
	[index > anOpener] whileTrue: [
		tok := tokens at: index.
		(#(')' ']' '}') anySatisfy: [:k | tok isOp: k]) ifTrue: [depth := depth + 1].
		(#('(' '[' '{') anySatisfy: [:k | tok isOp: k]) ifTrue: [depth := depth - 1].
		depth = 0 ifTrue: [
			(tok isOp: ':') ifTrue: [^ false].
			(tok isKeyword: 'lambda') ifTrue: [^ true]].
		index := index - 1].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isLegacyStatementName___: anIndex in: fieldTokens [
	"Whether the token at anIndex is a name that an expression starts with, the
	head of CPython's invalid_legacy_expression: NAME !'(' star_expressions."

	| before |
	anIndex < 1 ifTrue: [^ false].
	((fieldTokens at: anIndex) type == #NAME) ifFalse: [^ false].
	anIndex = 1 ifTrue: [^ true].
	before := fieldTokens at: anIndex - 1.
	^ (before isOp: ',') or: [(before isOp: '=') or: [(before isKeyword: 'else')
		or: [(before isKeyword: 'yield') or: [before isKeyword: 'from']]]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isMissingComma___: aSyntaxError [
	"Is aSyntaxError invalid_expression's missing comma?"

	| message |
	message := self ___messageOf___: aSyntaxError.
	^ (message isKindOf: CharacterCollection)
		and: [message beginsWith: 'invalid syntax. Perhaps you forgot a comma']

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___isOpenField___: aFieldStart of: anFString [
	"Whether the replacement field starting at aFieldStart is the one
	anFString ended inside of: its last."

	^ anFString openFieldAt notNil
		and: [anFString fieldStarts notNil
		and: [(anFString fieldStarts last at: 1) = aFieldStart]]

]

{ #category : 'Grail-target validation' }
PythonParser >> ___isParenthesized___: aNode [
	"Is aNode written inside its own parentheses -- ``(yield)'', ``(a + b)''?
	The tree keeps no record of a group, but the tokens do: the token before
	the node's first is ``('' and the one after its last is the matching ``)''."

	| i close |
	i := self ___tokenIndexAt___: aNode position.
	i <= 1 ifTrue: [^ false].
	((tokens at: i - 1) isOp: '(') ifFalse: [^ false].
	close := self ___indexOfClose___: i - 1.
	close isNil ifTrue: [^ false].
	^ (tokens at: close - 1) endPosition = aNode endPosition

]

{ #category : 'Grail-target validation' }
PythonParser >> ___isParenthesizedTuple___: aNode [
	"Is aNode a tuple written with its own parentheses -- (a, b)'', not
	a, b'' or (a), b''?"

	| i close |
	(aNode isKindOf: TupleAst) ifFalse: [^ false].
	i := self ___tokenIndexAt___: aNode position.
	(i = 0 or: [((tokens at: i) isOp: '(') not]) ifTrue: [^ false].
	close := self ___indexOfClose___: i.
	^ close notNil and: [(tokens at: close) endPosition = aNode endPosition]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isRaisedWithoutErrorRules___: aSyntaxError [
	"Does CPython raise aSyntaxError before it parses the source again with
	the error rules on, or only after a whole parse?  Its tokenizer's errors,
	the errors of a string's own text, a dictionary's, the
	refusal of a second statement in single input, and the ``:'' it demands
	after an else, a try or a finally (``&&':''' in Grammar/python.gram)."

	| message index |
	(self ___isDictionaryError___: aSyntaxError) ifTrue: [^ true].
	message := self ___messageOf___: aSyntaxError.
	(message isKindOf: CharacterCollection) ifFalse: [^ true].
	message = 'expected '':''' ifTrue: [
		index := self ___tokenIndexOf___: aSyntaxError.
		^ index notNil and: [index > 1 and: [#('else' 'try' 'finally') anySatisfy: [:each |
			(tokens at: index - 1) isKeyword: each]]]].
	((message beginsWith: 'f-string: ') or: [message beginsWith: 't-string: ']) ifTrue: [
		message := message copyFrom: 11 to: message size.
		^ message = 'expecting ''}''' or: [#('expressions nested too deeply' 'unmatched '
			'single ''}''' 'invalid conversion character ''' 'conversion type must come right after')
				anySatisfy: [:each | message beginsWith: each]]].
	^ message = 'cannot mix bytes and nonbytes literals'
		or: [#('multiple statements found ' '(unicode error)' '(value error)' 'bytes can only contain ASCII' 'unmatched '
			'closing parenthesis ' 'unterminated ' 'invalid character ' 'invalid non-printable character'
			'unexpected character after line continuation' 'unexpected EOF' 'invalid decimal literal'
			'invalid hexadecimal literal' 'invalid octal literal' 'invalid binary literal'
			'invalid imaginary literal' 'invalid digit ' 'leading zeros in decimal'
			'unindent does not match' 'inconsistent use of tabs')
				anySatisfy: [:each | message beginsWith: each]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isRepeatedStarBefore___: endOp annotations: aBoolean [
	"At a second ``*'' among parameters: does CPython name it?  Only when a
	comma or a whole parameter with no default follows (invalid_parameters_kwds
	and its lambda twin); any other is plain invalid syntax, ``def f(*a, *)''."

	^ self ___lookAheadAt___: position + 1 do: [
		(self atOp: ',') or: [
			(self peek notNil and: [self peekType == #NAME]) and: [
				[self parseSingleParamWithAnnotations: aBoolean.
				 (self atOp: ',') or: [self atOp: endOp]]
					on: SyntaxError do: [:ex | ex return: false]]]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___isTargetAt___: anIndex error: aSyntaxError [
	"Did CPython take the subscript at anIndex, where an expression could
	start, as a target?  The target rules come before the error rules, so it
	is one only where its statement parsed as far as the target needs: a
	del's to the end of the statement, a for's to its ``in'', a with's to the
	mark after it, an assignment's to its operator.  aSyntaxError refusing an
	assignment in that statement means none did."

	| first end depth tok failed |
	failed := self ___positionOf___: aSyntaxError.
	failed isNil ifTrue: [^ false].
	first := self ___firstTokenOfStatementAt___: anIndex.
	end := self ___endOfParseBy___: #parsePrimary from: anIndex withErrorRules: false.
	(end isNil or: [end > tokens size]) ifTrue: [^ false].
	(anIndex > 1 and: [(tokens at: anIndex - 1) isKeyword: 'as']) ifTrue: [
		^ ((first isKeyword: 'with') or: [first isKeyword: 'async'])
			and: [#(',' ':' ')') anySatisfy: [:each | (tokens at: end) isOp: each]]].
	(self ___innermostOpenerAt___: anIndex - 1) ifNotNil: [:opener |
		"``[x for print [b] in c]'', and ``(print [b]): c''."
		((tokens at: anIndex - 1) isKeyword: 'for') ifTrue: [^ true].
		^ opener = (anIndex - 1) and: [((tokens at: opener) isOp: '(')
			and: [(self ___opensStatementAt___: opener)
			and: [((tokens at: end) isOp: ')') and: [(tokens at: end + 1) isOp: ':']]]]].
	((tokens at: end) isOp: ':') ifTrue: [
		(self ___opensStatementAt___: anIndex) ifTrue: [
			^ (tokens at: end + 1) position < failed]].
	(anIndex > 1 and: [((tokens at: anIndex - 1) isOp: ':')
		and: [(self ___opensStatementAt___: anIndex) not]]) ifTrue: [^ false].
	depth := 0.
	end to: tokens size do: [:index |
		tok := tokens at: index.
		(#('(' '[' '{') anySatisfy: [:each | tok isOp: each]) ifTrue: [depth := depth + 1].
		(#(')' ']' '}') anySatisfy: [:each | tok isOp: each]) ifTrue: [depth := depth - 1].
		(tok isEndMarker or: [tok position notNil and: [tok position >= failed]]) ifTrue: [^ false].
		depth = 0 ifTrue: [
			(tok type == #NEWLINE or: [tok isOp: ';']) ifTrue: [^ first isKeyword: 'del'].
			(tok isOp: ':') ifTrue: [^ false].
			((tok isKeyword: 'in') and: [(first isKeyword: 'for') or: [first isKeyword: 'async']])
				ifTrue: [^ true].
			(self ___isAugmentedAssignment___: tok) ifTrue: [
				^ index = end and: [self ___opensStatementAt___: anIndex]].
			(tok isOp: '=') ifTrue: [
				^ ((self ___refusesAnAssignment___: aSyntaxError)
					and: [(self ___statementAt___: index reaches: failed)
					and: [((tokens indexOf: first) to: anIndex - 1)
						allSatisfy: [:k | ((tokens at: k) isOp: '=') not]]]) not]]].
	^ false

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___isTripleQuoteIn: aString at: anIndex [
	"Is the quote at anIndex of aString the first of three identical ones?"

	| quote |
	quote := aString at: anIndex.
	^ anIndex + 2 <= aString size
		and: [(aString at: anIndex + 1) == quote and: [(aString at: anIndex + 2) == quote]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___itemsReadToTheEndFrom___: anIndex keywords: aBoolean [
	"Do the items CPython's error pass parses from the token at anIndex,
	separated by commas, read to the end of the input?  Each is an expression
	parsed with the error rules on, after a ``*'', or with aBoolean after a
	``**'' or a keyword's ``='' as well, and a comma after one reads the
	next: args, as invalid_arguments reads them after a generator expression's
	comma, and without aBoolean star_expressions, as invalid_legacy_expression
	reads its operand, where a ``**'' ends the items (``foo a, **b, (c'' is
	invalid syntax, #3520)."

	| index stop |
	index := anIndex.
	[(self ___readsToTheEndAt___: index) ifTrue: [^ true].
	 (((tokens at: index) isOp: '*')
		or: [aBoolean and: [(tokens at: index) isOp: '**']])
			ifTrue: [index := index + 1]
			ifFalse: [
				(aBoolean and: [(tokens at: index) type == #NAME
					and: [(tokens at: index + 1) isOp: '=']])
						ifTrue: [index := index + 2]].
	 (self ___readsToTheEndAt___: index) ifTrue: [^ true].
	 (self ___readsToTheEndFrom___: index withErrorRules: true) ifTrue: [^ true].
	 stop := self ___endOfExpressionFrom___: index.
	 stop notNil and: [(tokens at: stop) isOp: ',']]
		whileTrue: [index := stop + 1].
	^ false

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___joinedStrFromParts___: parts from: startTok spans: someSpans [
	"What ast.parse answers for an f-string: CPython's JoinedStr, holding the
	literal text -- adjacent pieces merged into one Constant, as CPython's
	parser merges them -- and a FormattedValue per field.  Only the ast
	module sees it; compiled code keeps the concatenation parseFStringLiteral
	builds, which is why the ast form answered a Call or a BinOp.

	someSpans holds the source span of each literal piece parseFStringLiteral
	could place.  A merged Constant runs from its first piece's start to its
	last piece's end, as CPython's does: ``f'a{x}b' 'c''' gives 'bc' the
	columns from the b to the end of the second token, quotes included.  A
	run with a piece that has no span is placed at the literal's first token,
	where every part used to be (test_fstring
	test_ast_line_numbers_multiline_fstring)."

	| values literal span flush |
	values := OrderedCollection new.
	literal := nil.
	span := nil.
	flush := [
		literal isNil ifFalse: [| constant |
			constant := self ___fstringPartToAst: #literal -> literal from: startTok.
			span isNil ifFalse: [self ___locate___: constant span: span].
			values add: constant.
			literal := nil]].
	parts do: [:part | | partSpan |
		part key == #literal
			ifTrue: [
				partSpan := someSpans isNil ifTrue: [nil] ifFalse: [someSpans at: part otherwise: nil].
				literal isNil
					ifTrue: [
						literal := part value.
						span := partSpan]
					ifFalse: [
						literal := literal , part value.
						span := (span notNil and: [partSpan notNil])
							ifTrue: [{ span at: 1. partSpan at: 2. span at: 3. partSpan at: 4 }]
							ifFalse: [nil]]]
			ifFalse: [
				flush value.
				values add: part value]].
	flush value.
	^ JoinedStrAst new
		values: values asArray;
		from: startTok to: self lastToken;
		yourself

]

{ #category : 'Grail-node construction' }
PythonParser >> ___joinStringParts___: parts [
	"Concatenate adjacent string-literal parts.  With no surrogate part this
	is the original Unicode7 stream, byte for byte.  With one, the whole
	result must be a PyStrSurrogate -- concatenating a representable prefix
	onto an unrepresentable character does not make it representable."

	| anySurrogate cps writeStream |
	anySurrogate := parts anySatisfy: [:p | p isKindOf: PyStrSurrogate].
	anySurrogate ifFalse: [
		writeStream := AppendStream on: Unicode7 new.
		parts do: [:p | writeStream nextPutAll: p].
		^ writeStream contents].
	cps := OrderedCollection new.
	parts do: [:p |
		(p isKindOf: PyStrSurrogate)
			ifTrue: [cps addAll: p ___codePoints___]
			ifFalse: [p do: [:c | cps add: c codePoint]]].
	^ PyStrSurrogate ___fromCodePoints___: cps

]

{ #category : 'Grail-parsing' }
PythonParser >> ___lastLineReadFor___: aFieldError [
	"The line of the last token CPython had read when it raised aFieldError,
	an error in a field of an f-string, as far as it is known here: the one
	the error ends on, or one after its first line
	(___signalFieldError___:of:in:token:field:at:)."

	| first last |
	first := aFieldError dynamicInstVarAt: #'lineno'.
	last := aFieldError dynamicInstVarAt: #'end_lineno'.
	(last isKindOf: Integer) ifFalse: [last := first].
	^ (aFieldError dynamicInstVarAt: #'___linePassed___') == true
		ifTrue: [last max: first + 1]
		ifFalse: [last]

]

{ #category : 'Grail-parsing - arguments' }
PythonParser >> ___lastTokenOfArgumentClauses___ [
	"Read a comprehension's clauses after an argument that may not have any,
	as a rule of invalid_arguments or invalid_kwarg does, and answer their last
	token: the longest run that parses, ``for b in c'' of ``f(a, b for b in c
	if)''.  Where none does, the error is plain invalid syntax at the ``for'',
	which the first pass read no further than."

	| start last |
	start := position.
	last := [self parseComprehensions. self lastToken] on: SyntaxError do: [:ex |
		(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
		ex return: (self ___endOfLongestRunFrom___: start
			before: (self ___tokenIndexOfError___: ex) + 1
			parsing: [self parseComprehensions])].
	last isNil ifTrue: [^ self ___syntaxError___: 'invalid syntax' at: (tokens at: start)].
	^ last

]

{ #category : 'Grail-parsing' }
PythonParser >> ___lastTokenOfExpressionFrom___: anIndex [
	"The last token of the expression that starts at token anIndex, or nil
	when none does.  A lookahead only: the cursor is restored.

	It is the second operand of a missing comma, which CPython parses as
	expression_without_invalid, with its error rules off: so a walrus target
	that is not a name is not read past (walrusRefusalReads), and
	``x = (a {1: [y.z := 1'' stops at the ``:='' (#3255).  Where the
	primary before it ended (primaryEnd) is put back too: the brace after it
	in ``f(a {[y.z := 1'' is the one ___readsPastBraceAt___: reads past.

	A PEG rule takes the longest prefix that parses, where Grail's parse
	raises at the first token it cannot take.  So when the whole parse
	fails, the expression is the longest run of tokens from anIndex, up to
	and including the one the parse failed at, that parses whole: in
	``f(a b +)'' it is ``b'', and the hint runs from ``a'' to ``b'' (#3217).

	An expression takes no walrus, whatever the bracket around it allows, so
	a ``:='' after it is left alone (#leave): the hint in ``[a b := 1]'' ends
	at ``b''.  A bracket inside it still allows its own (#3557)."

	| saved savedReads savedEnd |
	saved := position.
	savedReads := walrusRefusalReads.
	savedEnd := primaryEnd.
	position := anIndex.
	walrusRefusalReads := false.
	^ [[self ___withWalrus___: #leave do: [self parseExpression]. self lastToken]
		on: SyntaxError do: [:ex |
			| stop |
			"Past where the cursor stands, too: a rule's error is located where
			the rule's expression begins, and ``c + 1'' of ``(b c + 1 if d)''
			would be tried no further than ``c'' (#4010)."
			stop := ((self ___tokenIndexOfError___: ex) max: position) + 1.
			ex return: (self ___lookAheadAt___: anIndex do: [
				walrusRefusalReads := false.
				self ___endOfLongestRunFrom___: anIndex before: stop parsing: [
					self ___withWalrus___: #leave do: [self parseExpression]]])]]
		ensure: [position := saved. walrusRefusalReads := savedReads. primaryEnd := savedEnd]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___lastTokenOfLine___ [
	"The last token before the NEWLINE that ends the current logical line."

	| j |
	j := position.
	[j < tokens size and: [((tokens at: j + 1) type == #NEWLINE
		or: [(tokens at: j + 1) type == #ENDMARKER]) not]] whileTrue: [j := j + 1].
	^ tokens at: (j min: tokens size)

]

{ #category : 'Grail-parsing' }
PythonParser >> ___lastTokenReadBefore___: stop [
	"The index of the last token CPython has read when it reports an ``Invalid
	star expression'' in an operand whose parse stopped at token stop: where
	that message goes (#3939).

	Past stop when a ``*'' inside the operand was read as an expression: one
	whose operand failed (___readStarExpressionErrorAt___: has noted it), and
	the first item of a display, ``[*a or b'', whose ``*'' takes only a
	bitwise_or.  invalid_comprehension reads that one, and no later item."

	| depth open end |
	tokens == sourceTokens ifFalse: [^ stop].
	depth := 0.
	open := stop - 1.
	[open > 0 and: [depth > 0 or: [(#('(' '[' '{') anySatisfy: [:each |
		(tokens at: open) isOp: each]) not]]] whileTrue: [
			(#(')' ']' '}') anySatisfy: [:each | (tokens at: open) isOp: each])
				ifTrue: [depth := depth + 1].
			(#('(' '[' '{') anySatisfy: [:each | (tokens at: open) isOp: each])
				ifTrue: [depth := depth - 1].
			open := open - 1].
	(open > 0 and: [(tokens at: open + 1) isOp: '*']) ifTrue: [
		end := self ___lookAheadAt___: open + 2 do: [
			[self ___withWalrus___: #leave do: [self parseExpression]. position]
				on: SyntaxError do: [:ex | ex return: (self ___tokenIndexOfError___: ex)]].
		self ___readsToTheEndAt___: end].
	^ stop max: furthestRead

]

{ #category : 'Grail-parsing' }
PythonParser >> ___laterErrors___ [
	"What ___noteError___:from:to:by: noted, or nil."

	^ laterErrors

]

{ #category : 'Grail-parsing' }
PythonParser >> ___legacyOperandReadsToTheEndFrom___: anIndex memoized: aBoolean [
	"Does invalid_legacy_expression's operand, parsed from the token at
	anIndex after a name that is not called, read to the end of the input?
	The rule is ``a=NAME !'(' b=star_expressions'' (Grammar/python.gram),
	tried after every name, not just print and exec, and star_expressions
	reads on across commas: the first expression as
	___readsToTheEndFrom___:withErrorRules:memoized: parses it, memoized with
	aBoolean, and after a comma each item in turn
	(___itemsReadToTheEndFrom___:keywords:).  So ``foo a, (b'' is the
	bracket, as are ``x = 1; foo a, b ('' and ``foo a b, (c'', where ``b, (c''
	is the operand of the rule at ``a'' (#3520)."

	| stop |
	(self ___readsToTheEndFrom___: anIndex withErrorRules: true memoized: aBoolean)
		ifTrue: [^ true].
	stop := self ___endOfExpressionFrom___: anIndex withErrorRules: aBoolean not.
	^ stop notNil
		and: [stop <= tokens size
		and: [((tokens at: stop) isOp: ',')
		and: [self ___itemsReadToTheEndFrom___: stop + 1 keywords: false]]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___lineReadToIn___: aSource movedBy: anOffset [
	"The line of aSource this parse of a replacement field's expression read
	to, when a position in the expression plus anOffset is one in aSource: 0
	when it is not known.  The parenthesis that ends the expression is Grail's
	own, and stands for what follows the field's text, past any blanks, line
	ends and comments."

	| furthest token at |
	(anOffset isNil or: [sourceTokens isNil]) ifTrue: [^ 0].
	furthest := PythonParser basicNew ___furthestReadOf___: self.
	furthest < 1 ifTrue: [^ 0].
	token := sourceTokens at: furthest.
	token position isNil ifTrue: [^ 0].
	at := token position + anOffset.
	token position >= source size ifTrue: [ | char |
		[at <= aSource size and: [
			char := aSource at: at.
			char == $# or: [PythonTokenizer ___isLayoutCharacter___: char]]] whileTrue: [
				char == $#
					ifTrue: [[at <= aSource size and: [(aSource at: at) ~~ Character lf]]
						whileTrue: [at := at + 1]]
					ifFalse: [at := at + 1]]].
	^ (PythonParser ___sourceLocationIn___: aSource at: at) @env0:at: 1

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___locate___: aNode span: aSpan [
	"Give aNode the span ___fstringSpanFrom___:to:in: answered."

	aNode
		beginPosition: (aSpan at: 1);
		endPosition: (aSpan at: 2);
		beginLine: (aSpan at: 3);
		endLine: (aSpan at: 4).
	^ aNode

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___locateFStringField___: aFormattedValue from: anOpen to: aClose spec: aColon in: aToken [
	"Give a field's FormattedValue the span ast.parse reports, its braces and
	all between them, conversion and spec included; its format spec's
	JoinedStr the text from the ``:'' up to the closing brace; and that
	spec's literal pieces the text between its nested fields.  Those fields
	were located by the spec's own parse, through the anchors the field scan
	recorded for them (___specFieldStartFor:field:at:specSize:), so only the
	literal text around them is placed here."

	| spec values |
	self ___locate___: aFormattedValue span: (self ___fstringSpanFrom___: anOpen to: aClose in: aToken).
	spec := aFormattedValue format_spec.
	(spec isNil or: [aColon isNil]) ifTrue: [^ self].
	self ___locate___: spec span: (self ___fstringSpanFrom___: aColon to: aClose - 1 in: aToken).
	values := spec values.
	values doWithIndex: [:each :i | | start end |
		(each isKindOf: ConstantAst) ifTrue: [
			start := i = 1
				ifTrue: [aColon + 1]
				ifFalse: [(values at: i - 1) endPosition ifNotNil: [:e | e + 1]].
			end := i = values size
				ifTrue: [aClose - 1]
				ifFalse: [(values at: i + 1) beginPosition ifNotNil: [:b | b - 1]].
			(start notNil and: [end notNil
				and: [start > aColon and: [end < aClose and: [start <= end]]]])
					ifTrue: [
						self ___locate___: each
							span: (self ___fstringSpanFrom___: start to: end in: aToken)]]]

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___longestPatternFrom___: start before: stop [
	"The pattern the longest run of tokens from start, short of stop, parses
	as, with the cursor after it; or nil, with the cursor where it was.  A
	PEG rule takes the longest prefix that parses
	(___endOfLongestRunFrom___:before:parsing:), where Grail's parse raises at
	the first token it cannot take: CPython's or_pattern ends before a ``|''
	that no closed pattern follows, and its as_pattern is the or_pattern
	alone before an ``as'' that no target follows, so ``w |'' and ``w as''
	are the pattern ``w''.  A run whose next token one of CPython's
	lookaheads refuses does not count (___patternLookaheadRefuses___:after:):
	``1 - a'' is no pattern at all, and ``w | x.'' is the pattern ``w''.  An
	error path only."

	| original last node |
	stop > start ifFalse: [^ nil].
	original := tokens.
	last := self ___endOfLongestRunFrom___: start before: stop parsing: [
		self parseMatchPattern.
		(position <= original size
			and: [self ___patternLookaheadRefuses___: (original at: position) after: position - 1])
				ifTrue: [Error signal: 'a lookahead refuses the next token']].
	last isNil ifTrue: [^ nil].
	last := tokens indexOf: last.
	tokens := (original copyFrom: 1 to: last) copyWith: original last.
	position := start.
	node := [self parseMatchPattern] ensure: [tokens := original].
	position := last + 1.
	^ node

]

{ #category : 'Grail-parsing' }
PythonParser >> ___lookAheadAt___: anIndex do: aBlock [
	"The value of aBlock, evaluated with the parser at token anIndex.  Nothing
	it parses counts: the position, the scope books and the rest of the parser's
	state are put back, so the same tokens can be parsed again for real.  Only a
	number refused on the way stays on record (___numberOf___:), and how far the
	tokens were read (___noteRead___), as CPython's parser reads them trying
	each alternative."

	| size saved |
	size := self class allInstVarNames size.
	saved := (1 to: size) collect: [:k | self instVarAt: k].
	^ [1 to: size do: [:k |
			| value |
			value := saved at: k.
			(value ~~ tokens and: [(value isKindOf: Array) or: [value isKindOf: OrderedCollection]]) ifTrue: [
				self instVarAt: k put: (value collect: [:each |
					((each isKindOf: IdentitySet) or: [each isKindOf: IdentityBag])
						ifTrue: [each copy] ifFalse: [each]])]].
		walrusAllowed := false.
		headWalrus := nil.
		position := anIndex.
		aBlock value]
			ensure: [
				| refusal furthest |
				refusal := numberRefusal.
				furthest := furthestRead.
				1 to: size do: [:k | self instVarAt: k put: (saved at: k)].
				numberRefusal := refusal.
				furthestRead := furthest]

]

{ #category : 'Grail-name mangling' }
PythonParser >> ___mangle___: aName [
	"CPython PRIVATE-NAME MANGLING, applied as each identifier is recorded.

	An identifier spelled ``__x'' anywhere inside a class body -- method bodies,
	nested defs, lambdas, comprehensions, defaults and decorators included --
	is rewritten to ``_C__x''.  The rule is LEXICAL, which is why it belongs
	here rather than in codegen: codegen used to mangle only the attribute-shaped
	names (class attributes, private methods, ``self.__x''), and applying it to
	bare names there as well cannot be made consistent.  Every scope set this
	parser builds -- variables, writes, globals, parameters -- is keyed on the
	name AS RECORDED, so a name mangled only at emit time is looked up under
	one spelling and bound under another.  Tried and measured: mangling the
	emit alone fixed ``global __x'' and broke a walrus targeting the
	pre-mangled spelling, two cases that had passed.  Mangling at the source
	gives every downstream consumer, text and IR, a single spelling.

	WHAT STAYS RAW, each measured on CPython 3.14.6:
	  * a def's or class's own NAME field -- __name__ and __qualname__ keep the
	    written spelling (``C.__m''); only the binding is mangled, through
	    declareWrite: here and ___mangledName___ / ___manglePrivate___: in
	    codegen;
	  * call-site keywords -- ``self.f(__a=1)'' passes __a even inside C;
	  * attribute names -- AttributeAst mangles those itself;
	  * anything outside a class body, and every dunder;
	  * every name of a parse for a tree (___parsingForAst___): ast.parse
	    answers names as written, and CPython mangles them only as it
	    compiles (#3467).

	The rule itself is AbstractNode class >> ___mangle___:forClass:, shared
	with codegen so the two cannot disagree.  It is idempotent, so codegen's
	existing calls pass harmlessly over names already mangled here.  Answers
	aName itself when nothing changes."

	| stack m |
	stack := self ___mangleClassStack___.
	stack isEmpty ifTrue: [^ aName].
	m := AbstractNode ___mangle___: aName forClass: stack last.
	(m == aName or: [self ___parsingForAst___]) ifTrue: [^ aName].
	^ m asSymbol

]

{ #category : 'Grail-name mangling' }
PythonParser >> ___mangleClassStack___ [
	"The enclosing class names, innermost last.  Lazy because an f-string's
	child parser is made with basicNew and is handed its parent's stack
	afterwards (___mangleClassStack___:) -- a field ``{__v}'' inside a method
	must mangle exactly as the same name outside the braces does."

	^ mangleClassStack ifNil: [mangleClassStack := OrderedCollection new]

]

{ #category : 'Grail-name mangling' }
PythonParser >> ___mangleClassStack___: aCollection [
	mangleClassStack := aCollection

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___markAsyncFunctionDef: funcNode [
	"Record that funcNode was written ``async def'' -- but ONLY when doing so
	does not destroy a more important classification.

	Both async-def parse paths used to re-class unconditionally, and inside a
	CLASS BODY that overwrote the Instance/Static/ClassFunctionDefAst the def
	had just been given.  ClassDefAst collects a class's methods by selecting
	InstanceFunctionDefAst nodes, so an ``async def'' in a class body was
	collected by nothing and SILENTLY DISCARDED -- the method simply did not
	exist:

	    class C:
	        async def m(self): ...
	    hasattr(C, 'm')        # False; CPython says True

	Nothing was reported, at parse time or after.  ``async def'' at MODULE
	scope was unaffected, which is why this survived: the node is a plain
	FunctionDefAst there and re-classing it costs nothing.

	The guard is ``still a plain FunctionDefAst''.  AsyncFunctionDefAst is a
	pure MARKER -- it adds no methods and overrides no codegen, because Grail
	emits ``async def'' as a regular def (see AsyncFunctionDefAst's class
	comment and AwaitAst) -- so declining to apply it inside a class body loses
	nothing that generates code, while applying it lost the method entirely.
	THE FLAG is what carries ``this was async'' now that the class cannot.  It is
	set UNCONDITIONALLY, so a class-body async def is both an
	InstanceFunctionDefAst and async, and FunctionDefAst >> ___wrapsBody___ can
	ask the question the codegen actually needs.  The changeClassTo: is kept for
	the module-scope case only, where it costs nothing and is what
	PythonParserTestCase pins."

	self ___requireVersion___: 5 for: 'Async functions are'.
	funcNode isAsync: true.
	funcNode class == FunctionDefAst ifTrue: [
		funcNode changeClassTo: AsyncFunctionDefAst].
	^funcNode

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___matchSequenceOf___: elts from: tok [
	"Build a sequence pattern.  More than one star is CPython's code
	generator's error, not its grammar's, so it is raised after the parse
	with the others (MatchSequenceAst >> ___validateBinding___:irrefutableAllowed:)."

	^MatchSequenceAst new
		patterns: elts;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___matchStatementReachFrom___: startTok [
	"The index of the furthest token CPython's first pass read trying
	match_stmt on the line startTok opens, or nil when it tried none or how
	far it read is not known (#3439).

	match_stmt is tried only where the soft keyword ``match'' opens its
	line: after a semicolon only a simple statement can follow, and a
	one-line suite is simple statements.  It reads ``""match"" subject_expr
	':' NEWLINE'', so it read the token where the subject stops, looking for
	the colon, and the token after a colon, looking for the end of the line:
	``match a b: pass'' read the ``b'' and ``match a: pass'' the ``pass''.
	A bare ``not'' that ends the subject read the token after it, looking
	for ``in'' (___tokenReadPast___:): ``match a not x'' read the ``x''.  A
	subject that does not parse read as far as its generic error, as
	``match 1 +: pass'' read the colon.  An error of any other kind would
	come from a rule of the second pass, which says nothing of the first."

	| start stop |
	(startTok notNil and: [startTok isName and: [startTok value = 'match']]) ifFalse: [^ nil].
	start := tokens indexOf: startTok.
	(self ___opensItsLine___: start) ifFalse: [^ nil].
	start < tokens size ifFalse: [^ nil].
	"Not ___endOfParseBy___:withErrorRules:, which refuses a star first: a
	subject_expr can begin with one (``match *a, b: pass'').  The error is
	located once the parser's state is back: it may have been raised over
	another run of tokens, as an f-string's field is parsed."
	stop := self ___lookAheadAt___: start + 1 do: [
		[self parseMatchSubject.
		 ((tokens at: position) isOp: ':')
			ifTrue: [position + 1 min: tokens size]
			ifFalse: [tokens indexOf: (self ___tokenReadPast___: (tokens at: position))]]
				on: SyntaxError, Error do: [:ex | ex return: ex]].
	(stop isKindOf: Integer) ifTrue: [^ stop].
	((stop isKindOf: SyntaxError) and: [(self ___messageOf___: stop) = 'invalid syntax'])
		ifFalse: [^ nil].
	^ self ___tokenIndexOf___: stop

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___matchStatementReadPast___: colonTok from: startTok [
	"Where CPython's first pass stopped reading a statement from startTok that
	it could not take at colonTok, a colon: the token after the colon when
	the statement opens its line with the soft keyword ``match'' and what
	follows the keyword parses as a match subject up to that colon, and
	otherwise the colon.  match_stmt is tried before the expression
	statement and reads ``""match"" subject_expr ':' NEWLINE'', so it read the
	token after the colon looking for the end of the line: ``match -a: pass''
	and ``match *a, b: pass'' are invalid syntax at the ``pass''.  After a
	semicolon only a simple statement can follow, so no match_stmt is tried:
	``x = 1; match -a: pass'' is invalid syntax at the colon."

	| reach |
	reach := self ___matchStatementReachFrom___: startTok.
	(reach notNil and: [reach > (tokens indexOf: colonTok)]) ifFalse: [^ colonTok].
	^ tokens at: reach

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___messageOf___: aSyntaxError [
	"aSyntaxError's message: its ``msg'' when one was stored, its messageText
	when it was signalled without Python arguments."

	| message |
	message := aSyntaxError dynamicInstVarAt: #'msg'.
	^ (message isKindOf: CharacterCollection)
		ifTrue: [message]
		ifFalse: [aSyntaxError messageText]

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___mightOpenMatchStatement___ [
	"Could the line at the parse position open a match statement, as CPython's
	grammar reads one -- the soft keyword ``match'' and then a token a
	subject can begin with?  Whether it is one, atMatchStatement decides."

	| tok next |
	tok := self peek.
	(tok notNil and: [tok isName and: [tok value = 'match']]) ifFalse: [^ false].
	position < tokens size ifFalse: [^ false].
	next := tokens at: position + 1.
	^ (next isOp: '*') or: [self ___canStartExpression___: next]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___namedExpressionReadsToTheEndFrom___: anIndex [
	"Does a named expression parsed from the token at anIndex, with CPython's
	error rules on, read to the end of the input?  A walrus target that is not
	a name is read past there, as invalid_named_expression reads it."

	self ___endOfParseBy___: #___parseNamedExpression___ from: anIndex withErrorRules: true.
	^ furthestRead >= tokens size

]

{ #category : 'Grail-initialization' }
PythonParser >> ___newTokenizer___ [
	"A tokenizer for the source, told what kind of input it is.

	Eval, single and func_type input are read without the newline CPython adds
	to exec input (PythonTokenizer class >> on:endsInNewline:).  Single input
	reached the parser without it (PythonParser class >> ___execInputText___:evalInput:)
	but the tokenizer was told it had one, so a backslash ending it was
	``unexpected EOF while parsing'' where CPython, reading on into nothing,
	reports the backslash itself, and a last line of only whitespace was blank."

	| tokenizer |
	tokenizer := PythonTokenizer on: source
		endsInNewline: (evalInput ~~ true
			and: [singleInput ~~ true and: [funcTypeInput ~~ true]]).
	"PyCF_TYPE_COMMENTS (``ast.parse(..., type_comments=True)''): the tokenizer
	reads ``# type:'' comments instead of skipping them, and this parse gives
	each to the node it types or refuses it (PythonTypeComment)."
	(SessionTemps current at: #'GrailTypeComments' otherwise: false) == true
		ifTrue: [tokenizer collectTypeComments].
	"A bracket left open at the end is this parse's to report, when it was
	asked to (___unclosedBracketPrecedes___:)."
	defersUnclosedBracket == true ifTrue: [tokenizer deferUnclosedBracket].
	^ tokenizer

]

{ #category : 'Grail-parsing - arguments' }
PythonParser >> ___nodeOr___: aToken of: anExpr [
	"Where anExpr begins: the node, as CPython has it, for the parentheses of
	``((b) for b in c)'' are not part of it; or aToken, its first, where the
	node has no position."

	^ ((anExpr isKindOf: AbstractLocationNode) and: [anExpr position notNil])
		ifTrue: [anExpr]
		ifFalse: [aToken]

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___noteCasePatternStart___ [
	"Record that a case's patterns start at the parse position, for
	___inCasePattern___:, and answer the record, whose end the caller fills
	in when the patterns end.  Only the source's own tokens count, as for
	___noteRead___."

	| range |
	tokens == sourceTokens ifFalse: [^ nil].
	range := Array with: position with: nil.
	casePatterns isNil ifTrue: [casePatterns := OrderedCollection new].
	casePatterns add: range.
	^ range

]

{ #category : 'Grail-node construction' }
PythonParser >> ___noteComprehensionScopeReadsOf___: aComprehension bound: boundNames [
	"Hand the current scope, as reads of a scope nested in it, the names read
	in aComprehension's OWN scope: its targets, conditions, later iterables and
	element, less the names its targets bind and boundNames.  Its first
	iterable is evaluated in the scope around it, so it is not searched.

	For a generator expression, which CPython compiles as a function of its own
	but the parser gives no scope: a name it reads that the enclosing function
	binds is then one of that function's cell variables (popScope).  Measured:
	``def f(k): return (x * k for x in xs)'' has co_cellvars ('k',)."

	| generators inner |
	generators := self ___comprehensionGeneratorsOf___: aComprehension.
	inner := IdentitySet withAll: boundNames.
	generators do: [:g |
		| names |
		names := OrderedCollection new.
		self ___collectBoundNamesIn___: g target into: names.
		names do: [:each | inner add: each id]].
	generators doWithIndex: [:g :i |
		self ___noteScopeReadsIn___: g target bound: inner.
		i > 1 ifTrue: [self ___noteScopeReadsIn___: g iter bound: inner].
		self ___noteScopeReadsIn___: g ifs bound: inner].
	self ___noteScopeReadsIn___: (self ___comprehensionElementsOf___: aComprehension)
		bound: inner

]

{ #category : 'Grail-parsing' }
PythonParser >> ___noteEmptySubscript___ [
	"Is the ``['' the parser is at, after a primary, an empty subscript's?
	If so, note it for ___tokenReadPast___:, as the token, which outlives a
	rewrite of the token array.  All of them: what an error rule reads after
	``b[]'' in ``b[][]'' is noted too, and the error is at the first."

	(position < tokens size and: [(tokens at: position + 1) isOp: ']']) ifFalse: [^ false].
	emptySubscripts isNil ifTrue: [emptySubscripts := OrderedCollection new].
	emptySubscripts add: (tokens at: position).
	^ true

]

{ #category : 'Grail-parsing' }
PythonParser >> ___noteError___: aMessage from: aFirst to: aLast by: aStage [
	"Note an error the grammar admits and CPython raises once the whole source
	has parsed, from the token or node aFirst to the end of aLast: aStage is
	#compiler, or for its symbol table, which comes first, #symbolTable, or
	#comprehension from the walk made once the parse has ended
	(___checkNamedExprsIn___:scopes:).  An error further on that
	the parse itself finds is the one CPython reports, and ast.parse, which
	stops after the parse, answers the tree (#3254).  ModuleAst class >>
	parseSource:allowTopLevelAwait:evalInput: raises them."

	laterErrors isNil ifTrue: [laterErrors := OrderedCollection new].
	laterErrors add: { aStage. aMessage. aFirst position. aLast endPosition }

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___noteErrorsOf___: aParser movedBy: anOffset [
	"Note the errors aParser, which parsed a part of this source, noted for
	after the parse.  anOffset takes its positions to this source's, and is
	nil where they have none in it."

	aParser ___laterErrors___ isNil ifTrue: [^ self].
	laterErrors isNil ifTrue: [laterErrors := OrderedCollection new].
	aParser ___laterErrors___ do: [:each |
		laterErrors add: {
			each at: 1.
			each at: 2.
			(anOffset isNil or: [(each at: 3) isNil]) ifFalse: [(each at: 3) + anOffset].
			(anOffset isNil or: [(each at: 4) isNil]) ifFalse: [(each at: 4) + anOffset] }]

]

{ #category : 'Grail-node construction' }
PythonParser >> ___noteGeneratorScope___: aGeneratorExp [
	"Answer aGeneratorExp, having handed the current scope the names its own
	scope reads (___noteComprehensionScopeReadsOf___:bound:) -- unless it is in
	an annotation under ``from __future__ import annotations'', which CPython
	never evaluates, so nothing in it is a nested scope's read
	(___parseAnnotation___:)."

	(futureAnnotations == true and: [unevaluatedAnnotationDepth notNil]) ifFalse: [
		self ___noteComprehensionScopeReadsOf___: aGeneratorExp bound: IdentitySet new].
	^ aGeneratorExp

]

{ #category : 'Grail-validation' }
PythonParser >> ___noteName___: aName flag: anInteger scope: scope [
	"Note a use of aName in a comprehension's scope, as symtable_add_def_helper
	does.  Its flags are 1 for a name in a for-clause's target (DEF_COMP_ITER),
	2 for one bound there (DEF_LOCAL) and 4 for one an assignment expression
	binds outside (DEF_GLOBAL, DEF_NONLOCAL).  A target that uses a name of
	the last kind is refused, though it may only read it."

	| flags |
	(scope at: 1) == #comprehension ifFalse: [^ self].
	flags := ((scope at: 2) at: aName id otherwise: 0) bitOr: anInteger.
	(scope at: 3) ifTrue: [
		(flags bitAnd: 4) = 4 ifTrue: [
			^ self ___noteError___:
				'comprehension inner loop cannot rebind assignment expression target '''
					, aName writtenId asString , ''''
				from: aName to: aName by: #comprehension].
		flags := flags bitOr: 1].
	(scope at: 2) at: aName id put: flags

]

{ #category : 'Grail-node construction' }
PythonParser >> ___noteNestedScopeReadsIn___: node bound: boundNames nested: isNested [
	"Record in the current scope the reads of an unevaluated annotation that
	CPython's symbol table counts all the same: those in a scope nested inside
	it (see ___parseAnnotation___:).  The parser opens a scope for a lambda, so
	a lambda body's reads have already arrived through popScope; it opens none
	for a comprehension, so a comprehension's are found here.  isNested is
	whether node is inside a comprehension's own scope, and boundNames the
	names the comprehensions around it bind there.

	A comprehension's FIRST iterable is evaluated in the scope around the
	comprehension, so its reads count only if that scope's do.  Its targets,
	conditions, later iterables and element are in its own scope, where every
	read counts except one of a name its targets bind.  Measured against
	CPython 3.14: ``inner: [outer for y in z]'' in bar makes bar a closure over
	foo's outer, and ``inner: [y for y in outer]'' does not.  A lambda's
	defaults are evaluated where the lambda is, so they are searched like the
	code around it, and its body is not searched at all."

	| generators inner |
	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self ___noteNestedScopeReadsIn___: each bound: boundNames nested: isNested].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	(node isKindOf: NameAst) ifTrue: [
		"Into the scope's reads, so that they reach the enclosing scopes, and
		into what its nested scopes read, so that the scope makes a cell of a
		name it binds itself: CPython's annotation block is a scope nested in
		it, and so is the comprehension inside that."
		(isNested and: [(boundNames includes: node id) not]) ifTrue: [
			readStack last add: node id.
			childFreeStack last add: node id].
		^ self].
	(node isKindOf: LambdaAst) ifTrue: [
		node args ifNotNil: [:args |
			self ___noteNestedScopeReadsIn___: args defaults bound: boundNames nested: isNested.
			self ___noteNestedScopeReadsIn___: args kw_defaults bound: boundNames nested: isNested].
		^ self].
	generators := self ___comprehensionGeneratorsOf___: node.
	generators notNil ifTrue: [
		self ___noteNestedScopeReadsIn___: generators first iter bound: boundNames nested: isNested.
		inner := IdentitySet withAll: boundNames.
		generators do: [:g |
			| names |
			names := OrderedCollection new.
			self ___collectBoundNamesIn___: g target into: names.
			names do: [:each | inner add: each id]].
		generators doWithIndex: [:g :i |
			self ___noteNestedScopeReadsIn___: g target bound: inner nested: true.
			i > 1 ifTrue: [self ___noteNestedScopeReadsIn___: g iter bound: inner nested: true].
			self ___noteNestedScopeReadsIn___: g ifs bound: inner nested: true].
		self ___noteNestedScopeReadsIn___: (self ___comprehensionElementsOf___: node)
			bound: inner nested: true.
		^ self].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self ___noteNestedScopeReadsIn___: (node instVarAt: i) bound: boundNames nested: isNested]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___noteRead___ [
	"Record that the token at ``position'' was read, for
	___unclosedBracketPrecedes___:.  Only the source's own tokens count, not
	a run of them copied to parse again."

	tokens == sourceTokens ifTrue: [
		furthestRead := furthestRead max: (position min: tokens size)]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___noteReads___ [
	"Record how far the tokens are read (furthestRead) though the source leaves
	no bracket open.  peek and advance record it only when unclosedBrackets is
	set, to keep them fast, so an empty list turns it on."

	unclosedBrackets isNil ifTrue: [unclosedBrackets := #()]

]

{ #category : 'Grail-node construction' }
PythonParser >> ___noteScopeReadsIn___: node bound: boundNames [
	"Hand the current scope every name node reads, other than boundNames, as the
	reads of a scope nested in it (___noteComprehensionScopeReadsOf___:bound:).
	A lambda's body is not searched: its own scope handed its reads over
	already.  Its defaults are, being evaluated where the lambda is.  A
	comprehension inside node has a scope of its own, past its first iterable."

	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self ___noteScopeReadsIn___: each bound: boundNames].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	(node isKindOf: NameAst) ifTrue: [
		(boundNames includes: node id) ifFalse: [childFreeStack last add: node id].
		^ self].
	(node isKindOf: LambdaAst) ifTrue: [
		node args ifNotNil: [:args |
			self ___noteScopeReadsIn___: args defaults bound: boundNames.
			self ___noteScopeReadsIn___: args kw_defaults bound: boundNames].
		^ self].
	(self ___comprehensionGeneratorsOf___: node) ifNotNil: [:generators |
		self ___noteScopeReadsIn___: generators first iter bound: boundNames.
		^ self ___noteComprehensionScopeReadsOf___: node bound: boundNames].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self ___noteScopeReadsIn___: (node instVarAt: i) bound: boundNames]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___noteTextReadFor___: anError with: aFreshParser [
	"Record with anError, a parser error, what CPython makes its text and
	columns from (_PyPegen_raise_error_known_location), for ModuleAst class >>
	___resignalSyntaxError___:, which knows the file it is reported in:

	- whether the tokenizer had read past the line the error starts on.  The
	  text is then that line without its newline;
	- the columns in UTF-8 bytes.  CPython turns BOTH into characters by the
	  text of the first line, so an end on a later line stops one past the
	  first line's end: ``f(a\n          yy)'' ends at 2, 4, not 2, 13;
	- whether this is a module's source, whose line CPython reads back from
	  the file when there is one.

	Not for an error of the compiler, which has its own text, nor for one of
	the lexer (___signalLexical___:message:in:from:to:), whose text is already
	without the newline.

	aFreshParser parses the tokens again when it is not known how far they
	were read."

	| lineno text endLine endByte |
	(anError dynamicInstVarAt: #'___compileStage___') == true ifTrue: [^ self].
	lineno := anError dynamicInstVarAt: #'lineno'.
	endLine := anError dynamicInstVarAt: #'end_lineno'.
	text := anError dynamicInstVarAt: #'text'.
	((lineno isKindOf: Integer) and: [(endLine isKindOf: Integer)
		and: [(text isKindOf: CharacterCollection)
		and: [text notEmpty and: [text last == Character lf]]]])
			ifFalse: [^ self].
	endByte := anError dynamicInstVarAt: #'___endByte___'.
	endByte isNil ifTrue: [
		endByte := PythonParser ___byteOffsetOf___: (anError dynamicInstVarAt: #'end_offset')
			onLine: endLine in: source].
	anError dynamicInstVarAt: #'___textRead___' put: {
		endLine > lineno
			or: [(anError dynamicInstVarAt: #'___linePassed___')
				ifNil: [self ___readPastLine___: lineno for: anError with: aFreshParser]].
		PythonParser ___byteOffsetOf___: (anError dynamicInstVarAt: #'offset')
			onLine: lineno in: source.
		endByte.
		(self ___parsingEvalInput___ or: [self ___parsingSingleInput___
			or: [self ___parsingFuncTypeInput___]]) not }

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___numberOf___: aToken [
	"The number aToken, a NUMBER, spells.  One of too many digits has none, and
	is a SyntaxError: past sys.set_int_max_str_digits, in CPython's words, and
	past what a GemStone integer holds (~130144 bits), which CPython has no
	limit for.  Both compiled, or ended the process: the kernel's NumericError
	is not a Python exception, so no ``except'' could catch it."

	| text refusal value |
	text := aToken value.
	"At the number, as CPython's number token check (Parser/pegen.c).  The
	token's value has its underscores taken out, so its source is asked."
	((aToken position notNil and: [aToken endPosition notNil
		and: [aToken endPosition <= source size]])
			and: [(source copyFrom: aToken position to: aToken endPosition) includes: $_])
				ifTrue: [self ___requireVersion___: 6 for: 'Underscores in numeric literals are'
					at: aToken].
	text size > 640 ifFalse: [^ self parseNumberValue: text].
	value := [self parseNumberValue: text]
		on: ValueError , NumericError
		do: [:ex |
			refusal := (ex isKindOf: ValueError)
				ifTrue: [(self ___messageOf___: ex)
					, ' - Consider hexadecimal for huge integer literals to avoid decimal conversion limits.']
				ifFalse: ['integer literal exceeds Grail integer capacity'].
			ex return: nil].
	refusal isNil ifTrue: [^ value].
	numberRefusal isNil ifTrue: [numberRefusal := Array with: refusal with: aToken position].
	^ self ___signalOnLine___: refusal at: aToken position

]

{ #category : 'Grail-parsing' }
PythonParser >> ___numberRefusalPrecedes___: aSyntaxError [
	"Whether a number was refused (___numberOf___:) and aSyntaxError is some
	other error, raised since.  An offset of 0 is the refusal's own."

	^ numberRefusal notNil and: [(aSyntaxError dynamicInstVarAt: #'offset') ~= 0]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___opensExpressionAt___: anIndex [
	"Does CPython's error pass read an ``expression'' at the token at anIndex,
	in source that parsed that far?  Not at an operand (``a + b'', ``not b'',
	the condition of ``a if b else c'').  A target counts, because where it
	is refused an error rule reads it so (___isTargetAt___:error:)."

	| prev opener |
	(self ___opensStatementAt___: anIndex) ifTrue: [^ true].
	prev := tokens at: anIndex - 1.
	(prev isOp: '@') ifTrue: [^ self ___opensItsLine___: anIndex - 1].
	((prev isOp: '->') or: [#('return' 'while' 'elif' 'with' 'assert' 'raise' 'del' 'except')
		anySatisfy: [:each | prev isKeyword: each]]) ifTrue: [^ true].
	(prev isKeyword: 'if') ifTrue: [
		^ (self ___opensItsLine___: anIndex - 1)
			or: [(self ___firstTokenOfStatementAt___: anIndex) value = 'case'
				and: [(self ___innermostOpenerAt___: anIndex - 1) isNil]]].
	(prev isName and: [prev value = 'match']) ifTrue: [^ self ___opensItsLine___: anIndex - 1].
	opener := self ___innermostOpenerAt___: anIndex - 1.
	(prev isKeyword: 'in') ifTrue: [
		^ opener isNil and: [#('for' 'async') includes: (self ___firstTokenOfStatementAt___: anIndex) value]].
	(prev isKeyword: 'from') ifTrue: [
		^ ((tokens at: anIndex - 2) isKeyword: 'yield')
			or: [(self ___firstTokenOfStatementAt___: anIndex) isKeyword: 'raise']].
	((prev isOp: '*') or: [prev isOp: '**']) ifTrue: [
		^ opener notNil and: [((tokens at: opener) isOp: '(')
			and: [(self ___opensGroupAt___: opener) not
			and: [(self ___bracketOpensNameList___: opener) not
			and: [opener = (anIndex - 2) or: [(tokens at: anIndex - 2) isOp: ',']]]]]].
	(self ___isAugmentedAssignment___: prev) ifTrue: [^ true].
	(opener isNil and: [(prev isOp: ',') and: [#('global' 'nonlocal' 'import' 'from')
		includes: (self ___firstTokenOfStatementAt___: anIndex) value]]) ifTrue: [^ false].
	^ self ___expressionIsDueAt___: anIndex

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___opensGenericAliasAt___: anIndex [
	"Is the source's token at anIndex the ``type'' of a statement ``type A[...''?"

	| tok before |
	tok := sourceTokens at: anIndex.
	(tok isName and: [tok value = 'type' and: [(sourceTokens at: anIndex + 1) isName
		and: [(sourceTokens at: anIndex + 2) isOp: '[']]]) ifFalse: [^ false].
	anIndex = 1 ifTrue: [^ true].
	before := sourceTokens at: anIndex - 1.
	^ (#(#NEWLINE #INDENT #DEDENT) includes: before type)
		or: [(before isOp: ';') or: [before isOp: ':']]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___opensGroupAt___: anIndex [
	"Does the token at anIndex open a parenthesized group, and not a call's
	arguments or a class's bases?"

	| before |
	(anIndex >= 1 and: [(tokens at: anIndex) isOp: '(']) ifFalse: [^ false].
	anIndex = 1 ifTrue: [^ true].
	before := tokens at: anIndex - 1.
	^ ((before isName or: [before isAnyString])
		or: [#(')' ']' '}') anySatisfy: [:each | before isOp: each]]) not

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___opensItsLine___: anIndex [
	"Whether the token at anIndex opens its logical line, where CPython tries
	a compound statement such as match_stmt.  After a semicolon only a simple
	statement can follow, and a one-line suite is simple statements, so
	``x = 1; match a'' and ``if x: match a'' are not match statements however
	they continue (#3476)."

	^ anIndex <= 1
		or: [#(#NEWLINE #INDENT #DEDENT) includes: (tokens at: anIndex - 1) type]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___opensLegacyOperandAt___: anIndex before: aPosition error: aSyntaxError [
	"Is the token at anIndex a print or an exec that opens an expression
	before source index aPosition, with an operator after it that could open
	an operand of its own?  A subscript that is a target is not read as an
	expression."

	| tok next |
	tok := tokens at: anIndex.
	(tok isName and: [#('print' 'exec') includes: tok value]) ifFalse: [^ false].
	(tok position notNil and: [tok position < aPosition]) ifFalse: [^ false].
	next := tokens at: anIndex + 1.
	(#('*' '-' '+' '[') anySatisfy: [:each | next isOp: each]) ifFalse: [^ false].
	(self ___opensExpressionAt___: anIndex) ifFalse: [^ false].
	"Two errors invalid_expression and invalid_for_target raise first."
	((self ___isMissingComma___: aSyntaxError)
		and: [(self ___tokenIndexOf___: aSyntaxError) = anIndex]) ifTrue: [^ false].
	((self ___messageOf___: aSyntaxError) = '''in'' expected after for-loop variables'
		and: [anIndex > 1 and: [(tokens at: anIndex - 1) isKeyword: 'for']]) ifTrue: [^ false].
	^ (next isOp: '[') not
		or: [(self ___isTargetAt___: anIndex error: aSyntaxError) not]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___opensStatementAt___: anIndex [
	"Is the token at anIndex the first of a statement: of its line, after a
	``;'', or after the colon of a block on one line?"

	| prev first |
	(self ___opensItsLine___: anIndex) ifTrue: [^ true].
	prev := tokens at: anIndex - 1.
	(prev isOp: ';') ifTrue: [^ true].
	((prev isOp: ':') and: [(self ___innermostOpenerAt___: anIndex - 1) isNil]) ifFalse: [^ false].
	first := anIndex - 1.
	[(self ___opensItsLine___: first) or: [(tokens at: first - 1) isOp: ';']]
		whileFalse: [
			first := first - 1.
			((tokens at: first) isOp: ':') ifTrue: [
				(self ___innermostOpenerAt___: first) isNil ifTrue: [^ false]]].
	^ #('if' 'elif' 'else' 'while' 'for' 'with' 'try' 'except' 'finally' 'def' 'class' 'async'
		'match' 'case') includes: (tokens at: first) value

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parenthesizedParametersReadToTheEndFrom___: anIndex annotations: aBoolean [
	"Do the parameters CPython's error pass parses after the ``('' at anIndex
	read to the end of the input?  invalid_parameters and
	invalid_lambda_parameters raise their ``parameters cannot be
	parenthesized'' only once the ``('', names separated by commas, a comma
	or none, and the ``)'' have parsed, so ``lambda (a,'' reads to the end
	and ``lambda (a): ('' does not.  With aBoolean, as in a def, a name may
	carry an annotation, an expression."

	| index stop |
	index := anIndex + 1.
	[(self ___readsToTheEndAt___: index) ifTrue: [^ true].
	 (tokens at: index) type == #NAME ifFalse: [^ false].
	 index := index + 1.
	 (self ___readsToTheEndAt___: index) ifTrue: [^ true].
	 (aBoolean and: [(tokens at: index) isOp: ':']) ifTrue: [
		(self ___readsToTheEndAt___: index + 1) ifTrue: [^ true].
		(self ___readsToTheEndFrom___: index + 1 withErrorRules: true) ifTrue: [^ true].
		stop := self ___endOfExpressionFrom___: index + 1.
		stop isNil ifTrue: [^ false].
		index := stop].
	 (tokens at: index) isOp: ',']
		whileTrue: [index := index + 1].
	^ false

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___parenthesizedWithItemsWinFrom___: start over: aSyntaxError [
	"Whether CPython reports the error of the parenthesized with-items list
	from start, which did not parse, rather than aSyntaxError, which the
	plain form met reading the parentheses as part of an expression
	(parseWith).  CPython tries the list first, in both its passes.  So a
	message of the list's own is the error: the second pass meets it before
	the plain form's.  Otherwise a message of the plain form's own is.
	Otherwise both are generic, and CPython's generic error is at the
	furthest token its first pass read: the list's error when the list got
	further, the plain form's on a tie.  ``with (a as b c)'' is invalid
	syntax at the ``c'' and ``with (a as b) c'' too, where the plain form
	stops at the ``as'' (#3220).

	The list is parsed again to find where it fails, which only an error
	path does.  Where it parses, it fails at the token after it, which is
	not a colon."

	| fallbackAt itemsMessage itemsAt |
	fallbackAt := position.
	position := start.
	itemsAt := nil.
	itemsMessage := [self ___parseParenthesizedWithItems___. nil]
		on: SyntaxError do: [:ex |
			itemsAt := position.
			ex return: (self ___messageOf___: ex)].
	itemsAt isNil ifTrue: [itemsAt := position].
	position := fallbackAt.
	(itemsMessage notNil and: [itemsMessage ~= 'invalid syntax']) ifTrue: [^ true].
	(self ___messageOf___: aSyntaxError) = 'invalid syntax' ifFalse: [^ false].
	^ itemsAt > fallbackAt

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseAnnotation___: isFunctionLocal [
	"An annotation, parsed so that its name reads reach the scope's read set --
	from which popScope makes every enclosing scope's, and so the closure
	cells (CallAst class >> ___freeVariableNamesFor___:) -- only where CPython's
	symbol table counts them (Python/symtable.c, symtable_visit_annotation):

	  * Under ``from __future__ import annotations'' no annotation is
	    evaluated: each is stored as its source text.  None of its reads
	    count, in a scope nested inside it either.
	  * Without it, an annotated assignment in a FUNCTION body (isFunctionLocal)
	    is not evaluated either -- CPython 3.14 marks it
	    ste_in_unevaluated_annotation -- but its symbol table still walks the
	    annotation, in a block of its own.  So a read at the annotation's own
	    level does not count, and one in a scope nested inside it does
	    (___noteNestedScopeReadsIn___:bound:nested:).
	  * Every other annotation is evaluated, and its reads count as any
	    expression's do.  CPython evaluates it in an annotate function, a scope
	    nested in this one, so they are also a nested scope's reads, which
	    make cells (popScope).

	Grail evaluates none of the first two either, so a read left out here is
	never compiled.  It used to count every one: ``def foo(): outer = 1; def
	bar(): inner: outer = 1'' made bar a closure over outer, with outer in its
	co_freevars and in its locals() (test_future_stmt
	test_annotations_symbol_table_pass)."

	^ self ___parseAnnotation___: isFunctionLocal parsing: [self parseExpression]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseAnnotation___: isFunctionLocal parsing: aBlock [
	"___parseAnnotation___:, with aBlock to parse the annotation itself: a
	``*args'' annotation is CPython's star_expression (``*args: *Ts'')."

	| saved annotation |
	(futureAnnotations == true or: [isFunctionLocal]) ifFalse: [
		"Evaluated, by the annotate function CPython 3.14 compiles for the def or
		class: a scope nested in this one.  So every name it reads is one a
		nested scope reads, and this scope makes a cell of one it binds
		(popScope) -- ``def g(a: outer)'' in bar makes outer one of bar's
		co_cellvars."
		annotation := aBlock value.
		self ___noteScopeReadsIn___: annotation bound: IdentitySet new.
		^ annotation].
	saved := unevaluatedAnnotationDepth.
	unevaluatedAnnotationDepth := readStack size.
	annotation := aBlock ensure: [unevaluatedAnnotationDepth := saved].
	futureAnnotations == true ifFalse: [
		self ___noteNestedScopeReadsIn___: annotation bound: IdentitySet new nested: false].
	^ annotation

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> ___parseDeclaredNames___ [
	"The names of a global or nonlocal statement, as Symbols:
	NAME (',' NAME)*.  Whatever token stood where a name belongs was taken as
	one, so ``global 5'', ``global x,'' and ``global'' alone all compiled."

	| names |
	names := Array new.
	[names add: (self expectType: #NAME) value asSymbol.
	self matchOp: ','] whileTrue.
	^ names

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseDictKey___ [
	"A dictionary key after the first: CPython's ``expression'', so no walrus
	stands in it.  A ``:='' after it is left for ___expectDictColonAfter___:,
	which is CPython's invalid_kvpair there: ``{1: 2, x := 3: 4}'' is '':''
	expected after dictionary key, on the x (#3454).

	CPython reads the key for that rule with its error rules off, so an error
	they would raise in it is not the one reported: the key is then the longest
	expression there, the ``a'' of ``{1: 2, a b: 3}'' and the ``f'' of ``{1: 2,
	f(x y): 3}'' (#3272).  How far the error rules read does not count either."

	| start read |
	start := position.
	read := furthestRead.
	^ [self ___withWalrus___: #leave do: [self parseExpression]] on: SyntaxError do: [:ex |
		| last next furthest |
		((self ___isRaisedWithoutErrorRules___: ex) or: [headWalrus notNil
			and: [(self ___messageOf___: ex) ~= 'invalid syntax']]) ifTrue: [ex pass].
		furthest := furthestRead.
		furthestRead := read.
		self ___endOfExpressionFrom___: start withErrorRules: false.
		read := furthestRead.
		furthestRead := furthest.
		last := self ___lastTokenOfExpressionFrom___: start.
		last isNil ifTrue: [ex pass].
		next := (tokens indexOf: last) + 1.
		((tokens at: next) isOp: ':') ifTrue: [ex pass].
		read isNil ifFalse: [furthestRead := read max: next].
		self ___signalDictKeyWithoutColon___: last endPosition]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___parseDictOrSetDisplay___ [

	| startTok first elts |
	startTok := self advance. "consume '{'"

	"Empty dict"
	(self atOp: '}') ifTrue: [
		self advance.
		^DictAst new
			keys: Array new;
			values: Array new;
			from: startTok to: self lastToken ; yourself
	].

	"Check for **unpack in dict"
	(self atOp: '**') ifTrue: [
		^self parseDictDisplayFromStar: startTok
	].

	first := self ___parseLeadingStarExpression___.
	self ___checkStrayEquals___: first.

	"A dict key is CPython's expression, never starred, so after a starred
	first element only a set display goes on: ``{*a: 1}'' and ``{*a: 1 for x
	in a}'' are invalid syntax at the colon.  A later key is refused at its
	star, by parseExpression: ``{3: 4, *a: 1}''."
	((first isKindOf: StarredAst) and: [self atOp: ':']) ifTrue: [
		^ self ___invalidSyntaxAt___: self peek].
	"Nor a bare walrus, which only a set display's element takes: ``{x := 1:
	2}'' is invalid syntax at the colon (#3454)."
	(((first isKindOf: NamedExprAst) and: [(self ___isParenthesized___: first) not])
		and: [self atOp: ':']) ifTrue: [^ self ___invalidSyntaxAt___: self peek].

	"Dict: key : value"
	(self matchOp: ':') ifTrue: [
		| value keys values |

		value := self ___parseDictValue___.

		"Dict comprehension — ``for`` or ``async for`` opens the clause"
		((self atKeyword: 'for') or: [self atKeyword: 'async']) ifTrue: [
			| generators |
			generators := self parseComprehensions.
			self expect: #OP value: '}'.
			^DictCompAst new
				key: first;
				value: value;
				generators: generators;
				from: startTok to: self lastToken ; yourself
		].

		"Regular dict"
		keys := Array new.
		values := Array new.
		keys add: first.
		values add: value.
		[self matchOp: ','] whileTrue: [
			(self atOp: '}') ifFalse: [
				(self atOp: '**') ifTrue: [
					self advance.
					keys add: nil.
					values add: self parseBitwiseOr.
				] ifFalse: [
					keys add: self ___parseDictKey___.
					self ___expectDictColonAfter___: keys last.
					values add: self ___parseDictValue___.
				].
			].
		].
		self ___checkUnparenthesizedComprehension___: 'invalid syntax'.
		self expect: #OP value: '}'.
		^DictAst new
			keys: keys;
			values: values;
			from: startTok to: self lastToken ; yourself
	].

	"Set comprehension — ``for`` or ``async for`` opens the clause"
	((self atKeyword: 'for') or: [self atKeyword: 'async']) ifTrue: [
		| generators |
		generators := self parseComprehensions.
		self expect: #OP value: '}'.
		^SetCompAst new
			elt: first;
			generators: generators;
			from: startTok to: self lastToken ; yourself
	].

	"Regular set"
	elts := Array new.
	elts add: first.
	[self matchOp: ','] whileTrue: [
		((self atOp: '}') or: [self ___atComprehensionClause___]) ifFalse: [
			elts add: self parseStarExpression.
			self ___checkStrayEquals___: elts last.
		].
	].
	self ___checkUnparenthesizedComprehension___: 'did you forget parentheses around the comprehension target?'
		elements: elts.
	self expect: #OP value: '}'.
	^SetAst new
		elts: elts;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseDictValue___ [
	"A dictionary value after its ``:''.  CPython names the two ways it goes
	wrong: nothing there, and a starred expression."

	| tok |
	tok := self peek.
	(tok notNil and: [(tok isOp: '}') or: [tok isOp: ',']]) ifTrue: [
		^ self ___syntaxError___: 'expression expected after dictionary key and '':'''
			at: self lastToken].
	(tok notNil and: [tok isOp: '*']) ifTrue: [
		self advance.
		^ self ___signalStarredDictValue___: tok].
	"CPython's kvpair value is ``expression'': no walrus (#3454)."
	^ self ___withWalrus___: false do: [self parseExpression]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseEvalExpression___ [
	"One element of eval input: CPython's ``expression'', a lambda or a
	conditional expression -- not a starred one, not a named expression, not a
	yield, each of which only a statement or a bracket admits."

	| tok |
	tok := self peek.
	((tok notNil and: [(tok isOp: '*') or: [tok isKeyword: 'yield']]))
		ifTrue: [^ self ___invalidSyntaxAt___: tok].
	^ (tok notNil and: [tok isKeyword: 'lambda'])
		ifTrue: [self parseLambda]
		ifFalse: [self parseTernary]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseEvalInput___ [
	"CPython's eval rule, ``eval: expressions NEWLINE* ENDMARKER''
	(Grammar/python.gram): one expression, or several separated by commas, and
	nothing after.  The first token outside it is ``invalid syntax'' there.

	Parsed as a module, ``x = 1 = 2'' raised the assignment's own ``cannot
	assign to literal'', ``f'' = 3'' its f-string refusal, and ``x = 1'' or
	``del x'' an ``invalid syntax'' with no location at all, found only after
	the whole module had parsed (test_fstring test_assignment, test_del)."

	| startTok value elements |
	startTok := self peek.
	self ___atEvalInputEnd___ ifTrue: [^ self ___invalidSyntaxAt___: startTok].
	value := self ___parseEvalExpression___.
	(self atOp: ',') ifTrue: [
		elements := OrderedCollection with: value.
		[(self matchOp: ',') and: [self ___atEvalInputEnd___ not]]
			whileTrue: [elements add: self ___parseEvalExpression___].
		value := TupleAst new
			elts: elements asArray;
			ctx: self loadCtx;
			from: startTok to: self lastToken;
			yourself].
	self skipNewlines.
	self ___atEvalInputEnd___ ifFalse: [^ self ___invalidSyntaxAt___: self peek].
	^ Array with: (ExprAst new
		value: value;
		from: startTok to: self lastToken;
		yourself)

]

{ #category : 'Grail-target validation' }
PythonParser >> ___parseForTarget___ [
	"Parse one target of a ``for'' and answer it, or nil when it cannot be
	assigned to.  An ``await'' opens no target, so the cursor stays at it."

	| target start |
	start := position.
	(self atOp: '*') ifTrue: [self advance].
	(self atKeyword: 'await') ifTrue: [^ nil].
	position := start.
	target := self parseStarTarget.
	^ (self ___invalidTarget___: target kind: #star) isNil ifTrue: [target] ifFalse: [nil]

]

{ #category : 'Grail-target validation' }
PythonParser >> ___parseForTargets___: aBoolean [
	"Parse the targets of a ``for'', a comprehension's when aBoolean, up to
	the ``in'', and answer them.  When they are not targets, or no ``in''
	follows, the error is worked out after the failed parse has unwound
	(___reportForTargetFrom___:stoppedAt:comprehension:)."

	| start targets stop |
	start := position.
	targets := [self parseStarTargets] on: SyntaxError do: [:ex |
		(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
		stop := position.
		ex return: nil].
	stop isNil ifTrue: [
		(targets notNil and: [self atKeyword: 'in']) ifTrue: [^ targets].
		stop := position].
	^ self ___reportForTargetFrom___: start stoppedAt: stop comprehension: aBoolean

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___parseFStringLiteralToken___: aToken [
	"Parse aToken, and nothing else, as an f-string literal."

	tokens := Array with: aToken.
	position := 1.
	^ self parseFStringLiteral

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseFuncTypeInput___ [
	"CPython's func_type rule: ``'(' [type_expressions] ')' '->' expression
	NEWLINE* ENDMARKER'', a function's type as a ``# type:'' comment writes
	it.  Anything else is ``invalid syntax'' where the rule stopped."

	| argtypes returns |
	(self atOp: '(') ifFalse: [^ self ___invalidSyntaxAt___: self peek].
	self advance.
	argtypes := (self atOp: ')')
		ifTrue: [#()]
		ifFalse: [self ___parseTypeExpressions___].
	(self atOp: ')') ifFalse: [^ self ___invalidSyntaxAt___: self peek].
	self advance.
	(self atOp: '->') ifFalse: [^ self ___invalidSyntaxAt___: self peek].
	self advance.
	returns := self ___parseTypeExpression___.
	self skipNewlines.
	(self peek notNil and: [self peek isEndMarker]) ifFalse: [
		^ self ___invalidSyntaxAt___: self peek].
	^ FunctionTypeAst new
		argtypes: argtypes;
		returns: returns;
		yourself

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseLeadingAtom___ [
	"The shortest prefix of an expression that PEG backtracking can leave
	parsed: its unary operators and ``not''s, then one atom."

	[self peek notNil
		and: [(#('+' '-' '~' '*') anySatisfy: [:operator | self peek isOp: operator])
			or: [self peek isKeyword: 'not']]]
				whileTrue: [self advance].
	^ self parseAtom

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___parseLeadingStarExpression___ [
	"parseStarExpression for the FIRST element of a bracketed display.
	CPython's invalid_comprehension reads that element as a
	starred_expression, so a ``*'' there whose operand does not parse is
	``Invalid star expression'' -- ``[*]'', ``(*, 1)'', ``{*: 1}'' -- where a
	later element's is plain invalid syntax (``[1, *]'').

	A display takes only a bitwise_or after the star, so when something else
	follows it the display does not parse.  Then the operand is read again as
	the expression it is to that rule, for an error of its own: ``[*a if b]''
	has no else, ``[*a y]'' is the missing comma, and ``[*a for b in c]'' is
	unpacking in a comprehension (#3259)."

	| starTok value start |
	(self atOp: '*') ifFalse: [^ self parseStarExpression].
	starTok := self advance.
	start := position.
	value := self ___invalidStarExpressionIn___: [self parseBitwiseOr].
	(#(',' ']' ')' '}') anySatisfy: [:each | self atOp: each]) ifFalse: [
		self ___signalStarredExpressionErrorFrom___: start.
		"Clauses that do not parse, ``[*a for b in]'', are plain invalid
		syntax where they start."
		((self atKeyword: 'for') or: [self atKeyword: 'async']) ifTrue: [
			^ self ___invalidSyntaxAt___: self peek]].
	^ StarredAst new
		value: value;
		ctx: self loadCtx;
		from: starTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___parseListDisplay___ [

	| startTok expr elts |
	startTok := self advance. "consume '['"

	"Empty list"
	(self atOp: ']') ifTrue: [
		self advance.
		^ListAst new
			elts: Array new;
			ctx: self loadCtx;
			from: startTok to: self lastToken ; yourself
	].

	expr := self ___parseLeadingStarExpression___.
	self ___checkStrayEquals___: expr.

	"List comprehension — either ``for`` or ``async for`` opens the clause"
	((self atKeyword: 'for') or: [self atKeyword: 'async']) ifTrue: [
		| generators |
		generators := self parseComprehensions.
		self expect: #OP value: ']'.
		^ListCompAst new
			elt: expr;
			generators: generators;
			from: startTok to: self lastToken ; yourself
	].

	"Regular list"
	elts := Array new.
	elts add: expr.
	[self matchOp: ','] whileTrue: [
		((self atOp: ']') or: [self ___atComprehensionClause___]) ifFalse: [
			elts add: self parseStarExpression.
			self ___checkStrayEquals___: elts last.
		].
	].
	self ___checkUnparenthesizedComprehension___: 'did you forget parentheses around the comprehension target?'
		elements: elts.
	self expect: #OP value: ']'.
	^ListAst new
		elts: elts;
		ctx: self loadCtx;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___parseNamedExpression___ [
	"A named expression, CPython's named_expression: an expression, or a walrus
	whatever its target (___walrusAfter___:from:at:mode:)."

	^ self ___withWalrus___: true do: [self parseExpression]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseNotOperand___: isBinary [
	"The operand of a ``not'' after an operator, for ___rejectNotOperand___:,
	which only needs to know where it ends: an inversion after a binary
	operator, a factor after a unary one.  Neither can be starred, and
	parseAtom refuses a star at its head, after any ``not''s of an inversion:
	``3 + not *x'' and ``3 + not not *x'' have no operand."

	isBinary ifFalse: [
		^ self parseFactor].
	[self atKeyword: 'not'] whileTrue: [self advance].
	^ self parseInversion

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseOneSourceStatement___ [
	"parseStatement for single input, which must parse ONE SOURCE STATEMENT
	and leave the position where that statement's tokens end.

	A generic def, class or type alias breaks both (___rewriteTypeParamStatement___):
	its tokens are replaced by those of three statements -- the scope function,
	the binding of its result, and the ``del'' of the function -- and the one
	that ended it, a def's or a class's NEWLINE or DEDENT, is dropped.  A
	module parse simply goes on to the next two.  Here they are parsed too,
	because they are this statement, and then the parse goes back to the
	tokens it was given.  The rewrite builds a NEW token array and keeps every
	token after the statement as it was, so the next original token is the
	one at the same distance from the end of both arrays.  Back there, the
	statement's last token is the one the rewrite dropped, and a NEWLINE is
	left unconsumed, as a simple statement's parse leaves it.  A type alias
	keeps the token that ended it, so the ``del'' and the rest of its line are
	parsed together -- and another alias on that line is rewritten in its turn,
	so the difference in size is taken afresh each time."

	| stmts original delta |
	delta := [tokens size - original size].
	original := tokens.
	stmts := self parseStatement.
	tokens == original ifTrue: [^ stmts].
	[| i |
		i := position - delta value.
		(i between: 1 and: original size) and: [(original at: i) == self peek]]
			whileFalse: [
				self peek type == #NEWLINE
					ifTrue: [self advance]
					ifFalse: [stmts := stmts , self parseStatement]].
	position := position - delta value.
	tokens := original.
	self lastToken type == #NEWLINE ifTrue: [position := position - 1].
	^ stmts

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___parseParenExpr___ [

	| startTok expr exprs isField |
	startTok := self advance. "consume '('"

	"Empty tuple"
	(self atOp: ')') ifTrue: [
		self advance.
		^TupleAst new
			elts: Array new;
			ctx: self loadCtx;
			from: startTok to: self lastToken ; yourself
	].

	(self atOp: '**') ifTrue: [^ self ___refuseDoubleStarredGroup___].
	"A YIELD EXPRESSION IS A WHOLE GROUP: CPython's group is ``'(' (yield_expr
	| named_expression) ')''', one of the few places a yield may start -- see
	___parseStarExpressionsOrYield___.  An f-string field arrives here too,
	parsed as ``(expr)''."
	(self atKeyword: 'yield') ifTrue: [
		expr := self parseYieldExpression.
		self expect: #OP value: ')'.
		^ expr].
	"The parentheses around a replacement field are Grail's: a field is parsed
	as ``(expr)''.  CPython's field has no group to read a starred_expression
	in, so ``f'{*}''' is its field error, ``expecting a valid expression after
	'{''' (___signalFieldStrayIn___:...), where ``f'{(*)}''' is ``Invalid
	star expression''."
	isField := self ___fstringNesting___ > 0 and: [startTok == tokens first].
	expr := isField
		ifTrue: [self parseStarExpression]
		ifFalse: [self ___parseLeadingStarExpression___].
	"Nor has a field a named expression, whose rule refuses an ``='':
	``f'{a.b=1}''' is the ``='' of a debug field (#3977)."
	isField ifFalse: [self ___checkStrayEquals___: expr].

	"Check for comprehension (generator expression) — ``for`` or ``async for`` opens the clause"
	((self atKeyword: 'for') or: [self atKeyword: 'async']) ifTrue: [
		| generators |
		generators := self parseComprehensions.
		self expect: #OP value: ')'.
		^ self ___noteGeneratorScope___: (GeneratorExpAst new
			elt: expr;
			generators: generators;
			from: startTok to: self lastToken ; yourself)
	].

	"Tuple or single expression"
	(self matchOp: ',') ifTrue: [
		"Tuple"
		exprs := Array new.
		exprs add: expr.
		(self atOp: ')') ifFalse: [
			exprs add: self parseStarExpression.
			isField ifFalse: [self ___checkStrayEquals___: exprs last].
			[self matchOp: ','] whileTrue: [
				(self atOp: ')') ifFalse: [
					exprs add: self parseStarExpression.
					isField ifFalse: [self ___checkStrayEquals___: exprs last].
				].
			].
		].
		self ___checkUnparenthesizedComprehension___: 'invalid syntax'.
		self expect: #OP value: ')'.
		"The parentheses a field is parsed in are not in its source, so a bare
		tuple there runs from its first item to its last token."
		^TupleAst new
			elts: exprs;
			ctx: self loadCtx;
			from: (isField ifTrue: [tokens at: 2] ifFalse: [startTok])
			to: (isField ifTrue: [tokens at: position - 2] ifFalse: [self lastToken]); yourself
	] ifFalse: [
		"Parenthesized single expression.  CPython's invalid_group names the
		star only when the group CLOSES after it, ``(*b)''; ``(*b:1)'' and
		``A[(*b:*b)]'' are invalid syntax where the parse stopped."
		(expr isKindOf: StarredAst) ifTrue: [
			(self atOp: ')') ifFalse: [^ self ___invalidSyntaxAt___: self peek].
			"The parentheses a field is parsed in are not a group: ``f'{*a}''' is
			a tree, and the compiler's error."
			isField ifFalse: [
				^ self ___syntaxError___: 'cannot use starred expression here' node: expr].
			self ___noteError___: 'can''t use starred expression here' from: expr to: expr by: #compiler].
		self expect: #OP value: ')'.
		^expr
	].

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___parseParenthesizedWithItems___ [
	"'(' with_item (',' with_item)* ','? ')', the PEP 617 parenthesized
	with-items list, from its ``(''."

	| items |
	items := Array new.
	self advance. "consume '('"
	items add: self parseWithItem.
	[self atOp: ','] whileTrue: [
		self advance.
		(self atOp: ')') ifFalse: [items add: self parseWithItem]].
	self expect: #OP value: ')'.
	^ items

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___parsePlainWithItems___ [
	"with_item (',' with_item)*, the with-items list with no parentheses
	around it.  Parentheses that start it are the first item's
	expression's, when they did not parse as a parenthesized list
	(tryParseParenthesizedWithItems)."

	| items |
	items := Array new.
	items add: self parseWithItem.
	[self matchOp: ','] whileTrue: [items add: self parseWithItem].
	^ items

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseReturnAnnotation___ [
	"The return annotation after a def's ``->'', just read.  CPython's
	function_def_raw reads ``['->' z=expression] &&':''': the annotation is
	optional, so where no expression follows the arrow the option fails, and
	the forced colon is checked at the arrow itself.  ``def f() ->:'' and
	``def f() -> yield:'' are ``expected ':''' over the ``->'', not invalid
	syntax after it (#3232).

	Where an expression does follow but no colon after it, the error is
	``expected ':''' at the token after the longest prefix that parses as an
	expression, which may be shorter than Grail's parse of it: ``def f() -> a
	+:'' is at the ``+'' and ``def f() -> lambda x: pass'' at the arrow
	(___endOfLongestRunFrom___:before:parsing:).  That is worked out after
	the failed parse has unwound, so the flags it set are restored.  An error
	with a message of its own stands, as CPython's second pass raises it
	while it parses the expression: ``-> f(a b):''.  So does the legacy print
	hint, tried before the colon is: ``-> print x:''.

	A bracket the source leaves open is weighed against the failed parse of
	the expression, not against the colon (___unclosedBracketPrecedes___:).
	CPython parses the expression before it checks the colon, so its parse
	has read as far as that failure reads, whatever the colon's error would
	be.  So ``def f() -> a[: pass'' is ``'[' was never closed'': the ``pass''
	where the slice's expression was due reads to the end.

	The expression is CPython's, which is never starred: ``-> *a:'' has
	none, and its error is at the arrow, not at the star."

	| arrow start failedAt annotation last |
	arrow := self lastToken.
	start := position.
	((self atOp: '*') or: [self atOp: '**']) ifTrue: [
		^ self ___syntaxError___: 'expected '':''' at: arrow].
	annotation := [self ___parseAnnotation___: false]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			(self ___unclosedBracketPrecedes___: ex) ifTrue: [ex pass].
			failedAt := position.
			ex return: nil].
	failedAt isNil ifTrue: [
		(self atOp: ':') ifFalse: [self ___signalLegacyCallBefore___: self peek].
		^ annotation].
	last := self ___endOfLongestRunFrom___: start before: failedAt
		parsing: [self parseExpression].
	last isNil ifTrue: [^ self ___syntaxError___: 'expected '':''' at: arrow].
	^ self ___syntaxError___: 'expected '':''' at: (tokens at: (tokens indexOf: last) + 1)

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> ___parseSimpleStatementHere___ [
	"The simple statement at the parse position, as an Array: itself, or for a
	generic type alias the three statements it is rewritten into
	(___rewriteTypeParamStatement___) -- the scope function, the binding of its
	result and the ``del'' of the function.  parseStatement rewrites one that
	starts a line; after a ``;'' and in a one-line suite it is met here, where
	it was refused: ``x = 1; type A[T] = list[T]'' (#3542).  The position is
	left at the token that ended the alias."

	| stmts |
	(self atTypeAliasStatement and: [self ___rewriteTypeParamStatement___])
		ifFalse: [^ Array with: self parseSimpleStatement].
	stmts := self parseStatement , self parseSimpleStatements.
	self advance. "the NEWLINE after the binding"
	^ stmts copyWith: self parseSimpleStatement

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___parseSimpleStatementsReadingMatchSubject___ [
	"parseSimpleStatements, for a line ``match'' opens that is not a match
	statement (atMatchStatement): ``match(x)'', ``match (y.z := 1)''.

	When it fails, CPython's error pass reads the line as a match statement
	first.  compound_stmt comes before simple_stmts, and match_stmt parses
	subject_expr after the soft keyword whatever follows it, so an error that
	parse raises is the one reported: ``match(y.z := 1)'' is the attribute,
	where the call would make it invalid syntax at the ``:='', and
	``match[0] := 1'' the list, where the statement's head would make it the
	subscript (#3255).  A subject read to the end of the input meets a bracket
	left open there, which the tokenizer reports: ``match(y.z := 1''.

	Plain invalid syntax stands where the line's own parse raised it, unless
	CPython's first pass read further trying match_stmt
	(___matchStatementReachFrom___:): the error lands at the furthest token
	read, so ``match a: pass'' is invalid syntax at the ``pass'' and ``match
	a b'' at the ``b'', not at the ``a'' (#3439).  An error raised over
	another run of tokens, as an f-string's field is parsed, is left where
	it is."

	| start run reach moved stmts |
	start := position.
	run := tokens.
	reach := self ___matchStatementReachFrom___: (tokens at: start).
	moved := false.
	stmts := [self parseSimpleStatements] on: SyntaxError do: [:ex | | at |
		self ___lookAheadAt___: start + 1 do: [
			[self parseMatchSubject] on: SyntaxError do: [:probe |
				(self ___messageOf___: probe) = 'invalid syntax' ifFalse: [probe pass].
				probe return: nil]].
		(reach notNil and: [tokens == run
			and: [(self ___messageOf___: ex) = 'invalid syntax'
			and: [(at := self ___tokenIndexOf___: ex) notNil and: [at < reach]]]])
				ifFalse: [ex pass].
		moved := true.
		ex return: nil].
	moved ifTrue: [^ self ___syntaxError___: 'invalid syntax' at: (tokens at: reach)].
	^ stmts

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseSingleInput___ [
	"The body of single input, compile(..., 'single'): CPython's ``interactive:
	statement_newline'' rule, ONE statement, and the checks Parser/pegen.c
	makes of what follows it.  Grail parsed single input as a module, so it
	accepted any number of statements, and none.

	- NO STATEMENT -- empty, blank or comment-only input -- is the generic
	  ``invalid syntax'' at the end of the input: the rule meets the ENDMARKER.
	- A SIMPLE STATEMENT (one logical line, ``;''-separated parts and all) may
	  be followed only by whitespace, blank lines and comments.  Anything else
	  is ``multiple statements found while compiling a single statement'' at
	  the NEWLINE ending it (___refuseTextAfterSingleStatement___).
	- A COMPOUND STATEMENT must end the input, which CPython's grammar spells
	  ``compound_stmt NEWLINE'': the NEWLINE is the one _PyPegen_fill_token
	  makes of the first ENDMARKER.  So anything after the statement is
	  ``invalid syntax'' at its first token.  And a body on the header line
	  that ends the input with no newline of its own is ``invalid syntax'' at
	  the end of the input: the body takes that NEWLINE, and the next
	  ENDMARKER stays one.  An indented body is not: its DEDENT comes between,
	  and any token but an ENDMARKER re-arms the conversion.

	The rest of the input is not parsed.  CPython never reads past the
	statement, so an error there is not the error.  Grail's tokenizer has
	already read it, though, so a TOKENIZER error there still wins."

	| tok compound stmts last |
	tok := self peek.
	(tok isNil or: [tok isEndMarker]) ifTrue: [^ self ___invalidSyntaxAt___: tok].
	compound := self ___atCompoundStatement___.
	stmts := self ___parseOneSourceStatement___.
	compound ifFalse: [
		self ___refuseTextAfterSingleStatement___.
		^ stmts].
	"A body on the header line has not consumed its NEWLINE, unless the parse
	looked past it for an ``elif'', ``else'', ``except'' or ``finally''."
	last := self lastToken.
	last type == #DEDENT ifFalse: [
		((tok := self peek) notNil and: [tok type == #NEWLINE]) ifTrue: [
			last := self advance]].
	(last type == #NEWLINE and: [self ___isEndOfInputToken___: last])
		ifTrue: [^ self ___invalidSyntaxAt___: self peek].
	"So does an indented body left open by a last line that is only a comment
	and has no newline.  A comment line is blank to CPython's tokenizer, so it
	computes no DEDENT, and the ENDMARKER becomes a NEWLINE while the body is
	still open, where the body wants its DEDENT.  A last line of only
	whitespace, with no newline, is not blank (PythonTokenizer >>
	tokenizeLine): it dedents to its own column, and when that column is a
	block's, not the left margin, that block is still open at the ENDMARKER --
	``if x:\n  pass\n  ''.  (A deeper column is an INDENT, and one between
	levels does not match any, and both are met before this.)"
	(last type == #DEDENT
		and: [(last position isNil or: [last position > source size])
		and: [self ___inputEndsInCommentLine___
			or: [self ___inputEndsInIndentedLine___]]])
			ifTrue: [^ self ___invalidSyntaxAt___: self peek].
	self skipNewlines.
	tok := self peek.
	(tok isNil or: [tok isEndMarker]) ifTrue: [^ stmts].
	^ self ___invalidSyntaxAt___: tok

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___parseStarExpressionsOrYield___ [
	"An assignment's right-hand side: CPython's ``yield_expr |
	star_expressions'', for ``='', the augmented forms and an annotated
	assignment's value.  A yield expression may start here and nowhere inside
	an expression -- see parseAtom."

	(self atKeyword: 'yield') ifTrue: [^ self parseYieldExpression].
	^ self parseStarExpressions

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> ___parseStatementHead___ [
	"The expressions a statement opens with, before an ``='', an augmented
	operator or an annotation's colon (parseExpressionOrAssignment).  No
	walrus stands there, but CPython's error pass reads one:
	invalid_assignment's ``star_named_expression ',' star_named_expressions*
	':' expression'' takes each item as a named expression, so a ``:='' after
	an item that is not a bare name is ``cannot use assignment expressions
	with <kind>'' over the item (``a.b := 1'', ``y, (a, b) := 1'', #3255).
	After a bare name the walrus parses, and the statement fails all the
	same, with the generic error at that first ``:='', where CPython's first
	pass, which reads no walrus here, stopped (``x := 1'', ``x := 1, *a :=
	2'').  So once one has parsed (headWalrus), a plain ``invalid syntax''
	after it is moved back to it, and so is a head that parses whole; an
	error of its own that a later item raises stands (``x := 1, (a, b) :=
	2''), and so does one of what follows the last (``x := 1 {b: }'', #3706).  What is nested inside an item is parsed as before
	(___walrusModeInside___:)."

	| saved expr |
	saved := headWalrus.
	headWalrus := nil.
	^ [expr := [self ___withWalrus___: #head do: [self parseStarExpressions]]
			on: SyntaxError do: [:ex |
				(headWalrus notNil and: [(self ___messageOf___: ex) = 'invalid syntax'])
					ifFalse: [ex pass].
				ex return: nil].
		headWalrus isNil ifFalse: [
			self ___signalRuleErrorBefore___: self peek.
			self ___syntaxError___: 'invalid syntax' at: headWalrus].
		expr]
			ensure: [headWalrus := saved]

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___parseTernary___ [
	"parseTernary's parse."

	| expr startTok startIndex |
	startTok := self peek.
	startIndex := position.
	expr := self parseDisjunction.
	expressionHead := startIndex to: position - 1.
	expressionHeadNode := expr.
	expressionHeadNamed := walrusAllowed == true.
	(self atKeyword: 'if') ifTrue: [
		| test orelse conditionStart failedAt bodyStart elseStart |
		"The conditional's errors run from the body NODE, as CPython's
		RAISE_SYNTAX_ERROR_KNOWN_RANGE(a, b) does: parentheses make no node of
		their own, so ``(a) if x'' starts at the ``a'', where its first token
		is the ``(''.  A tuple, a generator expression and ``(a).b'' are nodes
		that begin at the ``('' (#3477)."
		bodyStart := ((expr isKindOf: AbstractLocationNode) and: [expr position notNil])
			ifTrue: [expr]
			ifFalse: [startTok].
		self advance. "consume 'if'"
		conditionStart := position.
		test := [self parseDisjunction]
			on: SyntaxError do: [:ex |
				(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
				failedAt := position.
				ex return: nil].
		failedAt isNil ifFalse: [
			"invalid_expression reads the condition as the longest prefix that
			parses as a disjunction, so ``a if b + else c'' is the conditional
			with no else, from the ``a'' to the ``b'', where Grail's parse of the
			condition failed at the ``else'' (#3225).  The prefix is worked out
			after the failed parse has unwound, so the flags it set are
			restored.  With no prefix, or an else or a colon after it, the rule
			does not apply: the condition is parsed again, for its own error.
			The range ends where the prefix's NODE does, not at its last token:
			``a if (b) + else c'' ends at the ``b'' (#3477).  The run that
			parses whole is the last one the block is evaluated for, so prefix
			holds its node."
			| last next prefix |
			last := self ___endOfLongestRunFrom___: conditionStart before: failedAt
				parsing: [prefix := self parseDisjunction].
			(last isNil or: [self ___stringRuleHides___: startIndex]) ifFalse: [
				next := tokens at: (tokens indexOf: last) + 1.
				((next isKeyword: 'else') or: [next isOp: ':']) ifFalse: [
					^ self ___syntaxError___: 'expected ''else'' after ''if'' expression'
						from: bodyStart
						to: (((prefix isKindOf: AbstractLocationNode)
							and: [prefix endPosition notNil])
								ifTrue: [prefix]
								ifFalse: [last])]].
			position := conditionStart.
			test := self parseDisjunction].
		"CPython's invalid_expression: a conditional with no else names
		itself, from its body to its condition -- and an else with no
		expression after it says that a statement was given."
		(self atKeyword: 'else') ifFalse: [
			((self atOp: ':') or: [self ___stringRuleHides___: startIndex])
				ifTrue: [^ self ___invalidSyntaxAt___: self peek].
			^ self ___syntaxError___: 'expected ''else'' after ''if'' expression'
				from: bodyStart to: test].
		self advance.
		(self ___canStartExpression___: self peek) ifFalse: [
			"CPython tries an expression here all the same, and keeps that it
			failed (___startsReadFrom___:sideBySide:)."
			expressionStarts isNil ifFalse: [expressionStarts add: position].
			(self ___stringRuleHides___: startIndex)
				ifTrue: [^ self ___invalidSyntaxAt___: self peek].
			^ self ___refuseElseArmAt___: position].
		"``disjunction 'if' disjunction 'else' expression'' -- the else arm
		is EXPRESSION, so ``(a if b else c := 1)'' is not a walrus in the
		arm but a walrus applied to the whole conditional, which the
		expression around it decides: refused by name, over the whole
		conditional, where a named expression stands, and invalid syntax at
		the ``:='' elsewhere (#leave, #3255).  Parsed permitted, the arm
		swallowed the ``:='' and the construct was accepted."
		elseStart := position.
		orelse := [self ___withWalrus___: #leave do: [self parseExpression]]
			on: SyntaxError do: [:ex |
				"An arm of which no expression parses is no arm at all, as when
				a statement follows: ``1 if a else (1 +)'' (#3724)."
				((self ___messageOf___: ex) ~= 'invalid syntax'
					or: [(self ___stringRuleHides___: startIndex)
					or: [self ___anExpressionParsesAt___: elseStart]]) ifTrue: [ex pass].
				ex return: nil].
		orelse isNil ifTrue: [^ self ___refuseElseArmAt___: elseStart].
		^IfExpAst new
			test: test;
			body: expr;
			orelse: orelse;
			from: startTok to: self lastToken ; yourself
	].
	^expr

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseTypeExpression___ [
	"One of func_type's expressions, which is CPython's ``expression'': a
	star cannot open one.  parseExpression reads ``*x'' as a starred item,
	so ``() -> *x'' and ``(* *a) -> x'' are refused here, at the star, where
	CPython's parser stops."

	| tok |
	tok := self peek.
	(tok notNil and: [(tok isOp: '*') or: [tok isOp: '**']]) ifTrue: [
		^ self ___invalidSyntaxAt___: tok].
	^ self parseExpression

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parseTypeExpressions___ [
	"CPython's type_expressions: expressions separated by commas, then at
	most one ``*'' expression, then at most one ``**'' expression, the last
	ending the list; at least one in all, and no trailing comma.  The starred
	ones are listed as their expressions, unmarked, as CPython lists them."

	| items stage tok |
	items := OrderedCollection new.
	stage := 0.
	[tok := self peek.
	 (tok notNil and: [tok isOp: '**'])
		ifTrue: [
			self advance.
			stage := 2]
		ifFalse: [
			stage > 0 ifTrue: [^ self ___invalidSyntaxAt___: tok].
			(tok notNil and: [tok isOp: '*']) ifTrue: [
				self advance.
				stage := 1]].
	 items add: self ___parseTypeExpression___.
	 stage < 2 and: [self matchOp: ',']] whileTrue.
	^ items asArray

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___parseTypeParam___ [
	"CPython's type_param (Grammar/python.gram:685-695, 1230-1239), as
	___typeParamsAt___: describes one: ``NAME [: expression] [= expression]'',
	``*NAME [= star_expression]'' or ``**NAME [= expression]''.  A bound on
	either of the last two has an error of its own, from the colon through the
	token after the bound."

	| first kind name colon start node bound constraints default |
	first := position.
	kind := (self matchOp: '*')
		ifTrue: [1]
		ifFalse: [(self matchOp: '**') ifTrue: [2] ifFalse: [0]].
	self peekType == #NAME ifFalse: [
		^ self ___syntaxError___: 'invalid syntax' at: self peek].
	name := self advance value asString.
	(self atOp: ':') ifTrue: [
		colon := self advance.
		start := position.
		node := self ___parseUnstarred___.
		kind > 0 ifTrue: [
			^ PythonParser ___signal___: SyntaxError
				message: 'cannot use '
					, ((node isKindOf: TupleAst) ifTrue: ['constraints'] ifFalse: ['bound'])
					, ' with ' , (kind = 1 ifTrue: ['TypeVarTuple'] ifFalse: ['ParamSpec'])
				in: source from: colon position to: self peek endPosition].
		"An unparenthesized tuple cannot get here: a comma ends the bound."
		(node isKindOf: TupleAst)
			ifTrue: [constraints := (start to: position - 1) asArray]
			ifFalse: [bound := (start to: position - 1) asArray]].
	(self matchOp: '=') ifTrue: [
		start := position.
		(kind = 1 and: [self matchOp: '*'])
			ifTrue: [
				self parseBitwiseOr]
			ifFalse: [self ___parseUnstarred___].
		self ___requireVersion___: 13 for: 'Type parameter defaults are'.
		default := (start to: position - 1) asArray].
	^ {kind. name. bound. constraints. default. (first to: position - 1) asArray}

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___parseTypeParams___ [
	"CPython's type_params after its ``['': one type_param or more, between
	commas, and perhaps a last comma.  The parser is left at the ``]''."

	| params |
	(self atOp: ']') ifTrue: [^ self ___signalEmptyTypeParams___].
	params := OrderedCollection new.
	[params add: self ___parseTypeParam___.
	(self matchOp: ',') and: [(self atOp: ']') not]] whileTrue.
	(self atOp: ']') ifFalse: [
		^ self ___syntaxError___: 'invalid syntax' at: self peek].
	"At the ``]'', which CPython has just read."
	self ___requireVersion___: 12 for: 'Type parameter lists are'.
	^ params

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___parseUnstarred___ [
	"CPython's ``expression'' in a type parameter or an alias's value: a star
	before it is invalid syntax, and another expression right after it may be a
	missing comma."

	| node |
	((self atOp: '*') or: [self atOp: '**']) ifTrue: [
		^ self ___syntaxError___: 'invalid syntax' at: self peek].
	node := self parseExpression.
	self ___signalMissingCommaBefore___: self peek.
	^ node

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___parseWithTarget___ [
	"A with item's target, after its ``as'': CPython's star_target, which
	must end at a comma, a closing parenthesis or a colon
	(___atWithTargetEnd___) and is checked as a target only then.  Where it
	does not end there, CPython's second pass reads an expression after the
	``as'' instead (invalid_with_item), and an error that rule meets is the
	one reported (___rejectWithTargetFrom___:).  Otherwise the target is
	answered unchecked, and what follows it is the error: ``with a as True
	c'' is invalid syntax at the ``c'', not ``cannot assign to True''
	(#3220).  A star target is read as one, so ``with a as *b:'' is
	refused by ModuleAst's ___validateStarredTarget___:, as an assignment's
	is."

	| start target |
	start := position.
	target := [self parseStarTarget] on: SyntaxError do: [:ex | ex return: nil].
	(target notNil and: [self ___atWithTargetEnd___]) ifTrue: [
		self setStoreCtx: target.
		^ target].
	self ___rejectWithTargetFrom___: start.
	position := start.
	^ self parseStarTarget

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parsingEvalInput___ [
	"Whether this parse is of eval() input or compile(..., 'eval') source,
	which CPython parses with its eval rule rather than as a module (PythonParser
	class >> parseEvalInput:)."

	^ evalInput == true

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parsingForAst___ [
	"Whether this parse builds the tree the ast module answers (builtins >>
	___astTreeFor___:mode:optimized:level:), which is the tree the source
	spells: a generic def or class there stays a FunctionDef or ClassDef with
	its type_params, not the annotation scope ___rewriteTypeParamStatement___
	compiles it as.  A generic type alias is still rewritten -- the parser has
	no module-level TypeAlias with parameters to build instead."

	^ (SessionTemps current at: #'GrailParsingForAst' otherwise: nil) == true

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parsingFuncTypeInput___ [
	"Whether this parse is of compile(..., 'func_type') source, which CPython
	parses with its func_type rule (PythonParser class >> parseFuncTypeInput:)
	and, like eval input, reads without the newline it adds to exec input."

	^ funcTypeInput == true

]

{ #category : 'Grail-parsing' }
PythonParser >> ___parsingSingleInput___ [
	"Whether this parse is of compile(..., 'single') source, which CPython
	parses with its interactive rule rather than as a module
	(___parseSingleInput___)."

	^ singleInput == true

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___patternLookaheadRefuses___: nextTok after: anIndex [
	"Does one of CPython's negative lookaheads refuse nextTok after a pattern
	whose last token is at anIndex (Grammar/python.gram)?  Grail's patterns
	have none of them, so this is for a parse that has to end where CPython's
	does.

	- A number refuses a following ``+'' or ``-'' (``signed_number !('+' |
	  '-')''), unless it is the imaginary part of a complex literal, which
	  has no lookahead (``1+2j'').
	- A capture target and a value pattern refuse a following ``.'', ``(''
	  or ``='' (pattern_capture_target, value_pattern).  A wildcard ``_'' has
	  no lookahead."

	| tok before |
	nextTok isNil ifTrue: [^ false].
	tok := tokens at: anIndex.
	before := anIndex > 1 ifTrue: [tokens at: anIndex - 1] ifFalse: [nil].
	tok type == #NUMBER ifTrue: [
		((nextTok isOp: '+') or: [nextTok isOp: '-']) ifFalse: [^ false].
		^ ((tok value last == $j or: [tok value last == $J])
			and: [before notNil and: [(before isOp: '+') or: [before isOp: '-']]]) not].
	(tok type == #NAME) ifFalse: [^ false].
	(tok value = '_' and: [(before notNil and: [before isOp: '.']) not]) ifTrue: [^ false].
	^ (nextTok isOp: '.') or: [(nextTok isOp: '(') or: [nextTok isOp: '=']]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___positionalArgumentMessage___: afterUnpacking [
	"CPython's _PyPegen_arguments_parsing_error: the positional argument
	follows ``keyword argument unpacking'' when a ``**'' came before it, and a
	``keyword argument'' otherwise."

	^ afterUnpacking
		ifTrue: ['positional argument follows keyword argument unpacking']
		ifFalse: ['positional argument follows keyword argument']

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___positionalPatternAfterComma___ [
	"At a comma among the positional patterns that follow a class pattern's
	keyword ones, parse the pattern after it and answer it; or answer nil,
	with the cursor back at the comma, when no pattern follows.  One step of
	CPython's ``','.pattern+'' (___refusePositionalPatterns___).

	The pattern is the longest run of tokens that parses as one and that
	CPython's lookaheads let end where it does (___longestPatternFrom___:before:):
	``w=1'' and ``w.z=1'' are no pattern, so a keyword pattern ends the list,
	and ``a | x=1'' is the pattern ``a''.  ``_=1'' is the pattern ``_''.  An
	error with a message of its own that the pattern raises stands."

	| start pattern failedAt |
	start := position.
	self advance.
	pattern := [self parseMatchPattern]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			failedAt := position.
			ex return: nil].
	(pattern notNil and: [self ___patternLookaheadRefuses___: self peek after: position - 1])
		ifTrue: [
			pattern := nil.
			failedAt := position].
	pattern isNil ifTrue: [
		pattern := self ___longestPatternFrom___: start + 1 before: failedAt].
	pattern notNil ifTrue: [^ pattern].
	position := start.
	^ nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___positionOf___: aSyntaxError [
	"The source index aSyntaxError is located at, or nil.  Offset 0 is the end
	of eval or single input that ends with no newline."

	| lineno offset |
	lineno := aSyntaxError dynamicInstVarAt: #'lineno'.
	offset := aSyntaxError dynamicInstVarAt: #'offset'.
	((lineno isKindOf: Integer) and: [offset isKindOf: Integer]) ifFalse: [^ nil].
	offset = 0 ifTrue: [^ source size + 1].
	^ PythonParser ___indexIn___: source line: lineno offset: offset

]

{ #category : 'Grail-parsing' }
PythonParser >> ___positionReadBefore___: aSyntaxError [
	"The source index short of which CPython's error pass had read every
	expression with the error rules on when it raised aSyntaxError, or nil.
	It names an error after reading what the error covers, so that is its
	end.  Of a missing comma's two operands only the first is read so.  Plain
	invalid syntax is at the token that stopped the parse, where an
	expression may still open, and a ``:='' there is
	invalid_named_expression's, which reads the expression after it.  A target
	that cannot be annotated is named once the annotation has parsed:
	``f(): print -1'' (#3475)."

	| message lineno offset index end |
	message := self ___messageOf___: aSyntaxError.
	(message isKindOf: CharacterCollection) ifFalse: [^ nil].
	index := self ___tokenIndexOf___: aSyntaxError.
	(self ___isMissingComma___: aSyntaxError) ifTrue: [
		index isNil ifTrue: [^ self ___positionOf___: aSyntaxError].
		end := self ___endOfParseBy___: #parseDisjunction from: index withErrorRules: false.
		^ (tokens at: (end ifNil: [index])) position].
	message = 'invalid syntax' ifTrue: [
		index isNil ifTrue: [^ self ___positionOf___: aSyntaxError].
		((tokens at: index) isOp: ':=') ifTrue: [
			end := self ___endOfParseBy___: #parseTernary from: index + 1 withErrorRules: false].
		^ (tokens at: (end ifNil: [index])) position + 1].
	lineno := aSyntaxError dynamicInstVarAt: #'end_lineno'.
	offset := aSyntaxError dynamicInstVarAt: #'end_offset'.
	((lineno isKindOf: Integer) and: [(offset isKindOf: Integer) and: [offset > 0]])
		ifFalse: [^ self ___positionOf___: aSyntaxError].
	end := PythonParser ___indexIn___: source line: lineno offset: offset.
	(index notNil and: [message = 'illegal target for annotation'
		or: [message endsWith: ') can be annotated']]) ifTrue: [
			^ self ___endOfAnnotationAfter___: index past: end].
	^ end

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> ___py2StatementKeywordOf___: aStmt [
	"``print'' or ``exec'' when aStmt is an expression statement that is exactly
	that bare NAME -- the two Python-2 statement keywords CPython gives a
	migration hint for.  Answers nil for anything else, including a CALL of
	either (``print(x)'' is an ExprAst wrapping a CallAst, not a NameAst)."

	| val |
	(aStmt isKindOf: ExprAst) ifFalse: [^ nil].
	val := aStmt value.
	(val isKindOf: NameAst) ifFalse: [^ nil].
	((val id asString = 'print') or: [val id asString = 'exec'])
		ifTrue: [^ val id asString].
	^ nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___raise___: aClass message: aMessage at: aToken [
	"Raise aClass over the whole of aToken.

	An f-string or a t-string is one token here and several in CPython, which
	stopped at the first, FSTRING_START: the prefix and the opening quote
	(``x = 1 f'y''' is columns 7 to 9, #3473)."

	| opened |
	opened := self ___endOfFStringStart___: aToken.
	opened isNil ifTrue: [
		^ self ___raise___: aClass message: aMessage from: aToken to: aToken].
	^ PythonParser ___signal___: aClass message: aMessage in: source
		from: aToken position to: opened

]

{ #category : 'Grail-type comments' }
PythonParser >> ___raise___: aClass message: aMessage atIndent: anIndent [
	"Raise aClass where CPython's parser locates an error at an INDENT token:
	at the indentation's last column, offset equal to its width, with an
	end_offset of -1 (3.14.8)."

	| lineStart k |
	lineStart := PythonParser ___lineStartPositionIn___: source at: anIndent position.
	k := lineStart.
	"A form feed counts: it resets the indentation's column, not its width
	(PythonTokenizer >> readIndentation), and CPython's offset is where its
	lexer's cursor stopped, so `` \f x'' is offset 3, not 1."
	[k <= source size and: [(source at: k) == $  or: [(source at: k) == Character tab
		or: [(source at: k) codePoint == 12]]]]
			whileTrue: [k := k + 1].
	^ PythonParser ___signalLocated___: aClass
		message: aMessage
		in: source
		at: ((k - 1) max: lineStart)
		endOffset: -1

]

{ #category : 'Grail-parsing' }
PythonParser >> ___raise___: aClass message: aMessage from: startTokOrNode to: endTokOrNode [
	| startPos endPos |
	"At a token the end of the input supplies, CPython's known location is
	offset 0 and end_offset 0 on the last line: ``1 +'' as eval input is
	(1, 0, '1 +', 1, 0)."
	(self ___isEndOfInputToken___: startTokOrNode) ifTrue: [
		^ self ___signalAtEndOfInput___: aClass message: aMessage offset: 0 endOffset: 0].
	startPos := startTokOrNode isNil ifTrue: [nil] ifFalse: [startTokOrNode position].
	startPos isNil ifTrue: [^ aClass signal: aMessage].
	endPos := endTokOrNode isNil ifTrue: [nil] ifFalse: [endTokOrNode endPosition].
	endPos isNil ifTrue: [endPos := startPos].
	"An operator's width is its text; an end-of-input marker or a dedent is
	one character wide (___signal___: counts it past the end of the line).  A
	NEWLINE ends at its newline, whether it starts there or at a comment
	before it (PythonTokenizer >> skipNewline, #3219)."
	((endTokOrNode isKindOf: PythonToken) and: [endTokOrNode type == #OP])
		ifTrue: [endPos := endPos max: endTokOrNode position + endTokOrNode value size - 1].
	((endTokOrNode isKindOf: PythonToken)
		and: [#(#ENDMARKER #DEDENT) includes: endTokOrNode type])
			ifTrue: [endPos := endTokOrNode position].
	^ PythonParser ___signal___: aClass message: aMessage in: source
		from: startPos to: endPos + 1

]

{ #category : 'Grail-token access' }
PythonParser >> ___raiseIndentedBlockExpected___: aMessage at: aToken [
	"CPython's IndentationError for a missing block, at aToken, where the block
	should have begun.  When that is the end of the input -- the end marker, or
	a dedent the end of input closes -- CPython has no token position to give
	and reports where its tokenizer stands (Parser/pegen_errors.c,
	_PyPegen_raise_error, a token whose col_offset is -1): on the last line,
	after its last character, with end_offset -1, so ``if x:\n'' is (1, 6,
	'if x:\n', 1, -1).  Grail reported the line after the last one, with no
	text -- for every block left open at the end of a file, and, once exec
	input ended in its newline (PythonParser class >>
	___execInputText___:evalInput:), for ``exec('if x:')'' too."

	(aToken isNil
		or: [(#(#ENDMARKER #DEDENT) includes: aToken type)
			and: [aToken position isNil or: [aToken position > source size]]])
				ifTrue: [
					^ PythonParser ___signalLocated___: IndentationError
						message: aMessage in: source at: source size endOffset: -1].
	^ self ___raise___: IndentationError message: aMessage at: aToken

]

{ #category : 'Grail-parsing' }
PythonParser >> ___reachOfExpressionAt___: anIndex [
	"The index of the furthest token a parse of an expression at token
	anIndex reads: the one after the expression, or the one that stopped it
	(___tokenIndexOfError___:).  The expression is the second operand of a
	missing comma, which CPython parses with its error rules off, as
	___lastTokenOfExpressionFrom___: does.  A lookahead only, which puts back
	all of the parser's state: what it parses must not become the head the
	missing comma is then reported from."

	^ self ___lookAheadAt___: anIndex do: [
		walrusRefusalReads := false.
		[self parseExpression. position]
			on: SyntaxError do: [:ex | ex return: (self ___tokenIndexOfError___: ex)]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readALaterLineThan___: aBracket [
	"Did the rules the error pass follows read a token on a later line than
	aBracket ({char. position. line}), though none read to the end?  Then
	_PyPegen_tokenize_full_source_to_check_for_errors reports the bracket all
	the same (``a[: pass\nb = 1'', where invalid_expression reads the ``b''
	looking for an ``if'')."

	| line |
	furthestRead < 1 ifTrue: [^ false].
	line := (tokens at: furthestRead) line.
	^ (line isKindOf: Integer) and: [line > (aBracket at: 3)]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readComprehensionClauses___ [
	"Read a comprehension's clauses for a rule that only needs some to be
	there.  Like any of CPython's rules it takes the longest run that parses:
	``[*a for b in c if]'' has the clause ``for b in c''.  Plain invalid
	syntax when not even one parses."

	| start |
	start := position.
	[self parseComprehensions] on: SyntaxError do: [:ex |
		((self ___messageOf___: ex) = 'invalid syntax' and: [
			(self ___endOfLongestRunFrom___: start before: (self ___tokenIndexOfError___: ex) + 1
				parsing: [self parseComprehensions]) notNil]) ifFalse: [ex pass]]

]

{ #category : 'Grail-node construction' }
PythonParser >> ___readCountsHere___ [
	"Whether a name read here goes into the current scope's read set: not when
	it is in an annotation that is never evaluated (see ___parseAnnotation___:)
	-- at the annotation's own level, or under ``from __future__ import
	annotations'' at any level inside it."

	unevaluatedAnnotationDepth isNil ifTrue: [^ true].
	^ futureAnnotations == true
		ifTrue: [readStack size < unevaluatedAnnotationDepth]
		ifFalse: [readStack size ~= unevaluatedAnnotationDepth]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readInvalidComprehension___ [
	"Read what CPython's invalid_comprehension does from the ``{'' at the
	cursor, and leave the cursor at the token it stops at: a first item, and
	after a comma more items; then, after a comma or a starred first item, a
	comprehension's clauses.  Those raise the rule's own error once they
	parse."

	| first elts comma starTok |
	self advance.
	starTok := self peek.
	first := (self matchOp: '*')
		ifTrue: [
			"A starred_expression, whose operand is a whole expression."
			StarredAst new
				value: (self ___invalidStarExpressionIn___: [self parseExpression]);
				ctx: self loadCtx;
				from: starTok to: self lastToken ; yourself]
		ifFalse: [self parseExpression].
	self ___checkStrayEquals___: first.
	self ___signalRuleErrorBefore___: self peek.
	"Before a comma it is a star_named_expression, a bitwise_or after the
	star: ``a[*b or c, for x in y]'' is no such comprehension."
	((first isKindOf: StarredAst) and: [(self atOp: ',')
		and: [(self ___isBitwiseOrLevel___: first value) not]]) ifTrue: [^ self].
	elts := OrderedCollection with: first.
	comma := false.
	[self matchOp: ','] whileTrue: [
		comma := true.
		((self atOp: '*') or: [self ___canStartExpression___: self peek]) ifTrue: [
			elts add: self parseStarExpression.
			self ___checkStrayEquals___: elts last.
			self ___signalRuleErrorBefore___: self peek]].
	((self atKeyword: 'for') or: [self atKeyword: 'async']) ifFalse: [^ self].
	(comma or: [first isKindOf: StarredAst]) ifFalse: [^ self].
	self ___lookAheadAt___: position do: [self ___readComprehensionClauses___].
	comma ifFalse: [
		^ self ___syntaxError___: 'iterable unpacking cannot be used in comprehension' node: first].
	"Over the items, or the one item and its comma."
	^ self ___syntaxError___: 'did you forget parentheses around the comprehension target?'
		from: first to: (elts size = 1 ifTrue: [self lastToken] ifFalse: [elts last])

]

{ #category : 'Grail-parsing - parameters' }
PythonParser >> ___readParenthesizedParameters___: annotated [
	"Read names separated by commas, each with an annotation if annotated,
	and the ``)'' after them, past the ``(''.  Answer whether that is what
	follows (___refuseParenthesizedParameters___:annotated:)."

	[self peek notNil and: [self peek isName]] whileTrue: [
		self advance.
		(annotated and: [self matchOp: ':']) ifTrue: [
			self parseExpression.
			self ___signalRuleErrorBefore___: self peek].
		(self matchOp: ')') ifTrue: [^ true].
		(self matchOp: ',') ifFalse: [^ false].
		(self matchOp: ')') ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readPastLine___: aLineno for: anError with: aFreshParser [
	"Had CPython's tokenizer read a token past line aLineno when its parser
	raised anError?  Only where that line ends inside a bracket: no rule that
	raises an error on one line reads past a NEWLINE.  Plain invalid syntax is
	raised at the last token read.  The end of the source is on no line of its
	own: to read it is to have read the last line there is."

	| index token |
	"An error the tokenizer raised leaves no tokens."
	(sourceTokens isNil or: [(aLineno isKindOf: Integer) not
		or: [(self ___messageOf___: anError) = 'invalid syntax']])
			ifTrue: [^ false].
	index := sourceTokens findFirst: [:tok | (tok line isKindOf: Integer) and: [tok line > aLineno]].
	index < 2 ifTrue: [^ false].
	(sourceTokens at: index - 1) type == #NEWLINE ifTrue: [^ false].
	token := sourceTokens at: index.
	(token position isNil or: [token position > source size]) ifTrue: [
		(PythonParser ___sourceLocationIn___: source at: source size) first > aLineno
			ifFalse: [^ false]].
	unclosedBrackets isNil ifFalse: [^ furthestRead >= index].
	^ (aFreshParser ___furthestReadOf___: self) >= index

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readsComprehensionAt___: anIndex within: aStart [
	"Where a parse from the token at aStart failed at the token at anIndex,
	would one of CPython's comprehension rules read to the end of the input
	from a bracket open there that the parse opened?  invalid_arguments after
	a call's arguments (___argumentsReadComprehensionAt___:), or
	invalid_comprehension from the bracket
	(___invalidComprehensionReadsToTheEndFrom___:)."

	| opener |
	(anIndex > 1 and: [anIndex <= tokens size]) ifFalse: [^ false].
	opener := self ___innermostOpenerAt___: anIndex - 1.
	(opener notNil and: [opener >= aStart]) ifFalse: [^ false].
	^ (self ___argumentsReadComprehensionAt___: anIndex)
		or: [self ___invalidComprehensionReadsToTheEndFrom___: opener]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readsPastBraceAt___: anIndex [
	"Would CPython's error pass read to the end of the input past the token at
	anIndex, when it is a ``{'' right after a primary?  With the error rules
	on, its primary rule tries a call with a generator expression after every
	primary, and invalid_comprehension (Grammar/python.gram) takes a ``{'' to
	open one (___invalidComprehensionReadsToTheEndFrom___:: ``[*a {'', ``f(x
	for x in y {'', ``[*a {b, c'').  Grail's primaries try nothing of the
	kind, so its parse stops at the brace."

	(anIndex >= 1 and: [anIndex < tokens size]) ifFalse: [^ false].
	((tokens at: anIndex) isOp: '{') ifFalse: [^ false].
	^ self ___invalidComprehensionReadsToTheEndFrom___: anIndex

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___readsPastField___ [
	"In the child parse of a replacement field's expression, which Grail wraps
	in parentheses: had the parse asked for the token after the expression
	when it raised an error?  Where the f-string ended inside the field
	there is none, and CPython's lexer raises its own error the moment a rule
	asks, so that is the one reported: ``f'{a, b c''' is ``expecting '}''',
	not the missing comma.  Where a format spec follows, the token is its
	``:''."

	tokens isNil ifTrue: [^ false].
	tokens size to: 1 by: -1 do: [:i |
		((tokens at: i) isOp: ')') ifTrue: [^ furthestRead >= i]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readsPrefixOfStatementFrom___: start [
	"Whether a simple statement, or a prefix that is one, starts at the token
	at start.  An error of its own that the statement has is raised.

	A del_stmt is one only before a ``;'' or the end of the line, so ``(pass
	if a else del b)'' is plain invalid syntax.  The token after the
	statement is not read for its own sake: ``import (b)'' ends at its
	parenthesis."

	^ [self parseSimpleStatement.
		position <= tokens size ifTrue: [
			self ___signalRuleErrorBefore___: (tokens at: position)].
		((tokens at: start) isKeyword: 'del') not
			or: [self peek isNil or: [(self atOp: ';')
			or: [self peek isNewline or: [self peek isEndMarker]]]]]
			on: SyntaxError do: [:ex |
				(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
				ex return: (self ___endOfLongestRunFrom___: start
					before: (self ___tokenIndexOfError___: ex) + 1
					parsing: [self parseSimpleStatement]) notNil]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readStarExpressionErrorAt___: start [
	"___starExpressionErrorAt___:'s answer, found by reading the operand: nil
	when it parses as an expression, or when a prefix of it does; else the
	error, raised."

	| stop |
	position := start.
	"Under #leave, so a ``:='' after the operand is not the operand
	failing: ``f(*x := 1)'' is invalid syntax at the ``:='' (#3454)."
	stop := [self ___readStarredExpressionFrom___: start. self ___noteRead___. ^ nil]
		on: SyntaxError do: [:probe |
			(self ___messageOf___: probe) = 'invalid syntax' ifFalse: [probe pass].
			probe return: (self ___tokenIndexOfError___: probe)].
	position := stop.
	self ___noteRead___.
	(self ___expressionPrefixFrom___: start before: stop + 1) ifTrue: [^ nil].
	^ self ___syntaxError___: 'Invalid star expression'
		at: (tokens at: ((stop < tokens size and: [#('pass' 'break' 'continue') anySatisfy: [:each |
				(tokens at: stop) isKeyword: each]])
			ifTrue: [self ___endOfStatementBeforeIfFrom___: stop]
			ifFalse: [self ___lastTokenReadBefore___: stop]))

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readStarNamedExpression___ [
	"Read CPython's star_named_expression with the error rules on, the longest
	that parses, and leave the cursor after it.  Answer whether there is one;
	if not, the cursor stays.  An error with a message of its own stands.

	Right after an expression, invalid_expression has read this one with the
	error rules off, for the missing comma, and CPython keeps what it read.
	So an error inside it is not raised, nor one in the braces after it: ``a, b c (d e)'' is plain invalid syntax, and ``a, *b c
	(d e)'' the missing comma."

	| start stop failedAt last |
	start := position.
	(expressionHead notEmpty and: [expressionHead last + 1 = start
		and: [(self ___canStartExpression___: self peek)
		and: [self ___invalidExpressionOpensAt___: expressionHead first]]]) ifTrue: [
			stop := (self ___endOfParseBy___: #parseExpression from: start withErrorRules: false)
				ifNil: [tokens size]].
	[(self matchOp: '*')
		ifTrue: [self parseBitwiseOr]
		ifFalse: [
			self ___checkStrayEquals___: (self ___withWalrus___: true do: [self parseExpression]).
			stop isNil ifTrue: [self ___signalBraceErrorBefore___: self peek].
			self ___signalStringInterruptionBefore___: self peek.
			self ___signalDictionaryErrorBefore___: self peek.
			self ___signalLegacyCallBefore___: self peek.
			self ___signalMissingCommaBefore___: self peek.
			self ___signalOperandErrorBefore___: self peek].
	 ^ true]
		on: SyntaxError do: [:ex | | at |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [
				at := self ___positionOf___: ex.
				(stop notNil and: [at notNil and: [at > (tokens at: start) position
					and: [at < (tokens at: stop) position]]]) ifFalse: [ex pass]].
			failedAt := self ___tokenIndexOfError___: ex.
			ex return: nil].
	failedAt > start ifTrue: [
		last := self ___endOfLongestRunFrom___: start before: failedAt + 1 parsing: [
			(self matchOp: '*')
				ifTrue: [self parseBitwiseOr]
				ifFalse: [self ___withWalrus___: true do: [self parseExpression]]]].
	position := last isNil ifTrue: [start] ifFalse: [(tokens indexOf: last) + 1].
	^ last notNil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readStarredExpressionFrom___: start [
	"Read the operand of the ``*'' before the token at start as CPython's
	starred_expression does, as an expression with the error rules on, and
	raise the error of what follows it.  An ``='' and another expression are
	an assignment to it (invalid_starred_expression_unpacking), unless a rule
	refuses that expression first (``(*b = c if d)'', #3979).  Where it is
	the first thing in a bracket, a comprehension's clauses may not follow it
	(invalid_comprehension), and in parentheses that close after it the star
	has no place (invalid_group)."

	| starTok value end |
	starTok := tokens at: start - 1.
	position := start.
	value := self ___withWalrus___: #leave do: [self parseExpression].
	self ___errorRulesAreOff___ ifTrue: [^ self].
	self ___signalRuleErrorBefore___: self peek.
	(self atOp: '=') ifTrue: [
		self ___signalRuleErrorOfExpressionAt___: position + 1.
		end := self ___lastTokenOfExpressionFrom___: position + 1.
		end isNil ifFalse: [
			^ self ___syntaxError___: 'cannot assign to iterable argument unpacking'
				from: starTok to: end]].
	((start > 2 and: [#('(' '[' '{') anySatisfy: [:each | (tokens at: start - 2) isOp: each]])
		and: [(self atKeyword: 'for') or: [self atKeyword: 'async']]) ifTrue: [
			end := self lastToken.
			self ___readComprehensionClauses___.
			^ self ___syntaxError___: 'iterable unpacking cannot be used in comprehension'
				from: starTok to: end].
	((self atOp: ')') and: [(self ___opensGroupAt___: start - 2)
		and: [(start = 3 and: [self ___fstringNesting___ > 0]) not]]) ifTrue: [
		^ self ___syntaxError___: 'cannot use starred expression here' from: starTok to: value]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readsToTheEndAt___: anIndex [
	"Note that a rule the error pass follows reads the token at anIndex, as
	___noteRead___ notes the parse's, and answer whether that is the last."

	furthestRead := furthestRead max: (anIndex min: tokens size).
	^ anIndex >= tokens size

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readsToTheEndFrom___: anIndex withErrorRules: aBoolean [
	"Does an expression parsed from the token at anIndex, as an error rule of
	CPython's parses one, read to the end of the input?

	With aBoolean the expression is parsed with the error rules on, as
	invalid_legacy_expression parses its operand: so the one side by side
	with it is parsed too (invalid_expression), and when it is a single name
	not called, the expressions after it in turn (``a b c {''); and when it
	does not parse for want of an else, the conditional's parts
	(___conditionalReadsToTheEndFrom___:); when it begins with a pass,
	break or continue, what invalid_expression reads after that statement
	(___statementBeforeIfReadsToTheEndFrom___:); and when it is a list or a
	set, a comprehension's clauses where Grail's display reads none
	(___invalidComprehensionReadsToTheEndFrom___:).  Nothing parsed counts
	(___lookAheadAt___:do:)."

	^ self ___readsToTheEndFrom___: anIndex withErrorRules: aBoolean memoized: false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___readsToTheEndFrom___: anIndex withErrorRules: aBoolean memoized: memoBoolean [
	"___readsToTheEndFrom___:withErrorRules:, where with memoBoolean the
	expression at anIndex is one CPython's error pass does not parse afresh:
	invalid_legacy_expression's operand, after a single name.  Before that
	rule, invalid_expression has parsed the same tokens side by side with the
	name, as expression_without_invalid, with the error rules off, and its
	disjunction is memoized (Grammar/python.gram, ``disjunction (memo)'').
	So it is parsed with the rules off, as the memo answers it, and no walrus
	target in it is read past (___endOfParseBy___:from:withErrorRules:):
	``x = a {1: [y.z := 1'' is invalid syntax at the ``{'', and
	``if z{1: [y.z := 1'' at its ``{'' (#3255).  Nor is a display in it
	read again for a comprehension (___invalidComprehensionReadsToTheEndFrom___:),
	as its own invalid_comprehension would, an alternative of the atom inside
	that disjunction.  ``x = a {[y.z := 1'' is the bracket, for a rule that
	does parse afresh: invalid_comprehension, after the primary
	(___readsPastBraceAt___:), takes the list as its first item, and the
	``!(list|tuple|...)'' lookahead of invalid_named_expression reads it with
	the rules on.  A name after the operand is one more operand, memoized in
	turn, and its primary with it, so no rule reads the brace after it:
	``x = a b c {[y.z := 1'' is invalid syntax at the ``b''.  The items after
	its comma are parsed afresh (___legacyOperandReadsToTheEndFrom___:memoized:).

	After a soft keyword, or a name a string follows, invalid_expression
	parses nothing (___invalidExpressionOpensAt___:), so the operand is
	parsed afresh: ``case{y.z := 1'' is the bracket."

	| stop |
	(aBoolean and: [anIndex <= tokens size
		and: [self ___isBareStatementKeyword___: (tokens at: anIndex)]])
			ifTrue: [^ self ___statementBeforeIfReadsToTheEndFrom___: anIndex].
	stop := self ___endOfExpressionFrom___: anIndex
		withErrorRules: (aBoolean and: [memoBoolean not]).
	furthestRead >= tokens size ifTrue: [^ true].
	aBoolean ifFalse: [^ false].
	(memoBoolean not and: [self ___invalidComprehensionReadsToTheEndFrom___: anIndex])
		ifTrue: [^ true].
	stop isNil ifTrue: [^ self ___conditionalReadsToTheEndFrom___: anIndex].
	(self ___readsToTheEndFrom___: stop withErrorRules: false) ifTrue: [^ true].
	^ ((tokens at: anIndex) isName
		and: [stop = (anIndex + 1) and: [((tokens at: stop) isOp: '(') not]])
			and: [self ___legacyOperandReadsToTheEndFrom___: stop
				memoized: (self ___invalidExpressionOpensAt___: anIndex)]

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___recordDecoratorLines___: decorators on: aNode [
	"Keep each decorator's expression node on the def or class it decorates,
	and answer aNode (#1406).  CPython runs a decorator at its own line and
	starts a decorated def's code object at the first one; the def's decorator
	list cannot say, because a bare ``@name'' is reduced to a Symbol.  The
	nodes, not just their lines: the IR arm positions a send at a node.

	A node the decorator list does NOT hold is parented to aNode here, because
	nothing else would: a def's list keeps a bare ``@name'' (and a normalised
	``@enum.property'') as a Symbol, and setParent: walks named instance
	variables only, never this dynamic one.  A parentless node cannot answer its
	columns -- they are read from the module source, found by walking up -- so
	it failed the full-span test and put nothing in the position map.  The next
	decorator out, whose range contains this one's call, then won the
	innermost-node lookup: ``@ok()'' over ``@boom'' blamed line 4 for boom's
	raise where CPython blames line 5 (#2970).  A node the list does hold gets
	its parent from the tree walk, as it always has."

	decorators isEmpty ifFalse: [
		decorators do: [:each |
			((each isKindOf: AbstractNode)
				and: [((aNode decorator_list ifNil: [#()]) includesIdentical: each) not])
					ifTrue: [each setParent: aNode]].
		aNode dynamicInstVarAt: #decoratorNodes put: decorators asArray].
	^ aNode

]

{ #category : 'Grail-token access' }
PythonParser >> ___recordTypeParamBound___: someTokens in: names [
	"Append a TypeVar's bound to its entry in names -- ``T:b'' or, for a
	parenthesised tuple, ``T:c'' (constraints, the syntactic distinction CPython
	makes), then the bound's SOURCE, hex-encoded.

	Source rather than an AST because the entry is a string literal in four
	generated places (the def cascade and its IR twin, the class-side method
	table, the class's own names) and in ExecBlock's side table, and only
	ExecBlock class >> ___pyTypeVarNamed___:globals: ever reads it: that is where
	the bound is evaluated, on first read of __type_params__, in the defining
	module's globals -- CPython evaluates it lazily too.  HEX because a bound may
	be anything, and nothing that lands in a Smalltalk literal can break it.

	A bound holding a STRING token (``T: 'Fwd''') is dropped, as every bound
	was before: its token value is the decoded string, not the source, so it
	cannot be rebuilt faithfully."

	| src kind last |
	(someTokens isNil or: [someTokens isEmpty]) ifTrue: [^ self].
	names isEmpty ifTrue: [^ self].
	(someTokens anySatisfy: [:t | t type == #STRING]) ifTrue: [^ self].
	src := WriteStream on: String new.
	someTokens do: [:t | src nextPutAll: t value asString] separatedBy: [src space].
	kind := 'b'.
	((someTokens first isOp: '(') and: [(someTokens last isOp: ')')
		and: [self ___tokensHaveTopLevelComma___: someTokens]]) ifTrue: [kind := 'c'].
	last := names removeLast.
	names add: last , ':' , kind , (self ___hexPairs___: src contents)

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> ___refuseAnnotationOf___: expr from: startTok after: colonTok [
	"Raise the error for an annotated assignment, from startTok, whose target
	expr cannot be annotated (___canBeAnnotated___:), the cursor after its
	colon colonTok (#3424).

	CPython's first pass reads an annotation only after a target that can
	have one, so after any other target it stops at the colon, and that is
	where the generic error goes: ``x * a:'' and ``f(): pass'' are invalid
	syntax at the colon.  Its second pass reads ``<target> ':' expression''
	(invalid_assignment), whose expression is the longest prefix that
	parses, and nothing after it, the value included: ``x * a: 1 +'' and
	``f(): int = pass'' name the target (___checkAnnotationTarget___:).  A
	starred target is no expression, so no rule takes it: ``*x: int'' is
	invalid syntax at the colon.  An error with a message of its own, which
	that pass raises as it parses the annotation or looks at what follows it,
	stands: ``x * a: 1 if 2'', ``x * a: print 1''.

	Grail's parse raises at the first token it cannot take, so a parse that
	fails is tried again on shorter runs (___endOfLongestRunFrom___:before:parsing:).
	On a line that a match statement could open, the first pass may have read
	past the colon (___matchStatementReadPast___:from:)."

	| start failedAt parsed |
	start := position.
	parsed := false.
	(expr isKindOf: StarredAst) ifFalse: [
		self ___signalRuleErrorOfExpressionAt___: start.
		self ___secondPass___: [
			parsed := [self parseExpression. true]
				on: SyntaxError do: [:ex |
					(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
					failedAt := position.
					ex return: false].
			parsed ifFalse: [
				parsed := failedAt > start and: [
					(self ___endOfLongestRunFrom___: start before: failedAt
						parsing: [self parseExpression]) notNil]]]].
	parsed ifTrue: [^ self ___checkAnnotationTarget___: expr].
	^ self ___invalidSyntaxAt___: (self ___matchStatementReadPast___: colonTok from: startTok)

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___refuseAsTargetAt___: start [
	"Raise the error for what follows ``as'' in a case pattern, from the
	token at start, where pattern_capture_target refuses it
	(___isCaptureTargetAt___:).

	CPython's invalid_as_pattern says ``cannot use '_' as a target'' for an
	``_'', and otherwise parses an expression and names it: ``case y as
	z.w:'' is ``cannot use attribute as pattern target''.  Its expression is
	the longest prefix that parses, where Grail's parse raises at the first
	token it cannot take, so a parse that fails is tried again on shorter
	runs (___endOfLongestRunFrom___:before:parsing:): ``case y as z (:''
	names the z, and ``case y as z.w if g:'', whose conditional has no
	``else'', the z.w (#3385).  Where no expression starts, at a ``*'', a
	statement keyword or the colon, the error is the first pass's, plain
	invalid syntax at that token.  An error with a message of its own,
	which the error pass raises as it parses that expression, stands:
	``case y as pass if a else b''.  So does invalid_expression's missing
	comma, which that parse tries first: ``case [y as z.w w]:''
	(___signalMissingCommaBefore___:)."

	| tok expr failedAt last next |
	tok := tokens at: start.
	self ___endCasePatternAt___: start.
	(tok isName and: [tok value asString = '_'])
		ifTrue: [^ self ___syntaxError___: 'cannot use ''_'' as a target' at: tok].
	expr := [self parseExpression]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			failedAt := position.
			ex return: nil].
	next := position.
	(expr isNil and: [failedAt notNil and: [failedAt > start]]) ifTrue: [
		last := self ___secondPass___: [
			self ___endOfLongestRunFrom___: start before: failedAt
				parsing: [expr := self parseExpression]].
		"The longest run is tried first and the search stops at the first
		that parses whole, so expr is that run's parse, and the head it
		recorded is the missing comma's."
		last isNil
			ifTrue: [expr := nil]
			ifFalse: [next := (tokens indexOf: last) + 1]].
	expr isNil ifTrue: [^ self ___invalidSyntaxAt___: tok].
	next <= tokens size ifTrue: [self ___signalMissingCommaBefore___: (tokens at: next)].
	^ self ___syntaxError___: 'cannot use ' , (self ___exprName___: expr)
		, ' as pattern target' node: expr

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> ___refuseDeleteFrom___: start failedAt: failedAt [
	"Raise the error for a del statement whose targets, from start, Grail's
	parse refused with plain invalid syntax at failedAt (#3226).

	CPython's invalid_del_stmt reads ``'del' star_expressions'' in the second
	pass, which takes the longest prefix that parses, and names a target in
	it that cannot be deleted: ``del a + b +'' is ``cannot delete
	expression'' over the ``a + b'', where Grail's parse failed at the end of
	the line.  Where the prefix has no such target, or there is none, the
	rule raises nothing, and the error is the generic one where CPython's
	first pass stopped (___tokenAfterDelTargetsFrom___:): ``del a +'' is
	invalid syntax at the ``+''.

	Worked out after the failed parse has unwound, so the flags it set are
	restored.  An error with a message of its own never gets here: CPython's
	second pass raises it while it parses the targets, as in ``del a + not
	b''."

	| prefix bad |
	(self ___secondPass___: [
		self ___endOfLongestRunFrom___: start before: failedAt
			parsing: [prefix := self parseStarExpressions]]) isNil ifFalse: [
		"The longest run is tried first and the search stops at the first
		that parses whole, so prefix is that run's parse."
		bad := self ___invalidTarget___: prefix kind: #del.
		bad isNil ifFalse: [
			^ self ___syntaxError___: 'cannot delete ' , (self ___exprName___: bad) node: bad]].
	^ self ___invalidSyntaxAt___: (self ___tokenAfterDelTargetsFrom___: start)

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___refuseDictComprehensionOf___: starTok [
	"Raise the error for ``{**a for'', the cursor at the ``for'' and starTok
	the ``**''.

	CPython's invalid_dict_comprehension is ``'{' '**' bitwise_or
	for_if_clauses '}''', so it names the unpacking only once the clauses and
	the brace have parsed: ``{**a for: 1}'' is plain invalid syntax at the
	``for'', where the first pass stopped.  An error with a message of its
	own in the clauses stands, or after them: ``{**a for x in y {'' reads on
	from the y to the end, and finds the bracket open."

	| forTok closes |
	forTok := self peek.
	closes := [
		self parseComprehensions.
		(self atOp: '}') or: [self ___signalRuleErrorBefore___: self peek. false]]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			ex return: false].
	closes ifFalse: [^ self ___invalidSyntaxAt___: forTok].
	^ self ___syntaxError___: 'dict unpacking cannot be used in dict comprehension'
		at: starTok

]

{ #category : 'Grail-parsing' }
PythonParser >> ___refuseDoubleStarredGroup___ [
	"Refuse the ``**'' at the cursor, which opens a parenthesis.  CPython's
	invalid_group is ``'(' a='**' expression ')''', and only that whole group
	is ``cannot use double starred expression here''.  It parses the
	expression with the error rules on, so an error in it is the one raised:
	``(**b c)'' is the missing comma.  Anything else, ``(**b, c)'', is plain
	invalid syntax at the ``**'' (#3514)."

	| start named applies |
	start := position.
	(self ___errorRulesAreOff___ or: [openExpressions notEmpty
		and: [self ___stringRuleHides___: openExpressions last]])
			ifTrue: [^ self ___invalidSyntaxAt___: self peek].
	applies := self ___lookAheadAt___: start + 1 do: [
		[self ___withWalrus___: #leave do: [self parseExpression].
		self ___signalRuleErrorBefore___: self peek.
		self atOp: ')'] on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [named := ex].
			ex return: false]].
	named isNil ifFalse: [
		^ self ___resignalInvalidSyntax___: named as: (self ___messageOf___: named)].
	applies ifFalse: [^ self ___invalidSyntaxAt___: self peek].
	^ self ___syntaxError___: 'cannot use double starred expression here' at: self peek

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___refuseElseArmAt___: anIndex [
	"CPython's invalid_expression, for a conditional whose else no expression
	follows: the error is at the token after the ``else''.  A pass, break or
	continue there is where an expression was due, so its own error is first:
	``a if b else pass if c else d''."

	(self ___isBareStatementKeyword___: (tokens at: anIndex))
		ifTrue: [self ___signalStatementBeforeIfAt___: anIndex].
	position := anIndex.
	^ self ___syntaxErrorAtLastToken___:
		'expected expression after ''else'', but statement is given'
		at: self peek

]

{ #category : 'Grail-parsing - parameters' }
PythonParser >> ___refuseParenthesizedParameters___: afterOthers annotated: aBoolean [
	"Raise the error for the ``('' at the cursor, where a parameter of a def
	(aBoolean) or a lambda was due.

	CPython's invalid_parameters is ``param_no_default* '(' param_no_default+
	','? ')''', and invalid_lambda_parameters the same with names only.  So the
	parentheses are named when they hold nothing but parameters without a
	default, and only parameters without a default precede them: afterOthers
	says that one with a default, a star or a slash does.  Anything else,
	``lambda (1, 2): 3'', is plain invalid syntax at the ``(''.  An annotation
	is an expression, and an error of its own stands."

	| openTok named |
	openTok := self peek.
	named := afterOthers not and: [
		[self advance.
		 self ___readParenthesizedParameters___: aBoolean]
			on: SyntaxError do: [:ex |
				(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
				ex return: false]].
	named ifFalse: [^ self ___invalidSyntaxAt___: openTok].
	^ self ___syntaxError___: (aBoolean
			ifTrue: ['Function parameters cannot be parenthesized']
			ifFalse: ['Lambda expression parameters cannot be parenthesized'])
		from: openTok to: self lastToken

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___refusePositionalPatterns___ [
	"Raise ``positional patterns follow keyword patterns'' over the positional
	patterns at the cursor, which follow a class pattern's keyword ones.

	CPython raises it in invalid_class_argument_pattern (Grammar/python.gram),
	which reads them as positional_patterns, ``','.pattern+'': after each comma
	it parses a pattern, and the list ends before a comma no pattern follows
	(___positionalPatternAfterComma___).  So the error runs from the first of
	them to the last that parses: ``e(k=v, v, w)'', ``e(k=v, v, w,)'' and
	``e(k=v, v, w, x=1)'' all cover ``v, w'' (#3354).  It runs from node to
	node, and a group pattern is the pattern inside it, so ``e(k=v, (v))''
	covers the ``v''.  An error of its own that one of them raises stands
	(``e(k=v, v, 1 + 1)'').

	How far that parse read is how far CPython's did, and it decides whether
	a bracket the source never closes is reported instead
	(___ruleReadsToTheEndFrom___:message:)."

	| first last next |
	first := self parseMatchPattern.
	last := first.
	[(self atOp: ',') and: [(next := self ___positionalPatternAfterComma___) notNil]]
		whileTrue: [last := next].
	^ self ___syntaxError___: 'positional patterns follow keyword patterns'
		from: first to: last

]

{ #category : 'Grail-parsing' }
PythonParser >> ___refusesAnAssignment___: aSyntaxError [
	"Is aSyntaxError one of invalid_assignment's, which reads the statement's
	targets as expressions?"

	| message |
	message := self ___messageOf___: aSyntaxError.
	^ (message isKindOf: CharacterCollection)
		and: [(message beginsWith: 'cannot assign to ')
			and: [(message includesString: 'Maybe you meant') not]]

]

{ #category : 'Grail-type comments' }
PythonParser >> ___refuseStrayTypeCommentsBefore___: aToken [
	"Every type comment before aToken must have been claimed by now, the
	statements it could have belonged to being finished; one that was not is
	CPython's ``invalid syntax'', over the comment's text, where its grammar
	met a TYPE_COMMENT token it had no place for.  aToken nil means the end of
	the input."

	| limit comment |
	typeComments isNil ifTrue: [^ self].
	limit := aToken isNil ifTrue: [source size + 2] ifFalse: [aToken position].
	[typeCommentCursor <= typeComments size
		and: [(comment := typeComments at: typeCommentCursor) position < limit]]
			whileTrue: [
				comment isClaimed ifFalse: [
					^ PythonParser ___signal___: SyntaxError
						message: 'invalid syntax'
						in: source from: comment position to: comment endPosition].
				typeCommentCursor := typeCommentCursor + 1]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___refuseTextAfterSingleStatement___ [
	"After single input's one SIMPLE statement, only whitespace, blank lines
	and comments may follow.  CPython checks the raw text after the parse
	(Parser/pegen.c, bad_single_statement: spaces, tabs, newlines and form
	feeds are skipped, and a ``#'' up to the end of its line), and raises at
	the last token it read, the NEWLINE ending the statement's logical line.
	That is its RAISE_SYNTAX_ERROR, so the offsets are that token's own: from
	its first character plus one to one past its last.  The NEWLINE token
	starts at a comment before the newline, if there is one -- CPython's
	tokenizer reads the comment as part of it, and so does Grail's
	(PythonTokenizer >> skipNewline) -- and ends at the newline, so the text
	after the statement starts one past its end.

	The statement ends at that NEWLINE or at the end of the input, and at
	the end of the input nothing follows.

	With type comments asked for, a ``# type:'' comment is a token of its own
	in CPython, so the NEWLINE after one starts at the newline; and one the
	statement had no place for is the parser's error, met before this check
	(___refuseStrayTypeCommentsBefore___:)."

	| tok i c |
	tok := self peek.
	(tok isNil or: [tok isEndMarker or: [self ___isEndOfInputToken___: tok]])
		ifTrue: [^ self].
	self ___refuseStrayTypeCommentsBefore___: tok.
	i := tok endPosition + 1.
	[i <= source size] whileTrue: [
		c := source at: i.
		(c == $  or: [c == Character tab or: [c == Character lf
			or: [c codePoint == 12]]])
				ifTrue: [i := i + 1]
				ifFalse: [
					c == $# ifFalse: [
						^ PythonParser ___signal___: SyntaxError
							message: 'multiple statements found while compiling a single statement'
							in: source
							from: tok position
							to: tok endPosition + 1].
					[i <= source size and: [(source at: i) ~~ Character lf]]
						whileTrue: [i := i + 1]]]

]

{ #category : 'Grail-type comments' }
PythonParser >> ___refuseTypeCommentBefore___: aToken [
	"An error is about to be raised at aToken.  When a type comment that no
	rule took comes directly before it, CPython's parser met that
	TYPE_COMMENT first, had no place for it, and reported ``invalid syntax''
	over it instead: ``x = 1 +  # type: int'' fails at the comment, not at
	the end of the line."

	| comment |
	(typeComments isNil or: [aToken isNil]) ifTrue: [^ self].
	comment := typeComments
		detect: [:each | each isClaimed not and: [each nextToken == aToken]]
		ifNone: [^ self].
	^ PythonParser ___signal___: SyntaxError
		message: 'invalid syntax'
		in: source from: comment position to: comment endPosition

]

{ #category : 'Grail-type comments' }
PythonParser >> ___refuseTypeCommentsBeforeBody___: aToken header: aHeader [
	"Before the body of a compound statement, at aToken (its INDENT, when it
	is indented), no type comment may be left unclaimed.  One on the header's
	line that the header does not take is ``invalid syntax''.  One on a line
	of its own, which only a def takes, is CPython's IndentationError for the
	block (invalid_block and its siblings: NEWLINE !INDENT), at the furthest
	token its parser read: that comment, or for a def the token after it --
	func_type_comment looked past it for the INDENT -- which is the second
	such comment or, with none, aToken, where the error is raised as for any
	block that is not indented."

	| stray |
	(typeComments isNil or: [aToken isNil]) ifTrue: [^ self].
	stray := typeComments select: [:each |
		each isClaimed not and: [each position < aToken position]].
	stray isEmpty ifTrue: [^ self].
	(stray first isOwnLine and: [stray first nextToken == aToken])
		ifFalse: [^ self ___refuseStrayTypeCommentsBefore___: aToken].
	(aHeader notNil and: [(aHeader at: 1) = 'function definition']) ifTrue: [
		stray size = 1 ifTrue: [^ self].
		stray := stray allButFirst].
	^ PythonParser ___signal___: IndentationError
		message: (self ___indentedBlockMessage___: aHeader)
		in: source from: stray first position to: stray first endPosition

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___refuseWalrusTarget___: anExpr at: aWalrusTok [
	"CPython's invalid_named_expression, ``a=expression ':=' expression'', for
	a target that is not a bare name: ``cannot use assignment expressions with
	<kind>'' over a, named as _PyPegen_get_expr_name names it
	(___exprName___:).  A group makes no node of its own, so ``((x) := 1)'' is
	``name'', over the x.

	Only an error pass with its rules on parses that rule.  Where the reading
	is one CPython makes with them off, or memoized from one
	(walrusRefusalReads, ___endOfParseBy___:from:withErrorRules:), it stops at
	the ``:='' as its first pass does.

	The rule applies only once an expression follows the ``:='', the longest
	prefix that parses, as a PEG rule takes it: ``(a.b := 1 +)'' is the
	attribute.  With none (``(a.b :=)'', ``(a.b := *a)''), no rule takes the
	walrus, and the error is CPython's generic one at the ``:='', where its
	first pass stopped (#3255).  CPython parses the value before it raises, so
	the value's own errors come first: inside brackets, ``(a.b := 1 2)'' is
	the missing comma, and ``a.b := 1 {b: }'' the dictionary's."

	| start failedAt |
	walrusRefusalReads == false ifTrue: [^ self ___syntaxError___: 'invalid syntax' at: aWalrusTok].
	walrusReadPast := position.
	self advance.
	start := position.
	(self ___canStartExpression___: self peek) ifFalse: [
		^ self ___syntaxError___: 'invalid syntax' at: aWalrusTok].
	[self ___withWalrus___: false do: [self parseExpression]]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			failedAt := position.
			ex return: nil].
	failedAt isNil
		ifTrue: [self ___signalRuleErrorBefore___: self peek]
		ifFalse: [
			(self ___endOfLongestRunFrom___: start before: failedAt
				parsing: [self ___withWalrus___: false do: [self parseExpression]]) isNil
					ifTrue: [^ self ___syntaxError___: 'invalid syntax' at: aWalrusTok]].
	^ self ___syntaxError___:
		'cannot use assignment expressions with ' , (self ___exprName___: anExpr)
		node: anExpr

]

{ #category : 'Grail-parsing' }
PythonParser >> ___registerCompound___: aStmt [
	"aStmt as a one-statement Array, remembered as the last compound statement
	parsed unless one remembered starts on a LATER line: CPython's
	_PyPegen_register_stmts, whose record SyntaxError._metadata reports
	(___syntaxErrorMetadata___).  Only a compound statement counts, and only
	once it is complete -- so a nested one registers before the statement
	around it, and the later line keeps the record.

	A function definition never registers, decorated or async or not.  That is
	CPython's grammar, not a choice: in the error pass invalid_def_raw's last
	alternative matches a whole valid ``def'' and has no action, so what
	reaches the registration is not the FunctionDef (measured on 3.14.10:
	``def f(): pass'' then an error answers (0, 0), a ``class'' in its place
	answers its line)."

	| line |
	(aStmt isKindOf: FunctionDefAst) ifTrue: [^ Array with: aStmt].
	line := [aStmt beginLine] on: Error do: [:ex | ex return: nil].
	(line notNil and: [lastCompoundStmt isNil
		or: [lastCompoundStmt beginLine <= line]])
			ifTrue: [lastCompoundStmt := aStmt].
	^ Array with: aStmt

]

{ #category : 'Grail-parsing' }
PythonParser >> ___rejectNotOperand___: isBinary [
	"CPython's invalid_arithmetic and invalid_factor: a ``not'' right after
	an arithmetic operator -- ``3 + not 3'', ``- not 3'' -- is refused over
	the ``not'' and its operand, an inversion after a binary operator and a
	factor after a unary one.  After the other operators (``**'', ``<<'',
	``|'') the grammar has no such rule, and it stays invalid syntax at the
	``not''.

	Both rules are tried in CPython's second pass, and the operand is the
	longest prefix that parses, which may be shorter than Grail's parse of
	it: ``3 + not x[]'' is refused over ``not x''
	(___endOfNotOperandFrom___:binary:before:).  When no prefix parses --
	``3 + not'', ``- not -'', ``3 + not *x'' -- the rule fails, and the
	error is the generic one at the ``not'', the furthest token CPython's
	first pass read (#3218).  An error with a message of its own, raised by
	one of the operand's own invalid_ rules (``3 + not f(x for x in y,
	1)''), stands."

	| notTok start end |
	(self atKeyword: 'not') ifFalse: [^ self].
	notTok := self advance.
	start := position.
	end := [self ___parseNotOperand___: isBinary. self lastToken]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			ex return: (self ___endOfNotOperandFrom___: start binary: isBinary
				before: position)].
	end isNil ifTrue: [^ self ___invalidSyntaxAt___: notTok].
	^ self ___syntaxError___: '''not'' after an operator must be parenthesized'
		from: notTok to: end

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___rejectWithTargetFrom___: start [
	"CPython's invalid_with_item, in its second pass, for a with item whose
	target from start does not end where a target must: an expression read
	after the ``as''.  An error of that expression's own is the error.  So
	is ``cannot assign to'' it, when it ends where a target must --
	``with a as lambda: 1:'' -- and an error of what follows it: a comma
	missing inside brackets, ``with (a as b c)'', or a dictionary's own,
	``with a as (a) {b: }:''.  Its generic errors are not, as CPython
	places those where its first pass stopped.  Answer self when none
	applies.

	The expression is CPython's ``expression'', a conditional or a lambda,
	which parseExpression is less its walrus: ``with (a as b := c)'' is
	invalid syntax at the ``:=''."

	| expr illegal |
	position := start.
	targetsStart := start.
	"A bare ``not'' this second-pass read meets does not move the generic
	error: ``with a as b not:'' stays at the ``not'' (___secondPass___:)."
	expr := self ___secondPass___: [
		[(self atKeyword: 'lambda')
			ifTrue: [self parseLambda]
			ifFalse: [self parseTernary]]
			on: SyntaxError do: [:ex |
				(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
				ex return: nil]].
	expr isNil ifTrue: [^ self].
	self ___atWithTargetEnd___ ifFalse: [
		(expr isKindOf: StarredAst) ifTrue: [^ self].
		^ self ___signalRuleErrorBefore___: self peek].
	illegal := self ___invalidTarget___: expr kind: #star.
	illegal isNil ifTrue: [^ self].
	^ self ___syntaxError___: 'cannot assign to ' , (self ___exprName___: illegal) node: illegal

]

{ #category : 'Grail-target validation' }
PythonParser >> ___reportForTargetFrom___: aPosition stoppedAt: stop comprehension: aBoolean [
	"Raise the error for a ``for'' whose targets, from aPosition, are not
	targets followed by ``in''; the parse of them stopped at the token at
	stop.  CPython's error pass reads what follows the ``for'' again, with the
	error rules on, so an error with a message of its own that it meets there
	is the one reported: ``for 's' + (b c): pass'' is the missing comma
	(#3692).

	In a comprehension it reads bitwise_or expressions first, and unless an
	``in'' follows them the error is ``'in' expected after for-loop
	variables'', at the furthest token read (invalid_for_if_clause).  Then it
	reads star_expressions, and names a target in them that cannot be
	assigned to: ``for x + 1 in y'' is ``cannot assign to expression''
	(invalid_for_target).  Each reading takes the longest run that parses.
	Otherwise the error is the generic one where the targets stopped."

	| followed expr bad |
	aBoolean ifTrue: [
		followed := self ___forTargetPrefixFrom___: aPosition parsing: [
			[self parseBitwiseOr.
			 (self matchOp: ',') and: [self ___canStartExpression___: self peek]] whileTrue.
			self atKeyword: 'in'].
		followed == false ifTrue: [
			| read |
			read := (self ___signalBraceErrorBefore___: self peek) ifNil: [position].
			^ self ___syntaxError___: '''in'' expected after for-loop variables'
				at: (tokens at: (read max: stop))]].
	expr := self ___forTargetPrefixFrom___: aPosition parsing: [
		| read |
		read := self parseStarExpressions.
		self ___signalRuleErrorBefore___: self peek.
		read].
	expr isNil ifFalse: [
		bad := self ___invalidTarget___: expr kind: #for.
		bad isNil ifFalse: [
			^ self ___syntaxError___: 'cannot assign to ' , (self ___exprName___: bad)
				node: bad]].
	"Reading the targets again raises the error that stopped them, if one did."
	position := aPosition.
	self parseStarTargets.
	^ self ___invalidSyntaxAt___: (tokens at: stop)

]

{ #category : 'Grail-parsing' }
PythonParser >> ___requireVersion___: minor for: aFeature [
	"CPython's CHECK_VERSION (Parser/pegen.h): refuse a construct a later
	Python added when the parse was asked for an older one, as
	``ast.parse(source, feature_version=(3, N))'' asks -- compile() with
	PyCF_ONLY_AST and _feature_version N, which builtins >> _compile:kw:
	puts in the session as #GrailFeatureVersion for the parse.  Any other
	parse has no version and refuses nothing.

	Called as the construct is finished, which is when CPython's grammar
	actions run, so of two constructs that are both too new the inner one is
	named.  CPython reports the last token it has read, which by then is
	usually the one after the construct: so is this."

	^ self ___requireVersion___: minor for: aFeature at: (self peek ifNil: [self lastToken])

]

{ #category : 'Grail-parsing' }
PythonParser >> ___requireVersion___: minor for: aFeature at: aToken [
	"___requireVersion___:for:, located at aToken."

	| version |
	version := SessionTemps current at: #'GrailFeatureVersion' otherwise: nil.
	(version notNil and: [version < minor]) ifFalse: [^ self].
	^ self ___syntaxError___: aFeature , ' only supported in Python 3.' , minor printString
		, ' and greater' at: aToken

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___resignal___: anError message: aMessage in: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart [
	"Raise aMessage where anError, from the child parse of aWrappedSource,
	was located -- moved onto the field, whose expression starts at
	anExpressionStart -- or at the expression's start when it was not."

	| start end |
	start := self ___fieldIndexOf___: anError line: #'lineno' offset: #'offset'
		in: aWrappedSource at: anExpressionStart.
	start isNil ifTrue: [^ self ___fieldSyntaxError___: aMessage token: aTok fieldAt: aFieldStart
		from: anExpressionStart to: nil].
	"An end_offset of 0 is no place, but CPython's own (#___signalDictKeyWithoutColon___:)."
	((anError dynamicInstVarAt: #'end_offset') = 0
		and: [(self ___fieldOffset___: aFieldStart of: aTok) notNil]) ifTrue: [
			^ PythonParser ___signalLocated___: SyntaxError message: aMessage in: source
				at: start + (self ___fieldOffset___: aFieldStart of: aTok) endOffset: 0].
	end := self ___fieldIndexOf___: anError line: #'end_lineno' offset: #'end_offset'
		in: aWrappedSource at: anExpressionStart.
	^ self ___fieldSyntaxError___: aMessage token: aTok fieldAt: aFieldStart
		from: start to: ((end notNil and: [end > start]) ifTrue: [end] ifFalse: [nil])

]

{ #category : 'Grail-parsing' }
PythonParser >> ___resignalInvalidSyntax___: anError as: aMessage [
	"Raise aMessage where anError, a plain ``invalid syntax'', was raised:
	the same class and location, in CPython's more specific words."

	| location |
	(anError dynamicInstVarAt: #'lineno') isNil ifTrue: [^ anError class signal: aMessage].
	location := #(#'filename' #'lineno' #'offset' #'text' #'end_lineno' #'end_offset')
		collect: [:each | anError dynamicInstVarAt: each].
	^ PythonParser ___signal___: anError class message: aMessage located: location

]

{ #category : 'Grail-parsing' }
PythonParser >> ___rewriteGenericFunctionAt___: i typeParams: params decorators: decoRanges [
	"``[async] def f[T](params) -> R: body'' at module or function level,
	rewritten as the class and alias forms are (___rewriteTypeParamStatement___)
	into the annotation scope CPython's compiler builds for it:

	    def ___generic_parameters_of_f___(___tpdefault1___):
	        global f                  -- nonlocal f inside a function
	        ___typing___ = __import__('_typing')
	        T = ___typing___._grail_type_param(0, 'T', None, None, None)
	        def f(x=___tpdefault1___) -> R:
	            body
	        f.__type_params__ = (T,)
	        return f
	    f = deco(___generic_parameters_of_f___(<the default>))
	    del ___generic_parameters_of_f___

	so T is bound for the body and the annotations, which used to raise
	NameError.  The DEFAULTS are evaluated outside, before the scope function
	runs, as CPython evaluates them (Python/codegen.c, codegen_function):
	``def f[A](a=list[A]())'' stays a NameError.  The global / nonlocal
	declaration makes the def bind the function's own name, so a body that
	calls f reaches the decorated f, as in CPython, not a scope-local copy.

	A METHOD -- a def directly in a class body -- is rewritten too, inside a
	synthesized ``if True:'' and without the declaration: its name is a class
	attribute, bound by the class body's own assignment.  As for a generic
	class there (___rewriteTypeParamStatement___), the scope function is then
	emitted inline in the class build, so its bounds see the class namespace,
	and the method is the plain function it returns -- which a class attribute
	binds on an instance read as CPython's does.  It used to keep its parameter
	NAMES only, its bounds evaluated in the module's globals: T was a NameError
	in its annotations and body, and a bound naming a class attribute or an
	enclosing local was lost (test_type_params test_method_access_01,
	test_bound)."

	| defAt nameTok pOpen pClose colon range name w ref out names
	  segments defaults inClassBody endRef |
	defAt := ((tokens at: i) isKeyword: 'async') ifTrue: [i + 1] ifFalse: [i].
	nameTok := tokens at: defAt + 1.
	pOpen := (self ___indexOfClose___: defAt + 2) + 1.
	(pOpen <= tokens size and: [(tokens at: pOpen) isOp: '(']) ifFalse: [^ false].
	pClose := self ___indexOfClose___: pOpen.
	pClose isNil ifTrue: [^ false].
	colon := self ___headerColonAfter___: pClose.
	colon isNil ifTrue: [^ false].
	self ___expectIndentedBodyAfter___: colon header: 'function definition'
		line: (tokens at: defAt) line.
	range := self ___bodyRangeAfterColon___: colon.
	range isNil ifTrue: [^ false].
	self ___checkTypeParams___: params.
	name := nameTok value asString.
	w := '___generic_parameters_of_' , name , '___'.
	ref := tokens at: i.
	names := String new.
	params do: [:p | names := names , (p at: 2) , ','].
	segments := self ___segmentsFrom: pOpen + 1 to: pClose - 1.
	defaults := OrderedCollection new.
	segments do: [:seg |
		(self ___topLevelEqualsIn___: seg) ifNotNil: [:at |
			defaults add: (seg copyFrom: at + 1 to: seg size)]].
	out := OrderedCollection new.
	inClassBody := classNesting > 0.
	inClassBody ifTrue: [
		self ___synth: 'if True:' like: ref into: out.
		self ___synthType: #NEWLINE like: ref into: out.
		self ___synthType: #INDENT like: ref into: out].
	self ___synth: 'def ' , w , '(' like: ref into: out.
	1 to: defaults size do: [:n |
		self ___synth: '___tpdefault' , n printString , '___,' like: ref into: out].
	self ___synth: '):' like: ref into: out.
	self ___synthType: #NEWLINE like: ref into: out.
	self ___synthType: #INDENT like: ref into: out.
	inClassBody ifFalse: [
		self ___synth: (((variableStack size > 1) and: [((globalStack last) includes: name asSymbol) not])
				ifTrue: ['nonlocal '] ifFalse: ['global ']) , name
			like: ref into: out.
		self ___synthType: #NEWLINE like: ref into: out].
	self ___synth: '___typing___ = __import__(''_typing'')' like: ref into: out.
	self ___synthType: #NEWLINE like: ref into: out.
	params do: [:p | self ___emitTypeParam: p like: ref into: out renaming: Dictionary new].
	i to: defAt do: [:k | out add: (tokens at: k)].
	out add: nameTok.
	out add: (tokens at: pOpen).
	self ___emitParameters: segments withDefaultsAs: '___tpdefault' like: ref into: out.
	pClose to: colon do: [:k | out add: (tokens at: k)].
	self ___synthType: #NEWLINE like: ref into: out.
	self ___synthType: #INDENT like: ref into: out.
	(range at: 1) to: (range at: 2) do: [:k | out add: (tokens at: k)].
	self ___synthType: #DEDENT like: ref into: out.
	self ___synth: name , '.__type_params__ = (' , names , ')' like: ref into: out.
	self ___synthType: #NEWLINE like: ref into: out.
	"The scope ends where the def does (___synthSpanRef___:endingAt:)."
	endRef := self ___synthSpanRef___: ref endingAt: (range at: 2).
	self ___synth: 'return ' , name like: endRef into: out.
	self ___synthType: #NEWLINE like: ref into: out.
	self ___synthType: #DEDENT like: ref into: out.
	inClassBody ifTrue: [self ___synthType: #DEDENT like: ref into: out].
	self ___synth: name , ' =' like: ref into: out.
	decoRanges do: [:r |
		(r at: 1) to: (r at: 2) do: [:k | out add: (tokens at: k)].
		self ___synth: '(' like: ref into: out].
	self ___synth: w , '(' like: ref into: out.
	defaults do: [:expression |
		expression do: [:k | out add: (tokens at: k)].
		self ___synth: ',' like: ref into: out].
	self ___synth: ')' like: ref into: out.
	decoRanges size timesRepeat: [self ___synth: ')' like: ref into: out].
	self ___synthType: #NEWLINE like: ref into: out.
	self ___synth: 'del ' , w like: endRef into: out.
	self ___synthType: #NEWLINE like: ref into: out.
	tokens := (tokens copyFrom: 1 to: position - 1) , out asArray
		, (tokens copyFrom: (range at: 3) + 1 to: tokens size).
	^ true

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___rewriteTypeParamStatement___ [
	"PEP 695 type parameters on a CLASS or a TYPE ALIAS, by rewriting the tokens
	into what CPython's compiler builds -- an annotation scope that binds the
	parameters, with the definition inside it:

	    @deco
	    class C[T: int](Base, metaclass=M): body

	becomes

	    def ___generic_parameters_of_C___():
	        ___typing___ = __import__('_typing')
	        T = ___typing___._grail_type_param(0, 'T', lambda: int, None, None)
	        class C(Base, ___typing___._grail_generic_base((T,)), metaclass=M):
	            body
	        C.__type_params__ = (T,)
	        return C
	    C = deco(___generic_parameters_of_C___())
	    del ___generic_parameters_of_C___

	and ``type A[T] = V'' becomes the same function returning
	``___typing___._grail_type_alias('A', lambda: V, (T,))''.

	WHY TOKENS, and not an AST built by hand.  The parser keeps scope books as
	it goes -- declared writes, reads, globals, nonlocals, the class-nesting
	count, the private-name mangling stack -- and a synthesized FunctionDefAst
	would have to reproduce every one of them to be compiled correctly.
	Rewriting the tokens in place lets the ordinary def/class/assign parsers
	keep those books, so T is an ordinary local of the scope function and an
	ordinary free variable everywhere inside it: the class body, its methods,
	its lazily-evaluated annotations (``class Bar[T]: x: T''), a bound that
	names an earlier parameter.  None of that was reachable before, when only
	the NAMES were kept (skipTypeParams) and T resolved to whatever the
	enclosing scope happened to hold.

	The generic base is CPython's too: _Py_subscript_generic appends
	``Generic[*params]'' after the positional bases, which is what makes
	``class X[T](NamedTuple)'' have __orig_bases__ ``(NamedTuple, Generic[T])''
	and ``X[int]'' work at all.  The scope function is transparent to
	__qualname__ (CallAst class >> ___isTypeParamScope___:), as CPython's
	annotation scope is.

	Directly in a CLASS BODY (classNesting > 0) the scope function goes inside
	a synthesized ``if True:''.  CPython's annotation scope there sees the
	class namespace (Python/symtable.c:2872): ``class C: class Base: ...;
	class Child[T](Base)'' reads C's Base, and ``type A[X] = T'' after ``T =
	int'' C's T.  A class-body def compiled as a METHOD has no hold on the
	class it is defined in -- the body calls it with no receiver -- while a def
	in a class-body ``if'' is emitted inline in the class build, as a closure
	that sees the class's own variable (FunctionDefAst >>
	printSmalltalkClassBodyRuntimeDefOn:), which is what NameAst >>
	___annotationScopeClass___ reads it through.  A generic CLASS there used to
	keep its parameter names only, so its own T was a NameError in its body
	and its bases had no Generic[T].  Answers whether it rewrote anything; when
	it did, the tokens at ``position'' now start the scope function's
	statement."

	| i decoRanges kwTok nameTok isDef isClass lb rb params w ref out names c indent
	  bodyStart bodyEnd end name segs valueEnd inClassBody bindings outer endRef |
	i := position.
	decoRanges := OrderedCollection new.
	[i <= tokens size and: [(tokens at: i) isOp: '@']] whileTrue: [
		| j |
		j := i + 1.
		[j <= tokens size and: [(tokens at: j) isNewline not]] whileTrue: [j := j + 1].
		decoRanges add: (Array with: i + 1 with: j - 1).
		"A comment line after a decorator is a NEWLINE of its own."
		[j <= tokens size and: [(tokens at: j) isNewline]] whileTrue: [j := j + 1].
		i := j].
	i + 2 > tokens size ifTrue: [^ false].
	kwTok := tokens at: i.
	lb := (kwTok isKeyword: 'async') ifTrue: [i + 3] ifFalse: [i + 2].
	isDef := (tokens at: lb - 2) isKeyword: 'def'.
	isClass := kwTok isKeyword: 'class'.
	(isDef or: [isClass or: [decoRanges isEmpty and: [kwTok isName and: [kwTok value = 'type']]]])
		ifFalse: [^ false].
	nameTok := tokens at: lb - 1.
	(nameTok isName and: [lb <= tokens size and: [(tokens at: lb) isOp: '[']]) ifFalse: [^ false].
	rb := self ___indexOfClose___: lb.
	rb isNil ifTrue: [^ false].
	params := self ___typeParamsAt___: lb.
	((isDef or: [isClass]) and: [self ___parsingForAst___]) ifTrue: [^ false].
	"A generic FUNCTION has a rewrite of its own."
	isDef ifTrue: [
		^ self ___rewriteGenericFunctionAt___: i typeParams: params decorators: decoRanges].
	name := nameTok value asString.
	w := '___generic_parameters_of_' , name , '___'.
	ref := kwTok.
	"A CLASS's private parameters are bound MANGLED by the class's own name --
	 ``class Foo[__T]'' binds _Foo__T, which is what ``__T'' in the body reads --
	 and only they are: CPython's type-parameter scope for a class mangles its
	 parameter names and nothing else (Python/symtable.c:1926-1936, 3209-3222),
	 while each TypeVar keeps its written name.  The bounds, bases and keywords
	 are rewritten to the mangled spelling here because the parser reads them
	 outside the class body, where it mangles nothing.  An alias's parameters
	 take whatever the parser gives every name in its scope function."
	bindings := Dictionary new.
	isClass ifTrue: [
		params do: [:p |
			bindings at: (p at: 2) put: (AbstractNode ___mangle___: (p at: 2) forClass: name) asString]].
	names := String new.
	params do: [:p | names := names , (bindings at: (p at: 2) ifAbsent: [p at: 2]) , ','].
	out := OrderedCollection new.
	inClassBody := classNesting > 0.
	"THE CLASS'S OWN NAME is not bound in CPython's annotation scope: the
	 statement's result is stored in the enclosing scope after the scope
	 returns, so ``class C[T](C)'' reads the EARLIER C (#2441).  The ``class C''
	 in the scope function binds C, which made every read of C there -- the base
	 first, before the statement bound it -- an UnboundLocalError.  At module or
	 function level it is declared global or nonlocal, as the generic-def
	 rewrite declares its function's name, so the class statement binds the
	 enclosing C and a read before it finds the earlier one.  In a CLASS BODY no
	 declaration reaches the class namespace, so a header that reads the name
	 is given it as the scope function's default, evaluated in the class body
	 where CPython's scope reads it (through __classdict__)."
	outer := nil.
	(isClass and: [inClassBody
		and: [(params anySatisfy: [:p | (p at: 2) = name]) not
		and: [self ___classHeaderAfter___: rb reads: name]]])
			ifTrue: [outer := '___tpouter___'].
	inClassBody ifTrue: [
		self ___synth: 'if True:' like: ref into: out.
		self ___synthType: #NEWLINE like: ref into: out.
		self ___synthType: #INDENT like: ref into: out].
	outer isNil
		ifTrue: [self ___synth: 'def ' , w , '():' like: ref into: out]
		ifFalse: [
			self ___synth: 'def ' , w , '(' , outer , '=' like: ref into: out.
			self ___synthType: #NAME value: name like: nameTok into: out.
			self ___synth: '):' like: ref into: out].
	self ___synthType: #NEWLINE like: ref into: out.
	self ___synthType: #INDENT like: ref into: out.
	(isClass and: [inClassBody not]) ifTrue: [
		self ___synth: (((variableStack size > 1) and: [((globalStack last) includes: name asSymbol) not])
				ifTrue: ['nonlocal '] ifFalse: ['global ']) , name
			like: ref into: out.
		self ___synthType: #NEWLINE like: ref into: out].
	self ___synth: '___typing___ = __import__(''_typing'')' like: ref into: out.
	self ___synthType: #NEWLINE like: ref into: out.
	params do: [:p | self ___emitTypeParam: p like: ref into: out renaming: bindings].
	isClass
		ifTrue: [
			c := rb + 1.
			segs := #().
			(c <= tokens size and: [(tokens at: c) isOp: '(']) ifTrue: [
				| close |
				close := self ___indexOfClose___: c.
				close isNil ifTrue: [^ false].
				segs := self ___segmentsFrom: c + 1 to: close - 1.
				c := close + 1].
			((tokens at: c) isOp: ':') ifFalse: [^ false].
			self ___expectIndentedBodyAfter___: c header: 'class definition' line: kwTok line.
			self ___checkTypeParams___: params.
			self ___synth: 'class ' , name , '(' like: ref into: out.
			(segs reject: [:s | self ___isKeywordArgument___: s]) do: [:s |
				s do: [:k | self ___addHeaderToken: k renaming: bindings reading: name as: outer into: out].
				self ___synth: ',' like: ref into: out].
			self ___synth: '___typing___._grail_generic_base((' , names , '))' like: ref into: out.
			(segs select: [:s | self ___isKeywordArgument___: s]) do: [:s |
				self ___synth: ',' like: ref into: out.
				s do: [:k | self ___addHeaderToken: k renaming: bindings reading: name as: outer into: out]].
			self ___synth: '):' like: ref into: out.
			self ___synthType: #NEWLINE like: ref into: out.
			self ___synthType: #INDENT like: ref into: out.
			"An indented body, after however many NEWLINE tokens: a comment
			line between the header and the first statement is a NEWLINE of
			its own, and reading only one of them mistook ``class G[T]:
			# note'' for a one-line body."
			indent := c + 1.
			[indent <= tokens size and: [(tokens at: indent) isNewline]]
				whileTrue: [indent := indent + 1].
			(indent > (c + 1) and: [indent <= tokens size
				and: [(tokens at: indent) type == #INDENT]])
				ifTrue: [
					bodyStart := indent + 1.
					end := self ___indexOfMatchingDedent___: indent.
					end isNil ifTrue: [^ false].
					bodyEnd := end - 1]
				ifFalse: [
					bodyStart := c + 1.
					end := bodyStart.
					[end <= tokens size and: [(tokens at: end) isNewline not]]
						whileTrue: [end := end + 1].
					end > tokens size ifTrue: [^ false].
					bodyEnd := end].
			bodyStart to: bodyEnd do: [:k | out add: (tokens at: k)].
			self ___synthType: #DEDENT like: ref into: out.
			"Stored on the finished class, not bound in its body: a body binding
			is an attribute subclasses INHERIT, and CPython's __type_params__ is
			read from the class's own dict -- ``type('C', (A,), {})'' answers
			``()''.  A store lands in the class's own holder, which is exactly
			what Behavior >> __type_params__ reads."
			self ___synth: name , '.__type_params__ = (' , names , ')' like: ref into: out.
			self ___synthType: #NEWLINE like: ref into: out.
			"The scope ends where the class does (___synthSpanRef___:endingAt:)."
			endRef := self ___synthSpanRef___: ref endingAt: bodyEnd.
			self ___synth: 'return ' , name like: endRef into: out]
		ifFalse: [
			self ___checkTypeAliasValueAt___: rb + 1 params: lb.
			self ___checkTypeParams___: params.
			end := rb + 2.
			[end <= tokens size and: [(tokens at: end) isNewline not
				and: [((tokens at: end) isOp: ';') not]]] whileTrue: [end := end + 1].
			end > tokens size ifTrue: [^ false].
			valueEnd := end - 1.
			endRef := self ___synthSpanRef___: ref endingAt: valueEnd.
			self ___synth: 'return ___typing___._grail_type_alias(''' , name , ''', lambda:'
				like: ref into: out.
			rb + 2 to: valueEnd do: [:k | out add: (tokens at: k)].
			self ___synth: ', (' , names , '))' like: ref into: out].
	self ___synthType: #NEWLINE like: ref into: out.
	self ___synthType: #DEDENT like: ref into: out.
	inClassBody ifTrue: [self ___synthType: #DEDENT like: ref into: out].
	self ___synth: name , ' =' like: ref into: out.
	decoRanges do: [:r |
		(r at: 1) to: (r at: 2) do: [:k | out add: (tokens at: k)].
		self ___synth: '(' like: ref into: out].
	self ___synth: w , '()' like: ref into: out.
	decoRanges size timesRepeat: [self ___synth: ')' like: ref into: out].
	self ___synthType: #NEWLINE like: ref into: out.
	"Last in a class body, the ``del'' ends that body: it ends where the
	statement does, so the body's span takes the statement in."
	self ___synth: 'del ' , w like: endRef into: out.
	"An alias keeps the token that ends it: after a ``;'' its line goes on, and
	a one-line suite ends at the NEWLINE (___parseSimpleStatementHere___)."
	isClass ifTrue: [
		self ___synthType: #NEWLINE like: ref into: out.
		end := end + 1].
	tokens := (tokens copyFrom: 1 to: position - 1) , out asArray
		, (tokens copyFrom: end to: tokens size).
	^ true

]

{ #category : 'Grail-target validation' }
PythonParser >> ___rhsAfterEqualsIsBitwiseOr___ [
	"At an ``='': does a bitwise_or follow it that is not itself followed by
	``='' or ``:=''?  The tail of CPython's invalid_named_expression.  Answers
	the parsed node, that of the longest part that parses where the whole does
	not (``if x = 1 (pass)'', ``if x = a +''), or nil.  Looks ahead only: the
	position is restored.

	CPython parses it with the error rules on, so an error that a rule gives
	inside it comes first: the missing comma in ``(b = (c d))'' (#4011)."

	| saved node tok start stop last |
	saved := position.
	^ [self advance.
	   start := position.
	   tok := self peek.
	   (tok isNil or: [(tok isKeyword: 'not') or: [(tok isKeyword: 'lambda')
		or: [(tok isKeyword: 'yield') or: [(tok isOp: '*') or: [tok isOp: '**']]]]])
			ifTrue: [nil]
			ifFalse: [
				node := [self parseBitwiseOr] on: SyntaxError do: [:ex |
					(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
					stop := ((self ___tokenIndexOfError___: ex) max: position) + 1.
					ex return: nil].
				node isNil ifTrue: [
					last := self ___lookAheadAt___: start do: [
						self ___endOfLongestRunFrom___: start before: stop
							parsing: [node := self parseBitwiseOr]].
					last isNil
						ifTrue: [node := nil]
						ifFalse: [position := (tokens indexOf: last) + 1]].
				(node notNil and: [(tok := self peek) notNil
					and: [(tok isOp: '=') or: [tok isOp: ':=']]]) ifTrue: [node := nil].
				node]]
		ensure: [position := saved]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___ruleReadsToTheEndFrom___: anIndex message: aString [
	"Does the rule of CPython's error pass that raises aString, an error with
	a message of its own that starts at the token at anIndex, read on to the
	end of the input past where Grail raised it?  Most rules read no further
	than the token their parse stopped at.  These read on (Grammar/python.gram):

	- invalid_comprehension parses a starred first item's clauses, or the
	  items and clauses after a comma (``[*b for'', ``[b, c for'',
	  ___invalidComprehensionReadsToTheEndFrom___:), and
	  invalid_dict_comprehension a ``**'' operand's (``{**a for'');
	- invalid_legacy_expression parses star_expressions with the error rules
	  on, so the expression beside its operand too (``print x f(''), but
	  the operand itself is the one invalid_expression read with them off
	  (``print b [*c for'' is the missing parentheses,
	  ___legacyOperandReadsToTheEndFrom___:memoized:);
	- invalid_parameters and invalid_lambda_parameters parse the names in the
	  parentheses through the ``)'' (``lambda (a,'',
	  ___parenthesizedParametersReadToTheEndFrom___:annotations:);
	- invalid_except_stmt parses the name's place as an expression, then a
	  block after a colon (``except E as x.y ('', ``except E as x.y: ('').
	  Of the block, only an expression the line starts with is read here;
	- invalid_try_stmt parses the expression of an ``except'' that mixes the
	  two forms (``except* F ('', ``except F ['') before it raises at the
	  keyword;
	- invalid_class_argument_pattern parses every positional pattern after
	  the keyword ones, ``','.pattern+'', and so does Grail
	  (___refusePositionalPatterns___).  With a bracket never closed,
	  the pattern after a comma usually reads to the end (``case e(k=v, v,
	  (''); where the list ends short of that, the error stands (``case
	  e(k=v, v, w) ('', #3354).

	The errors start where the rule's own tokens do, and a class pattern's
	error read as far as the parse of its positional patterns did."

	| stop start |
	(#('iterable unpacking cannot be used in comprehension'
		'did you forget parentheses around the comprehension target?') includes: aString)
			ifTrue: [
				^ anIndex > 1
					and: [self ___invalidComprehensionReadsToTheEndFrom___: anIndex - 1]].
	aString = 'dict unpacking cannot be used in dict comprehension' ifTrue: [
		(self ___readsToTheEndAt___: anIndex + 1) ifTrue: [^ true].
		(self ___bitwiseOrReadsToTheEndFrom___: anIndex + 1) ifTrue: [^ true].
		stop := self ___endOfParseBy___: #parseBitwiseOr from: anIndex + 1 withErrorRules: true.
		^ stop notNil and: [self ___comprehensionClausesReadToTheEndAt___: stop]].
	(aString beginsWith: 'Missing parentheses in call to ') ifTrue: [
		(anIndex < tokens size and: [(tokens at: anIndex + 1) isOp: '*'])
			ifTrue: [^ self ___itemsReadToTheEndFrom___: anIndex + 1 keywords: false].
		^ self ___legacyOperandReadsToTheEndFrom___: anIndex + 1
			memoized: (self ___invalidExpressionOpensAt___: anIndex)].
	(#('Lambda expression parameters cannot be parenthesized'
		'Function parameters cannot be parenthesized') includes: aString)
			ifTrue: [
				^ self ___parenthesizedParametersReadToTheEndFrom___: anIndex
					annotations: aString first = $F].
	(aString beginsWith: 'cannot use except statement with ') ifTrue: [
		(self ___readsToTheEndFrom___: anIndex withErrorRules: true) ifTrue: [^ true].
		stop := self ___endOfExpressionFrom___: anIndex.
		^ stop notNil
			and: [((tokens at: stop) isOp: ':')
			and: [(self ___readsToTheEndAt___: stop + 1)
				or: [self ___readsToTheEndFrom___: stop + 1 withErrorRules: true]]]].
	aString = 'cannot have both ''except'' and ''except*'' on the same ''try''' ifTrue: [
		"The error is at the keyword, which a DEDENT ending the handler before
		shares its position with."
		start := anIndex.
		[start < tokens size and: [((tokens at: start) isKeyword: 'except') not]]
			whileTrue: [start := start + 1].
		start := start + 1.
		(start < tokens size and: [(tokens at: start) isOp: '*']) ifTrue: [start := start + 1].
		^ start < tokens size and: [self ___readsToTheEndFrom___: start withErrorRules: true]].
	(#('positional patterns follow keyword patterns'
		'expected expression before ''if'', but statement is given') includes: aString)
			ifTrue: [^ furthestRead >= tokens size].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___secondPass___: aBlock [
	"Answer aBlock's value.  aBlock re-reads tokens the way one of CPython's
	invalid_ rules does, in the second pass, so a bare ``not'' it meets does
	not move the generic error (___tokenReadPast___:)."

	| notIndex |
	notIndex := bareNotIndex.
	^ aBlock ensure: [bareNotIndex := notIndex]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___segmentsFrom: first to: last [
	"The comma-separated pieces of tokens first..last, each as an Array of token
	indexes.  An empty piece (a trailing comma) is dropped."

	| result start |
	result := OrderedCollection new.
	start := first.
	self ___topLevelFrom: first to: last do: [:k |
		((tokens at: k) isOp: ',') ifTrue: [
			k > start ifTrue: [result add: (start to: k - 1) asArray].
			start := k + 1]].
	last >= start ifTrue: [result add: (start to: last) asArray].
	^ result

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signal___: aClass message: aMessage atDedent: aDedent [
	"Raise aClass at aDedent, as CPython places an error raised at the last
	token read when that token is a DEDENT.  CPython's tokenizer gives a
	DEDENT no column, so the error is where the tokenizer stands
	(Parser/pegen_errors.c, _PyPegen_raise_error), with end_offset -1.  Mid-input
	that is after the indentation of the line the DEDENT returns to, where
	Grail places the token: ``if x:\n  @d\ny = 1\n'' is (3, 0, 'y = 1\n', 3,
	-1).  At the end of the input it is after the last character of the last
	line read: ``if x:\n  @d\n'' is (2, 5, '  @d\n', 2, -1)."

	| pos loc locTuple |
	pos := aDedent position.
	(pos isNil or: [pos > source size]) ifTrue: [
		^ PythonParser ___signalLocated___: aClass
			message: aMessage in: source at: source size endOffset: -1].
	loc := PythonParser ___sourceLocationIn___: source at: pos.
	locTuple := Array @env0:new: 6.
	locTuple @env0:at: 1 put: '<string>'.
	locTuple @env0:at: 2 put: (loc @env0:at: 1).
	locTuple @env0:at: 3 put: (loc @env0:at: 2) - 1.
	locTuple @env0:at: 4 put: (loc @env0:at: 3).
	locTuple @env0:at: 5 put: (loc @env0:at: 1).
	locTuple @env0:at: 6 put: -1.
	^ PythonParser ___signal___: aClass message: aMessage located: locTuple

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalAfterSpecSets___: anEndIndex in: aText token: aTok field: aFieldStart [
	"A lambda took the nested fields that open its field's format spec for its
	body (#___specSetsIn___:from:), up to anEndIndex of aText.  What follows is
	the spec's next literal part, to the next brace, which is empty before the
	field's ``}'': no end of the field."

	| stop |
	stop := anEndIndex + 1.
	[stop <= aText size and: [(aText at: stop) ~~ $} and: [(aText at: stop) ~~ ${]]]
		whileTrue: [stop := stop + 1].
	^ self ___fstringError___: 'expecting ''='', or ''!'', or '':'', or ''}'''
		token: aTok fieldAt: aFieldStart from: anEndIndex + 1 to: stop

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalAtEndOfInput___: aClass message: aMessage offset: anOffset endOffset: anEndOffset [
	"Raise aClass at a token the end of the input supplies
	(___isEndOfInputToken___:).  CPython gives such a token a column of -1,
	and the offsets it reports are what the raising macro makes of that
	(Parser/pegen.h, Parser/pegen_errors.c), so a caller passes the pair its
	CPython counterpart produces:

	- at a known location (RAISE_SYNTAX_ERROR_KNOWN_LOCATION and _RANGE: the
	  generic ``invalid syntax'', and a forced token such as the colon after
	  ``def f()''), the column plus one: 0 and 0;
	- at the last token read (RAISE_SYNTAX_ERROR, and _ON_NEXT_TOKEN), where
	  the tokenizer stands and -1: ___endOfInputColumn___ and -1;
	- from a token to where the tokenizer stands
	  (RAISE_SYNTAX_ERROR_STARTING_FROM): 0 and ___endOfInputColumn___.

	Grail reported all three one column past the end of the last line, and
	the ENDMARKER on the line after it, with no text."

	^ PythonParser
		___signal___: aClass
		message: aMessage
		located: (PythonParser ___endOfInputLocationIn___: source offset: anOffset endOffset: anEndOffset)

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalBareStarTypeCommentAfter___: aComma [
	"CPython's invalid_star_etc, for type comments: with them requested
	(``ast.parse(..., type_comments=True)'', PyCF_TYPE_COMMENTS), a bare ``*''
	whose comma is followed on its line by a ``# type:'' comment is ``bare *
	has associated type comment'', over the comment's text after ``type:''.
	Matched as CPython's tokenizer matches the prefix: blanks optional after
	the ``#'' and the colon.  ``# type: ignore'' is not a type comment.  Read
	from the source, as it was before the tokenizer recorded type comments
	(PythonTypeComment): a bare ``*'' has no parameter to claim one."

	| size pos start end skipBlanks ignoreEnd |
	(SessionTemps current at: #'GrailTypeComments' otherwise: false) == true
		ifFalse: [^ self].
	size := source size.
	skipBlanks := [[pos <= size and: [(source at: pos) == $  or: [(source at: pos) == Character tab]]]
		whileTrue: [pos := pos + 1]].
	pos := aComma position + 1.
	skipBlanks value.
	(pos <= size and: [(source at: pos) == $#]) ifFalse: [^ self].
	pos := pos + 1.
	skipBlanks value.
	(pos + 4 <= size and: [(source copyFrom: pos to: pos + 4) = 'type:']) ifFalse: [^ self].
	pos := pos + 5.
	skipBlanks value.
	start := pos.
	end := start.
	[end <= size and: [(source at: end) ~~ Character lf]] whileTrue: [end := end + 1].
	"A TYPE_IGNORE is ``ignore'' followed by the end of the comment or an ASCII
	character that is not alphanumeric."
	ignoreEnd := start + 6.
	(ignoreEnd <= end and: [(source copyFrom: start to: start + 5) = 'ignore'
		and: [ignoreEnd = end or: [((source at: ignoreEnd) codePoint < 128
			and: [(source at: ignoreEnd) isAlphaNumeric not])]]]) ifTrue: [^ self].
	^ PythonParser ___signal___: SyntaxError
		message: 'bare * has associated type comment'
		in: source from: start to: end

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalBraceErrorBefore___: aTok [
	"Raise the error in the braces that open at aTok, right after a primary,
	if they have one.  With the error rules on, CPython tries a call with a
	generator expression after every primary, and invalid_comprehension takes
	a ``{'' to open one.  So it reads the first items of the braces, and
	``a {b c}'' is the missing comma between b and c (#3726).

	Answer the index of the token where that reading stopped, or nil when
	aTok is no such brace, or when the primary was read with the error rules
	off (___stringRuleHides___:).  The expression the primary ends is still
	open while the braces are read, so a string that opens it hides what the
	string rule has read already: ``'s' {(b c)}'' is plain invalid syntax."

	| index hidden stop named |
	(aTok notNil and: [aTok isOp: '{']) ifFalse: [^ nil].
	index := tokens indexOf: aTok.
	primaryEnd = index ifFalse: [^ nil].
	hidden := expressionStarts notNil or: [
		expressionHead notEmpty and: [expressionHead last + 1 = index
			and: [(self ___stringRuleHides___: expressionHead first)
				or: [self ___stringRuleReadsOperandOf___: expressionHead node: expressionHeadNode]]]].
	hidden ifTrue: [^ nil].
	named := nil.
	stop := self ___lookAheadAt___: index do: [
		expressionHead notEmpty ifTrue: [openExpressions addLast: expressionHead first].
		[self ___withWalrus___: true do: [self ___readInvalidComprehension___]. position]
			on: SyntaxError do: [:ex |
				(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [named := ex].
				ex return: position]].
	named isNil ifTrue: [^ stop].
	^ self ___resignalInvalidSyntax___: named as: (self ___messageOf___: named)

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___signalBytesMixAt___: aToken [
	"CPython's ``cannot mix bytes and nonbytes literals'', at the token its
	parser fetched last: the one after the run -- of which only the opening,
	prefix and quotes, when it is an f-string or a t-string, because CPython's
	lexer hands that over as a token of its own."

	| openingEnd |
	(aToken isFString or: [aToken isTString]) ifFalse: [
		^ self ___syntaxError___: 'cannot mix bytes and nonbytes literals' at: aToken].
	openingEnd := aToken position.
	[(source at: openingEnd) isLetter] whileTrue: [openingEnd := openingEnd + 1].
	openingEnd := openingEnd + ((self ___isTripleQuoteIn: source at: openingEnd) ifTrue: [3] ifFalse: [1]).
	^ PythonParser ___signal___: SyntaxError
		message: 'cannot mix bytes and nonbytes literals'
		in: source from: aToken position to: openingEnd

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalDictionaryErrorBefore___: aTok [
	"Raise the error of a dictionary in the expression that starts at aTok,
	right after another expression, if it has one.  CPython's
	invalid_expression is ``a=disjunction b=expression_without_invalid''
	(Grammar/python.gram:1249).  It parses b for the missing comma, inside
	brackets or not, with the error rules off, but a dictionary's error is
	raised even so (___isDictionaryError___:): ``1 {b: }'' is ``expression
	expected after dictionary key and ':''', and ``1 {b: c d}'' plain
	invalid syntax (#3605).  Answer self when there is none.

	The head is the one parseTernary recorded last, as for the missing comma
	(___signalMissingCommaBefore___:).  Read under expressionStarts, which
	turns the rules for what follows an expression off."

	| head index named |
	head := expressionHead.
	(aTok isNil or: [head isEmpty]) ifTrue: [^ self].
	index := tokens indexOf: aTok.
	(head last + 1 = index and: [self ___canStartExpression___: aTok]) ifFalse: [^ self].
	(self ___invalidExpressionOpensAt___: head first) ifFalse: [^ self].
	(self ___stringRuleHides___: head first) ifTrue: [^ self].
	named := nil.
	self ___lookAheadAt___: index do: [
		expressionStarts := OrderedCollection new.
		walrusRefusalReads := false.
		[self ___withWalrus___: #leave do: [self parseExpression]]
			on: SyntaxError do: [:ex |
				(self ___isDictionaryError___: ex) ifTrue: [named := ex].
				ex return: nil]].
	named isNil ifFalse: [self ___resignalInvalidSyntax___: named as: (self ___messageOf___: named)]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalDictKeyWithoutColon___: anEndPosition [
	"CPython's invalid_kvpair: ``':' expected after dictionary key'', placed on
	the key's last character with an end_offset of 0, as CPython places it."

	^ PythonParser ___signalLocated___: SyntaxError
		message: ''':'' expected after dictionary key'
		in: source at: anEndPosition endOffset: 0

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___signalEmptyTypeParams___ [
	"The parser is at the ``]'' of a type parameter list with nothing in it.
	CPython's error ends where its tokenizer stands.  For a def or a class that
	is at the ``]''.  A type alias's ``[]'' it has read as a list as well, with
	what follows one (``type A[].b'', #3579)."

	| message bracket head stop |
	message := 'Type parameter list cannot be empty'.
	bracket := position - 1.
	head := bracket > 2 ifTrue: [tokens at: bracket - 2] ifFalse: [nil].
	stop := (head isNil or: [(head isKeyword: 'def') or: [head isKeyword: 'class']])
		ifTrue: [nil]
		ifFalse: [self ___endOfExpressionFrom___: bracket].
	stop isNil ifTrue: [
		^ PythonParser ___signal___: SyntaxError message: message
			in: source from: self peek position to: nil].
	^ PythonParser ___signal___: SyntaxError message: message
		in: source from: self peek position upToTheEndOf: (tokens at: stop) endPosition

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalErrorAfterTuple___: aTuple [
	"Raise the error CPython names in what follows aTuple, a statement without
	parentheses that ends before the cursor, if it names one.

	CPython's invalid_assignment is ``star_named_expression ','
	star_named_expressions* ':' expression'', and star_named_expressions is
	itself a list, so the rule reads on past a missing comma: ``a, b c: d'' is
	``only single target (not tuple) can be annotated'', and an error in what
	it reads on the way is raised there (``a, b (c d)'', ``a, b 1 {c: }'').
	Plain invalid syntax is the caller's to place."

	| named first |
	named := nil.
	first := tokens detect: [:each | each position = aTuple position] ifNone: [nil].
	self ___lookAheadAt___: position do: [
		[ | colon |
		 self ___signalRuleErrorBefore___: self peek.
		 [self ___readStarNamedExpression___] whileTrue: [self matchOp: ','].
		 (self atOp: ':') ifTrue: [
			colon := self advance.
			self ___refuseAnnotationOf___: aTuple from: first after: colon]]
				on: SyntaxError do: [:ex |
					(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [named := ex].
					ex return: nil]].
	named isNil ifFalse: [self ___resignalInvalidSyntax___: named as: (self ___messageOf___: named)]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___signalFieldError___: anError in: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart [
	"anError, raised by the child parse of a replacement field's expression
	(aWrappedSource, the expression in parentheses, its first character at
	anExpressionStart of the field), as CPython reports it.  The wrapping is
	Grail's, so two kinds of error are its artifacts: a plain ``invalid
	syntax'', and the messages a parenthesized group has and a bare field does
	not.  CPython's own field rules answer those
	(___signalFieldStrayIn___:...); a starred field is codegen's error there.
	Any other error is the expression's own, moved from the child's
	coordinates to the field's: Grail reported it at the child's, so
	``f'{a +}''' pointed at column 5 of the source whatever the field's place
	in it (test_fstring test_invalid_syntax_error_message)."

	| message |
	message := self ___messageOf___: anError.
	"An error with a line and no column (___signalOnLine___:at:) keeps to its
	line.  Two on from column 0 is past the parenthesis Grail wrote before the
	expression, which may itself stand for the newline before it."
	(anError dynamicInstVarAt: #'offset') = 0 ifTrue: [
		| index offset |
		index := self ___fieldIndexOf___: anError line: #'lineno' offset: #'offset'
			in: aWrappedSource at: anExpressionStart.
		offset := self ___fieldOffset___: aFieldStart of: aTok.
		^ self ___signalOnLine___: message
			at: (offset isNil ifTrue: [nil] ifFalse: [index + 2 + offset])].
	"A bracket the field leaves open, in a field the f-string ended inside of:
	CPython's parser asks for the token after it and meets its lexer's error
	first (``f'{a(''').  The parentheses the field is parsed in close a ``(''
	the expression left open, and meet a ``['' or a ``{'' as a mismatch, so
	that is the same error: ``f'{a[''' and ``f'{3:a{{''' are ``expecting '}'''."
	((self ___isOpenField___: aFieldStart of: aTok)
		and: [(message endsWith: 'was never closed')
			or: [message beginsWith: 'closing parenthesis '')'' does not match']])
				ifTrue: [^ self ___signalOpenFieldOf___: aTok].
	message = self ___unparenthesizedLambdaMessage___ ifTrue: [
		^ self ___resignal___: anError message: aTok fieldErrorPrefix , message
			in: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart].
	"The hint about ``=='' is the wrapping's only outside brackets of the
	field's own: ``f'{(a = 1)}''' has it in CPython too."
	(message = 'invalid syntax'
		or: [message = 'invalid syntax. Maybe you meant ''=='' or '':='' instead of ''=''?'
			and: [(self ___isBracketed___: anError in: aWrappedSource) not]]) ifTrue: [
			^ self ___signalFieldStrayIn___: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart].
	^ self ___resignal___: anError message: message
		in: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___signalFieldError___: anError of: aChildParser in: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart [
	"___signalFieldError___:in:token:field:at:, and record with the error it
	raises whether CPython's tokenizer had read past the line that error is
	on (___noteTextReadFor___:with:), which only the child parse can tell.

	The innermost field the error is in settles it, for it takes parsing that
	field again: settled at each level, an error 150 f-strings deep doubled the
	work at every one (test_fstring test_fstring_nested_too_deeply)."

	| passed readTo |
	passed := anError dynamicInstVarAt: #'___linePassed___'.
	readTo := (passed notNil or: [aChildParser isNil])
		ifTrue: [0]
		ifFalse: [aChildParser ___lineReadToIn___: source
			movedBy: ((self ___fieldOffset___: aFieldStart of: aTok)
				ifNotNil: [:offset | offset + anExpressionStart - 2])].
	^ [self ___signalFieldError___: anError in: aWrappedSource
			token: aTok field: aFieldStart at: anExpressionStart]
		on: SyntaxError
		do: [:moved | | line |
			line := moved dynamicInstVarAt: #'lineno'.
			"``expecting '!', or ':', or '}''' names the last token read."
			moved dynamicInstVarAt: #'___linePassed___' put: (passed ifNil: [
				(line isKindOf: Integer) and: [readTo > line
					and: [((self ___messageOf___: moved) endsWith: 'expecting ''!'', or '':'', or ''}''') not]]]).
			moved pass]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___signalFieldStrayIn___: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart [
	"CPython's errors for a replacement field whose expression is not one
	(Grammar/python.gram:1510-1527, invalid_fstring_replacement_field): the
	longest leading run of its tokens that is an expression, and the token
	after it.  None at all: ``expecting a valid expression after '{'''.  Then
	the debug ``='' and something other than a conversion, spec or end:
	``expecting '!', or ':', or '}'''.  Otherwise the stray token:
	``expecting '=', or '!', or ':', or '}'''.  Each is located at the token
	it names.  Grail reported ``invalid syntax'' (test_fstring
	test_invalid_syntax_error_message, test_missing_expression)."

	| fieldTokens prefixEnd stray |
	fieldTokens := self ___fieldTokensIn___: aWrappedSource.
	prefixEnd := (fieldTokens size to: 1 by: -1)
		detect: [:k | | text |
			text := aWrappedSource copyFrom: 1 to: (fieldTokens at: k) endPosition.
			"A starred expression stands in a field as in a tuple, and alone in
			parentheses it does not (#4001)."
			(self ___isExpression___: text , ')')
				or: [(fieldTokens first isOp: '*') and: [self ___isExpression___: text , ',)']]]
		ifNone: [0].
	stray := prefixEnd < fieldTokens size ifTrue: [fieldTokens at: prefixEnd + 1] ifFalse: [nil].
	"A field the f-string ended inside of: CPython's lexer error, whenever the
	parser would have asked for the token that was not there -- nothing after
	the ``{'', or nothing that ends the expression, or a string (whose next
	token the parser fetches first)."
	((self ___isOpenField___: aFieldStart of: aTok)
		and: [fieldTokens isEmpty or: [aTok isOpenInFormatSpec not
			and: [stray isNil or: [stray isAnyString]]]])
				ifTrue: [^ self ___signalOpenFieldOf___: aTok].
	fieldTokens isEmpty ifTrue: [
		^ self ___fstringError___: 'expecting a valid expression after ''{''' token: aTok
			fieldAt: aFieldStart index: anExpressionStart].
	(stray notNil and: [(aWrappedSource endsWith: ':)') and: [(stray isKeyword: 'lambda')
		and: [self ___isLegacyStatementName___: prefixEnd in: fieldTokens]]]) ifTrue: [
		self ___checkStrayLambda___: stray in: aWrappedSource token: aTok field: aFieldStart at: anExpressionStart].
	prefixEnd = 0 ifTrue: [
		^ self ___fstringError___: 'expecting a valid expression after ''{'''
			token: aTok field: aFieldStart tokenAt: fieldTokens first at: anExpressionStart].
	((stray isOp: '=') and: [prefixEnd + 2 <= fieldTokens size]) ifTrue: [
		^ self ___fstringError___: 'expecting ''!'', or '':'', or ''}'''
			token: aTok field: aFieldStart tokenAt: (fieldTokens at: prefixEnd + 2) at: anExpressionStart].
	^ self ___fstringError___: 'expecting ''='', or ''!'', or '':'', or ''}'''
		token: aTok field: aFieldStart tokenAt: stray at: anExpressionStart

]

{ #category : 'Grail-parsing - arguments' }
PythonParser >> ___signalGeneratorArgumentFrom___: startTokOrNode [
	"After an argument: if a comprehension's clauses follow, read them and
	raise that the generator expression must be parenthesized, from
	startTokOrNode to the last clause.  With nil there are not two positional
	arguments, so the error is plain invalid syntax at the ``for'', but an
	error a rule gives in the clauses comes first.  Where CPython read the call
	with the error rules off, no rule looks at the clauses."

	| clauses last |
	((self atKeyword: 'for') or: [self atKeyword: 'async']) ifFalse: [^ self].
	clauses := self peek.
	(self ___errorRulesAreOff___ or: [self ___trailerWasReadWithRulesOff___])
		ifTrue: [^ self ___invalidSyntaxAt___: clauses].
	last := self ___lastTokenOfArgumentClauses___.
	startTokOrNode isNil ifTrue: [^ self ___syntaxError___: 'invalid syntax' at: clauses].
	self ___signalSyntaxError___: 'Generator expression must be parenthesized'
		from: startTokOrNode to: last

]

{ #category : 'Grail-parsing - arguments' }
PythonParser >> ___signalGeneratorInBasesAt___: openIndex error: anError [
	"A class's bases are arguments, but not a generator expression without
	parentheses of its own, which Grail's argument list takes: ``class C(x for
	x in y)'' is invalid syntax at the ``for'' (#4041).  CPython reads nothing
	after it, so an error further on, anError, is not the one reported
	(``class C(x for x in y z)'', #3273), unless it has a message of its own.
	openIndex is the ``('' of the bases.  Returns where there is no such
	generator expression, or where anError stands before its ``for''."

	| index depth tok starred |
	index := openIndex + 1.
	depth := 0.
	[index > tokens size ifTrue: [^ self].
	tok := tokens at: index.
	(depth = 0 and: [(tok isOp: ',') or: [(tok isOp: ')') or: [tok isNewline]]]) ifTrue: [^ self].
	depth > 0 or: [((tok isKeyword: 'for') or: [tok isKeyword: 'async']) not]] whileTrue: [
		(#('(' '[' '{') anySatisfy: [:each | tok isOp: each]) ifTrue: [depth := depth + 1].
		(#(')' ']' '}') anySatisfy: [:each | tok isOp: each]) ifTrue: [depth := depth - 1].
		index := index + 1].
	anError isNil ifFalse: [
		starred := (self ___messageOf___: anError) = 'iterable unpacking cannot be used in comprehension'.
		(starred or: [(self ___messageOf___: anError) = 'invalid syntax'
			and: [(self ___tokenIndexOfError___: anError) >= index]]) ifFalse: [^ self]].
	^ self ___invalidSyntaxAt___: tok

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalLegacyCallAt___: anIndex to: aTok [
	"Raise the print hint for the print or exec at token anIndex, whose
	operand ends at aTok."

	| name |
	name := (sourceTokens at: anIndex) value.
	^ self ___syntaxError___: 'Missing parentheses in call to ''' , name
		, '''. Did you mean ' , name , '(...)?'
		from: (sourceTokens at: anIndex) to: aTok

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalLegacyCallBefore___: aTok [
	"CPython's invalid_legacy_expression (Grammar/python.gram:1226), an
	alternative of every ``expression'': the NAME print or exec, not followed
	by ``('', then star_expressions b, is ``Missing parentheses in call to
	'print'. Did you mean print(...)?'' from the NAME to the end of b.  So
	``f(print y)'', ``[print y]'' and ``x = print y'' are named as a statement
	that starts with print is (checkSimpleStatementTerminator:).  Answer self
	when the rule does not apply (#3176).

	The head is the one parseTernary recorded last, as for the missing comma:
	it ends right before aTok when the rule applies.  A comprehension's
	iterable records none, as CPython has no expression there: ``[a for a in
	print y]'' is invalid syntax at y.  A group is not a NAME: ``f((print)
	y)'' is invalid syntax too (#3128)."

	| head headNode index last name |
	head := expressionHead.
	headNode := expressionHeadNode.
	index := tokens indexOf: aTok.
	(head size = 1 and: [head last + 1 = index]) ifFalse: [^ self].
	((headNode isKindOf: NameAst) and: [#('print' 'exec') includes: headNode id asString])
		ifFalse: [^ self].
	(self ___canStartExpression___: aTok) ifFalse: [^ self].
	(self ___stringRuleHides___: head first) ifTrue: [^ self].
	last := self ___endOfLegacyArgumentFrom___: index.
	last isNil ifTrue: [^ self].
	name := headNode id asString.
	^ self ___syntaxError___: 'Missing parentheses in call to ''' , name
		, '''. Did you mean ' , name , '(...)?'
		from: headNode to: last

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalLegacyOperandBefore___: aSyntaxError [
	"The parse failed with aSyntaxError.  Raise the print hint instead, for an
	earlier print or exec whose operand opens with a sign, a star or a ``[''.

	Once a parse fails, CPython parses the source again from the start with
	the error rules on, and invalid_legacy_expression takes ``a=NAME !'('
	b=star_expressions'' at any expression.  So a valid ``print -1'', a
	subtraction, is ``Missing parentheses in call to 'print''' when any later
	line has an error, and so is the head of ``print *b +'' (#3785).  An
	error CPython raises without the error rules comes first
	(___isRaisedWithoutErrorRules___:).

	invalid_expression comes before that rule and reads the print's own
	disjunction, so an error CPython names inside it, or in the braces after
	it, is the one raised: ``print -a {b c}''."

	| limit found named last |
	(sourceTokens isNil or: [self ___isRaisedWithoutErrorRules___: aSyntaxError]) ifTrue: [^ self].
	((self ___tabErrorPrecedes___: aSyntaxError)
		or: [self ___numberRefusalPrecedes___: aSyntaxError]) ifTrue: [^ self].
	limit := self ___positionReadBefore___: aSyntaxError.
	limit isNil ifTrue: [^ self].
	self ___lookAheadAt___: 1 do: [
		tokens := sourceTokens.
		openExpressions := OrderedCollection new.
		expressionStarts := nil.
		memoizedStarts := nil.
		memoizedOperand := nil.
		walrusRefusalReads := nil.
		found := (1 to: tokens size - 1) detect: [:k |
			(self ___opensLegacyOperandAt___: k before: limit error: aSyntaxError) and: [
				[self ___lookAheadAt___: k do: [
					[self parseTernary.
					 self ___signalBraceErrorBefore___: self peek]
						on: SyntaxError do: [:ex |
							(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
							ex return: nil]].
				 last := self ___endOfLegacyArgumentFrom___: k + 1] on: SyntaxError do: [:ex |
					named := ex.
					ex return: nil].
				named notNil or: [last notNil]]]
			ifNone: [nil].
		"Reading that operand meets a print inside it first: ``print -1, print -2''."
		[found notNil and: [named isNil]] whileTrue: [ | inner end |
			inner := (found + 1 to: (tokens indexOf: last)) detect: [:k |
				(self ___opensLegacyOperandAt___: k before: last position + 1 error: aSyntaxError)
					and: [(end := self ___endOfLegacyArgumentFrom___: k + 1) notNil]]
				ifNone: [nil].
			inner isNil ifTrue: [^ self ___signalLegacyCallAt___: found to: last].
			found := inner.
			last := end]].
	found isNil ifTrue: [^ self].
	named isNil ifFalse: [
		^ self ___resignalInvalidSyntax___: named as: (self ___messageOf___: named)].
	^ self ___signalLegacyCallAt___: found to: last

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalMissingCommaBefore___: aTok [
	"CPython's invalid_expression (Grammar/python.gram:1248-1250): inside
	brackets, an expression whose head disjunction is followed directly by
	another expression is ``invalid syntax. Perhaps you forgot a comma?'',
	from the head to the end of the other.  Not when the head opens with a soft
	keyword or is a NAME followed by a string -- the shapes of a misspelt
	statement or string prefix -- nor when it is the legacy print or exec,
	which ___signalLegacyCallBefore___:, tried first, names instead.
	Answer self when the rule does not apply.

	The head is the one parseTernary recorded last, which is the one that ends
	right before aTok when the rule applies: a comprehension's iterable and
	conditions are parsed as disjunctions, not expressions, and record none, as
	CPython's grammar has no expression there (``[a for x in y z]'' is plain
	invalid syntax)."

	| head headNode index last start |
	head := expressionHead.
	"Both read now: finding the end of the expression after the head parses it,
	and that records ITS head over this one."
	headNode := expressionHeadNode.
	index := tokens indexOf: aTok.
	(head notEmpty and: [head last + 1 = index]) ifFalse: [^ self].
	((self ___canStartExpression___: aTok) and: [(self ___bracketLevelAt___: index) > 0])
		ifFalse: [^ self].
	(self ___excludesMissingCommaAt___: head node: headNode) ifTrue: [^ self].
	(self ___stringRuleHides___: head first) ifTrue: [^ self].
	last := self ___lastTokenOfExpressionFrom___: index.
	last isNil ifTrue: [^ self].
	"From the head NODE, as CPython's RAISE_SYNTAX_ERROR_KNOWN_RANGE(a, b):
	a group makes no node of its own, so ``f((x) y)'' starts at ``x'', where
	its first token is the ``(''.  A tuple and a generator expression are
	nodes that begin at their ``('' (#3128)."
	start := ((headNode isKindOf: AbstractLocationNode)
		and: [headNode position notNil])
			ifTrue: [headNode]
			ifFalse: [tokens at: head first].
	^ self ___syntaxError___: 'invalid syntax. Perhaps you forgot a comma?'
		from: start to: last

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___signalNoFStringConversionIn___: aFieldText at: anIndex token: aTok fieldAt: aFieldStart [
	"CPython's errors for a ``!'' with no NAME right after it, each located at
	what follows the ``!'' (Grammar/python.gram:1528-1530 and
	Parser/action_helpers.c:968-974): nothing before the ``:'' or ``}'', a
	NAME separated from the ``!'', or something that is not a NAME."

	| next nameEnd |
	next := PythonTokenizer ___indexAfterWhitespaceIn___: aFieldText from: anIndex + 1.
	"The f-string ended before a conversion could follow: CPython's lexer
	error, met as the parser asked for the NAME (``f'{3!''')."
	(next > aFieldText size and: [aTok openFieldAt notNil]) ifTrue: [
		^ self ___signalOpenFieldOf___: aTok].
	(next <= aFieldText size and: [':}' includesValue: (aFieldText at: next)]) ifTrue: [
		^ self ___fstringError___: 'missing conversion character' token: aTok fieldAt: aFieldStart index: next].
	nameEnd := PythonTokenizer ___identifierEndIn___: aFieldText from: next.
	nameEnd > next ifTrue: [
		^ self ___fstringError___: 'conversion type must come right after the exclamation mark'
			token: aTok fieldAt: aFieldStart from: anIndex to: nameEnd].
	^ self ___fstringError___: 'invalid conversion character' token: aTok fieldAt: aFieldStart index: next

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalNoImportNamesAt___: aNewline [
	"CPython's invalid_import and invalid_import_from_targets: ``Expected one
	or more names after 'import''', from the NEWLINE to where the tokenizer
	stands (RAISE_SYNTAX_ERROR_STARTING_FROM), which is the newline itself.
	At a newline of the source the two are one column, (1, 7, 'import\n', 1,
	7), unless a comment comes first, where the NEWLINE starts:
	``import  # c'' is (1, 9, ..., 1, 12).  Where the end of the input
	supplied the NEWLINE it has no column, so the error runs from 0 to the
	end of the line: ``import'' as single input is (1, 0, 'import', 1, 6)."

	(self ___isEndOfInputToken___: aNewline) ifTrue: [
		^ self ___signalAtEndOfInput___: SyntaxError
			message: 'Expected one or more names after ''import'''
			offset: 0 endOffset: self ___endOfInputColumn___].
	^ PythonParser ___signal___: SyntaxError
		message: 'Expected one or more names after ''import'''
		in: source from: aNewline position to: aNewline endPosition

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalNumberRefusal___ [
	"The error of the first number refused (___numberOf___:)."

	^ self ___signalOnLine___: (numberRefusal at: 1) at: (numberRefusal at: 2)

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalOnLine___: aMessage at: aPosition [
	"A SyntaxError on the line aPosition is on, at no column of it: CPython's
	answer for an integer literal past the digit limit, ``to avoid a wall of
	1000s of digits'' (Parser/pegen.c, _PyPegen_number_token).  Its offset and
	end_offset are 0."

	| location |
	location := PythonParser ___locationIn___: source from: aPosition to: nil.
	location ifNotNil: [
		location @env0:at: 3 put: 0.
		location @env0:at: 6 put: 0].
	^ PythonParser ___signal___: SyntaxError message: aMessage located: location

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___signalOpenFieldOf___: anFString [
	"The error of anFString, a token that ended with its last replacement field
	open, once nothing in the field is wrong before its end: CPython's
	``expecting '}', or format specs'' at the quote that ended it inside the
	format spec, or its lexer's ``expecting '}''' -- a point, at the string
	inside the field that took the f-string's quote
	(Parser/lexer/lexer.c:1180-1192; test_fstring test_mismatched_braces)."

	| prefix |
	prefix := anFString fieldErrorPrefix.
	anFString isOpenInFormatSpec ifTrue: [
		^ PythonParser ___signal___: SyntaxError
			message: prefix , 'expecting ''}'', or format specs'
			in: source from: anFString openFieldAt to: anFString openFieldAt + 1].
	^ PythonParser ___signalLexical___: SyntaxError
		message: prefix , 'expecting ''}'''
		in: source from: anFString openFieldAt to: nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalOperandErrorBefore___: aTok [
	"Raise the error of its own that a name's operand holds, if it holds one.
	CPython's invalid_legacy_expression is ``a=NAME !'(' b=star_expressions''
	(Grammar/python.gram:1226), an alternative of every expression.  Its hint
	is for print and exec (___signalLegacyCallBefore___:), but it parses b
	after any name, with the error rules on, before it looks at the name.  So
	``foo a if x'' is ``expected 'else' after 'if' expression'' over ``a if
	x'' (#3474), and ``f(match a b)'' the missing comma between a and b
	(#3536).

	Where invalid_expression's first alternative opens at the name
	(___invalidExpressionOpensAt___:), it has already parsed the disjunction
	after the name with the rules off, and the parse is memoized: when that
	disjunction does not parse, its own errors are not raised (``x = foo a
	[b c]'' is plain invalid syntax, ``x = match a [b c]'' the comma).  A
	star, a lambda or a pass, break or continue opens no disjunction, so what
	follows it is parsed afresh: ``foo pass if a else b'', ``foo lambda (x):
	a''.

	The head is the one parseTernary recorded last, as for the missing comma.
	It may be more than the name after a soft keyword: ``match [1] a'' reads
	as a subscript first, and the operand is ``[1] a''.

	A string that opens the operand can hide the errors after it, as it can
	in any expression (___stringRuleHides___:)."

	| head index first fresh |
	head := expressionHead.
	head isEmpty ifTrue: [^ self].
	index := head first + 1.
	"Where the head ends is asked first: a single input puts its tokens back
	after a rewrite, and a head recorded in the longer list is past their end."
	(head last + 1 = (tokens indexOf: aTok) and: [(tokens at: head first) isName])
		ifFalse: [^ self].
	first := tokens at: index.
	(first isOp: '(') ifTrue: [^ self].
	fresh := (first isOp: '*') or: [(first isKeyword: 'lambda')
		or: [self ___isBareStatementKeyword___: first]].
	(fresh or: [self ___canStartExpression___: first]) ifFalse: [^ self].
	(fresh not and: [(self ___invalidExpressionOpensAt___: head first)
		and: [head size > 1 or: [
			(self ___endOfParseBy___: #parseDisjunction from: index withErrorRules: false) isNil]]])
				ifTrue: [^ self].
	(self ___stringRuleHides___: head first) ifTrue: [^ self].
	[self ___endOfLegacyArgumentFrom___: index] on: SyntaxError do: [:ex |
		(self ___stringRuleHidesError___: ex) ifFalse: [ex pass].
		ex return: nil]

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> ___signalParenthesizedWithItemsErrorFrom___: start [
	"Raise the error of the parenthesized with-items list from start, which
	___parenthesizedWithItemsWinFrom___:over: found is the one CPython
	reports: the list's own, met by parsing it again, or, where the list
	parses, invalid syntax at the token after it."

	position := start.
	self ___parseParenthesizedWithItems___.
	^ self ___invalidSyntaxAt___: self peek

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalPendingTabError___ [
	"The TabError the tokenizer noted, if it noted one: CPython's E_TABSPACE,
	on its line at offset 1 with an end_offset of 0."

	tabErrorPosition ifNil: [^ self].
	^ PythonParser ___signalLocated___: TabError
		message: 'inconsistent use of tabs and spaces in indentation'
		in: source
		at: tabErrorPosition
		endOffset: 0

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalPositionalArgumentFrom___: startIndex failedAt: failedIndex message: aMessage [
	"A positional argument after a keyword or ``**'', starting at token
	startIndex, whose expression failed with plain invalid syntax at token
	failedIndex.  CPython's second args (invalid_arguments ``a=args ','
	args'') takes the longest prefix that parses as the argument, and
	aMessage goes at the furthest token read: ``f(k=a, b +)'' is at the
	``)'', ``f(k=a, b(c +))'' at the first ``)''.

	With no such prefix, or one a ``:='' or ``='' follows, which that args
	refuses (``(assignment_expression | expression !':=') !'='''), the rule
	does not apply and the error is the first pass's: plain invalid syntax at
	the last token it read.  A walrus is an assignment_expression, so another
	``:='' after one is no refusal (``f(k=a, b := y := 2)'' is the positional
	argument, at the second ``:=''), but its NAME ':=' is a cut: one whose
	value fails has no prefix (``f(k=a, b :=)'').

	The first pass looked for a keyword argument there, NAME '=', so it read
	the argument's first token, and the next one after a NAME: ``f(k=a, b.c
	:= 1)'' is at the ``.'', ``f(k=a, (b) := 1)'' at the ``('' and ``f(k=a,
	not)'' at the ``not''."

	| last lastIndex next first walrus |
	first := tokens at: startIndex.
	walrus := first isName
		and: [startIndex < tokens size and: [(tokens at: startIndex + 1) isOp: ':=']].
	last := self ___endOfLongestRunFrom___: startIndex before: failedIndex
		parsing: [self ___withWalrus___: #name do: [self parseExpression]].
	last isNil ifFalse: [
		lastIndex := tokens indexOf: last.
		next := tokens at: lastIndex + 1.
		(walrus
			ifTrue: [lastIndex > (startIndex + 1) and: [(next isOp: '=') not]]
			ifFalse: [((next isOp: ':=') or: [next isOp: '=']) not])
				ifTrue: [
					^ self ___syntaxErrorAtLastToken___: aMessage
						at: (tokens at: (failedIndex min: tokens size))]].
	^ self ___syntaxErrorAtLastToken___: 'invalid syntax'
		at: ((first isName and: [startIndex < tokens size])
			ifTrue: [tokens at: startIndex + 1]
			ifFalse: [first])

]

{ #category : 'Grail-target validation' }
PythonParser >> ___signalRuleErrorBefore___: aTok [
	"Raise the error of a rule of CPython's that looks at what follows an
	expression, when one applies with aTok right after it.  Answer self when
	none does."

	self ___signalBraceErrorBefore___: aTok.
	self ___signalStringInterruptionBefore___: aTok.
	self ___signalDictionaryErrorBefore___: aTok.
	self ___signalLegacyCallBefore___: aTok.
	self ___signalMissingCommaBefore___: aTok.
	self ___signalOperandErrorBefore___: aTok

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalRuleErrorOfExpressionAt___: anIndex [
	"Raise the error that one of CPython's rules gives the expression at
	anIndex, parsed with the error rules on, if one does.  The position is
	left as it was."

	| start |
	start := position.
	position := anIndex.
	[self parseExpression.
	 self ___signalRuleErrorBefore___: self peek]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			ex return: nil].
	position := start

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalStarredDictValue___: starTok [
	"After the ``*'' of a dictionary value: CPython's ``expression ':' a='*'
	bitwise_or'', an error from the star to where its tokenizer stands
	(RAISE_SYNTAX_ERROR_STARTING_FROM), after the token that ended the operand.
	The operand is the longest that parses, so the ``+'' of ``{a: *b +}'' was
	read on past; where none does, its own error stands."

	| start last |
	start := position.
	last := [self parseBitwiseOr. position] on: SyntaxError do: [:ex | | stop |
		stop := self ___tokenIndexOfError___: ex.
		((self ___messageOf___: ex) = 'invalid syntax' and: [stop > start
			and: [self ___expressionPrefixFrom___: start before: stop + 1]])
				ifFalse: [ex pass].
		ex return: stop].
	position := last min: tokens size.
	self ___noteRead___.
	^ PythonParser ___signal___: SyntaxError
		message: 'cannot use a starred expression in a dictionary value'
		in: source
		from: starTok position
		upToTheEndOf: (tokens at: position) endPosition

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalStarredExpressionErrorFrom___: start [
	"Raise the error CPython names in the starred expression whose operand
	starts at start (___readStarredExpressionFrom___:), if there is one.
	Plain invalid syntax is the caller's to place."

	| named |
	self ___errorRulesAreOff___ ifTrue: [^ self].
	named := nil.
	self ___lookAheadAt___: start do: [
		[self ___readStarredExpressionFrom___: start] on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [named := ex].
			ex return: nil]].
	named isNil ifFalse: [self ___resignalInvalidSyntax___: named as: (self ___messageOf___: named)]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalStarredTrailerErrorFrom___: start [
	"Raise the error in the starred item of a subscript or a call whose
	operand starts at start, as ___signalStarredExpressionErrorFrom___:
	does.  Not when CPython read the subscript or call with the error rules off
	(___trailerWasReadWithRulesOff___)."

	self ___trailerWasReadWithRulesOff___ ifTrue: [^ self].
	self ___signalStarredExpressionErrorFrom___: start

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalStatementBeforeIfAt___: anIndex [
	"CPython's invalid_expression, for a pass, break or continue at anIndex
	where an expression was due: ``a=(pass_stmt|break_stmt|continue_stmt)
	'if' b=disjunction 'else' c=simple_stmt'' is ``expected expression before
	'if', but statement is given''.

	The rule parses the condition and the statement with the error rules on,
	so an error of theirs is the one raised: ``pass if a else f(b c)'' is the
	missing comma.  With no statement there, ``pass if a else +'', nothing is
	raised here, and the caller's plain invalid syntax stands (#3735).  Of the
	statement a prefix is enough, as for any rule (``b = c d'')."

	| named applies start |
	((self ___stringRuleHides___: anIndex) or: [self ___errorRulesAreOff___]) ifTrue: [^ self].
	(self ___readsToTheEndAt___: anIndex + 1) ifTrue: [^ self].
	((tokens at: anIndex + 1) isKeyword: 'if') ifFalse: [^ self].
	applies := self ___lookAheadAt___: anIndex + 2 do: [
		[self parseDisjunction.
		(self matchKeyword: 'else') and: [
			start := position.
			(self ___isBareStatementKeyword___: self peek)
				ifTrue: [self ___signalStatementBeforeIfAt___: position].
			self ___readsPrefixOfStatementFrom___: start]]
				on: SyntaxError do: [:ex |
					(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [named := ex].
					ex return: false]].
	named isNil ifFalse: [
		^ self ___resignalInvalidSyntax___: named as: (self ___messageOf___: named)].
	applies ifTrue: [
		^ self ___syntaxError___: 'expected expression before ''if'', but statement is given'
			at: (tokens at: anIndex)]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalStringInterruptionAfter___: anIndex [
	"The rule of ___signalStringInterruptionBefore___:, for the token at
	anIndex, which starts an expression.  Answer self, with the parse where it
	was, when that token is not a string or the rule does not apply.  A bytes
	literal is a STRING token too; an f-string is not.  The range runs from
	the first expression's NODE to the last one's, and a group makes no node:
	in ``'a' (x) 'a''' it is the ``x''."

	| index aTok first last node start head headNode named starts interrupted isLiteral |
	isLiteral := [:tok | tok isString or: [tok isBytes]].
	index := anIndex + 1.
	index > tokens size ifTrue: [^ self].
	aTok := tokens at: index.
	(isLiteral value: (tokens at: anIndex)) ifFalse: [^ self].
	((isLiteral value: aTok) or: [(self ___canStartExpression___: aTok) not]) ifTrue: [^ self].
	(self ___stringRuleHides___: anIndex) ifTrue: [^ self].
	start := position.
	head := expressionHead.
	headNode := expressionHeadNode.
	named := expressionHeadNamed.
	starts := expressionStarts.
	position := index.
	interrupted := [[
		"What is between the strings is read with the error rules off."
		expressionStarts := OrderedCollection new.
		[
			node := self parseExpression.
			((node isKindOf: AbstractLocationNode)
				and: [node position notNil and: [node endPosition notNil]])
					ifTrue: [last := node]
					ifFalse: [last := self lastToken].
			first isNil ifTrue: [first := last == node ifTrue: [node] ifFalse: [aTok]].
			self peek notNil and: [(isLiteral value: self peek) not
				and: [self ___canStartExpression___: self peek]]
		] whileTrue.
		self peek notNil and: [isLiteral value: self peek]
	] on: SyntaxError do: [:ex |
		(self ___isDictionaryError___: ex) ifTrue: [ex pass].
		ex return: false]] ensure: [expressionStarts := starts].
	interrupted ifTrue: [
		^ self ___syntaxError___: 'invalid syntax. Is this intended to be part of the string?'
			from: first to: last].
	position := start.
	expressionHead := head.
	expressionHeadNode := headNode.
	expressionHeadNamed := named

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalStringInterruptionBefore___: aTok [
	"CPython's invalid_expression, first alternative: a string literal, then
	one or more expressions that are not strings, then another string -- the
	inner quotes of ``""The interesting object ""The important object"" is
	very important""'' ended the literal early.  It is ``invalid syntax. Is
	this intended to be part of the string?'', over the expressions between.

	aTok is where the parse stopped, directly after the first string.  That
	string must be a single literal starting an expression: after another
	string it is an implicit concatenation, after an operator an operand.  Or
	aTok is where it stopped after a longer expression that opens with the
	string: ``'a' (x) 'a''' is a call to Grail's parse, but the rule reads the
	``(x)'' as a group (#3604).  A
	string in a case's patterns is a literal pattern, which no expression rule
	reads (___inCasePattern___:): ``case ['a' y 'b']:'' is plain invalid
	syntax.
	Answer self when the rule does not apply, with the parse where it was: the
	expressions this tries record a head and move the position, and the
	missing-comma rule that runs next reads both (``f(""x"" y)'' is a missing
	comma)."

	| index before |
	index := tokens indexOf: aTok.
	index <= 1 ifTrue: [^ self].
	(self ___inCasePattern___: index - 1) ifTrue: [^ self].
	(expressionHead notEmpty and: [expressionHead last + 1 = index]) ifTrue: [
		^ self ___signalStringInterruptionAfter___: expressionHead first].
	before := index > 2 ifTrue: [tokens at: index - 2] ifFalse: [nil].
	(before isNil or: [(#(#NEWLINE #INDENT #DEDENT) includes: before type)
		or: [before type == #OP
			and: [#('(' '[' '{' ',' '=' ':' ';') includes: before value]]])
		ifFalse: [^ self].
	self ___signalStringInterruptionAfter___: index - 1

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___signalSubscriptComprehensionErrorFrom___: anIndex [
	"Raise the error of a comprehension's clauses after the items of the
	subscript that opens at anIndex, ``a[b, c for x in y]'', if a rule of
	CPython's has one.  With the error rules on, its primary tries a call with
	a generator expression after every primary, and invalid_comprehension
	takes a ``['' to open one, as it does a ``{''
	(___signalBraceErrorBefore___:).  So the subscript is told that the target
	needs parentheses, as a list is, or an error in the clauses is raised
	(#3270).  Plain invalid syntax is left for the caller, which places it at
	the ``for''."

	| named |
	self ___atComprehensionClause___ ifFalse: [^ self].
	(self ___errorRulesAreOff___ or: [self ___trailerWasReadWithRulesOff___]) ifTrue: [^ self].
	named := nil.
	self ___lookAheadAt___: anIndex do: [
		[self ___withWalrus___: true do: [self ___readInvalidComprehension___]]
			on: SyntaxError do: [:ex |
				(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [named := ex].
				ex return: nil]].
	named isNil ifFalse: [self ___resignalInvalidSyntax___: named as: (self ___messageOf___: named)]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalSyntaxError___: aMessage from: startTok to: endTok [
	"Raise a SyntaxError that SPANS a range of source, not just a point.

	The boundary handler in ``parse:'' fills in a location for any error that
	lacks one, but it can only report where the parser was LOOKING -- one
	position, and by then usually past the construct that was wrong.  An error
	about a whole construct wants the construct's extent: CPython underlines all
	of ``y for y in range(30)'' for an unparenthesized generator expression, and
	the boundary would have drawn a single caret somewhere after it.  So a site
	that knows its own span says so, and the boundary leaves it alone (it fills
	only an ABSENT lineno).

	``endTok'' is INCLUSIVE -- the last token of the construct -- and its width is
	added, because CPython's end_offset points one PAST the last character."

	| startPos loc offset endPos endOffset locTuple |
	startPos := startTok isNil ifTrue: [nil] ifFalse: [startTok position].
	loc := PythonParser ___sourceLocationIn___: source at: startPos.
	"No usable position: fall back to the plain signal and let the boundary try."
	loc isNil ifTrue: [^ SyntaxError signal: aMessage].
	offset := loc @env0:at: 2.
	endPos := (endTok isNil or: [endTok position isNil])
		ifTrue: [nil]
		ifFalse: [endTok position
			+ (endTok value isNil ifTrue: [1] ifFalse: [endTok value size])].
	endOffset := endPos isNil
		ifTrue: [offset + 1]
		ifFalse: [offset + (endPos - startPos)].
	locTuple := Array @env0:new: 6.
	locTuple @env0:at: 1 put: '<string>'.
	locTuple @env0:at: 2 put: (loc @env0:at: 1).
	locTuple @env0:at: 3 put: offset.
	locTuple @env0:at: 4 put: (loc @env0:at: 3).
	locTuple @env0:at: 5 put: (loc @env0:at: 1).
	locTuple @env0:at: 6 put: endOffset.
	^ SyntaxError @env1:___signalNew___:
		(Array @env0:with: aMessage with: (tuple @env0:withAll: locTuple))
		kw: nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalTokenizerError___ [
	"Raise the tokenizer's error that source: put off, if there is one, by
	reading the source again.  The error has no tokens of this parse."

	tokenizerError isNil ifTrue: [^ self].
	sourceTokens := nil.
	unclosedBrackets := nil.
	self ___newTokenizer___ tokenize

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalTryWithoutHandler___ [
	"``expected 'except' or 'finally' block'', where CPython puts it.  Its
	invalid_try_stmt raises the error with RAISE_SYNTAX_ERROR once the
	lookahead !('except' | 'finally') has read the token after the try's body,
	so the error is at that token, the last one read (Parser/pegen_errors.c,
	_PyPegen_raise_error):

	- an ordinary token is the error's span: ``try:\n  pass\nx = 1\n'' is
	  (3, 1, 3, 2), the ``x'', and an ``else'' or a second ``try'' is the
	  same.  Blank and comment lines between are not tokens.
	- a DEDENT, where the try ends the block around it too, has no column
	  (___signal___:message:atDedent:): ``def f():\n  try:\n    pass\nx = 1\n''
	  is (4, 0, 4, -1).
	- at the end of the input, a DEDENT there or the ENDMARKER, it is after
	  the last character of the last line read, a blank or comment line
	  included: ``try:\n  pass\n'' is (2, 7, 2, -1), ``try:\n  pass\n\n''
	  (3, 1, 3, -1) and ``try:\n  pass  # c\n'' (2, 12, 2, -1).

	Grail walked back to the newline ending the body whatever followed it,
	which is right only where the input ends on the body's last line (#3231)."

	| message next |
	message := 'expected ''except'' or ''finally'' block'.
	self skipNewlines.
	next := self peek.
	(next isNil
		or: [next type == #ENDMARKER
		or: [next type == #DEDENT and: [next position isNil or: [next position > source size]]]])
			ifTrue: [
				^ self ___signalAtEndOfInput___: SyntaxError
					message: message
					offset: self ___endOfInputColumn___ endOffset: -1].
	next type == #DEDENT ifTrue: [^ self ___signal___: SyntaxError message: message atDedent: next].
	^ self ___syntaxError___: message at: next

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalTypeAliasHintBefore___: aSyntaxError [
	"The parse failed with aSyntaxError.  Raise instead what CPython has for an
	earlier ``type A[T = int] = T'', a valid one: once a parse fails it parses
	the source again with the error rules on, and there reads the statement as
	the name ``type'' and the subscript ``A[T = int]'', which is ``Maybe you
	meant '==' or ':=' instead of '='?'' (#3579).  ___signalLegacyOperandBefore___:
	is the same for a print."

	| limit |
	(sourceTokens isNil or: [self ___isRaisedWithoutErrorRules___: aSyntaxError]) ifTrue: [^ self].
	((self ___tabErrorPrecedes___: aSyntaxError)
		or: [self ___numberRefusalPrecedes___: aSyntaxError]) ifTrue: [^ self].
	1 to: sourceTokens size - 3 do: [:k |
		(self ___opensGenericAliasAt___: k) ifTrue: [
			limit isNil ifTrue: [
				limit := self ___positionReadBefore___: aSyntaxError.
				limit isNil ifTrue: [^ self]].
			(sourceTokens at: k + 2) position >= limit ifTrue: [^ self].
			[self ___lookAheadAt___: k + 1 do: [
				tokens := sourceTokens.
				openExpressions := OrderedCollection new.
				expressionStarts := nil.
				memoizedStarts := nil.
				memoizedOperand := nil.
				walrusRefusalReads := nil.
				self parseStarExpressions]]
					on: SyntaxError do: [:ex |
						(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [
							^ self ___resignalInvalidSyntax___: ex as: (self ___messageOf___: ex)].
						ex return: nil]]]

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___signalTypeParamError___: anError at: lb [
	"anError, raised by the type parameter list whose ``['' is token lb or by a
	generic alias's value, as CPython's parser reports it.

	Where a def's list does not parse, the rule asks for the ``('' that should
	follow the name, so plain ``invalid syntax'' is ``expected '(''' at the
	``[''.  ``type X[...]'' is read as an expression first, a legacy statement
	of the print kind, so an error X[...] has as a subscript comes before
	anError: ``type X[T U] = int'' is ``Perhaps you forgot a comma?''."

	| head |
	head := tokens at: lb - 2.
	((head isKeyword: 'def') and: [(self ___messageOf___: anError) = 'invalid syntax']) ifTrue: [
		^ self ___syntaxError___: 'expected ''(''' at: (tokens at: lb)].
	((head isKeyword: 'def') or: [head isKeyword: 'class']) ifFalse: [
		[self ___lookAheadAt___: lb - 1 do: [self parseStarExpressions]]
			on: SyntaxError
			do: [:ex |
				(self ___messageOf___: ex) = 'invalid syntax'
					ifTrue: [ex return: nil]
					ifFalse: [ex pass]]].
	^ anError pass

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalUnclosedBracket___ [
	"The error for the innermost bracket the source leaves open
	(unclosedBrackets).  It stands in place of a number refused on the way
	(numberRefusal) as well: CPython reads on to the end after that error too."

	numberRefusal := nil.
	^ PythonParser ___signalUnclosedBracket___: (unclosedBrackets last at: 1)
		in: source
		at: (unclosedBrackets last at: 2)

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalUnexpectedUnindentAt___: aDedent [
	"CPython's error for a parse that fails at a DEDENT: an IndentationError,
	``unexpected unindent'' (Parser/pegen_errors.c, _Pypegen_set_syntax_error),
	as a parse that fails at an INDENT is ``unexpected indent'', and placed
	as any error at a DEDENT is (___signal___:message:atDedent:).  Grail said
	``invalid syntax'', on the line after the last one when the input ended
	there."

	^ self ___signal___: IndentationError message: 'unexpected unindent' atDedent: aDedent

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalUnpackingAfterKeywordsFrom___: commaTok in: openTok readTo: anIndex [
	"Raise invalid_arguments' error for a ``*'' after a ``**'', from the comma
	before it to where CPython's tokenizer stands, after the last token read
	(RAISE_SYNTAX_ERROR_STARTING_FROM).

	That is the token at anIndex, or one past it that invalid_legacy_expression
	has read: after every name in the arguments so far it tries the rest as the
	operand of a ``print'', and ``+ 1, c'' after the ``b'' of ``*b + 1, c'' is
	one.  Where that does not parse, the token it failed at was read too: the
	``)'' of ``f(**k, *b + 1, c +)'', the comma of ``f(**k, *b not, c)''
	(#3949).  An error in there is the one raised: ``f(**k, *b + 1, c d)'' is
	the missing comma."

	| last furthest |
	last := anIndex.
	furthest := furthestRead.
	(tokens indexOf: openTok) + 1 to: anIndex - 1 do: [:k | | next end |
		next := tokens at: k + 1.
		((tokens at: k) isName and: [(next isKeyword: 'not')
			or: [#('+' '-' '*' '[') anySatisfy: [:op | next isOp: op]]]) ifTrue: [
				furthestRead := 0.
				end := self ___lookAheadAt___: k + 1 do: [
					self ___noteReads___.
					self ___endOfLegacyArgumentFrom___: k + 1].
				last := last max: furthestRead.
				end isNil ifFalse: [last := last max: (tokens indexOf: end) + 1]]].
	furthestRead := furthest max: (last min: tokens size).
	^ PythonParser ___signal___: SyntaxError
		message: 'iterable argument unpacking follows keyword argument unpacking'
		in: source
		from: commaTok position
		upToTheEndOf: (tokens at: (last min: tokens size)) endPosition

]

{ #category : 'Grail-parsing' }
PythonParser >> ___signalUnpackingAfterKeywordsFrom___: commaTok in: openTok star: anIndex [
	"The operand of the ``*'' at token anIndex, which follows a ``**'', has been
	parsed.  Read the rest of the starred list that invalid_arguments has there,
	``a=',' ','.(starred_expression !'=')+'', and raise its error.  An error
	inside one of its items is raised instead.  The list ends at the first
	argument that is not starred, whose first token has been read (#3497)."

	| star failed |
	star := anIndex.
	[((self atOp: ',') or: [self atOp: ')']) ifFalse: [
		self ___signalStarredTrailerErrorFrom___: star + 1].
	self atOp: ','] whileTrue: [
		self advance.
		star := position.
		(self atOp: '*') ifFalse: [
			^ self ___signalUnpackingAfterKeywordsFrom___: commaTok in: openTok readTo: star].
		self advance.
		[self ___invalidStarExpressionIn___: [
			self ___withWalrus___: false do: [self parseExpression]]]
				on: SyntaxError do: [:ex |
					(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
					failed := self ___tokenIndexOfError___: ex.
					ex return: nil].
		failed isNil ifFalse: [
			^ self ___signalUnpackingAfterKeywordsFrom___: commaTok in: openTok readTo: failed]].
	^ self ___signalUnpackingAfterKeywordsFrom___: commaTok in: openTok readTo: position

]

{ #category : 'Grail-parsing' }
PythonParser >> ___singleInput___: aBoolean [
	"Parse by CPython's interactive rule rather than as a module (PythonParser
	class >> parse:evalInput:)."

	singleInput := aBoolean

]

{ #category : 'Grail-parsing' }
PythonParser >> ___source___ [

	^ source

]

{ #category : 'Grail-parsing' }
PythonParser >> ___sourceText___: aString [
	"The text this parser locates its errors in, for a parse of one token cut
	from it rather than of all of it (___fstringSpecExprFor:at:)."

	source := aString

]

{ #category : 'Grail-parsing' }
PythonParser >> ___sourceTokens___ [

	^ sourceTokens

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___specFieldStartFor: anFString field: aFieldStart at: aBraceIndex specSize: aSpecSize [
	"The anchor of a field nested in a format spec, whose brace is at
	aBraceIndex of anFString's value and whose spec so far is aSpecSize long:
	{ its text's index in the spec. its source offset. its line }, the shape
	PythonToken >> fieldStarts holds -- or nil when the enclosing field has no
	anchor of its own.  The spec's text may be shorter than the source before
	it (its escapes are decoded), but a field's text is verbatim, so one anchor
	per field is enough."

	| anchor sourceOffset location |
	anchor := anFString fieldStarts ifNil: [nil] ifNotNil: [:fs |
		fs detect: [:a | (a at: 1) = aFieldStart] ifNone: [nil]].
	anchor isNil ifTrue: [^ nil].
	sourceOffset := (anchor at: 2) - (anchor at: 1) + aBraceIndex + 1.
	location := PythonParser ___sourceLocationIn___: source at: sourceOffset.
	location isNil ifTrue: [^ nil].
	^ { aSpecSize + 2. sourceOffset. location at: 1 }

]

{ #category : 'Grail-parsing' }
PythonParser >> ___specSetsIn___: aText from: aStart [
	"Where the run of nested fields that opens a format spec at aStart ends in
	aText.  nil: no field opens it (``{{'' is a brace).  0: one of them has a
	conversion, a spec or a debug ``='' of its own, so it is no set display and
	the lambda has no body."

	| i size depth quote ch |
	size := aText size.
	i := aStart.
	[i < size and: [(aText at: i) == ${ and: [(aText at: i + 1) ~~ ${]]] whileTrue: [
		depth := 1.
		i := i + 1.
		[depth > 0] whileTrue: [
			i > size ifTrue: [^ 0].
			ch := aText at: i.
			(ch == $' or: [ch == $"]) ifTrue: [
				quote := ch.
				i := i + 1.
				[i <= size and: [(aText at: i) ~~ quote]] whileTrue: [i := i + 1]].
			(ch == $( or: [ch == $[ or: [ch == ${]]) ifTrue: [depth := depth + 1].
			(ch == $) or: [ch == $] or: [ch == $}]]) ifTrue: [depth := depth - 1].
			(depth = 1 and: [ch == $: or: [(ch == $! and: [i < size and: [(aText at: i + 1) ~~ $=]])
				or: [ch == $= and: [i < size and: [(aText at: i + 1) == $}
					and: [('=!<>' includes: (aText at: i - 1)) not]]]]]]) ifTrue: [^ 0].
			i := i + 1]].
	^ i = aStart ifTrue: [nil] ifFalse: [i - 1]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___starExpressionErrorAt___: start [
	"The error CPython reports for the operand at token start of a ``*'', which
	has failed with plain invalid syntax: {class. message. location}, or nil when
	that is the one (___invalidStarExpressionIn___:).

	Found once for each operand, and for each end of the input it is read up to
	(___endOfLongestRunFrom___:before:parsing: cuts the tokens short).  The
	operand can hold another ``*'', whose own operand is read again each time
	this one is, so without the record the time grew by five with each level of
	``f(*f(*f(* ...''  (#3759).  CPython memoizes each expression it parses."

	| known state error |
	starErrors isNil ifTrue: [starErrors := IdentityKeyValueDictionary new].
	known := starErrors at: (tokens at: start) otherwise: nil.
	known isNil ifTrue: [
		known := OrderedCollection new.
		starErrors at: (tokens at: start) put: known].
	state := { tokens size. expressionStarts. walrusRefusalReads. memoizedStarts. memoizedOperand.
		openExpressions size }.
	known do: [:each |
		((1 to: state size) allSatisfy: [:k | ((each at: 1) at: k) == (state at: k)]) ifTrue: [
			position := each at: 3.
			^ each at: 2]].
	error := [self ___readStarExpressionErrorAt___: start]
		on: SyntaxError do: [:ex | ex return: (self ___errorRecordOf___: ex)].
	known add: { state. error. position }.
	^ error

]

{ #category : 'Grail-parsing' }
PythonParser >> ___starredOperandReadsToTheEndBefore___: anIndex [
	"Would CPython's error pass read to the end of the input from the token at
	anIndex, where a parse failed right after a starred operand?  Where its
	grammar takes ``*'' and an expression (starred_expression: a call's
	arguments, a subscript, and through invalid_comprehension the first item
	of any display), or a call's ``**'' and one (kwargs), it parses that
	operand with the error rules on, so the expression beside it as well
	(``[*a f('', ``f(1, *a g(''), and the rest of an expression the item
	begins (``[*a or b f('', ``[*a if b {'').  After the first item it parses
	a comprehension's clauses too (``[*a for b in (pass'').  The other items of a display
	take ``*'' and a bitwise_or, which reads no further (``[1, *a f('')."

	| depth index star opener tok end |
	depth := 0.
	index := anIndex - 1.
	[star isNil] whileTrue: [
		index < 2 ifTrue: [^ false].
		tok := tokens at: index.
		(#(')' ']' '}') anySatisfy: [:k | tok isOp: k]) ifTrue: [depth := depth + 1].
		(#('(' '[' '{') anySatisfy: [:k | tok isOp: k]) ifTrue: [
			depth = 0 ifTrue: [^ false].
			depth := depth - 1].
		(depth = 0 and: [(tok isOp: ',') or: [tok type == #NEWLINE]]) ifTrue: [^ false].
		(depth = 0 and: [((tok isOp: '*') or: [tok isOp: '**'])
			and: [(self ___endsExpression___: (tokens at: index - 1)) not]])
				ifTrue: [star := index].
		index := index - 1].
	tok := tokens at: star - 1.
	((tok isOp: ',') or: [#('(' '[' '{') anySatisfy: [:k | tok isOp: k]])
		ifFalse: [^ false].
	opener := self ___innermostOpenerAt___: star - 1.
	opener isNil ifTrue: [^ false].
	tok := tokens at: opener.
	(self ___bracketOpensNameList___: opener) ifTrue: [^ false].
	((opener = (star - 1) and: [(tokens at: star) isOp: '*'])
		or: [opener > 1
			and: [(self ___endsExpression___: (tokens at: opener - 1))
			and: [(tok isOp: '(')
				or: [(tok isOp: '[') and: [(tokens at: star) isOp: '*']]]]])
					ifFalse: [^ false].
	end := self ___endOfExpressionFrom___: star + 1.
	(end notNil and: [end < anIndex]) ifTrue: [^ false].
	(self ___readsToTheEndFrom___: star + 1 withErrorRules: true) ifTrue: [^ true].
	^ opener = (star - 1) and: [self ___invalidComprehensionReadsToTheEndFrom___: opener]

]

{ #category : 'Grail-parsing - match' }
PythonParser >> ___starSubjectOpensMatchAt___: anIndex [
	"Whether the line whose match subject starts with the star at anIndex is
	a match statement.  CPython's subject_expr takes a star only as
	star_named_expression's ``'*' bitwise_or'' with a comma after it:

	    subject_expr: star_named_expression ',' star_named_expressions?
	                | named_expression

	With no comma there, match_stmt fails and the line is read again as an
	expression statement, in which ``match'' is a name and the star
	multiplies: ``match *a:'' is invalid syntax at the colon, where that
	statement fails, not at the star (#3295)."

	| stop |
	stop := self ___endOfParseBy___: #parseBitwiseOr from: anIndex + 1 withErrorRules: false.
	^ stop notNil and: [stop <= tokens size and: [(tokens at: stop) isOp: ',']]

]

{ #category : 'Grail-initialization' }
PythonParser >> ___startParse___ [
	"Stand before the first token, with no scope but the module's."

	furthestRead := 0.
	typeCommentCursor := 1.
	position := 1.
	walrusAllowed := false.
	variableStack := Array new.
	variableStack add: IdentitySet new.
	writeStack := Array new.
	writeStack add: IdentitySet new.
	blockingStack := Array new.
	blockingStack add: false.
	nonlocalStack := Array new.
	nonlocalStack add: IdentitySet new.
	globalStack := Array new.
	globalStack add: IdentitySet new.
	readStack := Array new.
	readStack add: IdentitySet new.
	childFreeStack := Array new.
	childFreeStack add: IdentitySet new.
	underscoreScopeStack := OrderedCollection new.
	classNesting := 0.
	mangleClassStack := OrderedCollection new.
	inCompTarget := false.
	futureImports := OrderedCollection new.
	hasDeclarations := false.
	expressionHead := 1 to: 0.
	expressionHeadNode := nil.
	openExpressions := OrderedCollection new.
	specFieldStarts := IdentityKeyValueDictionary new.

]

{ #category : 'Grail-parsing' }
PythonParser >> ___startsReadFrom___: anIndex sideBySide: aBoolean [
	"Where the expressions start that CPython reads from the token at anIndex
	with its error rules off (expression_without_invalid), and so memoizes:
	one expression, or with aBoolean as many side by side as parse, up to a
	string, as invalid_expression's string rule reads after its first string.
	What the last one reads before it fails counts.  The reading is replayed
	only on the way to an error, and how far it reads is not kept."

	| starts furthest |
	starts := OrderedCollection new.
	furthest := furthestRead.
	self ___lookAheadAt___: anIndex do: [
		expressionStarts := starts.
		walrusRefusalReads := false.
		[[(self ___canStartExpression___: self peek)
			and: [aBoolean
				ifTrue: [(self peek isString or: [self peek isBytes]) not]
				ifFalse: [position = anIndex]]]
				whileTrue: [self ___withWalrus___: #leave do: [self parseExpression]]]
			on: SyntaxError, Error do: [:ex | ex return: nil]].
	furthestRead := furthest.
	^ starts

]

{ #category : 'Grail-target validation' }
PythonParser >> ___startsWithExcludedAtom___: aNode [
	"CPython's ``!(list|tuple|genexp|'True'|'None'|'False')'' lookahead: does
	the source at aNode begin with one of those?  Not when aNode is in
	parentheses of its own, which make it a group: ``(True) = 1'' (#3977)."

	| index |
	index := self ___tokenIndexAt___: aNode position.
	(self ___isParenthesized___: aNode) ifTrue: [^ false].
	^ index > 0 and: [self ___startsWithExcludedAtomAt___: index]

]

{ #category : 'Grail-target validation' }
PythonParser >> ___startsWithExcludedAtomAt___: i [
	"___startsWithExcludedAtom___:, for the expression that begins with the
	token at i."

	| tok close |
	tok := tokens at: i.
	((tok isKeyword: 'None') or: [(tok isKeyword: 'True') or: [tok isKeyword: 'False']])
		ifTrue: [^ true].
	((tok isOp: '(') or: [tok isOp: '[']) ifFalse: [^ false].
	close := self ___indexOfClose___: i.
	close isNil ifTrue: [^ false].
	(tok isOp: '[') ifTrue: [
		"a list display, not a list comprehension"
		^ ((i + 1 to: close - 1) anySatisfy: [:k | (tokens at: k) isKeyword: 'for']) not].
	"a tuple, the empty one too, or a generator expression, not a plain group"
	^ close = (i + 1) or: [(self ___segmentsFrom: i + 1 to: close - 1) size > 1
		or: [((tokens at: close - 1) isOp: ',')
		or: [(i + 1 to: close - 1) anySatisfy: [:k | (tokens at: k) isKeyword: 'for']]]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___statementAt___: anIndex reaches: aPosition [
	"Does the statement of the token at anIndex go on to source index
	aPosition?"

	| tok |
	anIndex to: tokens size do: [:index |
		tok := tokens at: index.
		(tok isEndMarker or: [tok position notNil and: [tok position >= aPosition]]) ifTrue: [^ true].
		(tok type == #NEWLINE or: [tok isOp: ';']) ifTrue: [^ false]].
	^ true

]

{ #category : 'Grail-parsing' }
PythonParser >> ___statementBeforeIfReadsToTheEndFrom___: anIndex [
	"Does CPython's error pass read to the end of the input from the pass,
	break or continue at anIndex, where it parses an expression?  The last
	alternative of invalid_expression (Grammar/python.gram) parses that
	statement, then reads on for ``if'', a disjunction, ``else'' and a simple
	statement, to say ``expected expression before 'if', but statement is
	given''.  So ``a[pass'', ``a[pass if b'' and ``a[pass if b else c'' are
	the bracket, and ``a[pass x'' invalid syntax.  The simple statement is
	read as an expression, or as the bare statement it may be again."

	| next stop |
	next := anIndex + 1.
	(self ___readsToTheEndAt___: next) ifTrue: [^ true].
	((tokens at: next) isKeyword: 'if') ifFalse: [^ false].
	(self ___readsToTheEndAt___: next + 1) ifTrue: [^ true].
	stop := self ___endOfParseBy___: #parseDisjunction from: next + 1 withErrorRules: true.
	furthestRead >= tokens size ifTrue: [^ true].
	(stop notNil and: [(tokens at: stop) isKeyword: 'else']) ifFalse: [^ false].
	(self ___readsToTheEndAt___: stop + 1) ifTrue: [^ true].
	(self ___isBareStatementKeyword___: (tokens at: stop + 1))
		ifTrue: [^ self ___readsToTheEndAt___: stop + 2].
	^ self ___readsToTheEndFrom___: stop + 1 withErrorRules: true

]

{ #category : 'Grail-parsing' }
PythonParser >> ___statementReadsToTheEndAt___: anIndex [
	"Is the token at anIndex a pass, break or continue where CPython's error
	pass parses an expression (___expressionIsDueAt___:), so that
	invalid_expression reads on after it to the end of the input
	(___statementBeforeIfReadsToTheEndFrom___:)?  ``f(1, pass'' and ``{a:
	pass'' are the bracket; ``(a + pass'' and ``def f(a, pass'' invalid
	syntax."

	^ anIndex <= tokens size
		and: [(self ___isBareStatementKeyword___: (tokens at: anIndex))
		and: [(self ___expressionIsDueAt___: anIndex)
		and: [self ___statementBeforeIfReadsToTheEndFrom___: anIndex]]]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___stringKindOf___: aToken [
	"CPython's Constant.kind for a string literal: 'u' when its token is
	written with a LOWERCASE u prefix, else None
	(_PyPegen_constant_from_string, Parser/action_helpers.c, which tests the
	token's first character, so U'a' has none).  A run of adjacent literals
	takes its FIRST literal's kind (_build_concatenated_unicode): u'a' 'b' is
	'u', 'a' u'b' is not.  Grail set None for every string, so ast.dump of
	u'a' lost the kind and PEP 563 stored ``x: u'a''' as ``'a''' where
	CPython stores ``u'a''' (test_future_stmt's test_annotations)."

	| at |
	at := aToken position.
	(source isNil or: [at isNil or: [at < 1 or: [at > source size]]]) ifTrue: [^ nil].
	^ (source at: at) == $u ifTrue: ['u'] ifFalse: [nil]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___stringRuleHides___: anIndex [
	"Does CPython say nothing of an error in the expression that starts at
	the token at anIndex, because a string before it opens an expression
	still being parsed?

	invalid_expression tries ``STRING (!STRING expression_without_invalid)+
	STRING'' first (Grammar/python.gram:1243).  It reads what follows the
	string with the error rules off, and the parser memoizes each expression
	it reads on the way.  The second pass gets those back from the memo, so
	invalid_expression and invalid_legacy_expression never run at them.  In
	``f('s' [b c])'' the ``[b c]'' is read as a list, and ``b'' with it: the
	error is plain invalid syntax, not the missing comma.  In ``f('s' [1:b
	c])'' that list ends at the ``:'', so the comma after ``b'' is named
	(#3604).

	The string must open an ``expression'', which openExpressions holds.  An
	operand hides nothing: ``x + 's' [b c]'' is the missing comma.  Nor does
	a string that CPython has already read as a target, with the error rules
	on (___targetsReadFirst___:to:): ``x = 's' [b c]'' is the comma too.

	While that reading is replayed the rules are off, so every error is
	hidden.  And the operand of a name has been read with the rules off as
	well, whatever it opens with (memoizedStarts,
	___endOfLegacyArgumentFrom___:)."

	expressionStarts isNil ifFalse: [^ true].
	(memoizedStarts notNil and: [memoizedStarts includes: anIndex]) ifTrue: [^ true].
	^ openExpressions anySatisfy: [:start |
		start < anIndex
			and: [((tokens at: start) isString or: [(tokens at: start) isBytes])
			and: [((self ___startsReadFrom___: start + 1 sideBySide: true) includes: anIndex)
			and: [(self ___targetsReadFirst___: start to: anIndex) not]]]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___stringRuleHidesError___: anError [
	"Does CPython say nothing of anError, which any of its error rules may
	raise, because the string rule memoized an expression around it
	(___stringRuleHides___:)?  Asked while the error is being signaled, with
	the expressions around it still in openExpressions.

	invalid_expression does not run at a memoized expression, but one that
	is a group, a tuple or a list is read again: invalid_named_expression
	looks for one there before it takes the memo.  So ``foo 's' [(x = 1)]''
	raises the error in the group, and ``foo 's' [-(x = 1)]'' and ``foo 's'
	[f(b.c = 1)]'' do not.  A dictionary's missing value is raised even with
	the error rules off."

	(self ___isDictionaryError___: anError) ifTrue: [^ false].
	^ openExpressions anySatisfy: [:start | | depth |
		(self ___stringRuleHides___: start) and: [
			depth := 0.
			(((tokens at: start) isOp: '(') or: [(tokens at: start) isOp: '['])
				ifTrue: [
					start to: ((position - 1) min: tokens size) do: [:index |
						(index = start or: [depth > 0]) ifTrue: [
							depth := depth + (self ___bracketStepAt___: index)]]].
			depth <= 0]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___stringRuleReadsOperandOf___: head node: aNode [
	"Has CPython read the last operand of the expression whose tokens are
	head before it comes to it, because a string opens that expression and
	an operator that is also a sign follows?  The string rule reads what is
	after the string as an expression of its own, with the error rules off:
	the ``-a'' of ``'s' -a {b, for c}'' (___stringRuleHides___:)."

	| first next |
	first := tokens at: head first.
	(first isString or: [first isBytes]) ifFalse: [^ false].
	(aNode isKindOf: BinOpAst) ifFalse: [^ false].
	next := tokens at: head first + 1.
	^ #('-' '+') anySatisfy: [:each | next isOp: each]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___stringsMixBytesFrom___: aStartIndex to: anEndIndex [
	"Whether the string literals from aStartIndex to anEndIndex hold both bytes
	and something else."

	| strings |
	strings := (aStartIndex to: anEndIndex) collect: [:index | tokens at: index].
	^ (strings anySatisfy: [:each | each isBytes])
		and: [strings anySatisfy: [:each | each isBytes not]]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___subscriptAsListReadsToTheEndBefore___: anIndex [
	"Would CPython's error pass read to the end of the input from a subscript
	still open at the token at anIndex, read again as a list?  Where a
	subscript fails, invalid_expression's longest disjunction ends at the
	primary before its ``['', and the expression it parses beside that one
	(expression_without_invalid) is the subscript read as a list display,
	whose comprehension clauses read on (``x.a[b for'', ``1[b for'').  When
	the primary is a single name that an expression begins with,
	invalid_legacy_expression parses that list with the error rules on
	(``a[*b for'').  And after any primary, primary genexp tries
	invalid_comprehension from the ``['' (``x.a[b, c for'',
	___invalidComprehensionReadsToTheEndFrom___:).  Every subscript open
	there counts, innermost first; a class's type parameters are no
	subscript."

	| opener |
	opener := self ___innermostOpenerAt___: anIndex - 1.
	[opener notNil] whileTrue: [
		(((tokens at: opener) isOp: '[')
			and: [opener > 1
			and: [(self ___endsExpression___: (tokens at: opener - 1))
			and: [(self ___bracketOpensNameList___: opener) not]]]) ifTrue: [
				((self ___readsToTheEndFrom___: opener
					withErrorRules: (self ___beginsExpressionWithName___: opener - 1))
					or: [self ___invalidComprehensionReadsToTheEndFrom___: opener])
						ifTrue: [^ true]].
		opener := opener > 1
			ifTrue: [self ___innermostOpenerAt___: opener - 1]
			ifFalse: [nil]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___syntaxError___: aMessage at: aTok [
	"CPython's RAISE_SYNTAX_ERROR_KNOWN_LOCATION on a token: the whole token.
	Unless a type comment no rule took comes directly before it: CPython's
	parser met that TYPE_COMMENT first and stopped there
	(___refuseTypeCommentBefore___:)."

	self ___refuseTypeCommentBefore___: aTok.
	^ self ___raise___: SyntaxError message: aMessage at: aTok

]

{ #category : 'Grail-parsing' }
PythonParser >> ___syntaxError___: aMessage from: startTokOrNode to: endTokOrNode [
	"CPython's RAISE_SYNTAX_ERROR_KNOWN_RANGE: from the first character of
	the first token or node to one past the last character of the second."

	^ self ___raise___: SyntaxError message: aMessage
		from: startTokOrNode to: endTokOrNode

]

{ #category : 'Grail-parsing' }
PythonParser >> ___syntaxError___: aMessage node: aNode [
	"A compile-time error about one construct, located at its node."

	^ self ___syntaxError___: aMessage from: aNode to: aNode

]

{ #category : 'Grail-parsing' }
PythonParser >> ___syntaxErrorAtLastToken___: aMessage at: aTok [
	"CPython's RAISE_SYNTAX_ERROR (and _ON_NEXT_TOKEN) at aTok, the last
	token the parser read.  At a token of the source that is the whole token,
	as ___syntaxError___:at: has it.  At one the end of the input supplied, it
	is where the tokenizer stands, with end_offset -1: ``if x'' as single
	input is (1, 4, 'if x', 1, -1), where the newline of ``if x\n'' gives
	(1, 5, 'if x\n', 1, 6)."

	(self ___isEndOfInputToken___: aTok) ifTrue: [
		^ self ___signalAtEndOfInput___: SyntaxError message: aMessage
			offset: self ___endOfInputColumn___ endOffset: -1].
	^ self ___syntaxError___: aMessage at: aTok

]

{ #category : 'Grail-parsing' }
PythonParser >> ___syntaxErrorMetadata___ [
	"CPython's SyntaxError._metadata (_PyPegen_set_syntax_error_metadata): the
	line and UTF-8 column of the last complete compound statement, 0 and 0
	when there is none, and the source parsed.  traceback reads it to offer a
	keyword for a misspelt name (``Did you mean 'for'?''), re-parsing the
	lines from that statement to the error."

	| line col |
	line := 0.
	col := 0.
	lastCompoundStmt isNil ifFalse: [
		line := lastCompoundStmt beginLine.
		col := [lastCompoundStmt ___astColOffset___]
			on: Error do: [:ex | ex return: 0].
		col isNil ifTrue: [col := 0]].
	^ tuple withAll: (Array with: line with: col with: source)

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___synth: aString like: refTok into: out [
	"Append the tokens of a source FRAGMENT, each placed at refTok so an error
	in synthesized code reports the statement it came from.

	Scanned here rather than by PythonTokenizer, because the fragments are
	pieces of a statement -- ``class C('' and ``))'' -- and the tokenizer
	rightly refuses an unbalanced bracket.  The rewrite writes only names,
	keywords, small integers, single-quoted strings without escapes, ``**''
	and one-character operators, so that is all this recognises."

	| i n c keywords |
	keywords := PythonTokenizer keywords.
	i := 1.
	n := aString size.
	[i <= n] whileTrue: [
		c := aString at: i.
		c isSeparator
			ifTrue: [i := i + 1]
			ifFalse: [
				| j type value |
				j := i + 1.
				"The names here are the user's own, so PEP 3131's rule, as the
				tokenizer applies it."
				(PythonTokenizer ___isIdentifierStart___: c)
					ifTrue: [
						[j <= n and: [PythonTokenizer ___isIdentifierPart___: (aString at: j)]]
							whileTrue: [j := j + 1].
						value := aString copyFrom: i to: j - 1.
						type := (keywords includes: value) ifTrue: [#KEYWORD] ifFalse: [#NAME]]
					ifFalse: [
						c isDigit
							ifTrue: [
								[j <= n and: [(aString at: j) isDigit]] whileTrue: [j := j + 1].
								value := aString copyFrom: i to: j - 1.
								type := #NUMBER]
							ifFalse: [
								c == $'
									ifTrue: [
										[(aString at: j) == $'] whileFalse: [j := j + 1].
										value := aString copyFrom: i + 1 to: j - 1.
										j := j + 1.
										type := #STRING]
									ifFalse: [
										(c == $* and: [j <= n and: [(aString at: j) == $*]])
											ifTrue: [j := j + 1].
										value := aString copyFrom: i to: j - 1.
										type := #OP]]].
				self ___synthType: type value: value like: refTok into: out.
				i := j]]

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___synthSpanRef___: refTok endingAt: lastIndex [
	"A token to place the LAST synthesized statements of a PEP 695 rewrite
	with: it starts where refTok does, at the statement's keyword, and ends
	where the last token at or before lastIndex that occupies source text
	ends -- the end of the statement as written.

	The rewritten statement's own tokens all sit at the keyword, so the span
	of anything that ENDS with them ended there too: the scope function, whose
	last statement is ``return f'', and a class body whose last statement is
	the ``del'' of a generic method's scope.  A def's span is the slice of
	Python an IR method carries, so the scope function's slice was the bare
	``def'' and a class body's stopped at its last generic method's keyword.
	Every name read from the slice was then lost: the generic function's own
	frame, and those of the defs inside it, were ``<nested>'', and a class
	body's last generic method was named for the method before it, whose
	lines took in the rest (#2850).  Only the end moves, so the lines and
	columns these statements report are the keyword's, as before."

	| i tok |
	i := lastIndex.
	[i >= 1] whileTrue: [
		tok := tokens at: i.
		(tok isNewline
			or: [tok isEndMarker
			or: [tok type == #'INDENT'
			or: [tok type == #'DEDENT']]]) ifFalse: [
				^ (PythonToken type: refTok type value: refTok value
					line: refTok line position: refTok position)
					endPosition: (tok endPosition ifNil: [tok position]);
					endLine: (tok endLine ifNil: [tok line]);
					yourself].
		i := i - 1].
	^ refTok

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___synthType: aType like: refTok into: out [
	self ___synthType: aType value: '' like: refTok into: out

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___synthType: aType value: aString like: refTok into: out [
	out add: ((PythonToken type: aType value: aString line: refTok line position: refTok position)
		endPosition: refTok endPosition; endLine: refTok endLine; yourself)

]

{ #category : 'Grail-parsing' }
PythonParser >> ___tabErrorPrecedes___: aSyntaxError [
	"Would CPython's lexer have met the noted TabError before the parser met
	aSyntaxError?  It would unless the parser failed on an earlier line --
	``\tif 1:'' is an unexpected indent on line 1, whatever line 3 does."

	| failure |
	tabErrorPosition ifNil: [^ false].
	(aSyntaxError isKindOf: TabError) ifTrue: [^ false].
	failure := self ___currentSourcePosition___.
	^ failure isNil or: [failure >= tabErrorPosition]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___targetsReadFirst___: aStart to: anIndex [
	"Has CPython read the brackets that follow the string at aStart, up to
	the token at anIndex, as part of an assignment, del or with target
	before it reads that string as an expression?  A target is a t_primary:
	an atom, here the strings side by side, and the attributes, subscripts
	and calls after it, with the error rules on.  So ``x = 's' [b c]'' and ``a, 's'.x(b c)'' raise the
	errors in those brackets, and ``x = 's' + [b c]'' does not reach them.

	The string must be where a target can start: at targetsStart, after
	other targets and their commas, or in parentheses that open the
	statement, where an annotated target is tried (``('s' [b c])'')."

	| index opener depth reached |
	targetsStart isNil ifTrue: [^ false].
	index := aStart + 1.
	[#(#STRING #BYTES #FSTRING #TSTRING) includes: (tokens at: index) type] whileTrue: [index := index + 1].
	reached := false.
	[reached not and: [index < anIndex]] whileTrue: [
		((tokens at: index) isOp: '.')
			ifTrue: [index := index + 2]
			ifFalse: [
				(((tokens at: index) isOp: '[') or: [(tokens at: index) isOp: '('])
					ifFalse: [^ false].
				depth := 0.
				[depth := depth + (self ___bracketStepAt___: index).
				 index := index + 1.
				 depth > 0 and: [index <= anIndex]] whileTrue.
				reached := depth > 0]].
	reached ifFalse: [^ false].
	aStart = targetsStart ifTrue: [^ true].
	aStart < targetsStart ifTrue: [^ false].
	opener := aStart - 1.
	[opener > targetsStart and: [(tokens at: opener) isOp: '(']]
		whileTrue: [opener := opener - 1].
	(opener = targetsStart and: [(tokens at: opener) isOp: '(']) ifTrue: [
		^ opener = 1 or: [
			((tokens at: opener - 1) isOp: '=') not
				and: [((tokens at: opener - 1) isKeyword: 'del') not
				and: [((tokens at: opener - 1) isKeyword: 'as') not]]]].
	((tokens at: aStart - 1) isOp: ',') ifFalse: [^ false].
	^ self ___lookAheadAt___: targetsStart do: [
		expressionStarts := OrderedCollection new.
		[[position < aStart
			and: [(self ___invalidTarget___: self parseStarTarget kind: #star) isNil
			and: [self matchOp: ',']]] whileTrue.
		position = aStart]
			on: SyntaxError, Error do: [:ex | ex return: false]]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___templateFromParts___: parts from: startTok [
	"PEP 750: a t-string's parts as a TemplateStrAst -- a call to
	string.templatelib's _from_literal with each literal run as a str and each
	field as a (value, expression, conversion, format_spec) tuple.

	Reached through ``__import__'' because Template and Interpolation are Python
	classes in string/templatelib.py; CPython's are C types the compiler builds
	directly, so it needs no name at all.  The parts are also kept on the node,
	unevaluated, for the STRING format's source text (TemplateStrAst)."

	| loc args templateParts callee |
	loc := startTok.
	args := OrderedCollection new.
	templateParts := OrderedCollection new.
	parts do: [:assoc |
		assoc key == #literal
			ifTrue: [
				args add: (self ___fstringPartToAst: assoc from: loc).
				templateParts add: assoc value asString]
			ifFalse: [ | f conv spec specAst |
				f := assoc value.
				conv := (f at: 3) isNil ifTrue: [nil] ifFalse: [(f at: 3) asString].
				spec := f at: 4.
				specAst := spec isNil
					ifTrue: [ConstantAst new value: ''; kind: nil; from: loc to: loc; yourself]
					ifFalse: [(spec includes: ${)
						ifTrue: [self ___fstringSpecExprFor: spec at: loc]
						ifFalse: [ConstantAst new value: spec asString; kind: nil; from: loc to: loc; yourself]].
				args add: (TupleAst new
					elts: { f at: 1.
						ConstantAst new value: (f at: 2); kind: nil; from: loc to: loc; yourself.
						ConstantAst new value: conv; kind: nil; from: loc to: loc; yourself.
						specAst };
					ctx: self loadCtx;
					from: loc to: loc; yourself).
				templateParts add: { f at: 2. conv. spec isNil ifTrue: [nil] ifFalse: [spec asString] }]].
	"After its fields, as CPython checks the whole t-string once it has read
	its end."
	self ___requireVersion___: 14 for: 't-strings are' at: self lastToken.
	callee := AttributeAst new
		value: (CallAst new
			function: (NameAst new id: #'__import__'; ctx: self loadCtx; from: loc to: loc; yourself);
			arguments: {
				ConstantAst new value: 'string.templatelib'; kind: nil; from: loc to: loc; yourself.
				ConstantAst new value: nil; kind: nil; from: loc to: loc; yourself.
				ConstantAst new value: nil; kind: nil; from: loc to: loc; yourself.
				TupleAst new
					elts: { ConstantAst new value: '_from_literal'; kind: nil; from: loc to: loc; yourself };
					ctx: self loadCtx;
					from: loc to: loc; yourself };
			keywords: Array new;
			from: loc to: loc; yourself);
		attr: #'_from_literal';
		ctx: self loadCtx;
		from: loc to: loc; yourself.
	^ TemplateStrAst new
		function: callee;
		arguments: args asArray;
		keywords: Array new;
		templateParts: templateParts asArray;
		from: startTok to: self lastToken; yourself

]

{ #category : 'Grail-parsing' }
PythonParser >> ___tokenAfterDelTargetsFrom___: start [
	"The token where CPython's first pass stops reading a del statement's
	targets, from start.  That pass reads del_targets: primaries separated by
	commas, then the token after them, where a comma or the end of the
	statement is due.  So its generic error lands on an operator after a
	target, not past it: ``del a, b +'' is invalid syntax at the ``+''.  A
	target's trailers and brackets are read whole, as its t_primary reads
	them, so an error inside one is raised from here: ``del (a +)'' at the
	``)''.  No comparison is read outside brackets, so no bare ``not'' is
	noted (___tokenReadPast___:)."

	position := start.
	bareNotIndex := nil.
	[(self ___isAtomStart___: self peek)
		and: [self parsePrimary. self matchOp: ',']] whileTrue.
	^ self peek

]

{ #category : 'Grail-target validation' }
PythonParser >> ___tokenIndexAt___: aPosition [
	"The index in ``tokens'' of the token starting at source index aPosition.
	An INDENT or DEDENT marker has the position of the first token on its
	line, but no width, and begins no node, so it is skipped.  Answered, it
	hid that token from every caller, for a node that begins an indented line:
	``def f():\n (): int'' took the tuple as unparenthesized and failed on its
	first element, and ``def f():\n f'{x}' = 1'' named a function call (#3431)."

	tokens doWithIndex: [:each :i |
		(each position = aPosition and: [(#(#INDENT #DEDENT) includes: each type) not])
			ifTrue: [^ i]].
	^ 0

]

{ #category : 'Grail-parsing' }
PythonParser >> ___tokenIndexOf___: aSyntaxError [
	"The index of the token aSyntaxError is located at, or nil."

	| lineno offset index |
	lineno := aSyntaxError dynamicInstVarAt: #'lineno'.
	offset := aSyntaxError dynamicInstVarAt: #'offset'.
	((lineno isKindOf: Integer) and: [(offset isKindOf: Integer) and: [offset > 0]])
		ifFalse: [^ nil].
	index := PythonParser ___indexIn___: source line: lineno offset: offset.
	1 to: tokens size do: [:i | (tokens at: i) position = index ifTrue: [^ i]].
	^ nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___tokenIndexOfError___: aSyntaxError [
	"The index of the token aSyntaxError is located at, which is the token
	the parse could not take, or the cursor's when it is located at none.
	Not the cursor alone: a parse can move past the token before it raises,
	as an attribute does when no name follows its dot (``b.)'')."

	| index |
	index := self ___tokenIndexOf___: aSyntaxError.
	^ index isNil ifTrue: [position] ifFalse: [index]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___tokenizerErrorPrecedes___: aSyntaxError [
	"Would CPython report the tokenizer's error that source: put off, and not
	aSyntaxError, which the parse of the tokens before it raised?

	An error its lexer RAISES wins over nearly every other, because a parse
	that fails reads the rest of the source to look for one
	(_PyPegen_tokenize_full_source_to_check_for_errors).  Two errors come
	without that reading: an unexpected indent or unindent
	(_PyPegen_set_syntax_error returns before it), and the text after a single
	statement, which is looked at only when the parse succeeded.

	At the others the lexer only stops (PythonTokenizer >> stoppedQuietly), and
	the parser raises the error if it asks for the token there.  So the parse,
	or a rule of the error pass (___errorPassReadsToTheEndFrom___:message:),
	has to read that far: ``x = = 1'' stands before a bad dedent further on."

	| message index |
	tokenizerError isNil ifTrue: [^ false].
	message := self ___messageOf___: aSyntaxError.
	((message beginsWith: 'multiple statements found ')
		or: [#('unexpected indent' 'unexpected unindent') includes: message]) ifTrue: [^ false].
	tokenizerError == #raised ifTrue: [^ true].
	tokens == sourceTokens ifFalse: [^ true].
	furthestRead >= tokens size ifTrue: [^ true].
	(self ___isDictionaryError___: aSyntaxError) ifTrue: [^ false].
	index := self ___tokenIndexOf___: aSyntaxError.
	index isNil ifTrue: [^ false].
	"Placed past a bare ``not'' or a type statement's name
	(___tokenReadPast___:), the parse failed at it."
	(bareNotIndex = (index - 1)
		or: [index > 1 and: [(tokens at: index - 1) == typeNameToken]])
			ifTrue: [index := index - 1].
	(index to: tokens size) do: [:i |
		(tokens at: i) type == #NEWLINE ifTrue: [^ false]].
	^ self ___errorPassReadsToTheEndFrom___: index message: message

]

{ #category : 'Grail-parsing' }
PythonParser >> ___tokenReadPast___: aTok [
	"Where CPython's generic error lands when the parse could not accept aTok.
	That is the furthest token CPython's first pass read: _PyPegen_run_parser
	(Parser/pegen.c) takes it before the second pass, the one with the
	invalid_ rules, so no hint's lookahead moves it.  The first pass reads
	past aTok in three places.  One is the ``['' of an empty subscript after a
	primary (emptySubscripts), where it read the ``]'' (#3513).  Another is a
	bare ``not'' that ended a comparison, where notin_bitwise_or read the token
	after it looking for ``in''.  So ``f(a not)'' is invalid syntax at the
	``)'' and ``f(a not -)'' at the ``-'' (#3213).  The last is the name after
	a ``type'' that opens a simple statement, where type_alias read the token
	after it looking for ``['' or ``='' (atTypeAliasStatement): ``type a, b''
	is invalid syntax at
	the comma (#3535).  That read is made at every statement head, so its
	note is never dropped.  The note is the name's token, not its index, so
	it holds in the token array a PEP 695 generic rewrites, which keeps the
	source's tokens.

	peekComparisonOp notes that ``not''.  Where Grail parses a comparison and
	CPython's first pass does not, the note is dropped: after del targets
	(parseDelete), and wherever Grail re-reads tokens as one of CPython's
	invalid_ rules does (___secondPass___:)."

	| index |
	index := tokens indexOf: aTok.
	(index > 0 and: [index < tokens size
		and: [bareNotIndex = index or: [aTok == typeNameToken
			or: [emptySubscripts notNil and: [emptySubscripts includesIdentical: aTok]]]]])
			ifFalse: [^ aTok].
	^ tokens at: index + 1

]

{ #category : 'Grail-token access' }
PythonParser >> ___tokensHaveTopLevelComma___: someTokens [
	"Is ``( ... )'' a TUPLE -- a comma directly inside the outer parentheses --
	rather than a parenthesised single expression?"

	| depth |
	depth := 0.
	someTokens do: [:t |
		((t isOp: '(') or: [(t isOp: '[') or: [t isOp: '{']]) ifTrue: [depth := depth + 1].
		((t isOp: ')') or: [(t isOp: ']') or: [t isOp: '}']]) ifTrue: [depth := depth - 1].
		(depth = 1 and: [t isOp: ',']) ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-parsing' }
PythonParser >> ___topLevelEqualsIn___: seg [
	"The position within seg, a run of token indexes, of its first ``='' at the
	top level -- where a parameter's default starts -- or nil."

	self ___topLevelFrom: seg first to: seg last do: [:k |
		((tokens at: k) isOp: '=') ifTrue: [^ k - seg first + 1]].
	^ nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___topLevelFrom: first to: last do: aBlock [
	"Evaluate aBlock with the index of each token of first..last that is outside
	every bracket and every lambda's parameters, so that a ``,'', ``='' or ``:''
	it meets belongs to the construct and not to an expression in it:
	``k=lambda a, b=1: a'' is one parameter with one default."

	| depth lambdas |
	depth := 0.
	lambdas := 0.
	first to: last do: [:k |
		| t |
		t := tokens at: k.
		((t isOp: '(') or: [(t isOp: '[') or: [t isOp: '{']])
			ifTrue: [depth := depth + 1]
			ifFalse: [((t isOp: ')') or: [(t isOp: ']') or: [t isOp: '}']])
				ifTrue: [depth := depth - 1]
				ifFalse: [depth = 0 ifTrue: [
					(t isKeyword: 'lambda')
						ifTrue: [lambdas := lambdas + 1]
						ifFalse: [(lambdas > 0 and: [t isOp: ':'])
							ifTrue: [lambdas := lambdas - 1]
							ifFalse: [lambdas = 0 ifTrue: [aBlock value: k]]]]]]]

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___trailerWasReadWithRulesOff___ [
	"Did CPython read the expression the subscript or call at the cursor is in
	with the error rules off, and keep it, so that an error of the rules' own
	in there is never raised?  After a string (___stringRuleHides___:), or as
	the operand of a name (memoizedOperand): ``print b [*c = d]'' and ``print b
	[c = d]'' are the missing parentheses."

	| open |
	open := openExpressions isEmpty ifTrue: [nil] ifFalse: [openExpressions last].
	^ open notNil and: [memoizedOperand = open or: [self ___stringRuleHides___: open]]

]

{ #category : 'Grail-parsing - type alias' }
PythonParser >> ___typeAliasTarget___: aToken [
	"The alias name as a STORE target -- ``type X = int'' binds X in the
	enclosing scope exactly as an assignment would."

	| node |
	node := NameAst new
		id: (self ___mangle___: aToken value asSymbol);
		ctx: self loadCtx;
		token: aToken ; yourself.
	self setStoreCtx: node.
	^node

]

{ #category : 'Grail-parsing - type params' }
PythonParser >> ___typeParamsAt___: lb [
	"The type parameters of the list whose ``['' is token lb, after the name of a
	def, a class or a type alias: each {kind. name. bound. constraints. default.
	tokens}.  kind is 0 for a TypeVar, 1 for a TypeVarTuple (``*Ts'') and 2 for a
	ParamSpec (``**P''); the name is a String; the rest are Arrays of token
	indexes, nil when absent.  ``T: (A, B)'' is constraints, not a bound, as in
	CPython: the expression is a tuple.

	The list is PARSED, ahead of the statement, so that one CPython refuses is
	refused as CPython does it (___signalTypeParamError___:at:).  It used to be
	split at its commas and first ``='': ``def f[*]()'' ended the process,
	``def f[5]()'' compiled, and ``def f[T: g(a=1)]()'' and ``def f[T: lambda x,
	y: 1]()'' did not."

	^ [self ___lookAheadAt___: lb + 1 do: [self ___parseTypeParams___]]
		on: SyntaxError
		do: [:ex | self ___signalTypeParamError___: ex at: lb]

]

{ #category : 'Grail-parsing' }
PythonParser >> ___unclosedBracketPrecedes___: aSyntaxError [
	"Would CPython report the bracket the source leaves open (unclosedBrackets)
	rather than aSyntaxError?

	Its lexer reports the bracket in two places (Parser/pegen_errors.c).  When
	the parser asks for the token at the end of the input
	(_Pypegen_tokenizer_error, E_EOF), which a parse that reads that far
	always does, in either pass.  And after any other parse error:
	_PyPegen_tokenize_full_source_to_check_for_errors reads on to the end, and
	reports the bracket instead when the last token the parser read is on a
	LATER line than the innermost bracket.  So ``x = = ('' is invalid syntax at
	the second ``='', and ``(\nx = = 1'' is the bracket.

	How far Grail's parse read the tokens is furthestRead (___noteRead___).
	Reaching the end, or a line after the bracket's, is the bracket.  Short of
	that, the error stands only where CPython's could not have read further:

	- a NEWLINE between the error and the outermost bracket, which no rule
	  parses across;
	- on the same line, ``invalid syntax'', a forced ``expected ':''' or
	  ``expected '(''', a missing comma, or ``Maybe you meant '=='...'', unless
	  one of the error pass's rules that parse on past a failure would reach
	  the end (___errorRulesReadToTheEndAfter___:; for a missing comma, its
	  second operand; for the ``=='' hint, what follows the ``=''; for plain
	  invalid syntax, also a ``{'' right after a primary,
	  ___readsPastBraceAt___:, a starred operand's expression,
	  ___starredOperandReadsToTheEndBefore___:, a pass, break or continue
	  where an expression was due, ___statementReadsToTheEndAt___:, a
	  subscript still open, read again as a list,
	  ___subscriptAsListReadsToTheEndBefore___:, and a ``for'' after a call's
	  arguments, ___argumentsReadComprehensionAt___:).  A rule that reads onto a
	  line after the bracket's and stops there makes it the bracket all the
	  same (___readALaterLineThan___:);
	- on the same line, an error with a message of its own, which a rule of
	  the error pass raises where the parse stopped, unless that rule or one
	  of the rules above reads on from there to the end
	  (___errorPassReadsToTheEndFrom___:message:): ``try:\n  pass\nx = (''
	  is the missing handler, ``f(a=1, b) ('' the positional argument, and
	  ``f(x for x in y, ('' the bracket (#3341).

	An error inside a field of an f-string stands as well, for CPython's parser
	stopped in it: ``x = (f'{a b}'''.  In a triple-quoted one it may have
	stopped on a later line than the bracket's.

	Every other case is the bracket: an error CPython raises only after a
	parse (#3254).

	The rules read from where the parse failed, which for plain invalid
	syntax after a bare ``not'' is the ``not'', not where the error is placed
	(``x = a not ('' is the bracket).

	An unexpected indent or unindent stands wherever the bracket is, short of
	the end: _PyPegen_set_syntax_error raises it where the first pass stopped,
	at the INDENT or DEDENT, and returns before it reads on (``x = 1\n  y =
	('').

	A TabError CPython's lexer meets on the way stops that reading short, so
	with one noted the error stands, as ___tabErrorPrecedes___: words it.  A
	number refused before aSyntaxError (___numberRefusalPrecedes___:) is where
	CPython's parse stopped, so its line is the one compared."

	| innermost outermost location line lineno index |
	(unclosedBrackets isNil or: [unclosedBrackets isEmpty]) ifTrue: [^ false].
	tabErrorPosition isNil ifFalse: [^ false].
	innermost := unclosedBrackets last.
	outermost := unclosedBrackets first.
	(self ___numberRefusalPrecedes___: aSyntaxError) ifTrue: [
		location := PythonParser ___sourceLocationIn___: source at: (numberRefusal at: 2).
		^ location notNil and: [(location at: 1) > (innermost at: 3)]].
	tokens == sourceTokens ifFalse: [^ true].
	furthestRead >= tokens size ifTrue: [^ true].
	(#('unexpected indent' 'unexpected unindent') includes: (self ___messageOf___: aSyntaxError))
		ifTrue: [^ false].
	line := furthestRead < 1 ifTrue: [0] ifFalse: [(tokens at: furthestRead) line].
	(line isKindOf: Integer) ifFalse: [line := 0].
	lineno := aSyntaxError dynamicInstVarAt: #'lineno'.
	(lineno isKindOf: Integer) ifTrue: [line := line max: lineno].
	line > (innermost at: 3) ifTrue: [^ true].
	"A dictionary's own error is raised as soon as it is met."
	(self ___isDictionaryError___: aSyntaxError) ifTrue: [
		^ self ___readALaterLineThan___: innermost].
	index := self ___tokenIndexOf___: aSyntaxError.
	index isNil ifTrue: [
		(self ___isInsideAToken___: aSyntaxError) ifFalse: [^ true].
		^ (self ___lastLineReadFor___: aSyntaxError) > (innermost at: 3)].
	"Placed past a bare ``not'' or a type statement's name
	(___tokenReadPast___:), the parse failed at it."
	(bareNotIndex = (index - 1)
		or: [index > 1 and: [(tokens at: index - 1) == typeNameToken]])
			ifTrue: [index := index - 1].
	(index to: tokens size) do: [:i | | tok |
		tok := tokens at: i.
		(tok position isNil or: [tok position >= (outermost at: 2)]) ifTrue: [
			^ (self ___errorPassReadsToTheEndFrom___: index
					message: (self ___messageOf___: aSyntaxError))
				or: [self ___readALaterLineThan___: innermost]].
		tok type == #NEWLINE ifTrue: [^ false]].
	^ true

]

{ #category : 'Grail-parsing - names' }
PythonParser >> ___underscoreDeclaredSpelling___ [
	"The spelling of ``_'' this scope declared ``global'' or ``nonlocal'', or
	nil when it declared neither (___declaredSpellingOf___:global:)."

	globalStack last do: [:n |
		(NameAst ___isUnderscoreBinding___: n) ifTrue: [^ n]].
	nonlocalStack last do: [:n |
		(NameAst ___isUnderscoreBinding___: n) ifTrue: [^ n]].
	^ nil

]

{ #category : 'Grail-parsing' }
PythonParser >> ___unparenthesizedLambdaMessage___ [
	"What CPython says of a lambda whose ``:'' opens a replacement field's
	format spec, without the prefix that names the kind of string."

	^ 'lambda expressions are not allowed without parentheses'

]

{ #category : 'Grail-validation' }
PythonParser >> ___validateComprehensions___: node [
	"Walk node top-down, checking every comprehension found.  Same guards as
	ModuleAst >> collectGlobalNamesFrom:into:: strings are
	SequenceableCollections and recursing into one walks Characters for
	nothing, and ``parent'' is skipped so the walk cannot cycle upwards."

	self ___validateComprehensions___: node inClassBody: false

]

{ #category : 'Grail-validation' }
PythonParser >> ___validateComprehensions___: node inClassBody: aBoolean [
	"___validateComprehensions___:, knowing whether the scope node is
	evaluated in -- the nearest one that is not a comprehension -- is a class
	body.  A class's body is; its bases, keywords and decorators are the
	enclosing scope's.  A def's or lambda's body is not
	(___functionBodyHolds___:), but its decorators, defaults and annotations
	are the enclosing scope's, so ``lambda v=[(w := x) for x in s]: v'' in a
	class body is still in it.  A type alias's value is not: that is its own
	scope (held twice, as ``value'' and inside ``assign''), refused by
	ModuleAst >> ___validateTypeScope___:within:comprehension: with its own
	message.

	Every rule is about an assignment expression, so an outermost comprehension
	that holds none is done, and one that holds any is walked once, its nested
	comprehensions with it (___checkNamedExprsIn___:scopes:)."

	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self ___validateComprehensions___: each inClassBody: aBoolean].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	(self ___comprehensionGeneratorsOf___: node) isNil ifFalse: [
		(self ___firstNamedExprIn___: node) isNil ifFalse: [
			self ___checkNamedExprsIn___: node scopes: (OrderedCollection
				with: { aBoolean ifTrue: [#class] ifFalse: [#function]. nil. false. 0 })].
		^ self].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			| child |
			child := node instVarAt: i.
			self ___validateComprehensions___: child
				inClassBody: (((node isKindOf: ClassDefAst) and: [nameSym == #body])
					or: [aBoolean
						and: [(node ___functionBodyHolds___: child) not
						and: [(node isKindOf: TypeAliasAst) not]]])]]

]

{ #category : 'Grail-token access' }
PythonParser >> ___variableStack___ [
	"Read access to the parser's variableStack — used by the
	f-string parser to harvest declared variables from a child
	parser back into the outer scope."

	^ variableStack

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___walrusAfter___: anExpr from: startTok at: aWalrusTok mode: aMode [
	"A ``:='' after anExpr, which parseExpression parsed from startTok under
	the walrus mode aMode (___withWalrus___:do:).

	- #leave: the ``:='' is not this expression's but the one's around it,
	  left for it to decide (a lambda's body, a conditional's else arm):
	  ``(lambda: x := 1)'' is the lambda's walrus, ``x = lambda: x := 1''
	  invalid syntax.
	- false: no walrus stands here, and the error is CPython's generic one
	  at the ``:=''.
	- true and #head: a bare name is the walrus PEP 572 allows, which at a
	  statement's head ___parseStatementHead___ refuses; any other target
	  is refused by name (___refuseWalrusTarget___:at:).
	- #name: a call's positional argument and a generator expression's
	  element are an assignment_expression or an expression no ``:=''
	  follows, so the target is a bare NAME token and nothing else:
	  ``f(a.b := 1)'' and ``f((x) := 1)'' are invalid syntax at the ``:=''
	  (#3255).

	Where CPython reads on past the ``:='', walrusReadPast says so, for the
	rules that decide whether a bracket never closed is the error
	(___errorRulesReadToTheEndAfter___:)."

	| value |
	aMode == #leave ifTrue: [^ anExpr].
	(aMode == true or: [aMode == #head or: [aMode == #name]])
		ifFalse: [^ self ___syntaxError___: 'invalid syntax' at: aWalrusTok].
	((anExpr isKindOf: NameAst) and: [startTok == self lastToken]) ifFalse: [
		aMode == #name ifTrue: [^ self ___syntaxError___: 'invalid syntax' at: aWalrusTok].
		^ self ___refuseWalrusTarget___: anExpr at: aWalrusTok].
	walrusReadPast := position.
	(aMode == #head and: [headWalrus isNil]) ifTrue: [headWalrus := aWalrusTok].
	self advance.
	"The RIGHT-HAND SIDE is ``expression'' in CPython's grammar, not
	``namedexpr'': ``(x := y := 1)'' is invalid syntax, while the
	parenthesised ``(x := (y := 1))'' is fine.  Parsing it permitted
	accepted the chain."
	value := self ___withWalrus___: false do: [self parseExpression].
	self setStoreCtx: anExpr.
	self ___requireVersion___: 8 for: 'Assignment expressions are'.
	^ NamedExprAst new
		target: anExpr;
		value: value;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___walrusModeInside___: aMode [
	"The walrus mode for what is nested inside an expression parsed under
	aMode, where a site nested there sets none of its own.  The modes that
	decide only the ``:='' after the expression stop at it, and what is
	inside sees what it saw before they were added (#3255): a call's
	positional argument permitted (#name), a statement's head forbidden
	(#head), and a lambda's body and a conditional's else arm forbidden
	(#leave)."

	aMode == #name ifTrue: [^ true].
	(aMode == #head or: [aMode == #leave]) ifTrue: [^ false].
	^ aMode

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> ___withWalrus___: aMode do: aBlock [
	"Evaluate aBlock with the walrus mode aMode, restoring the previous one
	afterwards.

	PEP 572 does not let ``:='' appear just anywhere: the grammar admits it
	only where the production is ``namedexpr_test'', which is why ``x := 0''
	is a SyntaxError while ``(x := 0)'' is fine.  The two produce the SAME
	AST, so this cannot be checked after parsing the way the async and
	parameter placement rules are -- the distinction is the parenthesis,
	and only the parser knows about it.

	Default FORBIDDEN (false), permitted (true) explicitly at each site the
	grammar allows, which is the safer direction: a site missed here refuses
	valid code loudly rather than accepting invalid code silently, and the
	corpus finds it immediately.  Three more modes say how a ``:='' is taken
	where CPython's error rules read one its grammar does not allow
	(___walrusAfter___:from:at:mode:): #head at a statement's head, #name in
	a call's positional argument, and #leave in an expression that a ``:=''
	after it does not belong to."

	| saved |
	saved := walrusAllowed.
	walrusAllowed := aMode.
	^ [aBlock value] ensure: [walrusAllowed := saved]

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> ___wrapFStringExpr: exprAst conversion: conversionChar formatSpec: formatSpec at: locTok [
	"Wrap an f-string placeholder expression in the conversion /
	format pipeline: ``___fformat___(expr, conversion, spec)'', which
	applies ``!s'' / ``!r'' / ``!a'' and then answers format(value, spec)
	-- CPython's CONVERT_VALUE + FORMAT_SIMPLE / FORMAT_WITH_SPEC.
	``locTok`` is a real PythonToken (the source f-string token) used for
	AST location info.

	It used to call the builtins BY NAME -- str(expr), repr(expr),
	format(expr, spec) -- and three things were wrong with that:
	  * they are ordinary names, so a local or module global called
	    ``format'' / ``str'' / ``repr'' captured every field:
	    ``def f(format): return f'{1:>3}''' raised ``'str' object is not
	    callable''.  CPython's opcodes look nothing up.
	  * a field with no spec ran str(), not format(value, ''), so a class
	    with its own __format__ lost it: ``f'{x}''' is ``x.__format__('')''.
	  * a field with BOTH a conversion and a spec dropped the conversion:
	    ``f'{s!r:>5}''' formatted ``s'', not ``repr(s)''.
	No Python name can shadow ``___fformat___'' (the ___ spelling is Grail's
	own), so the call site's builtin fast path always reaches builtins.

	A spec containing {expr} placeholders (``f'{x:0{w}d}''' -- PEP 498
	one-level nesting) becomes a runtime concatenation instead of a literal
	(___fstringSpecExprFor:at:); vendored fractions.py's __format__ tests
	build specs this way."

	| conversionText specAst |
	conversionText := conversionChar isNil
		ifTrue: ['']
		ifFalse: [conversionChar asString].
	specAst := formatSpec isNil
		ifTrue: [ConstantAst new value: ''; kind: nil; from: locTok to: locTok; yourself]
		ifFalse: [
			(formatSpec includes: ${)
				ifTrue: [self ___fstringSpecExprFor: formatSpec at: locTok]
				ifFalse: [ | literal |
					literal := ConstantAst new
						value: formatSpec;
						kind: nil;
						from: locTok to: locTok ; yourself.
					"``f'{x:}''' gives a spec, and an empty one, which CPython keeps as a
					 JoinedStr with no values; marked as one, it stays apart from the
					 '' of no spec at all, so the annotation unparser can write the
					 colon back (AbstractNode >> ___fstringBodyOf___:on:).  The call
					 formats the same either way."
					formatSpec isEmpty ifTrue: [literal ___beAnFString___].
					literal]].
	^ CallAst new
		function: (NameAst new
			id: #'___fformat___';
			ctx: self loadCtx;
			from: locTok to: locTok ; yourself);
		arguments: { exprAst.
			ConstantAst new value: conversionText; kind: nil; from: locTok to: locTok; yourself.
			specAst };
		keywords: Array new;
		from: locTok to: locTok ; yourself

]

{ #category : 'Grail-token access' }
PythonParser >> advance [
	"Consume and return the current token."

	| tok |
	unclosedBrackets == nil ifFalse: [self ___noteRead___].
	tok := tokens at: position.
	position := position + 1.
	^tok

]

{ #category : 'Grail-token access' }
PythonParser >> atKeyword: aString [
	"Check if the current token is the given keyword without consuming."

	| tok |
	tok := self peek.
	^tok notNil and: [tok isKeyword: aString]

]

{ #category : 'Grail-parsing - helpers' }
PythonParser >> atKeywordSkippingNewlines: aString [
	"True when the next non-newline token is the given keyword -- AND
	consume the intervening newlines in that case; otherwise leave the
	stream position untouched.  Needed for compound-statement
	continuations after a SINGLE-LINE suite: ``try: a.clear()'' leaves
	the trailing NEWLINE unconsumed, so a bare atKeyword: 'except'
	never matched and the clause fell out to statement level
	(test_bytes line 2409)."

	| saved |
	saved := position.
	self skipNewlines.
	(self atKeyword: aString) ifTrue: [^ true].
	position := saved.
	^ false

]

{ #category : 'Grail-parsing - match' }
PythonParser >> atMatchStatement [
	"Is the current NAME ``match'' opening a match STATEMENT rather than
	being used as an ordinary identifier?

	``match'' is a soft keyword, so this cannot be answered by the token
	alone.  CPython's grammar accepts it only as

	    match SUBJECT ':' NEWLINE INDENT

	so the test is: the next token could start an expression, and the
	logical line ends with a colon.  That distinguishes every real-world
	shape without backtracking:

	    match x:         -> statement    (':' ends the line)
	    match(x)         -> a call       (no ':')
	    match = 1        -> assignment   (next token cannot start an expr)
	    match, y = 1, 2  -> tuple assign (ditto)
	    match: int = 5   -> annotated    (ditto)
	    match[i] = 2     -> subscript    (no ':')
	    match[i]: int    -> annotated    (':' present but not last)

	Deciding by lookahead rather than by trying-and-backtracking matters
	for error quality: a syntax error INSIDE a real match statement stays
	a match-statement error instead of being silently re-reported as a
	confusing expression-statement error."

	| tok next depth i lastWasColon |
	tok := self peek.
	(tok notNil and: [tok isName and: [tok value = 'match']]) ifFalse: [^false].
	next := position + 1 <= tokens size ifTrue: [tokens at: position + 1] ifFalse: [nil].
	next ifNil: [^false].
	"An operator that cannot begin an expression means ``match'' is being
	used as a plain name.  '-', '+', '~', '*', '(', '[', '{' and the Ellipsis
	'...' CAN begin one -- ``match ...:'' is a statement (test_patma), which
	read as an expression statement and was invalid syntax."
	(next type == #OP and: [
		(#('-' '+' '~' '*' '(' '[' '{' '...') includes: next value) not]) ifTrue: [^false].
	next isEndMarker ifTrue: [^false].
	next type == #NEWLINE ifTrue: [^false].
	"Scan the logical line: the colon that opens the block is the LAST
	token on it, at bracket depth zero."
	depth := 0.
	i := position + 1.
	lastWasColon := false.
	[i <= tokens size] whileTrue: [
		| t |
		t := tokens at: i.
		t isEndMarker ifTrue: [^false].
		(t type == #NEWLINE and: [depth = 0]) ifTrue: [
			^ lastWasColon and: [(next isOp: '*') not
				or: [self ___starSubjectOpensMatchAt___: position + 1]]].
		t type == #OP ifTrue: [
			(#('(' '[' '{') includes: t value) ifTrue: [depth := depth + 1].
			(#(')' ']' '}') includes: t value) ifTrue: [depth := depth - 1]].
		lastWasColon := depth = 0 and: [t type == #OP and: [t value = ':']].
		i := i + 1].
	^false

]

{ #category : 'Grail-token access' }
PythonParser >> atOp: aString [
	"Check if the current token is the given operator without consuming."

	| tok |
	tok := self peek.
	^tok notNil and: [tok isOp: aString]

]

{ #category : 'Grail-parsing - type alias' }
PythonParser >> atTypeAliasStatement [
	"Is the current NAME ``type'' opening a PEP 695 type-alias statement?

	``type'' is a soft keyword AND a builtin, so it appears as an ordinary
	identifier far more often than it opens a statement.  The grammar is

	    type NAME [type_params] '=' expression

	so the test is: ``type'' followed by a NAME, followed by ``='' or
	``[''.  Nothing else can look like that:

	    type X = int       -> statement    (NAME then '=')
	    type X[T] = list   -> statement    (NAME then '[')
	    type(x)            -> builtin call ('(' is not a NAME)
	    type = 5           -> assignment   ('=' is not a NAME)
	    type.__name__      -> attribute    ('.' is not a NAME)
	    isinstance(x, type)-> not at a statement head at all

	``type X'' with neither ``='' nor ``['' after it is not valid Python in
	any reading, so declining it here loses nothing.  But CPython's first
	pass has read the token after the name, looking for them, so the generic
	error of the expression statement that then refuses the name lands on
	that token: the name is noted for ___tokenReadPast___: (#3535)."

	| tok next after |
	tok := self peek.
	(tok notNil and: [tok isName and: [tok value = 'type']]) ifFalse: [^false].
	next := position + 1 <= tokens size ifTrue: [tokens at: position + 1] ifFalse: [nil].
	(next notNil and: [next isName]) ifFalse: [^false].
	after := position + 2 <= tokens size ifTrue: [tokens at: position + 2] ifFalse: [nil].
	after ifNil: [^false].
	((after isOp: '=') or: [after isOp: '[']) ifTrue: [^true].
	typeNameToken := next.
	^false

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> checkSimpleStatementTerminator: lastStmt [
	"A run of simple statements ends at a NEWLINE or the end of input.  Anything
	else means two expressions were juxtaposed with no separator between them,
	which is a SyntaxError -- and used to parse as TWO STATEMENTS, silently:

	    print ''Hello World''      -> ExprAst(print), ExprAst(''Hello World'')

	so a Python-2 print statement ran the name lookup, discarded the string and
	reported nothing.  ``print p'' did raise, but as a NameError naming p, which
	is a confusing way to be told the syntax is Python 2.

	The PY2 HINT is CPython's, and it is why this check earns its place rather
	than merely answering ``invalid syntax'': a bare ``print'' or ``exec''
	followed by the start of another expression is the one juxtaposition common
	enough to name, so CPython names it (test_print's TestPy2MigrationHint, six
	tests).  The message must keep CPython's exact wording -- the tests match
	its text, not the exception type."

	| tok |
	tok := self peek.
	tok isNil ifTrue: [^ self].
	(tok isNewline or: [tok isEndMarker]) ifTrue: [^ self].
	"Every ``;'' has already been consumed by the caller's loop, so reaching
	here with one is impossible; a dedent is the block parser's business."
	(self ___py2StatementKeywordOf___: lastStmt) ifNotNil: [:kw |
		"From the keyword to the end of what follows it, as CPython's
		invalid_legacy_expression draws it -- when anything that follows
		parses at all; otherwise the plain error below."
		(self ___endOfLegacyArgumentFrom___: position) ifNotNil: [:end |
			^ self ___syntaxError___: 'Missing parentheses in call to ''' , kw
				, '''. Did you mean ' , kw , '(...)?'
				from: lastStmt to: end]].
	"CPython's invalid_match_stmt: ``match x'' and the end of the line is a
	match statement missing its colon.  atMatchStatement decides by that
	colon, so the line was read as the bare name ``match'' and then another
	expression.  The rule is an alternative of match_stmt, which is tried
	only where ``match'' opens its line: ``x = 1; match a'' is invalid syntax
	at the ``a'', the second of two expressions (#3476)."
	((lastStmt isKindOf: ExprAst) and: [(lastStmt value isKindOf: NameAst)
		and: [(tokens at: position - 1) isName
		and: [(tokens at: position - 1) value = 'match'
		and: [self ___opensItsLine___: position - 1]]]]) ifTrue: [
			| saved |
			"An error in the subject comes first: the parse below catches it, and
			records a head of its own over the ``match''."
			self ___signalOperandErrorBefore___: tok.
			saved := position.
			([self parseMatchSubject. self peek notNil and: [self peek type == #NEWLINE]]
				on: SyntaxError do: [:ex | ex return: false])
					ifTrue: [^ self ___syntaxErrorAtLastToken___: 'expected '':''' at: self peek].
			position := saved].
	((lastStmt isKindOf: PassAst)
		or: [(lastStmt isKindOf: BreakAst) or: [lastStmt isKindOf: ContinueAst]])
			ifTrue: [self ___signalStatementBeforeIfAt___: position - 1].
	((lastStmt isKindOf: ExprAst) and: [(lastStmt value isKindOf: TupleAst)
		and: [(self ___isParenthesizedTuple___: lastStmt value) not]])
			ifTrue: [self ___signalErrorAfterTuple___: lastStmt value].
	^ self ___invalidSyntaxAt___: tok

]

{ #category : 'Grail-node construction' }
PythonParser >> declareVariable: aSymbol [
	"Register a name as ``in scope'' here — used for name resolution.
	Adds to the current scope's variable set only.  Use this for
	parameter declarations (the name is bound externally, so it
	shouldn't count as a body write) and for scope-resolution hints
	like names propagated from inner parsers (f-string expressions).

	For genuine body bindings — NameAst store ctx, walrus targets,
	def/class/import names — use declareWrite: instead so the binding
	also lands in the block's write set."

	variableStack last add: (self ___mangle___: aSymbol).

]

{ #category : 'Grail-node construction' }
PythonParser >> declareWrite: aSymbol [
	"Register a name as both ``in scope'' and ``written in this
	scope''.  Use this for any binding-creating form whose name is a
	body-local write — assignment targets (via setStoreCtx:), walrus
	targets, def/class statement names, import aliases, etc.

	The duplicated variableStack registration keeps existing name-
	resolution callers (isVariableIsDeclared:, NameAst codegen)
	working unchanged; the writeStack entry feeds
	FunctionDefAst >> assignedNamesInBody and is what the method-arg
	optimisation consults to decide whether a param needs a temp.

	COMPREHENSION TARGETS are the exception (inCompTarget, set by
	parseComprehensions around its target registration): Python 3
	scopes them to the comprehension itself, not the enclosing
	function, so they must NOT land in the enclosing scope's write
	set — ``writes'' is the set of true Python locals bound in the
	scope (params live on the args node) and NameAst's LEGB
	resolution depends on its precision.  They do not land in
	variableStack either: ``variables'' is what BlockAst declares as
	Smalltalk temps and what isVariableIsDeclared: reports, so a leaked
	target made the enclosing scope declare a nil temp that a LATER read
	of the same name then found -- ``[x for x in range(3)]; return x''
	raised UnboundLocalError instead of reading the enclosing/global x
	(test_listcomps test_nested_free and eight siblings).  Reads INSIDE
	the comprehension resolve through NameAst >>
	___isEnclosingComprehensionTarget___:, a parent-chain walk that does
	not depend on this set, and the comprehension codegen declares each
	target as a block-local temp of its own emitted block."

	"Any NON-def binding of ``_'' (assignment, for-target, ``with ... as _'',
	import alias) reaches here already renamed to the base ``___unused___''.
	It rebinds the name, so a later read of ``_'' must see it rather than a
	numbered def -- see underscoreDefName."
	aSymbol == #'___unused___' ifTrue: [underscoreCurrentName := #'___unused___'].
	inCompTarget == true ifTrue: [^ self].
	"Mangled here as well as at each name's source: def, class and import
	 names reach this helper as RAW tokens, and their NODES keep the raw
	 spelling on purpose -- CPython mangles the BINDING (_C__m) but leaves
	 __name__ and __qualname__ as written (__m, C.__m)."
	variableStack last add: (self ___mangle___: aSymbol).
	writeStack last add: (self ___mangle___: aSymbol).

]

{ #category : 'Grail-node construction' }
PythonParser >> delCtx [

	^DelAst basicNew

]

{ #category : 'Grail-token access' }
PythonParser >> expect: aType value: aValue [
	"Consume a token matching the given type and value, or signal an error at
	the token, before consuming it, as the parser signals everywhere
	(___currentSourcePosition___).  A parse that fails here then stands at the
	token it refused, where ___endOfParseBy___:from:withErrorRules: asks what
	CPython's error pass reads on from: the ``:'' of ``(b: pass'', not the
	``pass'' after it (#3525)."

	| tok |
	tok := self peek.
	(tok notNil and: [tok type == aType and: [tok value = aValue]]) ifFalse: [
		^ self ___invalidSyntaxAt___: tok].
	^ self advance

]

{ #category : 'Grail-token access' }
PythonParser >> expectType: aType [
	"Consume a token of the given type, or signal an error at the token,
	before consuming it, as expect:value: does (#3525)."

	| tok |
	tok := self peek.
	(tok notNil and: [tok type == aType]) ifFalse: [
		^ self ___invalidSyntaxAt___: tok].
	^ self advance

]

{ #category : 'Grail-node construction' }
PythonParser >> lastSpanToken [
	"The most recently consumed token that OCCUPIES SOURCE TEXT -- the token a
	COMPOUND statement's span has to end on.

	``lastToken'' is the literal previous token, and after ``parseBlock'' that is
	the block's closing DEDENT.  A DEDENT is recognised by seeing the SMALLER
	INDENTATION OF THE NEXT STATEMENT, so it is emitted with the tokenizer already
	standing on that statement's first character.  Ending a span there swallowed
	every blank line after the block plus one character of whatever followed:
	``def answer():'' + ``return 42'' reported endLine 5 and a span ending on the
	``d'' of the next ``def'' (issue #825).

	Skipping ONE DEDENT is not enough.  Closing several suites at once emits
	several -- ``def outer():'' / ``if c:'' / ``return 1'' followed by a
	module-level statement dedents 8 to 0 in one step -- and the inner block's
	parseBlock consumed only the first.  Hence the loop.

	The NEWLINE that terminated the block's last statement is skipped for the same
	reason it is never part of a SIMPLE statement's span: those nodes are built
	BEFORE their terminator is consumed.  Stopping on it would make a compound
	statement end one character past the simple statement nested inside it.

	Answers the literal last token if everything consumed is layout -- unreachable
	after a block, but it keeps the accessor total rather than answering nil."

	| i tok |
	i := position - 1.
	[i >= 1] whileTrue: [
		tok := tokens at: i.
		(tok isNewline
			or: [tok isEndMarker
			or: [tok type == #'INDENT'
			or: [tok type == #'DEDENT']]]) ifFalse: [^ tok].
		i := i - 1].
	^ self lastToken

]

{ #category : 'Grail-node construction' }
PythonParser >> lastToken [
	"Return the most recently consumed token."

	^tokens at: position - 1

]

{ #category : 'Grail-node construction' }
PythonParser >> loadCtx [

	^LoadAst basicNew

]

{ #category : 'Grail-node construction' }
PythonParser >> markScopeReturnBlocking [
	"Mark the current scope as containing a node whose codegen places
	statements AFTER the inlined body in the same Smalltalk block
	(``with'', ``try-finally'').  When the enclosing function body's
	BlockAst is built, its ``hasReturnBlocking'' is set to true and
	FunctionDefAst falls back to PythonReturn-exception ``return''
	codegen rather than Smalltalk ``^ X.''."

	blockingStack at: blockingStack size put: true.

]

{ #category : 'Grail-token access' }
PythonParser >> matchKeyword: aString [
	"If the current token is the given keyword, consume it and return true."

	| tok |
	tok := self peek.
	(tok notNil and: [tok isKeyword: aString]) ifTrue: [
		self advance.
		^true
	].
	^false

]

{ #category : 'Grail-parsing - helpers' }
PythonParser >> matchOp: aString [
	"If the current token is the given operator, consume it and return true."

	| tok |
	tok := self peek.
	(tok notNil and: [tok isOp: aString]) ifTrue: [
		self advance.
		^true
	].
	^false

]

{ #category : 'Grail-parsing - helpers' }
PythonParser >> operatorClassFor: opString [
	"Return the operator AST class for the given operator string."

	opString = '+' ifTrue: [^AddAst].
	opString = '-' ifTrue: [^SubAst].
	opString = '*' ifTrue: [^MultAst].
	opString = '/' ifTrue: [^DivAst].
	opString = '//' ifTrue: [^FloorDivAst].
	opString = '%' ifTrue: [^ModAst].
	opString = '**' ifTrue: [^PowAst].
	opString = '@' ifTrue: [^MatMultAst].
	opString = '<<' ifTrue: [^LShiftAst].
	opString = '>>' ifTrue: [^RShiftAst].
	opString = '|' ifTrue: [^BitOrAst].
	opString = '^' ifTrue: [^BitXorAst].
	opString = '&' ifTrue: [^BitAndAst].
	SyntaxError signal: 'Unknown operator: ' , opString.

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseAssert [
	"Parse: assert expr [, expr]"

	| tok test msg |
	tok := self advance. "consume 'assert'"
	test := self parseExpression.
	msg := nil.
	(self matchOp: ',') ifTrue: [
		msg := self parseExpression.
	].
	^ AssertAst new 
		test: test;
		msg: msg;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseAsync [
	"Parse: async def/for/with"

	| tok |
	tok := self advance. "consume 'async'"
	(self atKeyword: 'def') ifTrue: [
		| funcNode |
		funcNode := self parseFunctionDef.
		funcNode ___startAt___: tok.
		self ___markAsyncFunctionDef: funcNode.
		^funcNode
	].
	(self atKeyword: 'for') ifTrue: [
		| forNode |
		forNode := self parseFor.
		forNode ___startAt___: tok.
		self ___requireVersion___: 5 for: 'Async for loops are'.
		forNode changeClassTo: AsyncForAst.
		^forNode
	].
	(self atKeyword: 'with') ifTrue: [
		| withNode |
		withNode := self parseWith.
		withNode ___startAt___: tok.
		self ___requireVersion___: 5 for: 'Async with statements are'.
		withNode changeClassTo: AsyncWithAst.
		^withNode
	].
	^ self ___invalidSyntaxAt___: self peek

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseAtom [
	"Parse an atomic expression: literal, name, parenthesized, list, dict, set."

	| tok |
	tok := self peek.
	tok ifNil: [SyntaxError signal: 'Unexpected end of input'].

	"None, True, False"
	(tok isKeyword: 'None') ifTrue: [
		self advance.
		^ ConstantAst new
			value: nil;
			kind: nil;
			token: tok ; yourself 
	].
	(tok isKeyword: 'True') ifTrue: [
		self advance.
		^ConstantAst new
			value: true;
			kind: nil;
			token: tok ; yourself
	].
	(tok isKeyword: 'False') ifTrue: [
		self advance.
		^ConstantAst new
			value: false;
			kind: nil;
			token: tok ; yourself
	].

	"Numeric literals"
	tok isNumber ifTrue: [
		self advance.
		^ConstantAst new
			value: (self ___numberOf___: tok);
			kind: nil;
			token: tok ; yourself
	].

	"Adjacent string literals are one run whatever their kinds; a run whose
	kinds cannot be concatenated is refused first."
	tok isAnyString ifTrue: [self ___checkStringRunFrom___: position].

	"String literals (may be multiple concatenated).  When any
	adjacent token is an FSTRING, drop into the f-string parser
	which handles mixed STRING+FSTRING runs and emits a concat
	chain."
	"PEP 750 t-string: the same field scanner, building a Template instead."
	tok isTString ifTrue: [^ self parseFStringLiteral].
	(tok isString or: [tok isFString]) ifTrue: [
		"Look ahead: if any token in the adjacent string run is an
		FSTRING, route through parseFStringLiteral; otherwise the
		fast path produces a plain ConstantAst."
		| scan anyF |
		scan := position.
		anyF := false.
		[scan <= tokens size
			and: [(tokens at: scan) isString
				or: [(tokens at: scan) isFString or: [(tokens at: scan) isTString]]]] whileTrue: [
			((tokens at: scan) isFString or: [(tokens at: scan) isTString]) ifTrue: [anyF := true].
			scan := scan + 1.
		].
		anyF ifTrue: [^ self parseFStringLiteral].
		^ self parseStringLiteral
	].

	"Bytes literals"
	tok isBytes ifTrue: [
		^self parseBytesLiteral
	].

	"Ellipsis.  The value is the interned Symbol #'...' used as a compile-time
	MARKER -- ConstantAst turns it into a reference to the ``Ellipsis'' global,
	which is the singleton of the ``ellipsis'' class.  It is deliberately the one
	Symbol-valued ConstantAst in the parser, so that identity test is exact."
	(tok isOp: '...') ifTrue: [
		self advance.
		^ConstantAst new
			value: #'...';
			kind: nil;
			token: tok ; yourself
	].

	"Identifiers.  Python `_` (the conventional 'unused' name) isn't a
	valid Smalltalk identifier (Smalltalk requires letters), so rename
	it consistently at parse time — every NameAst that referred to `_`
	now refers to `___unused___`."
	tok isName ifTrue: [
		| nameSym written |
		self advance.
		nameSym := tok value asSymbol.
		"The SOURCE spelling, taken before either rename: the generated code
		 needs ``___unused___'' (or a numbered def) for ``_'', but text built
		 from the node -- the future import's annotation, a message quoting
		 the name -- says ``_'', as CPython's does.  It was taken after the
		 rename, so ``x: _'' was stored as ``___unused___''."
		written := nameSym.
		nameSym = #'_' ifTrue: [nameSym := self underscoreReadName].
		"Private-name mangling for every bare-name reference, loads and stores
		 alike -- this is the single funnel for both, so one line covers for /
		 with / walrus / comprehension targets and del as well."
		nameSym := self ___mangle___: nameSym.
		"Record the MENTION in this scope's read set.  This is the single
		funnel for every bare-name reference, which is what makes the free-
		variable set cheap to collect (see popScope).  Store targets pass
		through here too -- they are parsed as loads and retargeted later by
		setStoreCtx: -- but a name this scope binds is filtered out when the
		set is used, so the imprecision is harmless.  Not in an annotation that
		is never evaluated, which CPython does not count (___readCountsHere___)."
		self ___readCountsHere___ ifTrue: [readStack last add: nameSym].
		^NameAst new
			id: nameSym;
			writtenId: (written == nameSym ifTrue: [nil] ifFalse: [written]);
			ctx: self loadCtx;
			token: tok ; yourself
	].

	"Parenthesized expression, tuple, or generator"
	(tok isOp: '(') ifTrue: [
		^self parseParenExpr
	].

	"List or list comprehension"
	(tok isOp: '[') ifTrue: [
		^self parseListDisplay
	].

	"Dict, set, or comprehension"
	(tok isOp: '{') ifTrue: [
		^self parseDictOrSetDisplay
	].

	"A star is no atom either.  CPython's grammar admits a starred expression
	only where a rule names one -- star_expressions, a display's elements, a
	call's arguments, a subscript, a star target -- and each of those parsers
	takes the ``*'' itself.  So one met here is where no star can be:
	``not *a'', ``if *a:'', ``[x for x in *y]'', ``{*a: 1}'' are invalid
	syntax at the star, and it falls through to the end of this method."

	"A yield expression is no atom.  CPython's grammar admits one only as a
	statement, as the right-hand side of an assignment, and as a whole
	parenthesised group -- ___parseStarExpressionsOrYield___ and
	___parseParenExpr___ take those -- so one met here is inside a tuple, a
	call or an operator: ``1, yield 2'', ``f(yield 1)''."
	(tok isKeyword: 'yield') ifTrue: [
		^ self ___invalidSyntaxAt___: tok
	].

	"Await expression"
	(tok isKeyword: 'await') ifTrue: [
		| value nxt |
		self advance.
		"CPython's grammar restricts await's operand to a power expression, so
		``await await fut'' is a SyntaxError while ``await (await fut)'' is
		fine -- and at TOKEN level the two are trivially distinct: the legal
		spelling opens a parenthesis (test_coroutines' test_badsyntax_1)."
		nxt := self peek.
		(nxt notNil and: [nxt isKeyword: 'await']) ifTrue: [
			SyntaxError signal: 'invalid syntax'].
		value := self parsePrimary.
		self ___requireVersion___: 5 for: 'Await expressions are'.
		^AwaitAst new
			value: value;
			from: tok to: self lastToken ; yourself
	].

	"A STATEMENT keyword where an expression should be, as the body of a
	conditional expression: ``x = pass if 1 else 1''.  CPython's
	invalid_expression names it when an ``if ... else'' follows; the same
	shape as a statement is checkSimpleStatementTerminator:'s.  Only where an
	expression starts, not an operand: ``a + pass if b else c'' is invalid
	syntax, and so is ``(b = pass'', whose value is a bitwise_or."
	((self ___isBareStatementKeyword___: tok)
		and: [openExpressions notEmpty and: [openExpressions last = position]])
			ifTrue: [self ___signalStatementBeforeIfAt___: position].

	"An INDENT where an expression was expected is CPython's ``unexpected
	 indent'' -- an IndentationError, reported at COLUMN 1 with end_offset -1.
	 Column 1 is what suppresses the caret line: the renderer computes
	 colno = offset - 1 - (leading whitespace), which goes NEGATIVE for an
	 indented line, and CPython draws no caret at all there.  So the three-line
	 render test_bad_indentation asserts is a CONSEQUENCE of the offset, not a
	 special case in the renderer -- which is why the offset has to be 1 and not
	 the column the indent actually reached."
	^ self ___invalidSyntaxAt___: tok

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseBitwiseAnd [
	"Parse: shift_expr ('&' shift_expr)*"

	| left startTok |
	startTok := self peek.
	left := self parseShift.
	[self atOp: '&'] whileTrue: [
		| right |
		self advance.
		right := self parseShift.
		left := BinOpAst new
			left: left;
			op: BitAndAst basicNew;
			right: right;
			from: startTok to: self lastToken ; yourself.
	].
	^left

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseBitwiseOr [
	"Parse: bitwise_xor ('|' bitwise_xor)*"

	| left startTok |
	startTok := self peek.
	left := self parseBitwiseXor.
	[self atOp: '|'] whileTrue: [
		| right |
		self advance.
		right := self parseBitwiseXor.
		left := BinOpAst new
			left: left;
			op: BitOrAst basicNew;
			right: right;
			from: startTok to: self lastToken ; yourself.
	].
	^left

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseBitwiseXor [
	"Parse: bitwise_and ('^' bitwise_and)*"

	| left startTok |
	startTok := self peek.
	left := self parseBitwiseAnd.
	[self atOp: '^'] whileTrue: [
		| right |
		self advance.
		right := self parseBitwiseAnd.
		left := BinOpAst new
			left: left;
			op: BitXorAst basicNew;
			right: right;
			from: startTok to: self lastToken ; yourself.
	].
	^left

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseBlock [
	"Parse an indented block or a single-line body.
	Indented: NEWLINE INDENT stmt* DEDENT
	Single-line: simple_stmts (on same line as colon)
	Returns an array of statements."

	| stmts type aTok |
	"Check for single-line body (no NEWLINE/INDENT)"
	((aTok := self peek) notNil and: [ (type := aTok type)  ~~ #NEWLINE and: [ type ~~ #NL and: [ type ~~ #INDENT]]]) ifTrue: [
		^self parseSimpleStatements
	].
	self skipNewlines.
	self ___expectIndentedBlock___.
	stmts := self parseStatements.
	self expectType: #DEDENT.
	^stmts

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseBreak [

	| tok |
	tok := self advance. "consume 'break'"
	^BreakAst new token: tok ; yourself

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> parseBytesLiteral [
	"Parse one or more adjacent bytes tokens (implicit concatenation)."

	| startTok writeStream str ba tok |
	startTok := self peek.
	writeStream := AppendStream on: Unicode7 new.
	[ (tok := self peek) notNil and: [ tok isBytes]] whileTrue: [
		writeStream nextPutAll: self advance value.
	].
	str := writeStream contents.
	ba := ByteArray new: str size.
	1 to: str size do: [:i | ba at: i put: (str at: i) codePoint].
	^ConstantAst new
		value: ba;
		kind: nil;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - arguments' }
PythonParser >> parseCallArgList [
	"Parse function call arguments. Returns an Array of {positional. keywords}."

	^ self parseCallArgList: false

]

{ #category : 'Grail-parsing - arguments' }
PythonParser >> parseCallArgList: afterGenerator [
	"parseCallArgList, or with afterGenerator what CPython's invalid_arguments
	parses after a generator expression and a comma, before it raises
	``Generator expression must be parenthesized'': args.  An error inside
	that is the one raised (``f(a for a in b, c d)'' is the missing comma,
	#3501).  But args is a part of the argument list, so the errors
	invalid_arguments has for a whole one are not raised from in here, nor is
	a comprehension after an argument read: where it stops, it raises plain
	invalid syntax, which the caller drops."

	| args kwargs sawKeyword sawKwargsUnpack tok argStartTok openTok pending failedAt extra lastArgument |
	"The ``('' the caller has just consumed (a call's, or a class's bases'):
	a generator expression that is the sole argument spans from it (#2950)."
	openTok := self lastToken.
	args := Array new.
	kwargs := Array new.
	"Argument-ordering guards, matching CPython (test_keywordonlyarg
	testSyntaxErrorForFunctionCall).  ``sawKeyword'' tracks a ``name=value''
	keyword, ``sawKwargsUnpack'' a ``**'' splat."
	sawKeyword := false.
	sawKwargsUnpack := false.
	"A positional argument after a keyword or a ``**'' is CPython's
	invalid_arguments ``a=args ',' args'', which raises only once its second
	args has parsed as far as it will: at the furthest token read, past the
	positional argument itself (``f(k=a, b, c)'' is at the ``)''), and only if
	nothing before that raised an error of its own (``f(k=a, b c)'' is the
	missing comma).  So the message is PENDING from that argument on: the
	ordering checks it would have tripped are off, and a plain ``invalid
	syntax'' after it is where the pending error goes (#3461)."
	((tok := self peek) notNil and: [(tok isOp: ')') not]) ifTrue: [
		[[
			(self peek isOp: ')') ifTrue: [false] ifFalse: [
				argStartTok := self peek.
				"**kwargs"
				(self atOp: '**') ifTrue: [
					| kwValue |
					self advance.
					"CPython's ``'**' expression'': no walrus stands here, even in
					a call inside brackets that permit one (#3454)."
					kwValue := self ___withWalrus___: false do: [self parseExpression].
					(self atOp: '=') ifTrue: [
						self advance.
						^ self ___syntaxError___: 'cannot assign to keyword argument unpacking'
							from: argStartTok to: self ___endOfNextExpression___].
					(pending isNil and: [afterGenerator not]) ifTrue: [
						self ___signalGeneratorArgumentFrom___: (args size > 1 ifTrue: [lastArgument] ifFalse: [nil])].
					kwargs add: (KeywordAst new
						arg: nil;
						value: kwValue;
						from: argStartTok to: self lastToken ; yourself).
					sawKwargsUnpack := true.
				] ifFalse: [
				"*args"
				(self atOp: '*') ifTrue: [
					"``*x'' fills positional slots, so it may follow a keyword
					(``f(a=1, *b)'' is legal) but NOT ``**'' unpacking."
					| commaTok starValue |
					"args has no ``*'' after a ``**'', and ends before it."
					(afterGenerator and: [sawKwargsUnpack]) ifTrue: [
						^ self ___invalidSyntaxAt___: self peek].
					commaTok := self lastToken.
					self advance.
					"CPython's ``'*' expression'', which takes no walrus (#3454)."
					starValue := [self ___invalidStarExpressionIn___: [
						self ___withWalrus___: false do: [self parseExpression]]]
							on: SyntaxError do: [:ex |
								"Plain invalid syntax: the operand failed, but a prefix of it
								parsed (___invalidStarExpressionIn___:), so after a ``**''
								invalid_arguments' first alternative has its starred list:
								``f(**k, *b +)'' is iterable unpacking, from the comma to where
								the tokenizer stands, the token that stopped it (#3511)."
								((sawKwargsUnpack and: [pending isNil])
									and: [(self ___messageOf___: ex) = 'invalid syntax']) ifFalse: [ex pass].
								^ self ___signalUnpackingAfterKeywordsFrom___: commaTok
									in: openTok readTo: (self ___tokenIndexOfError___: ex)].
					(sawKwargsUnpack and: [pending isNil]) ifTrue: [
						^ self ___signalUnpackingAfterKeywordsFrom___: commaTok
							in: openTok star: (tokens indexOf: argStartTok)].
					((self atOp: ',') or: [self atOp: ')']) ifFalse: [
						self ___signalStarredTrailerErrorFrom___: (tokens indexOf: argStartTok) + 1.
						"invalid_arguments' ``args for_if_clauses'', which names the last
						of two positional arguments or more, starred ones among them
						(_PyPegen_nonparen_genexp_in_call): ``f(a, *b for b in c)'', and
						the ``*b'' of ``f(a, *b, **k for c in d)''.  One alone is plain
						invalid syntax at the ``for'' (#3947)."
						(pending isNil and: [afterGenerator not]) ifTrue: [
							self ___signalGeneratorArgumentFrom___: (args isEmpty ifTrue: [nil] ifFalse: [argStartTok])]].
					lastArgument := argStartTok.
					args add: (StarredAst new
						value: starValue;
						ctx: self loadCtx;
						from: argStartTok to: self lastToken ; yourself).
				] ifFalse: [
					| expr exprStartTok exprStart firstPositional exprFailedAt |
					"Kept so an unparenthesized generator expression can report its
					 own extent -- parseExpression has consumed it by the time the
					 ``for'' is seen."
					exprStartTok := self peek.
					exprStart := position.
					"The first argument that may be the positional one after a
					keyword or ``**''.  Where its expression fails with plain
					invalid syntax, the second args took the longest prefix that
					parses (___signalPositionalArgumentFrom___:failedAt:message:)."
					firstPositional := pending isNil and: [sawKeyword or: [sawKwargsUnpack]].
					"A POSITIONAL argument is an assignment_expression or an
					expression no ``:='' follows, so ``f(y := 5)'' is legal -- one
					of the shapes PEP 572 exists for -- with a bare name, and only
					with one: ``f(a.b := 1)'' is invalid syntax at the ``:='', with
					no named error (#name, #3255).  The keyword VALUE below takes no walrus:
					``f(a=b := 1)'' is a SyntaxError, which is why the permission
					stops here rather than covering the whole argument list."
					expr := [self ___withWalrus___: #name do: [self parseExpression]]
						on: SyntaxError do: [:ex |
							(firstPositional and: [(self ___messageOf___: ex) = 'invalid syntax'])
								ifFalse: [ex pass].
							afterGenerator ifTrue: [ex pass].
							exprFailedAt := self ___tokenIndexOfError___: ex.
							ex return: nil].
					exprFailedAt isNil ifFalse: [
						^ self ___signalPositionalArgumentFrom___: exprStart
							failedAt: exprFailedAt
							message: (self ___positionalArgumentMessage___: sawKwargsUnpack)].
					"Check for keyword argument: name=value"
					(self atOp: '=') ifTrue: [
						| name value eqTok |
						"A walrus is no ``expression'', so invalid_kwarg does not
						match it: ``f(b := 1 = 2)'' is plain invalid syntax at the
						``=''.  After a keyword or ``**'' the first pass read no
						further than the ``:='' (#3504)."
						((expr isKindOf: NamedExprAst) and: [(tokens at: exprStart + 1) isOp: ':=']) ifTrue: [
							^ self ___syntaxError___: 'invalid syntax'
								at: (firstPositional ifTrue: [tokens at: exprStart + 1] ifFalse: [self peek])].
						eqTok := self advance.
						"CPython's invalid_kwarg: only a bare name takes a keyword
						value.  True/False/None, any other expression, and a missing
						value are each refused with their own message."
						"The keyword itself, as its token: ``f((True)=1)'' is the
						expression below (#3977)."
						(#('True' 'False' 'None') anySatisfy: [:k |
							(exprStartTok isKeyword: k) and: [(tokens at: position - 2) == exprStartTok]]) ifTrue: [
								^ self ___syntaxError___: 'cannot assign to ' , exprStartTok value asString
									from: exprStartTok to: eqTok].
						"A bare NAME, that is: the name token directly before the
						``=''.  ``f((x)=2)'' parses to the same NameAst -- the
						parentheses leave no node -- and CPython still refuses it
						(``!(NAME '=') expression '=''')."
						((expr isKindOf: NameAst) and: [(tokens at: position - 2) == exprStartTok])
							ifFalse: [
								^ self ___syntaxError___:
									'expression cannot contain assignment, perhaps you meant "=="?'
									from: expr to: eqTok].
						(self peek isNil or: [(self atOp: ',') or: [self atOp: ')']]) ifTrue: [
							"invalid_arguments has this message only before its
							last alternative, so not with a positional argument
							pending: ``f(k=a, b, c=)'' is that argument, at the
							``)''."
							(pending isNil and: [afterGenerator not]) ifFalse: [
								^ self ___syntaxError___: 'invalid syntax' at: self peek].
							^ self ___syntaxError___: 'expected argument value expression'
								from: exprStartTok to: eqTok].
						"The keyword's RAW spelling, from its own token: expr is a NameAst
						 that parseAtom has MANGLED, and CPython never mangles a call-site
						 keyword -- ``self.f(__a=1)'' inside class C passes __a, which is
						 why it is a TypeError against a mangled parameter.  ``_'' is passed
						 as ``_'' too, not as the parser's ``___unused___'': a parameter
						 ``_'' binds a keyword by its written name (ArgAst >> pythonName),
						 and a ``**kwargs'' callee sees the key the source wrote (#2806)."
						name := (expr isKindOf: NameAst)
							ifTrue: [exprStartTok notNil
								ifTrue: [exprStartTok value asString]
								ifFalse: [NameAst ___writtenSpellingOf___: expr id]]
							ifFalse: [nil].
						"A REPEATED keyword is the code generator's error, not the
						parser's (ModuleAst class >> ___validateKeywords___:), so a
						parse error later in the source is the one CPython reports:
						``dict(x=34, x=1, y=2); x $ y'' is invalid syntax."
						sawKeyword := true.
						"Explicitly FORBIDDEN even though the call as a whole
						permits one: the value of ``name=...'' is a plain test."
						value := self ___withWalrus___: false do: [self parseExpression].
						"invalid_kwarg once more: a keyword's value running on into a
						comprehension -- ``dict(a = i for i in range(10))'' -- is a
						likely ``=='' or ``:='', underlined from the name through the
						``='' (Grammar/python.gram:1213-1214).  Grail reported a bare
						``invalid syntax'' at the ``for''."
						((self atKeyword: 'for') or: [self atKeyword: 'async']) ifTrue: [
							self ___lastTokenOfArgumentClauses___.
							^ self ___syntaxError___:
								'invalid syntax. Maybe you meant ''=='' or '':='' instead of ''=''?'
								from: exprStartTok to: eqTok].
						"From the name: the node is what ``keyword argument
						repeated'' is reported over, as CPython's keyword is."
						kwargs add: (KeywordAst new
							arg: name;
							value: value;
							from: exprStartTok to: self lastToken ; yourself).
					] ifFalse: [
						| atComprehension isWalrus |
						atComprehension := (self atKeyword: 'for') or: [self atKeyword: 'async'].
						isWalrus := (expr isKindOf: NamedExprAst)
							and: [(tokens at: exprStart + 1) isOp: ':='].
						"A bare positional argument may not follow a keyword or
						``**'' unpacking: the error is pending from here.  Not when
						a comprehension follows: invalid_arguments tries that
						alternative first, so ``f(k=a, b for b in c)'' is the
						unparenthesized generator expression, below.  But it takes
						an ``expression'', which a walrus is not, so ``f(k=a, b := 1
						for b in c)'' is the positional argument (#3948)."
						(firstPositional and: [atComprehension not or: [isWalrus]]) ifTrue: [
							pending := self ___positionalArgumentMessage___: sawKwargsUnpack].
						"Check for comprehension in generator expression — either ``for`` or ``async for``"
						atComprehension ifTrue: [
							| generators genEndTok |
							"After the pending argument the generator expression
							alternatives cannot span it, so the ``for'' is where the
							second args stopped: ``f(k=a, b, c for c in d)''."
							(pending isNil and: [afterGenerator not]) ifFalse: [
								^ self ___syntaxError___: 'invalid syntax' at: self peek].
							(args isEmpty and: [kwargs isEmpty]) ifFalse: [
								firstPositional ifTrue: [
									"Where no clause parses it is the positional argument
									after all, at the token that stopped the clauses."
									failedAt := self ___failureOfArgumentClauses___.
									failedAt isNil ifFalse: [
										^ self ___syntaxErrorAtLastToken___: (self ___positionalArgumentMessage___: sawKwargsUnpack)
											at: (tokens at: (failedAt min: tokens size))]].
								self ___signalGeneratorArgumentFrom___: (self ___nodeOr___: exprStartTok of: expr)].
							generators := self parseComprehensions.
							genEndTok := self lastToken.
							"A BARE generator expression is legal only as the SOLE
							 argument: ``f(x for x in y)'' is fine, ``f(a, x for x in
							 y)'' and ``f(x for x in y, z)'' are not.  Grail built the
							 GeneratorExpAst either way, so it silently accepted code
							 CPython refuses -- and the meaning it gave the accepted
							 form is not obviously the one the author intended.
							 Reported over the genexp's own extent, which is what
							 CPython underlines."
							(self peek notNil and: [self peek isOp: ',']) ifTrue: [
								"The rule for a first argument takes no walrus, and the
								one that does needs two arguments."
								isWalrus ifTrue: [^ self ___syntaxError___: 'invalid syntax' at: self peek].
								self ___checkArgumentsAfterGenerator___.
								self ___signalSyntaxError___:
									'Generator expression must be parenthesized'
									from: (self ___nodeOr___: exprStartTok of: expr) to: genEndTok].
							"CPython's node spans the call's parentheses, from the
							 ``('' to the ``)'' that has to come next.  It used to be
							 the clauses' last token alone, and its line is what the
							 expression's code object reports as co_firstlineno
							 (#2950)."
							args add: (self ___noteGeneratorScope___: (GeneratorExpAst new
								elt: expr;
								generators: generators;
								from: openTok
								to: ((self peek notNil and: [self peek isOp: ')'])
									ifTrue: [self peek]
									ifFalse: [self lastToken]) ; yourself)).
						] ifFalse: [
							args add: expr.
							lastArgument := self ___nodeOr___: exprStartTok of: expr.
						].
					].
				]].
				"A comma, or the end of the list.  It was optional, so ``f(a b)''
				compiled; CPython's invalid_expression calls it a missing comma
				(___signalMissingCommaBefore___:)."
				(self matchOp: ',') ifFalse: [
					(self peek isNil or: [self atOp: ')']) ifFalse: [
						"CPython's missing-comma rule reads an expression here
						and gives up, and the pending error goes as far as that
						read: ``f(k=a, b lambda)'' is at the ``)''."
						pending isNil ifFalse: [extra := self ___reachOfExpressionAt___: position].
						^ self ___invalidSyntaxAt___: self peek]].
				true
			]
		] whileTrue]
			on: SyntaxError do: [:ex |
				(pending notNil and: [(self ___messageOf___: ex) = 'invalid syntax'])
					ifFalse: [ex pass].
				failedAt := self ___tokenIndexOfError___: ex.
				extra isNil ifFalse: [failedAt := failedAt max: extra].
				ex return: nil].
	].
	pending isNil ifFalse: [
		afterGenerator ifTrue: [^ self ___syntaxError___: 'invalid syntax' at: self peek].
		^ self ___syntaxErrorAtLastToken___: pending
			at: (tokens at: ((failedAt isNil ifTrue: [position] ifFalse: [failedAt]) min: tokens size))].
	^Array with: args with: kwargs

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseCaseBlock [
	"Parse: case PATTERNS [if GUARD] ':' BLOCK

	``case'' is a soft keyword too, but unambiguous here -- nothing else
	may open a statement inside a match body."

	| tok range pattern guard body |
	tok := self peek.
	"Anything else in a match body is CPython's plain invalid syntax, at it:
	``match x:'' over an indented ``y = 3''."
	(tok notNil and: [tok isName and: [tok value = 'case']]) ifFalse: [
		^ self ___invalidSyntaxAt___: tok].
	self advance.
	range := self ___noteCasePatternStart___.
	pattern := self parseMatchPatterns.
	range isNil ifFalse: [range at: 2 put: position].
	guard := nil.
	"guard: 'if' named_expression -- a walrus is allowed bare, as in an
	``if'' or ``while'' condition."
	(self matchKeyword: 'if') ifTrue: [
		guard := self ___withWalrus___: true do: [self parseExpression]].
	self ___expectColon___: '''case'' statement' header: tok forced: false.
	body := self parseBlock.
	^MatchCaseAst new
		pattern: pattern;
		guard: guard;
		body: (self wrapSuite: body);
		from: tok to: self lastSpanToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseCaseBlocks [
	"The indented run of ``case'' clauses that forms a match body."

	| cases |
	self expectType: #NEWLINE.
	self skipNewlines.
	self ___expectIndentedBlock___.
	cases := Array new.
	self skipNewlines.
	[(self peek notNil)
		and: [self peek isEndMarker not
		and: [self peekType ~~ #DEDENT]]] whileTrue: [
			cases := cases copyWith: self parseCaseBlock.
			self skipNewlines].
	self peekType == #DEDENT ifTrue: [self advance].
	^cases

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseClassDef [
	"Parse: class name[(bases)]: body"

	^self parseClassDefWithDecorators: Array new

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseClassDefWithDecorators: decorators [
	"Parse a class definition with already-parsed decorators."

	| tok nameTok bases keywords body block variables writes blocking scope  classTypeParams |	tok := self advance. "consume 'class'"
	nameTok := self expectType: #NAME.
	"``class _:`` -- same parse-time rename as def _ / NameAst reads."
	nameTok value = '_' ifTrue: [nameTok value: self underscoreDefName asString].
	self declareWrite: nameTok value asSymbol.
	"KEEP the PEP 695 parameter names.  skipTypeParams already ANSWERS them --
	the def parser has stored them since __type_params__ became observable --
	and the class parser threw them away and set an empty array, so
	``class A[T]'' recorded nothing and A.__type_params__ could not exist."
	classTypeParams := self skipTypeParams.
	bases := Array new.
	keywords := Array new.
	(self matchOp: '(') ifTrue: [
		| result openIdx |
		openIdx := position - 1.
		result := [self parseCallArgList] on: SyntaxError do: [:ex |
			self ___signalGeneratorInBasesAt___: openIdx error: ex.
			ex pass].
		(result first size = 1 and: [(result first first isKindOf: GeneratorExpAst)
			and: [result first first position = (tokens at: openIdx) position]])
				ifTrue: [self ___signalGeneratorInBasesAt___: openIdx error: nil].
		bases := result first.
		keywords := result last.
		self expect: #OP value: ')'.
	].
	self ___expectColon___: 'class definition' header: tok forced: false.
	self pushScope.
	classNesting := classNesting + 1.
	"PRIVATE-NAME MANGLING is scoped to the class BODY, and only to it: the
	 name, bases, keywords and decorators above were parsed in the ENCLOSING
	 class's scope and mangle with that one (CPython compiles them there), so
	 the push happens here and not before them.  A separate stack rather than
	 classNesting because that count is ZEROED around every def body, while
	 mangling has to reach into method bodies -- CPython's rule is lexical."
	self ___mangleClassStack___ add: nameTok value asSymbol.
	body := [self parseBlock] ensure: [self ___mangleClassStack___ removeLast].
	classNesting := classNesting - 1.
	scope := self popScope.
	variables := scope at: 1.
	writes := scope at: 2.
	blocking := scope at: 3.
	block := BlockAst new
		body: body;
		variables: variables;
		writes: writes;
		hasReturnBlocking: blocking;
		globalNames: (scope at: 4);
		reads: (scope at: 5);
		nonlocalNames: (scope at: 6);
		yourself.
	^ self ___recordDecoratorLines___: decorators on: (ClassDefAst new
		name: nameTok value asSymbol;
		bases: bases;
		keywords: keywords;
		body: block;
		decorator_list: decorators;
		type_params: (classTypeParams ifNil: [Array new]);
		from: tok to: self lastSpanToken ; yourself)

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseComparison [
	"Parse: bitwise_or (comp_op bitwise_or)*"

	| left startTok ops comparators |
	startTok := self peek.
	left := self parseBitwiseOr.
	ops := Array new.
	comparators := Array new.
	[self peekComparisonOp notNil] whileTrue: [
		| op right |
		op := self parseComparisonOp.
		right := self parseBitwiseOr.
		ops add: op.
		comparators add: right.
	].
	ops isEmpty ifTrue: [^left].
	^CompareAst new
		left: left;
		cmpopList: ops;
		comparatorList: comparators;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseComparisonOp [
	"Parse a comparison operator and return its AST node."

	| tok |
	tok := self peek.
	(tok isOp: '==') ifTrue: [self advance. ^EqAst basicNew].
	(tok isOp: '!=') ifTrue: [
		barryAsFlufl == true ifTrue: [
			^ self ___syntaxError___: 'with Barry as BDFL, use ''<>'' instead of ''!=''' at: tok].
		self advance. ^NotEqAst basicNew].
	(tok isOp: '<') ifTrue: [
		| nxt |
		"``<>'' is two tokens to the lexer.  Adjacent, they are CPython's
		invalid_noteq (gh-151464): a suggestion of ``!='' -- or, after ``from
		__future__ import barry_as_FLUFL'', the inequality itself."
		nxt := position + 1 <= tokens size ifTrue: [tokens at: position + 1] ifFalse: [nil].
		(nxt notNil and: [(nxt isOp: '>') and: [nxt position = (tok position + 1)]]) ifTrue: [
			barryAsFlufl == true ifTrue: [self advance; advance. ^ NotEqAst basicNew].
			^ self ___syntaxError___: 'invalid syntax.  Maybe you meant ''!='' instead of ''<>''?'
				from: tok to: nxt].
		self advance. ^LtAst basicNew].
	(tok isOp: '<=') ifTrue: [self advance. ^LtEAst basicNew].
	(tok isOp: '>') ifTrue: [self advance. ^GtAst basicNew].
	(tok isOp: '>=') ifTrue: [self advance. ^GtEAst basicNew].
	(tok isKeyword: 'in') ifTrue: [self advance. ^InAst basicNew].
	(tok isKeyword: 'is') ifTrue: [
		self advance.
		(self matchKeyword: 'not') ifTrue: [^IsNotAst basicNew].
		^IsAst basicNew
	].
	(tok isKeyword: 'not') ifTrue: [
		self advance.
		self expect: #KEYWORD value: 'in'.
		^NotInAst basicNew
	].
	SyntaxError signal: 'Expected comparison operator'.

]

{ #category : 'Grail-parsing - comprehensions' }
PythonParser >> parseComprehensions [
	"Parse one or more 'for target in iter [if cond]*' or
	'async for target in iter [if cond]*' clauses."

	| generators |
	generators := Array new.
	[(self atKeyword: 'for') or: [self atKeyword: 'async']] whileTrue: [
		| forTok target iter ifs isAsync |
		isAsync := 0.
		(self atKeyword: 'async') ifTrue: [
			self advance.
			isAsync := 1.
		].
		forTok := self advance. "consume 'for'"
		target := self ___parseForTargets___: true.
		"Comprehension targets are comprehension-local in Python 3 —
		flag the registration so declareWrite: keeps them out of the
		enclosing scope's write set (see declareWrite:).  Save/restore
		rather than set/clear: nothing nests inside a target pattern,
		but restoring the prior value is future-proof and free."
		[ | saved |
			saved := inCompTarget.
			inCompTarget := true.
			[self setStoreCtx: target] ensure: [inCompTarget := saved]
		] value.
		self expect: #KEYWORD value: 'in'.
		iter := self parseDisjunction.
		"An UNPARENTHESISED walrus in the iterable -- ``[i + 1 for i in i := [1,2]]''.
		CPython's grammar cannot reach it and reports plain ``invalid syntax'',
		measured on 3.14.6 for list, set and generator displays alike.  Grail
		reported ``Expected OP ']' but got OP ':=''', which the CPython test
		matching on ``invalid syntax'' cannot see (test_named_expressions
		test_named_expression_invalid_16)."
		(self atOp: ':=') ifTrue: [
			"At the ``:='', over both its characters (#3454)."
			^ self ___syntaxError___: 'invalid syntax' at: self peek].
		ifs := Array new.
		[self atKeyword: 'if'] whileTrue: [
			self advance.
			ifs add: self parseDisjunction.
		].
		isAsync = 1 ifTrue: [self ___requireVersion___: 6 for: 'Async comprehensions are'].
		generators add: (ComprehensionAst new
			target: target;
			iter: iter;
			ifs: ifs;
			is_async: isAsync;
			yourself).
	].
	^generators

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseConjunction [
	"Parse: inversion ('and' inversion)*"

	| left startTok values |
	startTok := self peek.
	left := self parseInversion.
	(self atKeyword: 'and') ifFalse: [^left].
	values := Array new.
	values add: left.
	[self matchKeyword: 'and'] whileTrue: [
		values add: self parseInversion.
	].
	^AndAst new
		values: values;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseContinue [

	| tok |
	tok := self advance. "consume 'continue'"
	^ContinueAst new token: tok ; yourself

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseDecorated [
	"Parse a decorated function or class definition."

	| decorators |
	decorators := self parseDecorators.
	(self atKeyword: 'def') ifTrue: [
		^self parseFunctionDefWithDecorators: decorators
	].
	(self atKeyword: 'class') ifTrue: [
		^self parseClassDefWithDecorators: decorators
	].
	(self atKeyword: 'async') ifTrue: [
		| funcNode asyncTok |
		asyncTok := self advance. "consume 'async'"
		funcNode := self parseFunctionDefWithDecorators: decorators.
		funcNode ___startAt___: asyncTok.
		self ___markAsyncFunctionDef: funcNode.
		^funcNode
	].
	^ self ___invalidSyntaxAt___: self peek

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseDecorators [
	"Parse decorator list: @expr NEWLINE ..."

	| decorators |
	decorators := Array new.
	[self atOp: '@'] whileTrue: [
		self advance. "consume '@'"
		"PEP 614 made a decorator an arbitrary expression, and the
		production is namedexpr_test -- so ``@x := y'' is legal, which
		test_decorators asserts."
		decorators add: (self ___withWalrus___: true do: [self parseExpression]).
		self skipNewlines.
	].
	^decorators

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseDelete [
	"Parse: del target_list"

	| tok targets expr bad start failedAt |
	tok := self advance. "consume 'del'"
	start := position.
	targetsStart := start.
	"Parsed as CPython's invalid_del_stmt reads it -- star_expressions -- so
	that a target that cannot be deleted is named and placed: ``del f()'' is
	``cannot delete function call''.  Primaries alone accepted it, and
	``del (a if b else c)'' compiled.  Where that parse fails with plain
	invalid syntax, the error is worked out again after it has unwound
	(___refuseDeleteFrom___:failedAt:)."
	expr := [self parseStarExpressions]
		on: SyntaxError do: [:ex |
			(self ___messageOf___: ex) = 'invalid syntax' ifFalse: [ex pass].
			failedAt := position.
			ex return: nil].
	failedAt isNil ifFalse: [^ self ___refuseDeleteFrom___: start failedAt: failedAt].
	"CPython's first pass reads del_targets, which are not comparisons, so a
	bare ``not'' after a target is where its generic error lands: ``del a
	not'' is invalid syntax at the ``not'' (___tokenReadPast___:).  Inside
	brackets the comparison has already failed."
	bareNotIndex := nil.
	"CPython reads the targets as expressions before it names one, and raises
	there what it meets after the last: ``del 1 {b: }'' (#3605), ``del 1 {b
	c}'' (#3726)."
	self ___signalRuleErrorBefore___: self peek.
	bad := self ___invalidTarget___: expr kind: #del.
	bad isNil ifFalse: [
		^ self ___syntaxError___: 'cannot delete ' , (self ___exprName___: bad) node: bad].
	targets := ((expr isKindOf: TupleAst) and: [(self ___isParenthesizedTuple___: expr) not])
		ifTrue: [expr elts asArray]
		ifFalse: [Array with: expr].
	targets := targets collect: [:each | self setDelCtx: each].
	^DeleteAst new
		targets: targets;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> parseDictDisplayFromStar: startTok [
	"Parse dict display starting with **unpack.

	What follows ``**'' is a bitwise_or, not an expression
	(Grammar/python.gram:1017-1019), here and in ___parseDictOrSetDisplay___:
	``{**a or b}'' is invalid syntax at the ``or''.  Grail accepted it."

	| keys values starTok |
	keys := Array new.
	values := Array new.
	starTok := self advance. "consume '**'"
	keys add: nil.
	values add: self parseBitwiseOr.
	((self atKeyword: 'for') or: [self atKeyword: 'async']) ifTrue: [
		^ self ___refuseDictComprehensionOf___: starTok].
	[self matchOp: ','] whileTrue: [
		(self atOp: '}') ifFalse: [
			(self atOp: '**') ifTrue: [
				self advance.
				keys add: nil.
				values add: self parseBitwiseOr.
			] ifFalse: [
				keys add: self ___parseDictKey___.
				self ___expectDictColonAfter___: keys last.
				values add: self ___parseDictValue___.
			].
		].
	].
	self expect: #OP value: '}'.
	^DictAst new
		keys: keys;
		values: values;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> parseDictOrSetDisplay [
	"Parse dict/set display: {k:v, ...}, {expr, ...}, {k:v for ...}, {expr for ...}"
	"Contents are namedexpr_test: a walrus is legal inside any
	grouping, which is what makes ``(x := 5)'' the legal spelling of
	the statement CPython rejects bare."
	^ self ___withWalrus___: true do: [self ___parseDictOrSetDisplay___]

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseDisjunction [
	"Parse: conjunction ('or' conjunction)*"

	| left startTok values |
	startTok := self peek.
	left := self parseConjunction.
	(self atKeyword: 'or') ifFalse: [^left].
	values := Array new.
	values add: left.
	[self matchKeyword: 'or'] whileTrue: [
		values add: self parseConjunction.
	].
	^OrAst new
		values: values;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseElif [
	"Parse an elif clause as a nested IfAst."

	| tok test body orelse |
	tok := self advance. "consume 'elif'"
	"An elif condition is a namedexpr_test exactly as ``if'' is --
	Django writes ``elif query_string := extra.pop(...)'' and the first cut
	of this gate refused it, which is how four Django tests found the
	omission."
	test := self ___withWalrus___: true do: [self parseExpression].
	self ___checkStrayEquals___: test.
	self ___expectColon___: '''elif'' statement' header: tok forced: false.
	body := self parseBlock.
	orelse := Array new.
	"SkippingNewlines, because a SINGLE-LINE suite leaves its trailing NEWLINE
	unconsumed -- ``if x: a = 1'' followed by ``else:'' looked at that NEWLINE,
	found no continuation, and let the else fall out to statement level as
	``Unexpected token: KEYWORD else''.  Both spellings of the else body were
	rejected, and so was elif, because the header line is what decides it: the
	block form worked all along.  parseTry hit this first and
	atKeywordSkippingNewlines: was added for it; the conditional and loop
	statements needed the same treatment.  It consumes the newlines only when
	the keyword really follows, so an if with no else keeps its position."
	(self atKeywordSkippingNewlines: 'elif') ifTrue: [
		orelse := Array with: self parseElif.
	] ifFalse: [
		((self atKeywordSkippingNewlines: 'else') and: [self matchKeyword: 'else']) ifTrue: [
			self ___expectColon___: '''else'' statement' header: self lastToken forced: true.
			orelse := self parseBlock.
		].
	].
	^IfAst new
		test: test;
		body: (self wrapSuite: body);
		orelse: (self wrapSuite: orelse);
		from: tok to: self lastSpanToken ; yourself

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseExpression [
	"Parse an expression (handles ternary if/else, lambda, and walrus :=)."

	| tok startTok expr mode inner parse |
	tok := self peek.
	startTok := tok.
	"A lambda is parsed here rather than returned from here, so that a
	``:='' AFTER it still reaches the check below.  ``(lambda: x := 1)'' is
	a SyntaxError CPython names precisely -- ``cannot use assignment
	expressions with lambda'' -- and returning early made the whole
	construct invisible to it."
	parse := [(tok notNil and: [tok isKeyword: 'lambda'])
		ifTrue: [self parseLambda]
		ifFalse: [self parseTernary]].
	"The walrus mode decides the ``:='' after the expression; what is nested
	inside it sees ___walrusModeInside___:."
	mode := walrusAllowed.
	inner := self ___walrusModeInside___: mode.
	expr := inner == mode
		ifTrue: [parse value]
		ifFalse: [self ___withWalrus___: inner do: parse].
	"A call's argument is no named_expression, though one may stand inside it
	(#name), so invalid_named_expression reads nothing after its ``='' (#3502)."
	mode == #name ifTrue: [expressionHeadNamed := false].
	tok := self peek.
	(tok notNil and: [tok isOp: ':=']) ifTrue: [
		^ self ___walrusAfter___: expr from: startTok at: tok mode: mode].
	^expr

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> parseExpressionOrAssignment [
	"Parse an expression statement, assignment, augmented assignment, or annotated assignment."

	| startTok expr tok |
	startTok := self peek.
	targetsStart := position.
	expr := self ___parseStatementHead___.

	tok := self peek.

	"Augmented assignment: +=, -=, *=, /=, //=, %=, **=, &=, |=, ^=, <<=, >>=, @="
	(tok notNil and: [tok type == #OP and: [
		#('+=' '-=' '*=' '/=' '//=' '%=' '**=' '&=' '|=' '^=' '<<=' '>>=' '@=') includes: tok value]]) ifTrue: [
		| opTok opStr opClass value |
		opTok := self advance.
		"CPython checks ``@='' as it reads the token (its augassign rule)."
		opTok value = '@=' ifTrue: [
			self ___requireVersion___: 5 for: 'The ''@'' operator is' at: opTok].
		opStr := opTok value copyFrom: 1 to: opTok value size - 1. "Remove the '='"
		opClass := self operatorClassFor: opStr.
		"CPython: augassign ~ (yield_expr | star_expressions), so
		``t += 1, 2'' adds a tuple -- the same right-hand side as the
		annotated form below (#1419)."
		value := self ___parseStarExpressionsOrYield___.
		"CPython: an augmented-assignment target must be a single Name,
		Attribute, or Subscript.  A tuple/list/starred target (``x, b += 3'')
		is a SyntaxError, not an unpacking assignment."
		((expr isKindOf: NameAst)
			or: [(expr isKindOf: AttributeAst)
			or: [expr isKindOf: SubscriptAst]]) ifFalse: [
				^ self ___syntaxError___: '''' , (self ___exprName___: expr)
					, ''' is an illegal expression for augmented assignment'
					node: expr].
		self setStoreCtx: expr.
		^AugAssignAst new
			target: expr;
			op: opClass basicNew;
			value: value;
			from: startTok to: self lastToken ; yourself
	].

	"Annotated assignment: x: int = value"
	(tok notNil and: [tok isOp: ':']) ifTrue: [
		| colonTok annotation value simple aTok |
		colonTok := self advance.
		"After a target that cannot be annotated, CPython's first pass reads no
		annotation (#3424)."
		(self ___canBeAnnotated___: expr) ifFalse: [
			^ self ___refuseAnnotationOf___: expr from: startTok after: colonTok].
		"Check this isn't a walrus operator :="
		((aTok := self peek) notNil and: [ aTok isOp: '=']) ifFalse: [
			"An annotation is an expression, never starred: ``x: *b'' is
			invalid syntax at the star (only ``*args'' takes one)."
			(self atOp: '*') ifTrue: [^ self ___invalidSyntaxAt___: self peek].
			"In a function body (classNesting is zeroed around one, and the
			module is the bottom scope) an annotation is never evaluated."
			annotation := self ___parseAnnotation___: (classNesting = 0 and: [readStack size > 1]).
			value := nil.
			"CPython's annotated_rhs is yield_expr | star_expressions: a bare
			tuple, starred items included (``x: tuple = -1, None'', valid
			since 3.8).  A single expression made the comma a SyntaxError,
			which was the first thing keeping pyparsing from importing (#1419)."
			(self matchOp: '=') ifTrue: [
				value := self ___parseStarExpressionsOrYield___.
			].
			self ___checkAnnotationTarget___: expr.
			"``(x): int = 1'' is NOT simple: CPython evaluates the annotation
			and binds x, but records nothing in __annotations__.  The parens
			are gone from the tree, so the statement's first token says it."
			simple := ((expr isKindOf: NameAst) and: [(startTok isOp: '(') not])
				ifTrue: [1] ifFalse: [0].
			"A Name target is BOUND only when the annotation is simple or there
			is a value (Python/symtable.c:2024-2034), so ``(x): int'' alone
			binds nothing and a later read of x is the enclosing scope's -- a
			NameError, not an UnboundLocalError, for a name bound nowhere."
			"So is a bare ``x: int'' in a CLASS body, simple or not: the symtable
			marks x local there, but a class body looks every name up in its
			namespace and then globals, and nothing was stored -- so a later
			read is the enclosing scope's NameError.  Declared, the read
			compiled to a temp the class body does not have, and the class
			failed to compile: ``undefined symbol x''."
			((expr isKindOf: NameAst) and: [value isNil
				and: [simple = 0 or: [classNesting > 0]]])
				ifTrue: [expr ctx: self storeCtx]
				ifFalse: [self setStoreCtx: expr].
			self ___requireVersion___: 6 for: (simple = 1
				ifTrue: ['Variable annotation syntax is']
				ifFalse: ['Variable annotations syntax is']).
			^AnnAssignAst new
				target: expr;
				annotation: annotation;
				value: value;
				simple: simple;
				from: startTok to: self lastToken ; yourself
		].
	].

	"Regular assignment: x = value (possibly chained: x = y = value)"
	(tok notNil and: [tok isOp: '=']) ifTrue: [
		| targets value equalsIndex |
		(self ___invalidTarget___: expr kind: #star) isNil
			ifFalse: [self ___checkFirstAssignTarget___: expr].
		targets := Array new.
		self setStoreCtx: expr.
		targets add: expr.
		equalsIndex := position.
		[self matchOp: '='] whileTrue: [
			| nextExpr aTok |
			targetsStart := position.
			nextExpr := self ___parseStarExpressionsOrYield___.
			"Check if followed by another '=' - if so, this is another target"
			((aTok := self peek) notNil and: [ aTok isOp: '=']) ifTrue: [
				(nextExpr isKindOf: YieldAst) | (nextExpr isKindOf: YieldFromAst) ifTrue: [
					^ self ___syntaxError___: 'assignment to yield expression not possible'
						node: nextExpr].
				"A later target that cannot be assigned to fails the statement,
				and the first ``='' may be the error then: ``x = a or b = 1''
				(#3978)."
				(self ___invalidTarget___: nextExpr kind: #star) isNil ifFalse: [
					self ___lookAheadAt___: equalsIndex do: [
						self ___checkEqualsAfterFirstTarget___: expr]].
				self setStoreCtx: nextExpr.
				targets add: nextExpr.
			] ifFalse: [
				value := nextExpr.
			].
		].
		value ifNil: [value := targets removeLast].
		^AssignAst new
			targets: targets;
			value: (GenericClassAst valueOf: value for: targets scope: lastTypeParamScope);
			type_comment: (self ___claimTypeCommentBefore___: self peek);
			from: startTok to: self lastToken ; yourself
	].

	"NO statement-level walrus.  ``x := 0'' as a statement is a
	SyntaxError in CPython -- the parenthesised ``(x := 0)'' is the legal
	spelling.  A ``:='' after an expression was refused as the head was
	parsed (___parseStatementHead___); one that reaches here follows a
	starred item, which takes none (``*a := 1'')."
	(tok notNil and: [tok isOp: ':=']) ifTrue: [
		^ self ___invalidSyntaxAt___: tok].

	"Expression statement"
	^ExprAst new
		value: expr;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseFactor [
	"Parse: ('+' | '-' | '~') factor | power"

	| tok |
	tok := self peek.
	(tok notNil and: [tok isOp: '+']) ifTrue: [
		| operand |
		self advance.
		self ___rejectNotOperand___: false.
		operand := self parseFactor.
		^UAddAst new
			operand: operand;
			from: tok to: self lastToken ; yourself
	].
	(tok notNil and: [tok isOp: '-']) ifTrue: [
		| operand |
		self advance.
		self ___rejectNotOperand___: false.
		operand := self parseFactor.
		^USubAst new
			operand: operand;
			from: tok to: self lastToken ; yourself
	].
	(tok notNil and: [tok isOp: '~']) ifTrue: [
		| operand |
		self advance.
		self ___rejectNotOperand___: false.
		operand := self parseFactor.
		^InvertAst new
			operand: operand;
			from: tok to: self lastToken ; yourself
	].
	^self parsePower

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseFor [
	"Parse: for target in iter: body [else: body]"

	| tok target iter body orelse typeComment |
	tok := self advance. "consume 'for'"
	target := self ___parseForTargets___: false.
	self setStoreCtx: target.
	self expect: #KEYWORD value: 'in'.
	iter := self parseStarExpressions.
	self ___expectColon___: '''for'' statement' header: tok forced: false.
	typeComment := self ___claimHeaderTypeComment___.
	body := self parseBlock.
	orelse := Array new.
	"SkippingNewlines -- see parseIf.  A single-line suite leaves its trailing
	NEWLINE unconsumed, so ``for i in x: pass'' followed by ``else:'' never
	matched here."
	((self atKeywordSkippingNewlines: 'else') and: [self matchKeyword: 'else']) ifTrue: [
		self ___expectColon___: '''else'' statement' header: self lastToken forced: true.
		orelse := self parseBlock.
	].
	^ForAst new
		target: target;
		iter: iter;
		body: (self wrapSuite: body);
		orelse: (self wrapSuite: orelse);
		type_comment: typeComment;
		from: tok to: self lastSpanToken ; yourself

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseFromImportName [
	"Parse: NAME ['as' NAME]"

	| nameTok asName |
	nameTok := self expectType: #NAME.
	asName := nil.
	(self matchKeyword: 'as') ifTrue: [
		self ___checkImportTarget___.
		asName := self advance value asSymbol.
		"``as _'' must track NameAst's parse-time rename of ``_'' —
		reads of the alias emit ___unused___, so the binding has to
		land there too (``from django.utils.translation import
		gettext_lazy as _'')."
		asName == #'_' ifTrue: [asName := self underscoreBindName].
		asName := self ___mangle___: asName.
	].
	"Both halves are mangled.  Measured on 3.14.6, ``from modx import __spam''
	 inside class C looks up _C__spam IN THE MODULE and binds _C__spam -- the
	 imported name is an identifier in the class body like any other."
	^AliasAst new
		name: (self ___mangle___: nameTok value asSymbol);
		asName: asName;
		from: nameTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> parseFStringLiteral [
	"Parse a sequence of one or more adjacent string-like tokens
	(STRING / FSTRING) and emit a concatenation chain.  Each
	``{expr}`` inside an FSTRING becomes ``str(expr)`` (or
	``repr(expr)`` / ``ascii(expr)`` for ``!r`` / ``!a``); a
	format spec wraps as ``format(value, 'spec')``.  ``{{`` /
	``}}`` escape to literal ``{`` / ``}``.

	Implicit concatenation (``f'a' 'b' f'c'``) is supported by
	walking forward while the token is STRING or FSTRING."

	| startTok tok value parts pos len ch result converted
	  innerParser exprAst exprText conversion formatSpec exprStart
	  specBuf inSpec aTok innerSource debugEq rawExpr lead leadNewlines
	  lambdaField specSets
	  wrapped anchor sawT sawF sourceText
	  astSpans contentSpan segStart pending addLiteral closeSegment srcOpen srcClose specColon |
	startTok := self peek.
	parts := OrderedCollection new.
	sawT := false.
	sawF := false.
	"For ast.parse, where each part of the JoinedStr has a span of its own
	(___joinedStrFromParts___:from:spans:), the source span of each literal
	piece.  The literal text between two fields -- or between a quote and a
	field -- is one SEGMENT of the source, its escapes decoded and its doubled
	braces collapsed, so its pieces are placed when the segment ends: at the
	next field's brace or the closing quote.  segStart nil means the segment's
	start is not known, and its pieces keep the token's position."
	astSpans := self ___parsingForAst___ ifTrue: [IdentityDictionary new] ifFalse: [nil].
	astSpans notNil ifTrue: [pending := OrderedCollection new].
	addLiteral := [:text | | part |
		part := #literal -> text.
		parts add: part.
		astSpans notNil ifTrue: [pending add: part].
		part].
	closeSegment := [:segEnd |
		(astSpans notNil and: [segStart notNil and: [segEnd notNil and: [segEnd >= segStart]]])
			ifTrue: [| span |
				span := self ___fstringSpanFrom___: segStart to: segEnd in: tok.
				pending do: [:part | astSpans at: part put: span]].
		astSpans notNil ifTrue: [pending := OrderedCollection new]].
	[(aTok := self peek) notNil and: [aTok isString or: [aTok isFString or: [aTok isTString]]]] whileTrue: [
		tok := self advance.
		tok isTString ifTrue: [sawT := true].
		tok isFString ifTrue: [sawF := true].
		value := tok value.
		len := value size.
		(tok isFString or: [tok isTString]) ifFalse: [
			"Plain string token — append as a literal segment.  Its span is the
			whole token, prefix and quotes included, as CPython's is."
			(addLiteral value: value) ifNotNil: [:part |
				(astSpans notNil and: [tok endPosition notNil]) ifTrue: [
					astSpans at: part put: (self ___fstringSpanFrom___: tok position
						to: tok endPosition in: tok)]].
			astSpans notNil ifTrue: [pending := OrderedCollection new].
		] ifTrue: [
	"CPython's lexer refuses the string that would nest too deep as it opens,
	at its quote.  A field's child parse reads that string, so here the error
	is the child's, moved onto each enclosing field in turn
	(___signalFieldError___:in:token:field:at:).  Without the limit, the
	recursion through every child parse exhausted the stack instead."
	(tok isFormatSpec not
		and: [self ___fstringNesting___ + 1 >= self class maximumFStringNesting])
			ifTrue: [| quote |
				quote := tok position.
				[quote < source size and: [((source at: quote) == $' or: [(source at: quote) == $"]) not]]
					whileTrue: [quote := quote + 1].
				^ PythonParser ___signal___: SyntaxError
					message: 'too many nested f-strings or t-strings'
					in: source from: quote to: nil].
	astSpans notNil ifTrue: [
		contentSpan := self ___fstringContentSpanOf___: tok.
		segStart := contentSpan ifNotNil: [:span | span at: 1].
		pending := OrderedCollection new].
	pos := 1.
	[pos <= len] whileTrue: [
		ch := value at: pos.
		ch == ${ ifTrue: [
			"``{{`` is a literal ``{``, except in a format spec, where every ``{''
			opens a field, as CPython's lexer reads it (Parser/lexer/lexer.c:1478,
			``peek != '{' || in_format_spec''): ``f'{3:{{x}}}''' formats 3 with
			the set {x}, and ``f'{3:{{>10}''' is a field with no expression."
			((pos < len) and: [(value at: pos + 1) == ${ and: [tok isFormatSpec not]]) ifTrue: [
				addLiteral value: '{'.
				pos := pos + 2.
			] ifFalse: [
				"Placeholder: scan to the matching unescaped right-brace
				while tracking nested brackets so slice ``:`` inside
				``value[:n]`` doesn't trigger the format-spec opener,
				and tracking string-literal quotes so a right-brace
				inside an embedded string literal doesn't end the
				placeholder early."
				| bracketDepth strQuote strTriple exprEnd exprStop specStarts |
				pos := pos + 1.
				exprStart := pos.
				"Where the field's braces stand in the source, for ast.parse: its
				text is verbatim, so the tokenizer's anchor for it maps the one to
				the other (PythonToken >> fieldStarts).  The literal text before it
				ends at its brace."
				astSpans notNil ifTrue: [
					srcOpen := tok fieldStarts ifNotNil: [:fs |
						(fs detect: [:a | (a at: 1) = exprStart] ifNone: [nil])
							ifNotNil: [:a | (a at: 2) - 1]].
					(srcOpen notNil and: [srcOpen between: 1 and: source size]) ifTrue: [
						(source at: srcOpen) == ${ ifFalse: [srcOpen := nil]].
					srcOpen isNil ifTrue: [segStart := nil].
					closeSegment value: (srcOpen ifNotNil: [srcOpen - 1])].
				specColon := nil.
				"CPython's invalid_fstring_replacement_field: a field whose
				expression is missing, named by what stands in its place."
				[| k c |
				 k := self ___fieldExpressionStartIn___: value from: pos.
				 k <= len ifTrue: [
					c := value at: k.
					('=!:}' includesValue: c) ifTrue: [
						^ self ___fstringError___: 'valid expression required before '''
								, c asString , ''''
							token: tok fieldAt: exprStart index: k]]] value.
				bracketDepth := 0.
				strQuote := nil.
				exprStop := nil.
				conversion := nil.
				formatSpec := nil.
				inSpec := false.
				exprEnd := nil.
				"A spec holding a lone surrogate (#2674) is gathered as an Array:
				the token's value answers one as an Integer, which no string can hold."
				specBuf := WriteStream on: ((value isKindOf: PyStrSurrogate)
					ifTrue: [Array new] ifFalse: [Unicode7 new]).
				specStarts := OrderedCollection new.
				[pos <= len and: [exprEnd isNil]] whileTrue: [
					ch := value at: pos.
					strQuote ifNotNil: [
						"Inside a string literal — only the matching quote
						closes it.  Escapes (``\\``) skip one char."
						ch == $\ ifTrue: [
							inSpec ifTrue: [specBuf nextPut: ch].
							pos := pos + 1.
							pos <= len ifTrue: [
								inSpec ifTrue: [specBuf nextPut: (value at: pos)].
								pos := pos + 1.
							].
						] ifFalse: [
							"A literal opened with three quotes closes only on three, so
							its body may hold the quote alone: '''eric's''' (test_fstring)."
							(ch == strQuote
								and: [strTriple not or: [self ___isTripleQuoteIn: value at: pos]])
									ifTrue: [
										strTriple ifTrue: [
											inSpec ifTrue: [specBuf nextPut: ch; nextPut: ch].
											pos := pos + 2].
										strQuote := nil].
							inSpec ifTrue: [specBuf nextPut: ch].
							pos := pos + 1.
						].
					] ifNil: [
						"A comment (PEP 701) runs to the end of its line: a brace,
						quote, ``!'' or ``:'' in it is not structure.  Not inside a
						format spec, where ``#'' is the alternate-form flag."
						(ch == $# and: [inSpec not]) ifTrue: [
							[pos <= len and: [(value at: pos) ~= Character lf]]
								whileTrue: [pos := pos + 1]
						] ifFalse: [
						"In a format spec's own text a quote or a paren is a literal
						character -- a quote may be the fill, as in f'{s:''^7}' -- and only braces
						are structure; inside a field nested in the spec (depth > 0)
						it is expression text again."
						((ch == $' or: [ch == $"]) and: [inSpec not or: [bracketDepth > 0]]) ifTrue: [ | literalEnd |
							"An f-string is passed whole, as the tokenizer passed it, up
							to its closing quote."
							literalEnd := PythonTokenizer ___endOfFStringIn___: value at: pos.
							literalEnd isNil
								ifFalse: [
									inSpec ifTrue: [pos to: literalEnd - 2 do: [:k | specBuf nextPut: (value at: k)]].
									pos := literalEnd - 1.
									ch := value at: pos]
								ifTrue: [
							strQuote := ch.
							strTriple := self ___isTripleQuoteIn: value at: pos.
							strTriple ifTrue: [
								inSpec ifTrue: [specBuf nextPut: ch; nextPut: ch].
								pos := pos + 2]].
							inSpec ifTrue: [specBuf nextPut: ch].
							pos := pos + 1.
						] ifFalse: [
							"A field nested in the spec: where its text starts in the
							spec, and in the source, for the spec's own parse."
							(ch == ${ and: [inSpec and: [bracketDepth == 0]]) ifTrue: [
								(self ___specFieldStartFor: tok field: exprStart at: pos specSize: specBuf contents size)
									ifNotNil: [:start | specStarts add: start]].
							(ch == ${ or: [(ch == $( or: [ch == $[])
									and: [inSpec not or: [bracketDepth > 0]]])
								ifTrue: [bracketDepth := bracketDepth + 1].
							(ch == $} or: [(ch == $) or: [ch == $]])
									and: [inSpec not or: [bracketDepth > 0]]])
								ifTrue: [
									ch == $} ifTrue: [
										bracketDepth == 0 ifTrue: [
											"End of placeholder."
											exprEnd := pos.
										] ifFalse: [bracketDepth := bracketDepth - 1].
									] ifFalse: [
										bracketDepth := bracketDepth - 1.
									].
								].
							exprEnd isNil ifTrue: [
								inSpec ifTrue: [specBuf nextPut: ch. pos := pos + 1] ifFalse: [
									"Conversion flag: ``!r`` / ``!s`` / ``!a``
									(only at depth 0, after the expression).  A
									``!'' that is not ``!='' opens a conversion,
									checked as CPython checks it
									(___checkedFStringConversionIn___:...)."
									(ch == $! and: [bracketDepth == 0 and: [(pos < len
										and: [(value at: pos + 1) ~~ $=])
											or: [pos = len and: [tok openFieldAt notNil]]]])
										ifTrue: [
											exprStop := pos - 1.
											pos := self ___checkedFStringConversionIn___: value
												at: pos token: tok fieldAt: exprStart.
											conversion := value at: pos - 1.
									] ifFalse: [
										"Format spec opener: ``:`` at depth 0."
										(ch == $: and: [bracketDepth == 0]) ifTrue: [
											exprStop ifNil: [exprStop := pos - 1].
											specColon := pos.
											inSpec := true.
											pos := pos + 1.
										] ifFalse: [
											pos := pos + 1.
										].
									].
								].
							].
						].
						].
					].
				].
				"After loop, pos is at the position past ``}``."
				pos := exprEnd ifNil: [pos] ifNotNil: [exprEnd + 1].
				astSpans notNil ifTrue: [
					srcClose := (srcOpen notNil and: [exprEnd notNil])
						ifTrue: [srcOpen + 1 + (exprEnd - exprStart)]
						ifFalse: [nil].
					"A spec's escapes are decoded (PythonTokenizer >> tokenizeString),
					so past one the value no longer tracks the source."
					(srcClose notNil and: [srcClose <= source size
						and: [(source at: srcClose) == $}]]) ifFalse: [srcClose := nil]].
				"The expression stops where its conversion or spec starts, as
				recorded when the scan met the ``!'' or ``:''.  Counting back from
				the brace instead missed whitespace after a conversion, which is
				legal: f'{3!s  }' read ``3!s'' as the expression (test_fstring)."
				exprText := value copyFrom: exprStart to: (exprStop ifNil: [
					exprEnd ifNil: [pos - 1] ifNotNil: [exprEnd - 1]]).
				formatSpec := inSpec ifTrue: [self ___fstringSpecFrom___: specBuf contents] ifFalse: [nil].
				(formatSpec notNil and: [specStarts notEmpty]) ifTrue: [
					specFieldStarts at: formatSpec put: specStarts asArray].
				"The debug text and a t-string's expression are CPython's
				comment-free reconstruction.  The child parse cannot take a
				comment either -- wrapped as ``(x  # c)'' its closing paren is
				commented out -- but it is given blanks for one, so that a
				position in its text is still one in the source."
				sourceText := self ___ftstringExprWithBlankComments___: exprText.
				exprText := self ___ftstringExprWithoutComments___: exprText.
				"``f'{expr=}''' -- the self-documenting form (Python 3.8).  The field's
				SOURCE is emitted verbatim, surrounding whitespace and the ``='' with
				it, and then the value: repr'd when no conversion and no format spec
				were given, formatted when a spec was.  So f'{a=}' is 'a=10' while
				f'{a=:x}' is 'a=a'.
				Grail used to drop the ``='' silently -- the child parse simply
				stopped there and nobody noticed, because the shape mostly appears
				inside assertion messages that a passing test never reads."
				debugEq := self ___fstringDebugEqualsIn___: exprText.
				debugEq == 0 ifFalse: [
					"Its span is the field's text up to where the conversion or spec
					starts, the ``='' and the whitespace after it included."
					(addLiteral value: exprText asString) ifNotNil: [:part |
						(astSpans notNil and: [srcOpen notNil]) ifTrue: [
							astSpans at: part put: (self ___fstringSpanFrom___: srcOpen + 1
								to: srcOpen + 1 + ((exprStop ifNil: [exprEnd ifNil: [pos - 1] ifNotNil: [exprEnd - 1]]) - exprStart)
								in: tok)]].
					astSpans notNil ifTrue: [pending := OrderedCollection new].
					(conversion isNil and: [formatSpec isNil])
						ifTrue: [conversion := $r].
					exprText := exprText copyFrom: 1 to: debugEq - 1.
					sourceText := sourceText copyFrom: 1 to: (self ___fstringDebugEqualsIn___: sourceText) - 1].
				"Parse the inner expression with a child parser.  Uses
				the same tokenizer pipeline as the top-level parse so
				operators, names, calls, and attribute reads all
				resolve through standard PythonParser productions.
				After parsing, propagate the child's freshly-declared
				variables (e.g. comprehension loop targets like ``x``)
				into the OUTER parser's current scope so isVariable
				IsDeclared finds them via the parent BlockAst walk
				at codegen time — otherwise the spliced-in NameAst
				reads fall back to the module-symbol-lookup path and
				raise NameError at runtime."
				"Parse the field as if PARENTHESIZED, which is what CPython does:
				a replacement field is one expression, not a statement, so neither
				indentation nor a line break inside it is structure.  The child parse
				starts at column 1, so ``f'{ x }''' would otherwise open with an
				INDENT, and PEP 701's multi-line fields would break on the NEWLINE.
				The tokenizer already suppresses both while parenDepth > 0, so the
				wrapping is all that is needed.  An EMPTY field is left unwrapped so
				it still fails, rather than quietly becoming the empty tuple."
				rawExpr := sourceText asString.
				"Only the layout Python's tokenizer skips: trimSeparators also took
				 off a U+00A0, so ``f'{\xa0}''' was an empty field rather than
				 CPython's ``invalid non-printable character U+00A0''
				 (test_fstring test_missing_expression)."
				innerSource := PythonTokenizer ___withoutLayoutAround___: rawExpr.
				"How much was taken off the FRONT, and how many lines that spans:
				 both shift the child's coordinates relative to the field's start,
				 and a PEP 701 field may legitimately open with a newline."
				lead := 0.
				[lead < rawExpr size and: [PythonTokenizer ___isLayoutCharacter___: (rawExpr at: lead + 1)]]
					whileTrue: [lead := lead + 1].
				leadNewlines := 0.
				1 to: lead do: [:k |
					(rawExpr at: k) == Character lf ifTrue: [
						leadNewlines := leadNewlines + 1]].
				self ___checkFieldExpressionStart___: innerSource token: tok field: exprStart index: exprStart + lead.
				"A lambda outside brackets, which no field can have.  CPython's
				parser reads on past the expression to refuse it, so the child
				is given what it reads: the debug ``='', or the ``:'' of the
				format spec, which it takes for the lambda's own (#parseLambda),
				and the nested fields right after that, which it takes for sets."
				lambdaField := (debugEq ~~ 0 or: [formatSpec notNil and: [conversion isNil]])
					and: [self ___hasTopLevelLambda___: innerSource].
				specSets := nil.
				lambdaField ifTrue: [
					debugEq == 0
						ifTrue: [
							specSets := self ___specSetsIn___: value from: specColon + 1.
							specSets == 0 ifFalse: [
								innerSource := value copyFrom: exprStart + lead to: (specSets ifNil: [specColon])]]
						ifFalse: [
							innerSource := value copyFrom: exprStart + lead to: (exprStop ifNil: [
								exprEnd ifNil: [pos - 1] ifNotNil: [exprEnd - 1]])]].
				wrapped := innerSource isEmpty not.
				wrapped ifTrue: [
					innerSource := '(' , innerSource , ')'].
				"An error in the child parse is reported as CPython reports it,
				at the field's own position (___signalFieldError___:...); so is
				a generator that only the wrapping parenthesized.  A field the
				f-string ended inside of is refused once its expression is known
				to be one (___signalOpenFieldOf___:)."
				(exprEnd isNil and: [innerSource isEmpty]) ifTrue: [
					^ self ___signalOpenFieldOf___: tok].
				innerParser := nil.
				exprAst := [
					innerParser := PythonParser basicNew source: innerSource.
					innerParser ___mangleClassStack___: self ___mangleClassStack___ copy.
					innerParser ___fstringNesting___: self ___fstringNesting___ + 1.
					lambdaField ifTrue: [innerParser ___endsAtSpecColon___: true].
					(exprEnd isNil or: [formatSpec notNil]) ifTrue: [innerParser ___noteReads___].
					innerParser parseExpression]
						on: SyntaxError
						do: [:error |
							(innerParser notNil and: [debugEq == 0
								and: [innerParser ___readsPastField___]]) ifTrue: [
									"Nothing follows the expression, so the read met the
									end of the f-string."
									(exprEnd isNil and: [exprStop isNil])
										ifTrue: [^ self ___signalOpenFieldOf___: tok].
									"The spec's ``:'' follows it, and before a colon
									invalid_expression asks for no else: ``f'{a if b:x}'''
									is a stray ``if'' (#3485)."
									(formatSpec notNil and: [conversion isNil
										and: [(self ___messageOf___: error) = 'expected ''else'' after ''if'' expression']])
											ifTrue: [^ self ___signalFieldStrayIn___: innerSource
												token: tok field: exprStart at: exprStart + lead]].
							self ___signalFieldError___: error of: innerParser in: innerSource
								token: tok field: exprStart at: exprStart + lead].
				self ___noteErrorsOf___: innerParser movedBy: ((self ___fieldOffset___: exprStart of: tok)
					ifNotNil: [:offset | offset + exprStart + lead - 2]).
				specSets notNil ifTrue: [
					^ self ___signalAfterSpecSets___: specSets in: value token: tok field: exprStart].
				(wrapped and: [self ___isBareGenerator___: exprAst in: innerSource]) ifTrue: [
					self ___signalFieldStrayIn___: innerSource token: tok field: exprStart at: exprStart + lead].
				exprEnd isNil ifTrue: [
					"The f-string ended inside this field.  The nested fields of its
					spec come first, as CPython's parser meets their errors before
					the end of the f-string: ``f'{3:{>}''' is the nested field's
					``expecting a valid expression after '{'''."
					(formatSpec notNil and: [formatSpec includes: ${])
						ifTrue: [self ___fstringSpecExprFor: formatSpec at: tok].
					^ self ___signalOpenFieldOf___: tok].
				"Its positions are relative to the FIELD, not the module: the
				child parse sees ``(expr)'' as a whole source, so every node in
				it counts from there.  REBASE them onto the module when the
				tokenizer left an anchor for this field (PythonToken >>
				fieldStarts), so the subtree carries real spans and CPython's
				columns come out of a traceback -- ``f'{boom()}''' should
				underline ``boom()'', not the whole literal.

				The arithmetic: a child offset p lands at
				``anchorSourceOffset + lead + (p - 2)'' -- one back for the
				``('' this parse prepends, plus whatever trimSeparators took off
				the front -- and a child line L at
				``anchorLine + leadNewlines + (L - 1)''.  Valid only because the
				tokenizer keeps a field's text VERBATIM, so value indices and
				source offsets differ by a constant across it.

				WITHOUT an anchor, fall back to marking the subtree so the map
				SKIPS it: a bogus span nested inside a true one is worse than no
				span at all, since the map answers the smallest range containing
				the send.  That is the case for an empty field (nothing was
				wrapped, so the offsets do not line up) and for a field nested
				inside a format spec, whose text is a substring of a substring
				and needs two anchors composed -- see the other
				___markFragmentPositions___ call."
				exprAst ifNotNil: [:e |
					anchor := tok fieldStarts ifNil: [nil] ifNotNil: [:fs |
						fs detect: [:a | (a at: 1) = exprStart] ifNone: [nil]].
					(wrapped and: [anchor notNil])
						ifTrue: [
							e ___rebaseFragmentPositionsBy: (anchor at: 2) + lead - 2
								line: (anchor at: 3) + leadNewlines - 1]
						ifFalse: [e ___markFragmentPositions___]].
				innerParser ___variableStack___ do: [:innerScope |
					innerScope do: [:varName | self declareVariable: varName]].
				"Apply conversion / format spec."
				(tok isTString and: [self ___parsingForAst___ not])
					ifTrue: [
						"PEP 750: the field stays UNCONVERTED -- the value, its source
						 text, the conversion and the spec go into an Interpolation.
						 The text is verbatim up to the delimiter, whitespace at both
						 ends included: t'{ x }' has expression ' x '.  CPython 3.14.7
						 and earlier dropped the trailing whitespace (' x'); 3.14.8
						 keeps it (gh-154719).  For the debug form the ``='' and what
						 follows it are already gone (see above)."
						parts add: #interp -> { exprAst. exprText asString. conversion. formatSpec }]
					ifFalse: [
						converted := self ___parsingForAst___
							ifTrue: [self ___formattedValueOf: exprAst conversion: conversion formatSpec: formatSpec at: tok]
							ifFalse: [self ___wrapFStringExpr: exprAst conversion: conversion formatSpec: formatSpec at: tok].
						tok isTString ifTrue: [
							converted := InterpolationAst from: converted source: exprText asString].
						(astSpans notNil and: [srcOpen notNil and: [srcClose notNil]]) ifTrue: [
							self ___locateFStringField___: converted from: srcOpen to: srcClose
								spec: (specColon ifNotNil: [:colon | srcOpen + 1 + (colon - exprStart)])
								in: tok].
						parts add: #expr -> converted].
				"The literal text after the field starts past its closing brace."
				astSpans notNil ifTrue: [
					segStart := (contentSpan notNil and: [srcClose notNil])
						ifTrue: [srcClose + 1]
						ifFalse: [nil]].
			]
		] ifFalse: [
			ch == $} ifTrue: [
				"``}}`` is a literal ``}``.  A single one outside a field is
				CPython's SyntaxError -- it was forgiven here, so ``f'x}''' and
				``f'{{}''' compiled (test_fstring test_mismatched_braces).  A brace
				an escape decoded to arrives doubled (PythonTokenizer >>
				tokenizeString), so only a brace written as itself gets here alone."
				((pos < len) and: [(value at: pos + 1) == $}]) ifTrue: [
					addLiteral value: '}'.
					pos := pos + 2.
				] ifFalse: [
					^ self ___syntaxError___:
						tok fieldErrorPrefix , 'single ''}'' is not allowed'
						at: tok]
			] ifFalse: [
				"Plain literal run."
				| runStart |
				runStart := pos.
				[pos <= len
					and: [(value at: pos) ~= ${ and: [(value at: pos) ~= $}]]]
					whileTrue: [pos := pos + 1].
				addLiteral value: (value copyFrom: runStart to: pos - 1).
			]
		]
	].
	"The literal text after the last field ends at the closing quote."
	astSpans notNil ifTrue: [
		closeSegment value: (contentSpan ifNotNil: [:span | span at: 2])].
	].
	].
	(sawT and: [self ___parsingForAst___ not])
		ifTrue: [^ self ___templateFromParts___: parts from: startTok].
	"After its fields, as in ___templateFromParts___:from:."
	sawT ifTrue: [self ___requireVersion___: 14 for: 't-strings are' at: self lastToken].
	((sawF or: [sawT]) and: [self ___parsingForAst___]) ifTrue: [ | joined |
		joined := self ___joinedStrFromParts___: parts from: startTok spans: astSpans.
		^ sawT ifTrue: [TemplateStrTreeAst from: joined] ifFalse: [joined]].
	"Empty f-string → empty literal."
	parts isEmpty ifTrue: [
		result := ConstantAst new
			value: '';
			kind: nil;
			from: startTok to: self lastToken ; yourself.
		sawF ifTrue: [result ___beAnFString___].
		^ result
	].
	result := self
		___balancedJoinOf: (parts collect: [:part | self ___fstringPartToAst: part from: startTok])
		from: startTok.
	"An f-string with no fields folds to its text, still an f-string to CPython."
	(sawF and: [result isKindOf: ConstantAst]) ifTrue: [result ___beAnFString___].
	^ result

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseFunctionDef [
	"Parse: def name(params) [-> type]: body"

	^self parseFunctionDefWithDecorators: Array new

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseFunctionDefWithDecorators: decorators [
	"Parse a function definition with already-parsed decorators."

	| tok nameTok args returns body block funcNode decoratorNames variables writes blocking scope
	  savedNesting typeParamNames decoNodes typeComment |
	decoNodes := decorators.
	tok := self advance. "consume 'def'"
	nameTok := self expectType: #NAME.
	"``def _(...)`` -- apply the same parse-time rename NameAst reads
	get (see the identifier atom): `_` is GemStone's legacy assignment
	token, not an identifier."
	nameTok value = '_' ifTrue: [nameTok value: self underscoreDefName asString].
	self declareWrite: nameTok value asSymbol.
	typeParamNames := self skipTypeParams.
	self ___expectForced___: '('.
	args := self parseFunctionParametersUntil: ')'.
	self expect: #OP value: ')'.
	returns := nil.
	(self matchOp: '->') ifTrue: [returns := self ___parseReturnAnnotation___].
	self ___expectColon___: 'function definition' header: tok forced: true.
	typeComment := self ___claimDefTypeComment___.
	self pushScope.
	"Declare parameter names in the function body's scope so name
	resolution treats parameters as locals (Python LEGB).  Without
	this, a parameter shadowing a builtin (e.g. `def parse(str, ...)`)
	would resolve to the builtin inside the body.  Use declareVariable:
	(scope-only) rather than declareWrite: so the params don't show up
	in body.writes — the writeSet is meant to flag *body* rebinds, not
	parameter declarations."
	self ___declareParameters___: args.
	"Save + zero classNesting around the body parse so nested ``def
	c(x):`` inside a method body doesn't get re-classed as an
	InstanceFunctionDefAst (which would emit instance-style
	dispatch + treat `x` as an instVar fallback).  Restored before
	the InstanceFunctionDefAst conversion check below — that check
	still uses the original (now-restored) nesting to decide
	whether THIS def is at class-body level."
	savedNesting := classNesting.
	classNesting := 0.
	body := [self parseBlock] ensure: [classNesting := savedNesting].
	scope := self popScope.
	variables := scope at: 1.
	writes := scope at: 2.
	blocking := scope at: 3.
	block := BlockAst new
		body: body;
		variables: variables;
		writes: writes;
		hasReturnBlocking: blocking;
		globalNames: (scope at: 4);
		reads: (scope at: 5);
		nonlocalNames: (scope at: 6);
		cellNames: (scope at: 7);
		yourself.
	decoratorNames := decorators collect: [:each |
		(each isKindOf: NameAst)
			ifTrue: ["A bare ``@DynamicClassAttribute (from ``from types import
				DynamicClassAttribute'') is CPython's getset descriptor that enum
				member properties are built on -- same role as ``@property'' /
				``@enum.property'', so re-class the def declaratively as a property
				(test_enum test_subclass_duplicate_name_dynamic).  Other bare names
				pass through unchanged."
				(each id asString = 'DynamicClassAttribute')
					ifTrue: [#'property']
					ifFalse: [each id]]
			ifFalse: [self ___declarativeDecoratorSymbolFor: each]
	].
	"AN EXPLICIT @staticmethod ON __new__ IS THE IMPLICIT ONE.  CPython's
	type.__new__ wraps a class body's ``__new__'' function in staticmethod
	itself, so ``@staticmethod def __new__(cls, ...)'' and the plain def are the
	same class.  Grail compiles the plain def as the constructor; re-classed as a
	@staticmethod it compiled onto the metaclass instead, where construction
	never looks, and ``C(1, 2)'' silently ran object's __new__ (test_descr's
	test_funny_new and test_metaclass).  Dropped only when it is the OUTERMOST
	decorator, the one CPython's wrap would add."
	(classNesting > 0
		and: [nameTok value asString = '__new__'
		and: [decoratorNames notEmpty
		and: [decoratorNames first == #'staticmethod']]]) ifTrue: [
			decoratorNames := decoratorNames allButFirst.
			decoNodes := decoNodes allButFirst].
	funcNode := FunctionDefAst new 
		name: nameTok value asSymbol;
		args: args;
		body: block;
		decorator_list: decoratorNames;
		returns: returns;
		type_comment: typeComment;
		type_params: typeParamNames;
		from: tok to: self lastSpanToken.
	"Convert to appropriate subclass when inside a class"
	classNesting > 0 ifTrue: [
		(decoratorNames includes: #'staticmethod')
			ifTrue: [funcNode changeClassTo: StaticFunctionDefAst]
			ifFalse: [(decoratorNames includes: #'classmethod')
				ifTrue: [funcNode changeClassTo: ClassFunctionDefAst]
				ifFalse: [funcNode changeClassTo: InstanceFunctionDefAst]].
	].
	"Normalising above makes ``@enum.property'' and ``@DynamicClassAttribute''
	read #property, exactly like the builtin -- right for the accessor pair all
	three compile to, but the class __dict__ holds a real ``property'' for the
	builtin alone.  Record which this was while the nodes still say
	(FunctionDefAst >> ___isBuiltinPropertyDef___)."
	(decorators anySatisfy: [:each |
		((each isKindOf: NameAst) and: [each id asString = 'property'])
			or: [(each isKindOf: AttributeAst)
				and: [each attr asString = 'property'
				and: [(each value isKindOf: NameAst)
				and: [#('builtins' 'bltns') includes: each value id asString]]]]])
		ifTrue: [funcNode dynamicInstVarAt: #builtinProperty put: true].
	self ___recordDecoratorLines___: decoNodes on: funcNode.
	^funcNode

]

{ #category : 'Grail-parsing - parameters' }
PythonParser >> parseFunctionParametersUntil: endOp [
	"Parse function parameters until endOp (')' for def, ':' for lambda).
	Returns an ArgumentsAst."

	| posonlyargs args vararg kwonlyargs kw_defaults kwarg defaults
	  sawSlash sawStar sawDefault allowAnnotations seenNames aTok starTok |
	posonlyargs := Array new.
	args := Array new.
	vararg := nil.
	kwonlyargs := Array new.
	kw_defaults := Array new.
	kwarg := nil.
	defaults := Array new.
	sawSlash := false.
	sawStar := false.
	sawDefault := false.
	allowAnnotations := endOp ~= ':'.

	((aTok := self peek) notNil and: [(aTok isOp: endOp) not]) ifTrue: [
		[
			| tok |
			tok := self peek.
			(tok isOp: endOp) ifTrue: [false] ifFalse: [
				"Nothing may follow ``**kwargs`` -- a parameter, *, ** or /
				alike, one message for all four (CPython's pegen).  Anything
				else is no parameter: ``def f(**k, (a))''."
				kwarg notNil ifTrue: [
					(tok isName or: [#('*' '**' '/') anySatisfy: [:each | tok isOp: each]])
						ifFalse: [^ self ___invalidSyntaxAt___: tok].
					^ self ___syntaxError___: 'arguments cannot follow var-keyword argument' at: tok].
				"``def f((a))'': CPython names the parentheses, after nothing but
				parameters without a default."
				(tok isOp: '(') ifTrue: [
					^ self ___refuseParenthesizedParameters___: (sawDefault or: [sawStar or: [sawSlash]])
						annotated: allowAnnotations].
				"Check for / (positional-only separator)"
				(tok isOp: '/') ifTrue: [
					| slashTok |
					slashTok := self advance.
					"CPython's three placement refusals, in its precedence:
					after any * (bare, *args, or inside the keyword-only
					section) the slash is too late; a second slash may not
					appear; and SOMETHING must precede it, which the grammar
					says only of a slash that a comma follows: ``def f(/)`` is
					plain invalid syntax, at the slash."
					sawStar ifTrue: [
						^ self ___syntaxError___: '/ must be ahead of *' at: slashTok].
					sawSlash ifTrue: [
						^ self ___syntaxError___: '/ may appear only once' at: slashTok].
					args isEmpty ifTrue: [
						(self atOp: ',') ifFalse: [^ self ___invalidSyntaxAt___: slashTok].
						^ self ___syntaxError___: 'at least one argument must precede /' at: slashTok].
					posonlyargs := args.
					args := Array new.
					"Move defaults to posonlyargs"
					sawSlash := true.
					"``def f(a=1, /*, b)'': the comma between them is missing,
					and CPython names it, at the star."
					(self atOp: '*') ifTrue: [
						^ self ___syntaxError___: 'expected comma between / and *' at: self peek].
					self ___endParameterBefore___: endOp.
				] ifFalse: [
				"Check for * (keyword-only separator or *args)"
				(tok isOp: '*') ifTrue: [
					sawStar ifTrue: [
						(self ___isRepeatedStarBefore___: endOp annotations: allowAnnotations)
							ifFalse: [^ self ___invalidSyntaxAt___: tok].
						^ self ___syntaxError___: '* argument may appear only once' at: tok].
					starTok := self advance.
					sawStar := true.
					allowAnnotations ifFalse: [self ___checkBareLambdaStar___].
					"If followed by name, it's *args"
					(self peek notNil and: [self peekType == #NAME]) ifTrue: [
						| argNode |
						argNode := self parseSingleParamWithAnnotations: allowAnnotations starred: true.
						vararg := argNode.
						"CPython's refusal is the rule ``'*' param '='``, and its
						param's annotation is an expression, which a PEP 646
						``*args: *Ts`` star annotation is not: with one,
						``def f(*args: *Ts = ())`` matches no rule and is plain
						invalid syntax at the ``=`` (test_pep646_syntax)."
						(self atOp: '=') ifTrue: [
							(argNode annotation isKindOf: StarredAst) ifTrue: [
								^ self ___invalidSyntaxAt___: self peek].
							^ self ___syntaxError___: 'var-positional argument cannot have default value'
								at: self peek].
					].
					(vararg isNil and: [allowAnnotations and: [self atOp: ',']]) ifTrue: [
						self ___signalBareStarTypeCommentAfter___: self peek].
					vararg isNil
						ifTrue: [self ___endParameterBefore___: endOp]
						ifFalse: [self ___endParameter___: vararg before: endOp].
				] ifFalse: [
				"Check for **kwargs"
				(tok isOp: '**') ifTrue: [
					self advance.
					kwarg := self parseSingleParamWithAnnotations: allowAnnotations.
					(self atOp: '=') ifTrue: [
						^ self ___syntaxError___: 'var-keyword argument cannot have default value'
							at: self peek].
					self ___endParameter___: kwarg before: endOp.
				] ifFalse: [
					"Regular parameter"
					| param default paramTok |
					paramTok := self peek.
					param := self parseSingleParamWithAnnotations: allowAnnotations.
					default := nil.
					(self atOp: '=') ifTrue: [
						| eqTok |
						eqTok := self advance.
						"CPython's invalid_default: an ``='' with nothing after it
						before the next parameter or the end, ``def f(a, d=, c)''."
						(((self atOp: ')') and: [self ___atFieldEnd___ not]) or: [self atOp: ',']) ifTrue: [
							^ self ___syntaxError___: 'expected default value expression' at: eqTok].
						"``default: '=' expression'': no walrus, even in a lambda
						inside brackets that permit one (#3454)."
						default := self ___withWalrus___: false do: [self parseExpression].
					].
					sawStar ifTrue: [
						kwonlyargs add: param.
						kw_defaults add: (default ifNil: [nil]).
					] ifFalse: [
						"A positional parameter without a default may not
						follow one with a default.  The slash does NOT reset
						this (``def f(a, b=5, /, c)`` is the corpus's leading
						sample); the star DOES -- keyword-only parameters are
						named at the call, so bare ones after defaults are
						fine and the sawStar branch above never looks."
						default isNil
							ifTrue: [
								sawDefault ifTrue: [
									"Only of a parameter that is complete: in
									``x=1, y z'' the error is the missing comma."
									self ___endParameterBefore___: endOp.
									^ self ___syntaxError___: 'parameter without a default follows parameter with a default'
										at: paramTok]]
							ifFalse: [sawDefault := true].
						args add: param.
						default ifNotNil: [defaults add: default].
					].
					self ___endParameter___: param before: endOp.
				]]].
				true
			]
		] whileTrue.
	].

	"A bare ``*'' must be followed by at least one keyword-only parameter.
	``*args'' fills vararg and ``*, k'' fills kwonlyargs, so an empty
	keyword-only section after a star is CPython's ``named arguments must
	follow bare *'' (test_keywordonlyarg testSyntaxErrorForFunctionDefinition:
	``def f(p, *)'', ``def f(p1, *, **k1)'')."
	(sawStar and: [vararg isNil and: [kwonlyargs isEmpty]]) ifTrue: [
		^ self ___syntaxError___: 'named arguments must follow bare *' at: starTok].
	"A parameter name may appear only once across the whole signature -- the
	posonly / regular / *vararg / keyword-only / **kwarg sections share one
	namespace.  CPython: ``duplicate argument 'X' in function definition''
	(same test: ``def f(p1, *, p1=100)'', ``def f(p1, *k1, k1=100)'',
	``def f(p1, *, k1, k1=100)'', ``def f(p1, *, k1, **k1)'').
	CPython finds this in its symbol table, AFTER the parse, so it is noted
	for then (___noteError___:from:to:by:, #3254).
	The name is quoted as written: ``_'' rather than the parser's spelling
	of it (#2811)."
	posonlyargs isEmpty ifFalse: [
		self ___requireVersion___: 8 for: 'Positional-only parameters are'].
	seenNames := IdentitySet new.
	(posonlyargs, args, kwonlyargs,
		(vararg isNil ifTrue: [#()] ifFalse: [{vararg}]),
		(kwarg isNil ifTrue: [#()] ifFalse: [{kwarg}]))
		do: [:p |
			(seenNames includes: p name asSymbol) ifTrue: [
				self ___noteError___:
					'duplicate argument ''' , (NameAst ___writtenSpellingOf___: p name) ,
						''' in function definition'
					from: p to: p by: #symbolTable].
			seenNames add: p name asSymbol].

	^ArgumentsAst new
		posonlyargs: posonlyargs;
		args: args;
		vararg: vararg;
		kwonlyargs: kwonlyargs;
		kw_defaults: kw_defaults;
		kwarg: kwarg;
		defaults: defaults;
		yourself

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseGlobal [
	"Parse: global name, ...

	Each declared name is registered in the current scope's
	globalStack (so popScope strips it from the local variable + write
	sets — an inner ``x = expr'' must not declare a fresh Smalltalk
	temp) AND in the module scope (``variableStack first'') so NameAst
	codegen recognises it as a module-scope name and routes reads /
	writes through the module instance's dynamicInstVarAt: storage.
	The latter also makes ``global x; x = 1'' create a brand-new module
	binding even when no module-level assignment to ``x'' exists."

	| tok names written |
	tok := self advance. "consume 'global'"
	names := self ___parseDeclaredNames___.
	"``global __x'' inside a class declares _C__x -- the same name every mangled
	 reference to __x in that scope now uses.  This line is the one the whole
	 change exists for: test_named_expressions'
	 test_named_expression_scope_mangled_names, where the global was declared
	 under the raw spelling and a walrus writing the pre-mangled one reached a
	 different variable."
	written := names.
	names := names collect: [:n | self ___mangle___: (self ___declaredSpellingOf___: n global: true)].
	hasDeclarations := true.
	names do: [:n |
		globalStack last add: n.
		variableStack first add: n.
	].
	^GlobalAst new
		names: names;
		writtenNames: written;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseIf [
	"Parse: if test: body [elif test: body]* [else: body]"

	| tok test body orelse |
	tok := self advance. "consume 'if'"
	"The condition is a namedexpr_test: ``if (n := f()) > 0'' is the
	point of PEP 572, and the unparenthesised ``if n := f()'' is legal
	too."
	test := self ___withWalrus___: true do: [self parseExpression].
	self ___checkStrayEquals___: test.
	self ___expectColon___: '''if'' statement' header: tok forced: false.
	body := self parseBlock.
	orelse := Array new.
	"SkippingNewlines, because a SINGLE-LINE suite leaves its trailing NEWLINE
	unconsumed -- ``if x: a = 1'' followed by ``else:'' looked at that NEWLINE,
	found no continuation, and let the else fall out to statement level as
	``Unexpected token: KEYWORD else''.  Both spellings of the else body were
	rejected, and so was elif, because the header line is what decides it: the
	block form worked all along.  parseTry hit this first and
	atKeywordSkippingNewlines: was added for it; the conditional and loop
	statements needed the same treatment.  It consumes the newlines only when
	the keyword really follows, so an if with no else keeps its position."
	(self atKeywordSkippingNewlines: 'elif') ifTrue: [
		orelse := Array with: self parseElif.
	] ifFalse: [
		((self atKeywordSkippingNewlines: 'else') and: [self matchKeyword: 'else']) ifTrue: [
			self ___expectColon___: '''else'' statement' header: self lastToken forced: true.
			orelse := self parseBlock.
			(self atKeywordSkippingNewlines: 'elif') ifTrue: [
				^ self ___syntaxError___: '''elif'' block follows an ''else'' block' at: self peek].
		].
	].
	^IfAst new
		test: test;
		body: (self wrapSuite: body);
		orelse: (self wrapSuite: orelse);
		from: tok to: self lastSpanToken ; yourself

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseImport [
	"Parse: import name [as alias], ...

	Python's binding for `import a.b.c` is the *top-level* package `a`,
	not `a.b.c`. The dotted submodule is reachable as an attribute chain
	(`a.b.c`) on the bound name. Only `import a.b.c as alias` binds the
	alias to the leaf submodule. Without this split, Grail tries to declare
	`a.b.c` as an instance variable on the enclosing module class and
	GemStone rejects the dotted identifier."

	| tok names |
	tok := self advance. "consume 'import'"
	"``import'' and nothing else: CPython's invalid_import names what is
	missing, from the end of the line -- as parseImportFrom does."
	(self peek notNil and: [self peek type == #NEWLINE]) ifTrue: [
		^ self ___signalNoImportNamesAt___: self peek].
	names := Array new.
	names add: self parseImportName.
	[self matchOp: ','] whileTrue: [
		names add: self parseImportName.
	].
	(self atKeyword: 'from') ifTrue: [
		^ self ___syntaxError___: 'Did you mean to use ''from ... import ...'' instead?'
			from: tok to: (self ___lastTokenOfLine___)].
	names do: [:alias |
		| bound |
		bound := alias asName ifNil: [
			(alias name includes: $.)
				ifTrue: [($. split: alias name asString) first asSymbol]
				ifFalse: [alias name]
		].
		self declareWrite: bound
	].
	^ImportAst new
		names: names;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseImportFrom [
	"Parse: from [dots] [module] import names"

	| tok level moduleStr names statement |
	tok := self advance. "consume 'from'"
	level := 0.
	"Dots in any mix: the tokenizer reads ``...'' as one Ellipsis token, so
	``from ....error import X'' (graphql-core) arrives as ``...'' then ``.''.
	Two loops, dots first, left that trailing dot unread -- a SyntaxError."
	[(self matchOp: '.')
		ifTrue: [level := level + 1. true]
		ifFalse: [(self matchOp: '...')
			ifTrue: [level := level + 3. true]
			ifFalse: [false]]] whileTrue.
	"Module name (optional if we have dots)"
	moduleStr := nil.
	(self peek notNil and: [self peekType == #NAME]) ifTrue: [
		moduleStr := self advance value.
		[self matchOp: '.'] whileTrue: [
			moduleStr := moduleStr , '.' , (self expectType: #NAME) value.
		].
	].
	(level = 0 and: [moduleStr isNil]) ifTrue: [^ self ___invalidSyntaxAt___: self peek].
	self expect: #KEYWORD value: 'import'.
	(self peek notNil and: [self peek type == #NEWLINE]) ifTrue: [
		^ self ___signalNoImportNamesAt___: self peek].
	"Parse names"
	(self matchOp: '*') ifTrue: [
		"``from X import *'' is legal ONLY at module level.  A star import
		dumps an unknown name set into the scope, which would make every
		bare name in an enclosing function ambiguous between local and
		imported -- CPython rejects it at compile time for that reason
		(``import * only allowed at module level'').  variableStack holds
		one entry for the module body (seeded by source:), so a size above
		1 means we are inside a function, lambda or class body.
		Grail already ASSUMED this rule rather than enforcing it:
		ImportFromAst >> ___boundTargetNames___ excludes star imports
		because ``it can never reach a class body'', and codegen only
		handles the module-level merge (importlib expandStarImports:).
		Without the check the statement silently bound nothing, so the
		later reference raised NameError at run time instead of
		SyntaxError at compile time (test_scope testUnoptimizedNamespaces)."
		variableStack size > 1 ifTrue: [
			self ___noteError___: 'import * only allowed at module level'
				from: self lastToken to: self lastToken by: #symbolTable].
		names := Array with: (AliasAst new
			name: #'*';
			asName: nil;
			token: self lastToken ; yourself).
	] ifFalse: [
		| hasParen aTok |
		hasParen := self matchOp: '('.
		names := Array new.
		names add: self parseFromImportName.
		[self matchOp: ','] whileTrue: [
			(hasParen not and: [self peek notNil and: [self peek type == #NEWLINE]]) ifTrue: [
				^ self ___syntaxErrorAtLastToken___: 'trailing comma not allowed without surrounding parentheses'
					at: self peek].
			((aTok := self peek) notNil and: [ aTok isOp: ')']) ifFalse: [
				names add: self parseFromImportName.
			].
		].
		hasParen ifTrue: [self expect: #OP value: ')'].
	].
	names do: [:alias |
		alias name ~~ #'*' ifTrue: [
			self declareWrite: (alias asName ifNil: [alias name]).
		].
	].
	statement := ImportFromAst new
		module: moduleStr;
		names: names;
		level: level;
		from: tok to: self lastToken ; yourself.
	statement ___isFutureImport___ ifTrue: [
		(names anySatisfy: [:alias | alias name == #'barry_as_FLUFL'])
			ifTrue: [barryAsFlufl := true].
		(names anySatisfy: [:alias | alias name == #'annotations'])
			ifTrue: [futureAnnotations := true].
		futureImports add: statement].
	^ statement

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseImportName [
	"Parse: dotted_name ['as' NAME]"

	| nameTok nameStr asName |
	nameTok := self expectType: #NAME.
	nameStr := nameTok value.
	[self matchOp: '.'] whileTrue: [
		nameStr := nameStr , '.' , (self expectType: #NAME) value.
	].
	asName := nil.
	(self matchKeyword: 'as') ifTrue: [
		"The alias must be a NAME -- ``import math as await'' consumed the
		KEYWORD token as if it were one (test_badsyntax_2)."
		self ___checkImportTarget___.
		asName := self advance value asSymbol.
		asName == #'_' ifTrue: [asName := self underscoreBindName].
		asName := self ___mangle___: asName.
	].
	"``import __m'' binds _C__m while still importing module __m, so the
	 mangled binding goes in asName and the module path is left alone.  A
	 DOTTED import binds only its first component and must not gain an alias
	 (``import a.b as x'' binds a.b, not a), so it is not touched."
	(asName isNil and: [(nameStr includes: $.) not]) ifTrue: [
		| m |
		m := self ___mangle___: nameStr asSymbol.
		m == nameStr asSymbol ifFalse: [asName := m]].
	^AliasAst new
		name: nameStr asSymbol;
		asName: asName;
		from: nameTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseInversion [
	"Parse: 'not' inversion | comparison"

	| tok |
	tok := self peek.
	(tok notNil and: [tok isKeyword: 'not']) ifTrue: [
		| operand |
		self advance.
		operand := self parseInversion.
		^NotAst new
			operand: operand;
			from: tok to: self lastToken ; yourself
	].
	^self parseComparison

]

{ #category : 'Grail-parsing - lambda' }
PythonParser >> parseLambda [
	"Parse: lambda [params]: expr.

	Pushes a fresh scope so the lambda's parameters resolve as
	locals inside the body — without this, ``lambda p: p[0]`` would
	emit a module symbol-lookup for ``p`` (NameAst treats undeclared
	names as free / global), trip the NameError fallback at call
	time, and report ``name 'p' is not defined``."

	| tok args body scope colon |
	tok := self advance. "consume 'lambda'"
	(self atOp: ':') ifTrue: [
		args := ArgumentsAst new
			posonlyargs: { } ;
			args: { } ;
			vararg: nil;
			kwonlyargs: { } ;
			kw_defaults: { } ;
			kwarg: nil;
			defaults: { } ;
			yourself.
	] ifFalse: [
		args := self parseFunctionParametersUntil: ':'.
	].
	colon := self expect: #OP value: ':'.
	"In a replacement field that colon may be the one that opens the format
	spec: ``f'{lambda x: 1}''' (invalid_expression's ``'lambda' [lambda_params]
	':' &FSTRING_MIDDLE''', #3484)."
	(endsAtSpecColon == true and: [colon endPosition = (source size - 1)]) ifTrue: [
		^ PythonParser ___signal___: SyntaxError
			message: self ___unparenthesizedLambdaMessage___
			in: source from: tok position to: colon endPosition + 1].
	self pushScope.
	self ___declareParameters___: args.
	"The body is ``expression'', NOT ``namedexpr'': a ``:='' after it is the
	lambda's, not the body's, and the expression around the lambda decides
	it (#leave, #3255).  ``(lambda: x := 1)'' is ``cannot use assignment
	expressions with lambda'', over the lambda, and ``(x := lambda: y :=
	1)'' invalid syntax at the second ``:='', where the first walrus's value
	stands and no walrus does (test_named_expressions invalid_14 and
	invalid_15).  Parsed permitted, the walrus was ACCEPTED inside the body,
	and the placement gate that this sits behind was silently one site too
	generous."
	body := self ___withWalrus___: #leave do: [self parseExpression].
	scope := self popScope.
	^LambdaAst new
		args: args;
		body: body;
		"{variables. writes. hasReturnBlocking} -- the WRITE set, which for
		a lambda holds exactly its walrus targets, and which used to be
		discarded here.  A lambda is a scope like any other: PEP 572 binds
		``lambda: (n := 1) + n'' in the LAMBDA, so the name needs a temp in
		the emitted block and must not reach out to an enclosing function's
		same-named local.  See LambdaAst >> writes."
		writes: (scope at: 2);
		cellNames: (scope at: 7);
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> parseListDisplay [
	"Parse list display: [expr, ...] or [expr for ...]"
	"Contents are namedexpr_test: a walrus is legal inside any
	grouping, which is what makes ``(x := 5)'' the legal spelling of
	the statement CPython rejects bare."
	^ self ___withWalrus___: true do: [self ___parseListDisplay___]

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatch [
	"Parse: match SUBJECT ':' NEWLINE INDENT case_block+ DEDENT"

	| tok subject cases |
	tok := self advance.  "consume the soft keyword 'match'"
	subject := self parseMatchSubject.
	self ___expectColon___: '''match'' statement' header: tok forced: false.
	cases := self parseCaseBlocks.
	cases isEmpty ifTrue: [
		SyntaxError signal: 'expected at least one case block at line ',
			tok line printString].
	self ___requireVersion___: 10 for: 'Pattern matching is'.
	^MatchAst new
		subject: subject;
		cases: cases;
		from: tok to: self lastSpanToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchCaptureTarget [
	"A name a pattern BINDS.  Registered as a write so the enclosing
	scope allocates it -- a captured name is an ordinary local, and
	without this it would compile as an unbound read.

	Where no NAME stands, CPython's star_pattern, double_star_pattern and
	as_pattern fail at that token, and no rule of the error pass names it,
	so the error is plain invalid syntax there: ``case [*1]:'', ``case
	{**pass}:'' (#3385).  An as_pattern's target is refused before it gets
	here when CPython's invalid_as_pattern has an error of its own for it
	(___refuseAsTargetAt___:)."

	| tok node |
	tok := self peek.
	(tok notNil and: [tok isName]) ifFalse: [^ self ___invalidSyntaxAt___: tok].
	self advance.
	node := NameAst new
		id: (self ___mangle___: tok value asSymbol);
		ctx: self loadCtx;
		token: tok ; yourself.
	self setStoreCtx: node.
	^node

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchClassPattern: clsNode from: tok [
	"``C(p, q, kw=r)'' -- positional sub-patterns first, then keyword
	ones.  A positional after a keyword is a syntax error, as it is in a
	call (___refusePositionalPatterns___)."

	| pats kwNames kwPats seenKeyword |
	self expect: #OP value: '('.
	pats := Array new.
	kwNames := Array new.
	kwPats := Array new.
	seenKeyword := false.
	[self atOp: ')'] whileFalse: [
		| nxt |
		nxt := position + 1 <= tokens size ifTrue: [tokens at: position + 1] ifFalse: [nil].
		(self peek isName and: [nxt notNil and: [nxt isOp: '=']])
			ifTrue: [
				| nameTok |
				seenKeyword := true.
				nameTok := self advance.
				self advance.  "consume '='"
				kwNames := kwNames copyWith: nameTok value asSymbol.
				kwPats := kwPats copyWith: self parseMatchPattern]
			ifFalse: [
				seenKeyword ifTrue: [^ self ___refusePositionalPatterns___].
				pats := pats copyWith: self parseMatchPattern].
		(self matchOp: ',') ifFalse: [
			self expect: #OP value: ')'.
			^MatchClassAst new cls: clsNode; patterns: pats;
				kwdAttrs: kwNames; kwdPatterns: kwPats;
				from: tok to: self lastToken ; yourself]].
	self expect: #OP value: ')'.
	^MatchClassAst new
		cls: clsNode;
		patterns: pats;
		kwdAttrs: kwNames;
		kwdPatterns: kwPats;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchClosedPattern [
	"One pattern with no top-level ``|'' or ``as''.

	The NAME cases are where PEP 634's one genuinely surprising rule
	lives: a BARE name CAPTURES (it is a binding, never a comparison),
	while a DOTTED name is a VALUE pattern (a comparison, never a
	binding).  So ``case RED:'' always matches and rebinds RED, and only
	``case Color.RED:'' tests against the constant -- the single most
	common way to write a wrong match statement, and not something the
	implementation may quietly smooth over."

	| tok |
	tok := self peek.
	tok ifNil: [SyntaxError signal: 'Unexpected end of input in pattern'].

	(tok isKeyword: 'None') ifTrue: [^ self parseMatchSingleton].
	(tok isKeyword: 'True') ifTrue: [^ self parseMatchSingleton].
	(tok isKeyword: 'False') ifTrue: [^ self parseMatchSingleton].

	(tok isOp: '[') ifTrue: [^ self parseMatchSequence: '[' close: ']'].
	(tok isOp: '(') ifTrue: [^ self parseMatchGroupOrSequence].
	(tok isOp: '{') ifTrue: [^ self parseMatchMapping].
	"No closed_pattern starts with a star: CPython's grammar reaches
	star_pattern only through maybe_star_pattern, an element of a sequence
	(parseMatchMaybeStarPattern).  Anywhere else, ``case e(*y):'' and
	``case {1: *y}:'', it is plain invalid syntax at the star (#3383)."
	(tok isOp: '*') ifTrue: [^ self ___invalidSyntaxAt___: tok].

	tok isName ifTrue: [^ self parseMatchNamePattern].

	"Everything else is a literal: numbers, strings, the unary minus of a
	number, and a complex number -- or invalid syntax."
	^MatchValueAst new
		value: self parseMatchLiteral;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchDottedName [
	"NAME ('.' NAME)* as a LOAD expression -- the value-pattern and
	class-pattern head."

	| tok node |
	tok := self advance.
	node := NameAst new
		id: (self ___mangle___: tok value asSymbol);
		ctx: self loadCtx;
		token: tok ; yourself.
	[self atOp: '.'] whileTrue: [
		| attrTok |
		self advance.
		attrTok := self expectType: #NAME.
		node := AttributeAst new
			value: node;
			attr: attrTok value asSymbol;
			ctx: self loadCtx;
			from: tok to: self lastToken ; yourself].
	^node

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchGroupOrSequence [
	"``(P)'' is a GROUP -- just parentheses around one pattern -- but
	``(P,)'' and ``(P, Q)'' are sequence patterns, exactly as they are for
	expressions.  The trailing comma is the whole difference."

	| tok first elts |
	tok := self expect: #OP value: '('.
	(self atOp: ')') ifTrue: [
		self advance.
		^MatchSequenceAst new patterns: Array new;
			from: tok to: self lastToken ; yourself].
	first := self parseMatchMaybeStarPattern.
	(self atOp: ')') ifTrue: [
		"group_pattern is ``'(' pattern ')''': a star pattern stands only in a
		sequence, so ``(*x)'' is invalid where ``(*x,)'' is a sequence."
		(first isKindOf: MatchStarAst) ifTrue: [^ self ___invalidSyntaxAt___: self peek].
		self advance.
		^first].
	elts := Array with: first.
	[self matchOp: ','] whileTrue: [
		(self atOp: ')') ifTrue: [
			self advance.
			^self ___matchSequenceOf___: elts from: tok].
		elts := elts copyWith: self parseMatchMaybeStarPattern].
	self expect: #OP value: ')'.
	^self ___matchSequenceOf___: elts from: tok

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchLiteral [
	"A literal in a pattern: CPython's literal_expr (Grammar/python.gram),
	read token by token as its rules read it, and no further.

	- None, True, False, or strings (one adjacent run, bytes and f-strings
	  included: an f-string is refused later, by codegen_pattern_value);
	- signed_number !('+' | '-'): NUMBER, or '-' NUMBER;
	- complex_number: signed_real_number ('+' | '-') imaginary_number, where
	  each side is ONE NUMBER, and the real part is checked
	  (``real number required in complex literal'') as soon as it is read --
	  before the token after the operator is -- and the imaginary part as
	  soon as that is.

	Anything else is plain invalid syntax at the token the rule could not
	take.  Grail parsed a whole bitwise-xor expression here and checked it
	afterwards, so ``case 1 + (2j):'', ``-(1)'', ``{(1): y}'' and
	``'a'.b'' compiled, and ``1 + x'' or ``-x'' was refused for the wrong
	reason, at the wrong place, or after reading on to the end of the input
	past a bracket never closed (#3352)."

	| tok number left opTok right |
	tok := self peek.
	(tok notNil and: [(tok isKeyword: 'None') or: [(tok isKeyword: 'True')
		or: [(tok isKeyword: 'False') or: [tok isAnyString]]]]) ifTrue: [^ self parseAtom].
	(tok notNil and: [tok isOp: '-'])
		ifTrue: [
			self advance.
			(self peek notNil and: [self peek isNumber]) ifFalse: [^ self ___invalidSyntaxAt___: self peek].
			number := self parseAtom.
			left := USubAst new operand: number; from: tok to: self lastToken; yourself]
		ifFalse: [
			(tok notNil and: [tok isNumber]) ifFalse: [^ self ___invalidSyntaxAt___: tok].
			left := number := self parseAtom].
	opTok := self peek.
	(opTok notNil and: [(opTok isOp: '+') or: [opTok isOp: '-']]) ifFalse: [^ left].
	(number value isKindOf: complex) ifTrue: [
		^ self ___syntaxError___: 'real number required in complex literal' node: number].
	self advance.
	(self peek notNil and: [self peek isNumber]) ifFalse: [^ self ___invalidSyntaxAt___: self peek].
	right := self parseAtom.
	(right value isKindOf: complex) ifFalse: [
		^ self ___syntaxError___: 'imaginary number required in complex literal' node: right].
	^ BinOpAst new
		left: left;
		op: (opTok value = '+' ifTrue: [AddAst] ifFalse: [SubAst]) basicNew;
		right: right;
		from: tok to: self lastToken;
		yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchMapping [
	"``{KEY: P, ..., **rest}''.

	Keys are literals or dotted names -- never patterns, and never bare
	capture names, because a mapping pattern LOOKS UP its keys."

	| tok keys pats rest |
	tok := self expect: #OP value: '{'.
	keys := Array new.
	pats := Array new.
	rest := nil.
	[self atOp: '}'] whileFalse: [
		(self atOp: '**')
			ifTrue: [
				self advance.
				"double_star_pattern binds a pattern_capture_target, which is
				never ``_'' (Grammar/python.gram)."
				(self peek notNil and: [self peek isName and: [self peek value = '_']])
					ifTrue: [^ self ___invalidSyntaxAt___: self peek].
				rest := self parseMatchCaptureTarget.
				"The double-star capture comes last."
				((self atOp: ',') and: [(position + 1 <= tokens size)
					and: [((tokens at: position + 1) isOp: '}') not]]) ifTrue: [
						^ self ___invalidSyntaxAt___: (tokens at: position + 1)]]
			ifFalse: [
				keys := keys copyWith: self parseMatchMappingKey.
				self expect: #OP value: ':'.
				pats := pats copyWith: self parseMatchPattern].
		(self matchOp: ',') ifFalse: [
			self expect: #OP value: '}'.
			^MatchMappingAst new keys: keys; patterns: pats; rest: rest;
				from: tok to: self lastToken ; yourself]].
	self expect: #OP value: '}'.
	^MatchMappingAst new
		keys: keys;
		patterns: pats;
		rest: rest;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchMappingKey [
	"A mapping pattern's key: key_value_pattern's ``literal_expr | attr''.
	A name starts only an attr, ``name_or_attr '.' NAME'', which needs a dot,
	so ``case {y: 1}:'' fails at the token after the name, where CPython's
	parse does. MatchMappingAst's check for a key that is neither is then
	left to an f-string key, as in CPython's compiler (#3384)."

	| tok key |
	tok := self peek.
	(tok notNil and: [tok isName]) ifTrue: [
		key := self parseMatchDottedName.
		(key isKindOf: NameAst) ifTrue: [^ self ___invalidSyntaxAt___: self peek].
		^ key].
	"key_value_pattern's literal_expr, as a value pattern reads it."
	^ self parseMatchLiteral

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchMaybeStarPattern [
	"maybe_star_pattern: star_pattern | pattern.

	An element of a sequence pattern -- ``[...]'', a parenthesized sequence,
	or an open one (``case a, *b:'') -- and the only place CPython's grammar
	lets a star pattern stand (#3383)."

	(self atOp: '*') ifTrue: [^ self parseMatchStar].
	^ self parseMatchPattern

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchNamePattern [
	"A NAME at the head of a pattern is one of three different things:

	    _          wildcard  -- matches anything, binds nothing
	    x          capture   -- matches anything, BINDS x
	    a.b        value     -- compares against a.b
	    C(...)     class     -- isinstance plus sub-patterns"

	| tok node |
	tok := self peek.
	"wildcard_pattern comes before value_pattern and class_pattern in
	CPython's closed_pattern, and an ordered choice never goes back to an
	alternative after one has succeeded.  So ``_'' is always the whole
	wildcard, and ``case _.y:'' and ``case _():'' fail at the token after it
	(#3415).  A mapping key takes attr directly, so ``{_.z: 1}'' is
	parseMatchMappingKey's and stays valid."
	tok value = '_' ifTrue: [
		self advance.
		^MatchAsAst new pattern: nil; name: nil;
			from: tok to: self lastToken ; yourself].
	node := self parseMatchDottedName.
	(self atOp: '(') ifTrue: [^ self parseMatchClassPattern: node from: tok].
	(node isKindOf: NameAst) ifTrue: [
		"A bare name captures.  Re-declare it as a WRITE: parseMatchDottedName
		registered a read, which is right for the dotted case and wrong here."
		| target |
		target := NameAst new
			id: node id;
			ctx: self loadCtx;
			token: tok ; yourself.
		self setStoreCtx: target.
		^MatchAsAst new pattern: nil; name: target;
			from: tok to: self lastToken ; yourself].
	^MatchValueAst new
		value: node;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchOrPattern [
	"closed_pattern ('|' closed_pattern)*"

	| tok alts |
	tok := self peek.
	alts := Array with: self parseMatchClosedPattern.
	[self atOp: '|'] whileTrue: [
		self advance.
		alts := alts copyWith: self parseMatchClosedPattern].
	alts size = 1 ifTrue: [^alts first].
	^MatchOrAst new
		patterns: alts;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchPattern [
	"or_pattern ['as' pattern_capture_target]

	A NAME after ``as'' is the target unless CPython's pattern_capture_target
	refuses it (___isCaptureTargetAt___:); anything else is the error its
	invalid_as_pattern raises (___refuseAsTargetAt___:)."

	| tok inner target |
	tok := self peek.
	inner := self parseMatchOrPattern.
	(self atKeyword: 'as') ifFalse: [^inner].
	self advance.
	(self ___isCaptureTargetAt___: position)
		ifFalse: [^ self ___refuseAsTargetAt___: position].
	target := self parseMatchCaptureTarget.
	^MatchAsAst new
		pattern: inner;
		name: target;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchPatterns [
	"Top level of a case's pattern.  A bare comma makes an OPEN sequence
	pattern: ``case 1, 2:'' is the same as ``case [1, 2]:''."

	| first elts startTok |
	startTok := self peek.
	first := self parseMatchMaybeStarPattern.
	(self atOp: ',') ifFalse: [
		"A star pattern is open_sequence_pattern's first element only with a
		comma after it, and pattern never starts with one: ``case *y:'' and
		``case *y as z:'' fail at the token after the star (#3383)."
		(first isKindOf: MatchStarAst) ifTrue: [^ self ___invalidSyntaxAt___: self peek].
		^first].
	elts := Array with: first.
	[self matchOp: ','] whileTrue: [
		"A trailing comma ends the sequence (maybe_sequence_pattern's ``','?''):
		before the colon, a guard, or the end of the line, where parseCaseBlock's
		colon check says ``expected ':''', as CPython's invalid_case_block does
		for ``case 1,'' (#3403)."
		((self atOp: ':') or: [(self atKeyword: 'if')
			or: [self peek isNil or: [self peek isNewline or: [self peek isEndMarker]]]]) ifTrue: [
				^MatchSequenceAst new patterns: elts;
					from: startTok to: self lastToken ; yourself].
		elts := elts copyWith: self parseMatchMaybeStarPattern].
	^MatchSequenceAst new
		patterns: elts;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchSequence: openOp close: closeOp [
	"``[p, q]'' or ``(p, q)'' -- an exact-arity sequence pattern unless it
	contains a star."

	| tok elts |
	tok := self expect: #OP value: openOp.
	elts := Array new.
	[self atOp: closeOp] whileFalse: [
		elts := elts copyWith: self parseMatchMaybeStarPattern.
		(self matchOp: ',') ifFalse: [
			self expect: #OP value: closeOp.
			^self ___matchSequenceOf___: elts from: tok]].
	self expect: #OP value: closeOp.
	^self ___matchSequenceOf___: elts from: tok

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchSingleton [
	"None / True / False -- compared by identity, so they get their own
	node rather than folding into MatchValueAst."

	| tok |
	tok := self peek.
	^MatchSingletonAst new
		value: self parseAtom;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchStar [
	"``*name'' or ``*_'': star_pattern, which only a sequence pattern's
	elements reach (parseMatchMaybeStarPattern)."

	| tok target |
	tok := self advance.  "consume '*'"
	target := nil.
	(self peek notNil and: [self peek isName and: [self peek value = '_']])
		ifTrue: [self advance]
		ifFalse: [target := self parseMatchCaptureTarget].
	^MatchStarAst new
		name: target;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchSubject [
	"The subject expression, CPython's ``subject_expr'' (Grammar/python.gram):

	    subject_expr: star_named_expression ',' star_named_expressions?
	                | named_expression

	A bare comma makes it a TUPLE, without parentheses: ``match x, y:''
	matches the pair.  Every element is a NAMED expression -- a walrus is
	allowed, ``match w := x,:'' -- and a tuple's elements may be starred.
	Each element was read as a plain expression, so a walrus anywhere in
	the subject was ``invalid syntax'' and test_patma could not compile at
	all.  A starred subject that is not part of a tuple is no subject_expr.
	``match *x:'' never reaches here, because atMatchStatement reads that line
	as an expression statement (#3295); the check for a missing colon
	(``match *x'' at the end of the line) does, and finds no subject.

	The elements after the comma are optional, so a trailing comma ends the
	subject before any token that cannot begin one, the end of the line
	among them: ``match a,'' is a match statement missing its colon, as
	``match a, b'' is (#3476)."

	| first elts startTok |
	startTok := self peek.
	first := self parseMatchSubjectElement.
	(self atOp: ',') ifFalse: [
		(first isKindOf: StarredAst) ifTrue: [
			^ self ___syntaxError___: 'invalid syntax' at: startTok].
		^ first].
	elts := Array with: first.
	[self matchOp: ','] whileTrue: [
		((self atOp: '*') or: [self ___canStartExpression___: self peek]) ifFalse: [^TupleAst new
			elts: elts; ctx: self loadCtx;
			from: startTok to: self lastToken ; yourself].
		elts := elts copyWith: self parseMatchSubjectElement].
	^TupleAst new
		elts: elts;
		ctx: self loadCtx;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - match' }
PythonParser >> parseMatchSubjectElement [

	"One element of a match subject: CPython's star_named_expression -- a
	walrus, or a starred expression.  An ``='' after it may have been meant as
	``=='' (#3260)."

	^ self ___withWalrus___: true do: [ | element |
		element := self parseStarExpression.
		self ___checkStrayEquals___: element.
		element]

]

{ #category : 'Grail-parsing - module' }
PythonParser >> parseModule [
	"Parse a complete module. Returns a ModuleAst."

	| body block module variables writes blocking scope |
	self skipNewlines.
	body := self ___parsingEvalInput___
		ifTrue: [self ___parseEvalInput___]
		ifFalse: [funcTypeInput == true
			ifTrue: [{self ___parseFuncTypeInput___}]
			ifFalse: [self ___parsingSingleInput___
				ifTrue: [self ___parseSingleInput___]
				ifFalse: [self parseStatements]]].
	self ___refuseStrayTypeCommentsBefore___: nil.
	"PEP 572's comprehension restrictions, checked over the finished tree --
	see ___validateComprehensions___: for why this cannot run at construction
	time."
	self ___validateComprehensions___: body.
	scope := self popScope.
	variables := scope at: 1.
	writes := scope at: 2.
	blocking := scope at: 3.
	block := BlockAst new
		body: body;
		variables: variables;
		writes: writes;
		hasReturnBlocking: blocking;
		globalNames: (scope at: 4);
		reads: (scope at: 5);
		nonlocalNames: (scope at: 6);
		yourself.
	module := ModuleAst basicNew.
	module
		name: '__main__';
		path: nil;
		source: source;
		useTempsForBlock: true;
		hasDeclarations: hasDeclarations;
		laterErrors: laterErrors;
		type_ignore: typeIgnores;
		setBlock: block.
	^module

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseNonlocal [
	"Parse: nonlocal name, ...

	Each declared name is also registered in the current scope's
	nonlocalStack so popScope strips it from the variable + write
	sets at scope exit.  Without that strip, an inner ``x = expr''
	would declare a fresh Smalltalk temp for ``x'' that shadows the
	outer scope's binding — Python's nonlocal contract is exactly
	the opposite (assignments should reach the enclosing scope's
	location)."

	| tok names written |
	tok := self advance. "consume 'nonlocal'"
	names := self ___parseDeclaredNames___.
	written := names.
	names := names collect: [:n | self ___mangle___: (self ___declaredSpellingOf___: n global: false)].
	hasDeclarations := true.
	names do: [:n | nonlocalStack last add: n].
	"A nonlocal name is FREE in this scope, and so in every scope out to its
	binding (popScope's free-name propagation), whether or not a NameAst
	mentions it.  An assignment target does, because it is parsed as a load
	first; an import alias, a def or class name and an ``except ... as'' name
	never do.  So ``nonlocal x; import os as x'' in a method of a
	method-local class left x out of the class scope's reads, and the class
	statement was refused IR as classDef:nonlocalNotCarried (#2233)."
	names do: [:n | readStack last add: n].
	^NonlocalAst new
		names: names;
		writtenNames: written;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> parseNumberValue: aString [
	"Convert a number string to a Smalltalk number."

	| str |
	str := aString.

	"Python permits underscore digit separators in every numeric literal
	(1_000_000, 0xdead_beef, 1_0.5e1_0); GemStone's asNumber stops at the
	first underscore and returns a truncated value, so strip them first."
	(str includes: $_) ifTrue: [str := str copyWithout: $_].

	"Python allows a leading-dot float with no integer part (.5, .3e2,
	.5j); GemStone's asNumber rejects it with rtErrBadFormat, so supply
	the implicit leading zero."
	(str notEmpty and: [str first == $.]) ifTrue: [str := '0' , str].

	"Complex number"
	(str notEmpty and: [(str last == $j) or: [str last == $J]]) ifTrue: [
		| realPart |
		"A float whatever it looks like: 400 digits and a ``j'' is infj, where
		the integer they spell is too large to convert."
		realPart := Float @env1:___floatFromNumeral___: (str copyFrom: 1 to: str size - 1).
		^complex @env1:__new__: 0.0 _: realPart
	].

	"Hex / octal / binary — via integerFrom:radix: rather than the
	('16r' , digits) asInteger idiom, which breaks on host extents
	that override CharacterCollection>>asInteger (see the helper)."
	(str size > 2 and: [(str copyFrom: 1 to: 2) = '0x' or: [(str copyFrom: 1 to: 2) = '0X']]) ifTrue: [
		^PythonParser integerFrom: (str copyFrom: 3 to: str size) radix: 16
	].

	"Octal"
	(str size > 2 and: [(str copyFrom: 1 to: 2) = '0o' or: [(str copyFrom: 1 to: 2) = '0O']]) ifTrue: [
		^PythonParser integerFrom: (str copyFrom: 3 to: str size) radix: 8
	].

	"Binary"
	(str size > 2 and: [(str copyFrom: 1 to: 2) = '0b' or: [(str copyFrom: 1 to: 2) = '0B']]) ifTrue: [
		^PythonParser integerFrom: (str copyFrom: 3 to: str size) radix: 2
	].

	str size > 640 ifTrue: [
		"A float whose digits run past what asNumber can read: it clips the
		exponent without counting them, so 1000...0e-20000 came out inf."
		((str includes: $.) or: [(str includes: $e) or: [str includes: $E]]) ifTrue: [
			^Float @env1:___floatFromNumeral___: str
		].
		"An integer that starts with a 0 is all zeros (the tokenizer refuses any
		other), and CPython reads it with no limit on its length."
		str first == $0 ifTrue: [^0].
		"sys.set_int_max_str_digits applies to a literal as it does to int().
		640 is the lowest limit it takes."
		Integer @env1:___checkStrDigitLimit___: str
	].

	"Float or integer"
	^str asNumber

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> parseParenExpr [
	"Parse parenthesized expression, tuple, or generator."
	"Contents are namedexpr_test: a walrus is legal inside any
	grouping, which is what makes ``(x := 5)'' the legal spelling of
	the statement CPython rejects bare."
	^ self ___withWalrus___: true do: [self ___parseParenExpr___]

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parsePass [

	| tok |
	tok := self advance. "consume 'pass'"
	^PassAst new token: tok ; yourself

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parsePower [
	"Parse: primary ['**' factor]"

	| left startTok |
	startTok := self peek.
	left := self parsePrimary.
	(self atOp: '**') ifTrue: [
		| right |
		self advance.
		right := self parseFactor.
		^BinOpAst new
			left: left;
			op: PowAst basicNew;
			right: right;
			from: startTok to: self lastToken ; yourself
	].
	^left

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parsePrimary [
	"Parse: atom trailer* where trailer is .name, [subscript], or (args)

	An empty ``[]'' is no subscript: CPython's rule fails at the ``]'' and the
	primary ends before the ``['' (#3513).  What follows is a list, so
	``f(b[])'' is a missing comma."

	| expr startTok aTok |
	startTok := self peek.
	expr := self parseAtom.
	"Parse trailers"
	[(aTok := self peek) notNil and: [(aTok isOp: '.') or: [((aTok isOp: '[')
		and: [(self ___noteEmptySubscript___) not]) or: [aTok isOp: '(']]]] whileTrue: [
		(self atOp: '.') ifTrue: [
			| nameTok |
			self advance.
			nameTok := self expectType: #NAME.
			expr := AttributeAst new
				value: expr;
				attr: nameTok value asSymbol;
				ctx: self loadCtx;
				from: startTok to: self lastToken ; yourself.
		] ifFalse: [
		(self atOp: '[') ifTrue: [
			| slice open |
			open := position.
			self advance.
			"A subscript is a namedexpr_test too: ``a[b := 0]'' is legal,
			and it is the shape test_named_expressions itself uses -- which is
			how the first cut of this gate stopped that module importing at
			all."
			slice := self ___withWalrus___: true do: [self parseSubscript].
			self ___signalSubscriptComprehensionErrorFrom___: open.
			self expect: #OP value: ']'.
			expr := SubscriptAst new
				value: expr;
				slice: slice;
				ctx: self loadCtx;
				from: startTok to: self lastToken ; yourself.
		] ifFalse: [
		(self atOp: '(') ifTrue: [
			| result callArgs callKwargs |
			self advance.
			result := self parseCallArgList.
			callArgs := result first.
			callKwargs := result last.
			self expect: #OP value: ')'.
			expr := CallAst new
				function: expr;
				arguments: callArgs;
				keywords: callKwargs;
				from: startTok to: self lastToken ; yourself.
		]]].
	].
	"Where it ended, for ___unclosedBracketPrecedes___:: CPython's error
	pass reads on past a brace right after a primary."
	primaryEnd := position.
	^expr

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseRaise [
	"Parse: raise [expr ['from' expr]]"

	| tok exc cause aTok |
	tok := self advance. "consume 'raise'"
	exc := nil.
	cause := nil.
	((aTok:= self peek) notNil and: [ aTok isNewline not and: [ aTok isEndMarker not]]) ifTrue: [
		exc := self parseExpression.
		(self matchKeyword: 'from') ifTrue: [
			cause := self parseExpression.
		].
	].
	^RaiseAst new
		exc: exc;
		cause: cause;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseReturn [
	"Parse: return [expr]"

	| tok value aTok |
	tok := self advance. "consume 'return'"
	value := nil.
	((aTok := self peek) notNil and: [ aTok isNewline not and: [ aTok isEndMarker not and: [(aTok isOp: ';') not]]]) ifTrue: [
		value := self parseStarExpressions.
	].
	^ReturnAst new
		value: value;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseShift [
	"Parse: sum (('<<' | '>>') sum)*"

	| left startTok aTok |
	startTok := self peek.
	left := self parseSum.
	[(aTok := self peek) notNil and: [(aTok isOp: '<<') or: [ aTok isOp: '>>']]] whileTrue: [
		| opTok opClass right |
		opTok := self advance.
		opClass := opTok value = '<<' ifTrue: [LShiftAst] ifFalse: [RShiftAst].
		right := self parseSum.
		left := BinOpAst new
			left: left;
			op: opClass basicNew;
			right: right;
			from: startTok to: self lastToken ; yourself.
	].
	^left

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> parseSimpleStatement [
	"Parse a single simple statement."

	| tok |
	tok := self peek.

	(tok isKeyword: 'return') ifTrue: [^self parseReturn].
	(tok isKeyword: 'import') ifTrue: [^self parseImport].
	(tok isKeyword: 'from') ifTrue: [^self parseImportFrom].
	(tok isKeyword: 'raise') ifTrue: [^self parseRaise].
	(tok isKeyword: 'assert') ifTrue: [^self parseAssert].
	(tok isKeyword: 'del') ifTrue: [^self parseDelete].
	(tok isKeyword: 'global') ifTrue: [^self parseGlobal].
	(tok isKeyword: 'nonlocal') ifTrue: [^self parseNonlocal].
	(tok isKeyword: 'pass') ifTrue: [^self parsePass].
	(tok isKeyword: 'break') ifTrue: [^self parseBreak].
	(tok isKeyword: 'continue') ifTrue: [^self parseContinue].
	(tok isKeyword: 'yield') ifTrue: [^self parseYieldStatement].
	"``type'' is a soft keyword (PEP 695), and a far more heavily used
	identifier than ``match'' -- it is a BUILTIN.  See atTypeAliasStatement.  A
	SIMPLE statement in CPython's grammar, so it is recognised here, where a
	one-line suite and a ``;'' run reach it too: ``def f(): type X = int'' was
	invalid syntax, the check standing only at the head of a full statement."
	self atTypeAliasStatement ifTrue: [^self parseTypeAlias].

	"Assignment or expression statement"
	^self parseExpressionOrAssignment

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> parseSimpleStatements [
	"Parse one or more simple statements separated by ';'."

	| stmts |
	stmts := Array new.
	stmts addAll: self ___parseSimpleStatementHere___.
	[self matchOp: ';'] whileTrue: [ | aTok |
		((aTok := self peek) notNil and: [ aTok isNewline or: [ aTok isEndMarker]]) ifTrue: [
			"Trailing semicolon"
		] ifFalse: [
			stmts addAll: self ___parseSimpleStatementHere___.
		].
	].
	self checkSimpleStatementTerminator: stmts last.
	^stmts

]

{ #category : 'Grail-parsing - parameters' }
PythonParser >> parseSingleParam [
	"Parse a single parameter: NAME [: annotation]"

	^self parseSingleParamWithAnnotations: true

]

{ #category : 'Grail-parsing - parameters' }
PythonParser >> parseSingleParamWithAnnotations: allowAnnotations [
	"A parameter that is not ``*args'', whose annotation may not be starred."

	^ self parseSingleParamWithAnnotations: allowAnnotations starred: false

]

{ #category : 'Grail-parsing - parameters' }
PythonParser >> parseSingleParamWithAnnotations: allowAnnotations starred: isVarPositional [
	"Parse a single parameter: NAME [: annotation].  Rename a bare
	`_` parameter to `___unused___` so it doesn't break the emitted
	Smalltalk (`_` alone isn't a valid Smalltalk identifier).  See
	the same rename in parsePrimary's NameAst construction.

	Only ``*args'' may have a starred annotation (PEP 646's star_annotation,
	``*args: *Ts''); on any other parameter the star is invalid syntax, as it
	is in ``x: *b''.  The annotation is a star_expression, which parseAtom does
	not read, so the refusal is made here and the star is parseStarExpression's."

	| nameTok annotation argName |
	nameTok := self expectType: #NAME.
	annotation := nil.
	(allowAnnotations and: [self matchOp: ':']) ifTrue: [
		(isVarPositional not and: [self atOp: '*']) ifTrue: [
			^ self ___invalidSyntaxAt___: self peek].
		annotation := self ___parseAnnotation___: false
			parsing: [self parseStarExpression].
	].
	argName := nameTok value asSymbol.
	argName = #'_' ifTrue: [argName := #'___unused___'].
	"A private PARAMETER is mangled too: CPython's co_varnames for
	 ``def f(self, __a)'' in class C is ('self', '_C__a'), so a keyword call has
	 to spell it _C__a -- ``c.f(__a=1)'' is a TypeError even from inside C,
	 because call-site keywords are never mangled (see parseCallArgList)."
	argName := self ___mangle___: argName.
	^ArgAst new
		arg: argName;
		annotation: annotation;
		type_comment: nil;
		from: nameTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - subscript' }
PythonParser >> parseSliceOrExpr [
	"Parse either a slice (lower:upper[:step]) or a regular expression.

	A starred element is CPython's starred_expression, ``*'' and an
	expression, and is never part of a slice: ``A[*b:]'' is invalid syntax at
	the colon, ``A[:*b]'' and ``A[::*b]'' at the star.  An operand that does
	not parse is ``Invalid star expression'' -- ``A[*]'', ``A[*:]''."

	| lower upper step hasColon startTok |
	startTok := self peek.
	hasColon := false.
	(self atOp: '*') ifTrue: [
		| starred |
		self advance.
		starred := StarredAst new
			value: (self ___invalidStarExpressionIn___: [
				self ___withWalrus___: false do: [self parseExpression]]);
			ctx: self loadCtx;
			from: startTok to: self lastToken ; yourself.
		(self atOp: ':') ifTrue: [^ self ___invalidSyntaxAt___: self peek].
		((self atOp: ',') or: [self atOp: ']']) ifFalse: [
			self ___signalStarredTrailerErrorFrom___: (tokens indexOf: startTok) + 1].
		^ starred].

	"Check for initial colon (no lower bound)"
	(self atOp: ':') ifTrue: [
		lower := nil.
		hasColon := true.
	] ifFalse: [
		lower := self parseExpression.
		(self atOp: ':') ifTrue: [
			"A slice's bounds are ``expression''.  A bare walrus here was read
			as the subscript's named_expression, so the colon after it is
			CPython's error: ``a[x := 1:2]'' (#3454)."
			((lower isKindOf: NamedExprAst) and: [(self ___isParenthesized___: lower) not])
				ifTrue: [^ self ___invalidSyntaxAt___: self peek].
			hasColon := true.
		] ifFalse: [
			"Just an expression, not a slice: CPython's named_expression, so an
			``='' after it may have been meant as ``=='' (#3260)."
			self ___trailerWasReadWithRulesOff___ ifFalse: [
				self ___checkStrayEquals___: lower].
			^lower
		].
	].

	"Parse upper bound"
	self advance. "consume ':'"
	upper := nil.
	((self atOp: ':') or: [(self atOp: ']') or: [self atOp: ',']]) ifFalse: [
		upper := self ___withWalrus___: false do: [self parseExpression].
	].

	"Parse optional step"
	step := nil.
	(self matchOp: ':') ifTrue: [
		((self atOp: ']') or: [self atOp: ',']) ifFalse: [
			step := self ___withWalrus___: false do: [self parseExpression].
		].
	].

	^SliceAst new
		lower: lower;
		upper: upper;
		step: step;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - star expressions' }
PythonParser >> parseStarExpression [
	"Parse: '*' bitwise_or | expression"

	| tok |
	tok := self peek.
	(tok notNil and: [tok isOp: '*']) ifTrue: [
		| value |
		self advance.
		value := self parseBitwiseOr.
		^StarredAst new
			value: value;
			ctx: self loadCtx;
			from: tok to: self lastToken ; yourself
	].
	^self parseExpression

]

{ #category : 'Grail-parsing - star expressions' }
PythonParser >> parseStarExpressions [
	"Parse comma-separated expressions, possibly starred.
	Returns a single expression or a tuple if there's a comma."

	| first exprs startTok aTok |
	startTok := self peek.
	first := self parseStarExpression.
	((aTok := self peek) notNil and: [ aTok isOp: ',']) ifFalse: [^first].

	exprs := Array new.
	exprs add: first.
	[self matchOp: ','] whileTrue: [ 
		((aTok := self peek) notNil and: [ aTok isNewline not and: [ aTok isEndMarker not 
      and:[( aTok isOp: ')') not and: [( aTok isOp: ']') not and: [( aTok isOp: '}') not 
      and: [( aTok isOp: ':') not and: [( aTok isOp: ';') not and: [( aTok isOp: '=') not]]]]]]]]) ifTrue: [
			exprs add: self parseStarExpression.
		].
	].
	"A trailing comma after a single element is a 1-tuple, NOT the bare
	expression: ``x,'' is ``(x,)'' and ``arr, = f()'' unpacks a 1-tuple
	(arr := f()[0]).  We only reach here when a comma was consumed, so
	always build a TupleAst — collapsing size==1 to ``first'' would turn
	``arr, = f()'' into ``arr = f()'' (binding the whole result).  The
	``=''-stop in the guard above keeps ``x, = ...'' from trying to parse
	the ``='' as another tuple element."
	^TupleAst new
		elts: exprs;
		ctx: self loadCtx;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - star expressions' }
PythonParser >> parseStarTarget [
	"Parse: '*' primary | primary"

	| tok |
	tok := self peek.
	(tok notNil and: [tok isOp: '*']) ifTrue: [
		| value |
		self advance.
		value := self parsePrimary.
		^StarredAst new
			value: value;
			ctx: self loadCtx;
			from: tok to: self lastToken ; yourself
	].
	^self parsePrimary

]

{ #category : 'Grail-parsing - star expressions' }
PythonParser >> parseStarTargets [
	"Parse the targets of a ``for'', possibly starred, possibly as a tuple.
	Answer nil at the first that cannot be assigned to, with the cursor after
	it: CPython reads star_targets, which ends there, so ``for a(), *b c in
	d'' has read only the comma when it goes on to the error."

	| first targets startTok aTok |
	startTok := self peek.
	(first := self ___parseForTarget___) isNil ifTrue: [^ nil].
	((aTok := self peek) notNil and: [ aTok isOp: ',']) ifFalse: [^first].

	targets := Array new.
	targets add: first.
	[self matchOp: ','] whileTrue: [
		((aTok := self peek) notNil and: [( aTok isKeyword: 'in') not and: [ aTok isNewline not 
     and: [( aTok isOp: ':') not and: [( aTok isOp: ')') not]]]]) ifTrue: [
			| next |
			(next := self ___parseForTarget___) isNil ifTrue: [^ nil].
			targets add: next.
		].
	].
	^TupleAst new
		elts: targets;
		ctx: self loadCtx;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> parseStatement [
	"Parse a single statement. Returns an array of statements
	(simple_stmts can contain multiple ';'-separated statements)."

	| tok |
	tok := self peek.
	tok ifNil: [^Array new].

	"PEP 695: ``class C[T]'' and ``type A[T] = V'' are rewritten, in the token
	stream, into the scope function CPython's compiler builds -- see
	___rewriteTypeParamStatement___.  What follows then parses its ``def''."
	self ___rewriteTypeParamStatement___ ifTrue: [tok := self peek].

	"Compound statements"
	(tok isKeyword: 'if') ifTrue: [^self ___registerCompound___: self parseIf].
	(tok isKeyword: 'while') ifTrue: [^self ___registerCompound___: self parseWhile].
	(tok isKeyword: 'for') ifTrue: [^self ___registerCompound___: self parseFor].
	(tok isKeyword: 'def') ifTrue: [ | def |
		def := self parseFunctionDef.
		"For the statement after it, which binds what the function answers
		(GenericClassAst).  Only outside every def and class: a class made in one
		is new at each execution, and its statement needs nothing more."
		lastTypeParamScope := (classNesting = 0 and: [variableStack size <= 1
			and: [CallAst ___isTypeParamScope___: def]]) ifTrue: [def] ifFalse: [nil].
		^self ___registerCompound___: def].
	(tok isKeyword: 'class') ifTrue: [^self ___registerCompound___: self parseClassDef].
	(tok isKeyword: 'try') ifTrue: [^self ___registerCompound___: self parseTry].
	(tok isKeyword: 'with') ifTrue: [^self ___registerCompound___: self parseWith].
	(tok isKeyword: 'async') ifTrue: [^self ___registerCompound___: self parseAsync].
	(tok isOp: '@') ifTrue: [^self ___registerCompound___: self parseDecorated].

	"``match'' is a SOFT keyword (PEP 634): it is an ordinary identifier
	everywhere except at the head of a match statement, so ``match = 1'',
	``match(x)'' and ``match[i] = 2'' all have to keep working.  The
	tokenizer therefore hands it over as a NAME and the decision is made
	here, by lookahead -- see atMatchStatement."
	self atMatchStatement ifTrue: [^self ___registerCompound___: self parseMatch].

	"Simple statements -- a type alias among them (parseSimpleStatement).  One
	that ``match'' opens is still a match statement to CPython's error pass
	(___parseSimpleStatementsReadingMatchSubject___)."
	self ___mightOpenMatchStatement___ ifTrue: [^ self ___parseSimpleStatementsReadingMatchSubject___].
	^self parseSimpleStatements

]

{ #category : 'Grail-parsing - statements' }
PythonParser >> parseStatements [
	"Parse a sequence of statements until ENDMARKER or DEDENT."

	| stmts aTok|
	stmts := Array new.
	self skipNewlines.
	[self ___refuseStrayTypeCommentsBefore___: (aTok := self peek).
	 aTok notNil and: [aTok isEndMarker not and: [aTok type ~~ #DEDENT ]]] whileTrue: [
		stmts addAll: self parseStatement.
		self skipNewlines.
	].
	^stmts

]

{ #category : 'Grail-parsing - atoms' }
PythonParser >> parseStringLiteral [
	"Parse one or more adjacent string tokens (implicit concatenation).

	Collect the parts first, because a part may be a PyStrSurrogate -- a
	str the tokenizer could not build as a CharacterCollection because it
	holds a lone surrogate.  Streaming straight into a Unicode7 sent
	``addAll:'' to that object and died on ``do:''.  Adjacent-literal
	concatenation is how these appear in practice: CPython's own tests
	write them split across source lines."

	| startTok parts aTok |
	startTok := self peek.
	parts := OrderedCollection new.
	[(aTok := self peek) notNil and: [ aTok isString]] whileTrue: [
		parts add: self advance value.
	].
	^ConstantAst new
		value: (self ___joinStringParts___: parts);
		kind: (self ___stringKindOf___: startTok);
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - subscript' }
PythonParser >> parseSubscript [
	"Parse a subscript expression which may be a slice or a regular expression.
	Handles: expr, lower:upper, lower:upper:step, and tuples of slices.

	A TUPLE OF THEM STARTS AT ITS FIRST ELEMENT, as CPython's slices rule
	spans it: ``x[a, b]'' is a Tuple from column 2.  It was located from the
	token before the parse position once every element had been read, which is
	the LAST element, so ast.parse put it at column 5."

	| items first startTok |
	startTok := self peek.
	first := self parseSliceOrExpr.

	"Check for tuple of slices: a[1:2, 3]"
	(self matchOp: ',') ifTrue: [
		items := Array new.
		items add: first.
		((self atOp: ']') or: [self ___atComprehensionClause___]) ifFalse: [
			items add: self parseSliceOrExpr.
			[self matchOp: ','] whileTrue: [
				((self atOp: ']') or: [self ___atComprehensionClause___]) ifFalse: [
					items add: self parseSliceOrExpr.
				].
			].
		].
		^TupleAst new
			elts: items;
			ctx: self loadCtx;
			from: startTok to: self lastToken ; yourself
	].

	"``a[*b]'' is ``a[(*b,)]'' (PEP 646): a lone starred index is a one-element
	 tuple display.  Bare, it reached StarredAst's expression printer, which
	 answers a ``*-unpack in call sites'' TypeError -- so ``tuple[*Ts]'' failed."
	(first isKindOf: StarredAst) ifTrue: [
		^ TupleAst new
			elts: { first };
			ctx: self loadCtx;
			from: startTok to: self lastToken ; yourself].

	^first

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseSum [
	"Parse: term (('+' | '-') term)*"

	| left startTok aTok |
	startTok := self peek.
	left := self parseTerm.
	[(aTok := self peek) notNil and: [(aTok isOp: '+') or: [aTok isOp: '-']]] whileTrue: [
		| opTok opClass right |
		opTok := self advance.
		opClass := opTok value = '+' ifTrue: [AddAst] ifFalse: [SubAst].
		self ___rejectNotOperand___: true.
		right := self parseTerm.
		left := BinOpAst new
			left: left;
			op: opClass basicNew;
			right: right;
			from: startTok to: self lastToken ; yourself.
	].
	^left

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseTerm [
	"Parse: factor (('*' | '/' | '//' | '%' | '@') factor)*"

	| left startTok aTok |
	startTok := self peek.
	left := self parseFactor.
	[(aTok := self peek) notNil and: [(aTok isOp: '*') or: [(aTok isOp: '/') or: [(aTok isOp: '//') 
     or: [(aTok isOp: '%') or: [aTok isOp: '@']]]]]] whileTrue: [
		| opTok opClass right |
		opTok := self advance.
		opClass := self operatorClassFor: opTok value.
		self ___rejectNotOperand___: true.
		right := self parseFactor.
		(opTok isOp: '@') ifTrue: [self ___requireVersion___: 5 for: 'The ''@'' operator is'].
		left := BinOpAst new
			left: left;
			op: opClass basicNew;
			right: right;
			from: startTok to: self lastToken ; yourself.
	].
	^left

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> parseTernary [
	"Parse: expr ['if' condition 'else' expr]

	Where each expression starts is kept while it is parsed, and its head
	disjunction's tokens once parsed, for CPython's missing-comma error
	(___signalMissingCommaBefore___:).  Where the string rule's reading is
	replayed, each start is noted as well (___startsReadFrom___:sideBySide:)."

	openExpressions addLast: position.
	expressionStarts isNil ifFalse: [expressionStarts add: position].
	^ [self ___parseTernary___] ensure: [openExpressions removeLast]

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseTry [
	"Parse: try: body [except [type [as name]]: body]+ [else: body] [finally: body]"

	| tok body handlers orelse finalbody |
	tok := self advance. "consume 'try'"
	self ___expectColon___: '''try'' statement' header: tok forced: true.
	body := self parseBlock.
	"CPython's invalid_try_stmt: a try with neither handler is refused, at
	the end of its body's last line."
	((self atKeywordSkippingNewlines: 'except') or: [self atKeywordSkippingNewlines: 'finally'])
		ifFalse: [^ self ___signalTryWithoutHandler___].
	handlers := Array new.
	orelse := Array new.
	finalbody := Array new.

	"Parse except clauses"
	[self atKeywordSkippingNewlines: 'except'] whileTrue: [
		| exceptTok excType excName exceptBody aTok isStarClause starTok bareTypes |
		exceptTok := self advance. "consume 'except'"
		"PEP 654 ``except*''.  Consumed HERE, before the type expression:
		left in place it parsed as a STARRED EXPRESSION -- ``except (*T)''
		-- and surfaced at runtime as ``*-unpack in call sites is not yet
		supported'', an error naming neither except nor exception groups."
		starTok := self peek.
		isStarClause := self matchOp: '*'.
		"CPython refuses mixing the two forms in one try, at the clause that
		mixes them: ``except*'' after ``except'' over both tokens, ``except''
		after ``except*'' at the keyword.  And an ``except*'' must name a type."
		(handlers notEmpty and: [handlers first isStar ~~ isStarClause]) ifTrue: [
			^ isStarClause
				ifTrue: [self ___syntaxError___:
					'cannot have both ''except'' and ''except*'' on the same ''try'''
					from: exceptTok to: starTok]
				ifFalse: [self ___syntaxError___:
					'cannot have both ''except'' and ''except*'' on the same ''try'''
					at: exceptTok]].
		(isStarClause and: [self peek notNil and: [(self atOp: ':') or: [self peek type == #NEWLINE]]])
			ifTrue: [^ self ___syntaxErrorAtLastToken___: 'expected one or more exception types' at: self peek].
		excType := nil.
		excName := nil.
		bareTypes := false.
		"``except'' alone on its line is missing its colon (invalid_except_stmt)."
		(self peek notNil and: [self peek type == #NEWLINE]) ifTrue: [
			^ self ___syntaxErrorAtLastToken___: 'expected '':''' at: self peek].
		((aTok := self peek) notNil and: [(aTok isOp: ':') not]) ifTrue: [
			excType := self parseExpression.
			"PEP 758 (3.14): the types may be listed without parentheses when
			there is no ``as''.  With one, CPython asks for the parentheses,
			from the first type to the name."
			(self atOp: ',') ifTrue: [
				| types |
				types := OrderedCollection with: excType.
				[self matchOp: ','] whileTrue: [types add: self parseExpression].
				(self atKeyword: 'as') ifTrue: [
					self advance.
					^ self ___syntaxError___:
						'multiple exception types must be parenthesized when using ''as'''
						from: excType to: self peek].
				bareTypes := true.
				excType := TupleAst new
					elts: types asArray;
					ctx: self loadCtx;
					from: excType to: self lastToken ; yourself].
			(self matchKeyword: 'as') ifTrue: [
				"Only a NAME may follow, and only if the header ends there.
				Anything else that parses as an expression up to the colon is
				CPython's ``cannot use except statement with attribute'' (or
				subscript, tuple, literal ...), at it; the token was taken as
				the name whatever it was, and ``except E as 1:'' reached the
				code generator."
				(self peekType == #NAME and: [position + 1 <= tokens size
					and: [((tokens at: position + 1) isOp: ':')
						or: [(tokens at: position + 1) type == #NEWLINE]]]) ifFalse: [
						| targetTok target |
						targetTok := self peek.
						"CPython's invalid_except_stmt, in its second pass: a bare
						``not'' read here does not move the generic error, so
						``except E as b not:'' stays at the ``not''."
						target := self ___secondPass___: [
							[self parseExpression] on: SyntaxError do: [:ex |
								ex return: nil]].
						(target notNil and: [self atOp: ':']) ifTrue: [
							^ self ___syntaxError___: 'cannot use '
									, (isStarClause ifTrue: ['except*'] ifFalse: ['except'])
									, ' statement with ' , (self ___exprName___: target)
								node: target].
						^ self ___invalidSyntaxAt___: (target isNil
							ifTrue: [targetTok]
							ifFalse: [self peek])].
				excName := self advance value asSymbol.
				"``except E as _'' must track the parse-time rename of ``_''
				that NameAst and the import-alias sites (parseFromImportName,
				parseDottedAsName) already apply: a BARE ``_'' is not an
				identifier in GemStone Smalltalk at all -- it lexes as the
				legacy assignment operator (``x _ 5'' assigns) -- so emitting
				it as a method temp produced ``| ___curPos___ _ e |'' and the
				whole function failed to compile.  Underscores WITHIN an
				identifier are fine, which is what makes ___unused___ legal."
				excName == #'_' ifTrue: [excName := self underscoreBindName].
				excName := self ___mangle___: excName.
				"Bind the except name into the enclosing scope (module body
				or function), so a module-level ``except X as e'' records e
				as a module variable rather than an undeclared name."
				self declareWrite: excName.
			].
		].
		self ___expectColon___: (isStarClause
				ifTrue: ['''except*'' statement'] ifFalse: ['''except'' statement'])
			header: exceptTok forced: false.
		exceptBody := self parseBlock.
		bareTypes ifTrue: [
			self ___requireVersion___: 14 for: 'except expressions without parentheses are'].
		handlers add: (ExceptHandlerAst new
			type: excType;
			name: excName;
			isStar: isStarClause;
			body: (self wrapSuite: exceptBody);
			from: exceptTok to: self lastSpanToken ; yourself).
		"CPython rejects mixing the two forms in one try, and so must we:
		the emitted shapes are different, so a mixed try has no meaning to
		fall back on."

	].

	"Parse else clause"
	((self atKeywordSkippingNewlines: 'else') and: [self matchKeyword: 'else']) ifTrue: [
		self ___expectColon___: '''else'' statement' header: self lastToken forced: true.
		orelse := self parseBlock.
	].

	"Parse finally clause"
	((self atKeywordSkippingNewlines: 'finally') and: [self matchKeyword: 'finally']) ifTrue: [
		self ___expectColon___: '''finally'' statement' header: self lastToken forced: true.
		finalbody := self parseBlock.
		"Flag the enclosing scope as return-blocking — the finally
		cleanup is emitted AFTER the try body, the same pattern that
		makes ``^''-style returns produce dead code."
		self markScopeReturnBlocking.
	].

	(handlers notEmpty and: [handlers first isStar]) ifTrue: [
		self ___requireVersion___: 11 for: 'Exception groups are'].
	^TryAst new
		body: (self wrapSuite: body);
		handlers: handlers;
		orelse: (self wrapSuite: orelse);
		finalbody: (self wrapSuite: finalbody);
		from: tok to: self lastSpanToken ; yourself

]

{ #category : 'Grail-parsing - type alias' }
PythonParser >> parseTypeAlias [
	"Parse: type NAME '=' expression

	The PARAMETERISED form ``type X[T] = list[T]'' does not come here: its
	tokens are rewritten into a scope function first
	(___rewriteTypeParamStatement___, ___parseSimpleStatementHere___).  One the
	rewrite declines, its ``['' never closed, is REFUSED rather than quietly
	given no type parameters."

	| tok target valueExpr nameNode aliasValue |
	tok := self advance.  "consume the soft keyword 'type'"
	target := self expectType: #NAME.
	"The rewrite took every list that is closed, so this one is an error: its
	own, ``type A[T;'', or the bracket's."
	(self atOp: '[') ifTrue: [
		self ___typeParamsAt___: position.
		^ self ___syntaxError___: 'invalid syntax' at: self peek].
	self expect: #OP value: '='.
	valueExpr := self parseExpression.
	self ___requireVersion___: 12 for: 'Type statement is'.
	nameNode := self ___typeAliasTarget___: target.
	aliasValue := TypeAliasValueAst new
		aliasName: target value asString;
		value: valueExpr;
		from: tok to: self lastToken ; yourself.
	^TypeAliasAst new
		name: nameNode;
		value: valueExpr;
		assign: (AssignAst new
			targets: (Array with: nameNode);
			value: aliasValue;
			from: tok to: self lastToken ; yourself);
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseWhile [
	"Parse: while test: body [else: body]"

	| tok test body orelse |
	tok := self advance. "consume 'while'"
	"The condition is a namedexpr_test: ``while (n := f()) > 0'' is the
	point of PEP 572, and the unparenthesised ``while n := f()'' is legal
	too."
	test := self ___withWalrus___: true do: [self parseExpression].
	self ___checkStrayEquals___: test.
	self ___expectColon___: '''while'' statement' header: tok forced: false.
	body := self parseBlock.
	orelse := Array new.
	"SkippingNewlines -- see parseIf.  A single-line suite leaves its trailing
	NEWLINE unconsumed, so ``for i in x: pass'' followed by ``else:'' never
	matched here."
	((self atKeywordSkippingNewlines: 'else') and: [self matchKeyword: 'else']) ifTrue: [
		self ___expectColon___: '''else'' statement' header: self lastToken forced: true.
		orelse := self parseBlock.
	].
	^WhileAst new
		test: test;
		body: (self wrapSuite: body);
		orelse: (self wrapSuite: orelse);
		from: tok to: self lastSpanToken ; yourself

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseWith [
	"Parse: with expr [as target], ...: body -- also handles the PEP 617
	parenthesized form: with (expr [as target], ...): body."

	| tok items body typeComment parenthesized start |
	tok := self advance. "consume 'with'"
	"Flag the enclosing scope as ``return-blocking'' — WithAst's
	codegen emits the context manager's __exit__ call AFTER the
	body, which is the post-body cleanup that ``^''-style returns
	can't coexist with.  FunctionDefAst reads this off the body's
	BlockAst to choose PythonReturn-exception return codegen."
	self markScopeReturnBlocking.
	parenthesized := self atOp: '('.
	start := position.
	items := parenthesized ifTrue: [self tryParseParenthesizedWithItems] ifFalse: [nil].
	items isNil
		ifTrue: [
			"Where a parenthesized list was tried first and did not parse, its
			error may be the one CPython reports (#3220)."
			[items := self ___parsePlainWithItems___.
			self ___expectColon___: '''with'' statement' header: tok forced: false]
				on: SyntaxError do: [:ex |
					(parenthesized and: [self ___parenthesizedWithItemsWinFrom___: start over: ex])
						ifFalse: [ex pass].
					self ___signalParenthesizedWithItemsErrorFrom___: start]]
		ifFalse: [self ___expectColon___: '''with'' statement' header: tok forced: false].
	typeComment := self ___claimHeaderTypeComment___.
	body := self parseBlock.
	^WithAst new
		items: items;
		body: (self wrapSuite: body);
		type_comment: typeComment;
		from: tok to: self lastSpanToken ; yourself

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> parseWithItem [
	"Parse: expr ['as' target]"

	| expr optVars startTok |
	startTok := self peek.
	expr := self parseExpression.
	optVars := nil.
	(self matchKeyword: 'as') ifTrue: [optVars := self ___parseWithTarget___].
	^WithItemAst new
		context_expr: expr;
		optional_vars: optVars;
		from: startTok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - yield' }
PythonParser >> parseYieldExpression [
	"Parse: yield [from expr] | yield [expr_list]"

	| tok value aTok |
	tok := self advance. "consume 'yield'"
	"Both operands take no walrus: ``'yield' 'from' expression'' and
	``'yield' [star_expressions]'' (#3454)."
	(self matchKeyword: 'from') ifTrue: [
		value := self ___withWalrus___: false do: [self parseExpression].
		^YieldFromAst new
			value: value;
			from: tok to: self lastToken ; yourself
	].
	value := nil.
	((aTok := self peek) notNil and: [aTok isNewline not and: [aTok isEndMarker not and: [(aTok isOp:')') not 
        and: [(aTok isOp: ']') not and: [(aTok isOp: '=') not and: [(aTok isOp: ';') not]]]]]]) ifTrue: [
		value := self ___withWalrus___: false do: [self parseStarExpressions].
	].
	^YieldAst new
		value: value;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-parsing - simple statements' }
PythonParser >> parseYieldStatement [
	"Parse yield as a statement (wraps in ExprAst)."

	| tok expr |
	tok := self peek.
	expr := self parseYieldExpression.
	(self atOp: '=') ifTrue: [
		^ self ___syntaxError___: 'assignment to yield expression not possible' node: expr].
	^ExprAst new
		value: expr;
		from: tok to: self lastToken ; yourself

]

{ #category : 'Grail-token access' }
PythonParser >> peek [
	"Return the current token without consuming it."

	unclosedBrackets == nil ifFalse: [self ___noteRead___].
	position > tokens size ifTrue: [^nil].
	^tokens at: position

]

{ #category : 'Grail-parsing - expressions' }
PythonParser >> peekComparisonOp [
	"Return a comparison operator class if one is at the current position, else nil."

	| tok |
	tok := self peek.
	tok ifNil: [^nil].
	(tok isOp: '==') ifTrue: [^EqAst].
	(tok isOp: '!=') ifTrue: [^NotEqAst].
	(tok isOp: '<') ifTrue: [^LtAst].
	(tok isOp: '<=') ifTrue: [^LtEAst].
	(tok isOp: '>') ifTrue: [^GtAst].
	(tok isOp: '>=') ifTrue: [^GtEAst].
	(tok isKeyword: 'in') ifTrue: [^InAst].
	(tok isKeyword: 'is') ifTrue: [
		"Check for 'is not'"
		| next |
		next := position + 1 <= tokens size ifTrue: [tokens at: position + 1] ifFalse: [nil].
		(next notNil and: [next isKeyword: 'not']) ifTrue: [^IsNotAst].
		^IsAst
	].
	(tok isKeyword: 'not') ifTrue: [
		"Check for 'not in'.  A bare ``not'' ends the comparison here, but
		CPython's notin_bitwise_or has read the token after it, looking for
		the ``in'', so its generic error lands on that token: noted for
		___tokenReadPast___: (#3213).  It counts as read: ``(b c not'' ends
		in an open bracket."
		| next |
		next := position + 1 <= tokens size ifTrue: [tokens at: position + 1] ifFalse: [nil].
		(next notNil and: [next isKeyword: 'in']) ifTrue: [^NotInAst].
		bareNotIndex := position.
		tokens == sourceTokens ifTrue: [
			furthestRead := furthestRead max: (position + 1 min: tokens size)].
		^nil
	].
	^nil

]

{ #category : 'Grail-token access' }
PythonParser >> peekType [
	"Return the type of the current token."

	| tok |
	tok := self peek.
	tok ifNil: [^nil].
	^tok type

]

{ #category : 'Grail-token access' }
PythonParser >> peekValue [
	"Return the value of the current token."

	| tok |
	tok := self peek.
	tok ifNil: [^nil].
	^tok value

]

{ #category : 'Grail-Scope' }
PythonParser >> popScope [
	"Pop the current variable, write, and return-blocking scopes in
	lockstep and return them as a 3-element Array
	{variables. writes. hasReturnBlocking.}.  Callers that only care
	about the variable set can ``first'' the result; callers that
	build a BlockAst pass all three onto the node so codegen can
	read body writes and the return-blocking flag directly.

	The parallel nonlocal-names scope is popped at the same time;
	its names are removed from the returned variable and write sets
	so the enclosing FunctionDefAst codegen doesn't declare them as
	Smalltalk temps for this block — letting writes propagate to
	the outer scope's closure-captured location instead of binding
	a fresh shadow."

	| vars writes blocking nonlocals globals reads childFree cells |
	vars := variableStack removeLast.
	writes := writeStack removeLast.
	blocking := blockingStack removeLast.
	nonlocals := nonlocalStack removeLast.
	globals := globalStack removeLast.
	reads := readStack removeLast.
	"Back to the enclosing scope's spelling of ``_'' (pushScope).  The module
	scope is opened without pushScope, so there is nothing to restore when it
	closes."
	underscoreScopeStack isEmpty ifFalse: [
		underscoreCurrentName := underscoreScopeStack removeLast].
	childFree := childFreeStack removeLast.
	nonlocals do: [:n |
		"...with ONE exception: ``__class__''.

		Every other nonlocal has an enclosing binding to propagate to, because
		a nonlocal without one is a SyntaxError in CPython.  ``__class__'' is
		the name the language exempts: a class body provides it to its methods
		as an implicit closure cell.  Nothing on the Smalltalk side declares
		it, so stripping it leaves the assignment with an undeclared target --
		which does not compile, so the whole method is replaced by a raising
		stub (Class.gs's CompileError fallback) and every call reports a
		codegen gap.  test_super's TestSuper.tearDown is exactly that --

		    def tearDown(self):
		        nonlocal __class__
		        __class__ = TestSuper

		-- and because tearDown runs after EVERY test in the class, the stub
		turned one uncompilable method into an error on nine of them.

		Keeping the name local declares the Smalltalk temp, so the method
		compiles and the assignment is readable within it.  Grail resolves
		``__class__'' lexically rather than through a rebindable cell (see
		CallAst's zero-arg ``super()'' codegen), so the write does not
		propagate to the class's other methods as CPython's would -- which
		also means the damage that this tearDown exists to repair cannot
		happen here.

		Testing the NAME rather than ``does any enclosing scope bind it'' is
		deliberate: the scopes are built as the parse walks, so at popScope
		time an enclosing binding that appears LATER in the source has not
		been recorded yet.  ``nonlocal ret'' in a function defined above
		``ret = None'' is legal Python and common --

		    def gen():
		        nonlocal ret
		        ret = yield from MyIter()
		    ret = None

		-- and a binding test would wrongly keep ``ret'' local there, leaving
		the outer name unwritten (test_yield_from) or unbound
		(functools' lru_cache counters, an UnboundLocalError).  The name test
		has no such ordering hazard."
		n == #'__class__' ifFalse: [
			vars remove: n ifAbsent: [].
			writes remove: n ifAbsent: []].
	].
	"``global x'' names are likewise stripped from this scope's local
	sets so an inner ``x = expr'' doesn't declare a fresh Smalltalk
	temp.  parseGlobal additionally registered each name in the module
	scope (variableStack first), so NameAst codegen resolves it through
	the module instance's dynamicInstVarAt: storage instead.

	NOT IN THE MODULE SCOPE ITSELF, the last one popped: its names are globals
	with or without the declaration, and an exec()'s scope gets a slot for each
	name left here (ModuleAst >> ensureModuleScope:).  Without one, ``global h''
	and then ``def h(): ...'' did not compile (#3793)."
	variableStack isEmpty ifFalse: [
		globals do: [:n |
			vars remove: n ifAbsent: [].
			writes remove: n ifAbsent: []]].
	"The globals set itself is returned so scope builders can record it
	on the BlockAst (globalNames) -- codegen needs per-scope global
	declarations to route reads/stores of those names to the module
	even past enclosing-function shadows."

	"FREE-NAME PROPAGATION.  Every name this scope MENTIONS but does not
	BIND is a candidate free variable of the enclosing scope too -- Python's
	rule is that a name referenced by a nested function is free in every
	scope between the reference and the binding, which is why the cell has
	to be threaded through the intermediate function at all.  Propagating
	on the way out gives each scope the transitive read set with one pass
	and no separate symtable walk.
	Consumed by CallAst >> printFunctionLocalsSnapshotOn:, which intersects
	it with the enclosing function scopes' bound names to decide which free
	variables ``locals()'' must report (CPython includes them; Grail listed
	only the scope's own locals)."
	readStack isEmpty ifFalse: [
		reads do: [:n |
			(vars includes: n) ifFalse: [readStack last add: n]]].
	"CELL VARIABLES: the names this scope binds that a scope nested directly in
	it reads as free -- CPython's co_cellvars, a cell because the nested
	function has to share the binding, not copy it.  Each scope hands its
	parent its FREE names (what it mentions, nested scopes included, minus what
	it binds or declares global), so a name read only by a deeper scope arrives
	here through the scope between, exactly where it is free.  A nonlocal or
	global name of this scope's was stripped from vars above, so it is free
	here, not a cell.  The parser opens no scope for a comprehension, so a
	generator expression is not a nested scope here, as it is in CPython."
	cells := childFree select: [:n | vars includes: n].
	childFreeStack isEmpty ifFalse: [
		reads do: [:n |
			((vars includes: n) or: [globals includes: n])
				ifFalse: [childFreeStack last add: n]]].
	"The nonlocal set is returned too, for the same reason the globals set is:
	stripping the names from this scope's locals is not enough on its own,
	because codegen has to be able to tell a ``nonlocal'' name APART from a
	name that was simply never bound here.  A class body is where the
	difference shows -- ClassDefAst must emit ``nonlocal x; x += 1'' as a write
	to the enclosing binding rather than treating it as a class attribute or,
	as it did before, dropping the statement entirely."
	"Brace array, not ``Array with:...'': the with: family stops at five
	arguments, and this scope tuple now carries seven."
	^ { vars. writes. blocking. globals. reads. nonlocals. cells }

]

{ #category : 'Grail-node construction' }
PythonParser >> pushScope [
	"Push a new variable scope (and the parallel write,
	return-blocking, and nonlocal-name scopes)."

	variableStack add: IdentitySet new.
	writeStack add: IdentitySet new.
	blockingStack add: false.
	nonlocalStack add: IdentitySet new.
	globalStack add: IdentitySet new.
	readStack add: IdentitySet new.
	childFreeStack add: IdentitySet new.
	"What ``_'' is spelled as where this scope opens, restored when it closes:
	a ``def _'' inside it renames ``_'' for this scope only (underscoreDefName)."
	underscoreScopeStack addLast: underscoreCurrentName.

]

{ #category : 'Grail-node construction' }
PythonParser >> setDelCtx: anExpr [
	"Change an expression's context to Del.

	A BARE-NAME target (``del x'', as opposed to ``del obj.attr'' or
	``del d[k]'') is registered as a write of the current scope.  ``del''
	is a binding-affecting operation on x -- Python lists a del target as
	bound in the block for exactly this reason -- and two things downstream
	depend on it:

	  * FunctionDefAst >> paramNeedsTemp:assigned:instVars: consults
	    ``writes'' to decide whether a parameter needs a transport temp.
	    Without this, ``def f(a): del a'' emitted ``a := nil'' against the
	    Smalltalk METHOD ARGUMENT, which is not assignable -- CompileError
	    1029, ``expected an assignable variable'', failing the whole module
	    build.  Registering the del gives the parameter a temp, exactly as
	    a rebinding ``a = ...'' already does.
	  * The name needs a Smalltalk temp declaration for the ``x := nil''
	    that DeleteAst emits for a function-local del.

	The unbound-local guard analysis does NOT read this set -- being in
	``writes'' cannot distinguish a del from an ordinary rebind, and a
	rebound parameter stays bound.  It walks for DeleteAst nodes instead;
	see FunctionDefAst >> deletedNamesInSubtree."

	| varNames index |
	(anExpr isKindOf: NameAst) ifTrue: [
		self declareWrite: anExpr id asSymbol].
	varNames := anExpr class allInstVarNames.
	index := varNames indexOf: #ctx.
	index > 0 ifTrue: [anExpr instVarAt: index put: self delCtx].
	"``del (a, [b, c])'' deletes every element, so each is a Del target in
	its own right -- CPython's tree marks them Del too."
	((anExpr isKindOf: TupleAst) or: [anExpr isKindOf: ListAst]) ifTrue: [
		anExpr elts do: [:each | self setDelCtx: each]].
	^anExpr

]

{ #category : 'Grail-node construction' }
PythonParser >> setStoreCtx: anExpr [
	"Change an expression's context to Store (for assignment targets).
	Also registers variable names with the current scope."

	| varNames index illegal |
	"Reject a target that can never be assigned to (a comprehension /
	generator expression) with CPython's ``cannot assign'' SyntaxError.  Applies
	to every store context -- assignment, for-target, with-as -- since none of
	them permit a comprehension target.  The env-0 parser can set only
	messageText; builtins>>_compile: re-raises with that text through the env-1
	___signal___: so the Python str(e) carries it (test_illegal_assignment's
	assertRaisesRegex)."
	illegal := self ___invalidTarget___: anExpr kind: #star.
	illegal ifNotNil: [
		^ self ___syntaxError___: 'cannot assign to ' , (self ___exprName___: illegal)
			node: illegal].
	varNames := anExpr class allInstVarNames.
	index := varNames indexOf: #ctx.
	index > 0 ifTrue: [anExpr instVarAt: index put: self storeCtx].
	"Register variable name as a write — this NameAst is in store
	context (assignment target, for-loop target, augmented-assign
	target, walrus, except-as, with-as, ...)."
	(anExpr isKindOf: NameAst) ifTrue: [
		self declareWrite: anExpr id.
	].
	"Recurse into tuples and lists (use instVarAt for elts)"
	((anExpr isKindOf: TupleAst) or: [anExpr isKindOf: ListAst]) ifTrue: [
		| eltsIndex |
		eltsIndex := varNames indexOf: #elts.
		eltsIndex > 0 ifTrue: [
			(anExpr instVarAt: eltsIndex) do: [:each | self setStoreCtx: each].
		].
	].
	(anExpr isKindOf: StarredAst) ifTrue: [
		| valueIndex |
		valueIndex := varNames indexOf: #value.
		valueIndex > 0 ifTrue: [
			self setStoreCtx: (anExpr instVarAt: valueIndex).
		].
	].
	^anExpr

]

{ #category : 'Grail-token access' }
PythonParser >> skipNewlines [
	"Skip any NEWLINE and NL tokens."
  | aTok |
	[(aTok := self peek) notNil and: [ aTok isNewline]] whileTrue: [
		self advance.
	].

]

{ #category : 'Grail-token access' }
PythonParser >> skipTypeParams [
	"PEP 695 type-parameter list after a def/class name --
	``def f[T](...)'' / ``class C[T: bound]:'' / ``def g[*Ts, **P]()''.
	Consumes the balanced bracket group and ANSWERS the parameter names.

	It used to discard them, reasoning that ``the parameter names only appear in
	annotations, which Grail never evaluates''.  Annotations are evaluated now
	(PEP 649), and the names are observable in their own right:
	``f.__type_params__'' is one of functools.WRAPPER_ASSIGNMENTS, and
	test_functools unpacks it (``T, = f.__type_params__'').

	Only the NAME of each parameter is kept, with its KIND as a prefix: ``*Ts''
	for a TypeVarTuple, ``**P'' for a ParamSpec, a bare name for a TypeVar.  The
	kind decides which typing class __type_params__ builds, and it is visible:
	``tuple[*Ts]'' iterates a TypeVarTuple, ``Callable[P, str]'' needs a
	ParamSpec.  A bound or constraint (``[T: int]'', ``[T: (int, str)]'') is
	consumed and dropped -- Grail models a type parameter as an opaque
	placeholder, so its constraints have nothing to act on.  A consumer that
	wants the bare name strips the stars (ExecBlock >> ___pyTypeVarNamed___:)."

	| lb names |
	names := OrderedCollection new.
	(self atOp: '[') ifFalse: [^ names asArray].
	lb := position.
	(self ___typeParamsAt___: lb) do: [:p |
		names add: (#('' '*' '**') at: (p at: 1) + 1) , (p at: 2).
		((p at: 3) ifNil: [p at: 4]) ifNotNil: [:range |
			self ___recordTypeParamBound___: (range collect: [:k | tokens at: k]) in: names]].
	position := (self ___indexOfClose___: lb) + 1.
	^ names asArray

]

{ #category : 'Grail-initialization' }
PythonParser >> source: aString [
	"Universal newlines, as the tokenizer reads them: its tokens' positions
	count the translated text, so the errors located with them have to be
	located in it too.  Kept raw, every error after a CRLF was one column early
	per CR before it -- ``x=1\r\ny=1 +'' at column 5 -- and after a lone CR on
	the wrong line."

	| tokenizer |
	source := PythonTokenizer translateNewlines: aString.
	tokenizer := self ___newTokenizer___.
	"An error the TOKENIZER raises comes after any TabError it noted, which is
	on an earlier line, so CPython's lexer would have stopped at the TabError.
	The top-level parse goes through the tokens before either, for an error of
	its own may come first (___tokenizerErrorPrecedes___:)."
	tokenizerError := nil.
	tokens := [tokenizer tokenize]
		on: SyntaxError
		do: [:ex |
			tabErrorPosition := tokenizer tabErrorPosition.
			defersUnclosedBracket == true
				ifTrue: [
					tabErrorPosition isNil ifTrue: [
						tokenizerError := tokenizer stoppedQuietly
							ifTrue: [#stopped]
							ifFalse: [#raised]].
					ex return: tokenizer tokensBeforeError].
			((ex isKindOf: TabError) not and: [tabErrorPosition notNil])
				ifTrue: [self ___signalPendingTabError___].
			ex pass].
	unclosedBrackets := tokenizerError == #stopped
		ifTrue: [tokenizer openBrackets]
		ifFalse: [tokenizer unclosedBrackets].
	sourceTokens := tokens.
	tabErrorPosition := tokenizer tabErrorPosition.
	typeComments := tokenizer typeComments.
	(typeComments notNil and: [typeComments isEmpty]) ifTrue: [typeComments := nil].
	typeIgnores := tokenizer typeIgnores.
	self ___startParse___

]

{ #category : 'Grail-node construction' }
PythonParser >> storeCtx [

	^StoreAst basicNew

]

{ #category : 'Grail-parsing - compound statements' }
PythonParser >> tryParseParenthesizedWithItems [
	"Tentatively parse the PEP 617 parenthesized with-items list --
	'(' with_item (',' with_item)* ','? ')' -- called only when the
	next token is '('.  On success returns the parsed Array of
	WithItemAst; on failure restores the token position and returns
	nil so the caller falls back to treating the parenthesized group
	as an ordinary single with-item's context expression (a grouped
	expression, tuple, or generator expression -- e.g. ``with (a + b):''
	or ``with (x for x in y):'').  This mirrors CPython's PEG grammar,
	which tries the parenthesized-items alternative first and backtracks
	to the plain form on failure -- and matches CPython's (surprising)
	behavior that ``with (a, b):'' means two context managers, not one
	tuple (verified against CPython 3.14's own ast.parse).  When the plain
	form fails too, parseWith asks whether this list's error is the one to
	report (___parenthesizedWithItemsWinFrom___:over:)."

	| saved items ok |
	saved := position.
	ok := true.
	items := [self ___parseParenthesizedWithItems___]
		on: SyntaxError do: [:e | ok := false. e return: nil].
	"CPython's invalid_with_stmt: the items parsed and the line ENDS where the
	colon should be -- ``with (a as b)'' over its body.  Falling back would
	read the group as an expression and stop at the ``as'', plain invalid
	syntax."
	(ok and: [self peek notNil and: [self peek type == #NEWLINE]]) ifTrue: [
		^ self ___syntaxErrorAtLastToken___: 'expected '':''' at: self peek].
	(ok and: [self atOp: ':']) ifFalse: [position := saved. ^ nil].
	^ items

]

{ #category : 'Grail-parsing - names' }
PythonParser >> underscoreBindName [
	"The name an ``import ... as _'' or ``except ... as _'' binds: the spelling
	this scope declared ``global'' or ``nonlocal'', when it declared one, and
	the base ``___unused___'' otherwise (declareWrite: then makes it the name
	a read of ``_'' takes)."

	^ self ___underscoreDeclaredSpelling___ ifNil: [#'___unused___']

]

{ #category : 'Grail-parsing - names' }
PythonParser >> underscoreDefName [
	"The name to compile a ``def _'' / ``class _'' under.

	``_'' is not a valid Smalltalk identifier (it is GemStone's legacy
	assignment token), so every ``_'' is renamed at parse time.  Renaming them
	all to one name silently DISCARDED every ``def _'' but the last: they
	compile to a single selector, so the second definition overwrote the
	first.  Nothing complained, and the lost method simply never ran.

	That is the shape of the standard singledispatch idiom, where each
	registered implementation is spelled ``_'':

	    @t.register(int)
	    def _(self, arg): ...
	    @t.register(str)
	    def _(self, arg): ...

	-- two distinct functions, and with the class-body decorator now applying,
	collapsing them would register BOTH types against whichever body survived.
	So each definition gets its own name.  The first keeps the historical
	``___unused___'' so the common single-def case compiles exactly as before.

	The counter runs over the whole parse rather than per scope: names only
	need to be unique where they collide, and a single counter cannot produce
	a collision anywhere.  The name a READ then takes is per scope, though
	(pushScope, popScope): a ``def _'' inside a function renamed ``_'' for
	everything parsed after it, so the module's own ``_'' read as a name
	nothing had bound.

	Under ``global _'' or ``nonlocal _'' the def binds the declared name, so
	it takes that spelling and no new one: a new one was a local of the
	function, and the module's ``_'' was never rebound."

	self ___underscoreDeclaredSpelling___ ifNotNil: [:declared |
		^ underscoreCurrentName := declared].
	underscoreDefCount := (underscoreDefCount ifNil: [0]) + 1.
	underscoreCurrentName := underscoreDefCount = 1
		ifTrue: [#'___unused___']
		ifFalse: [('___unused' , underscoreDefCount printString , '___') asSymbol].
	^ underscoreCurrentName

]

{ #category : 'Grail-parsing - names' }
PythonParser >> underscoreReadName [
	"What a READ of ``_'' resolves to: the most recent binding of the name,
	which is a numbered def when the last thing to bind ``_'' was a def and
	the base name otherwise (declareWrite: resets it)."

	^ underscoreCurrentName ifNil: [#'___unused___']

]

{ #category : 'Grail-parsing - helpers' }
PythonParser >> wrapSuite: statementsArray [
	"Wrap an array of statements into a SuiteAst."

	^SuiteAst new
		body: statementsArray;
		yourself .

]
