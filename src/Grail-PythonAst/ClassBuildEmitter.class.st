"The interface ClassDefAst writes a class statement's BUILD through: the
run-time code that mints the class, compiles its methods and tables, runs the
body's statements, the metaclass and the decorators, and binds the name
(ClassDefAst >> printSmalltalkRuntimeWith:).

ONE EMITTER, TWO OUTPUTS.  The class build is the bulk of every module body's
generated code -- 94-98% of the module-body text compiled (P0.2's census) --
and a second, hand-written IR copy of a text emitter drifts from the text it
copies.  So the emitter is written once, against this protocol, and the output
is the backend's business: ClassBuildTextEmitter writes the Smalltalk source
the class build has always been, byte for byte; an IR backend builds the same
code as GsCompilerIRNode trees through PyMethodIRBuilder.

EVERY OPERATION IS A SMALLTALK CONSTRUCT, evaluated IN SOURCE ORDER.
Sub-expressions are zero-argument blocks the backend evaluates where the
construct puts them (receiver, then each argument), so a text backend can
stream -- which it must: a child AST node's emitter writes straight onto the
stream and records position-map entries against stream offsets, so nothing can
be built out of order and spliced in.  An IR backend evaluates the same blocks
and uses what each answers as the node.

Some operations exist only because the text has more than one spelling of one
construct: ``openValueBlock:'' and ``openValueBlockLine:'' are the same real
block with temps sent ``@env0:value''; ``braceArray:'' and
``compactBraceArray:'' the same ``{ }''; ``symbolArray:'', ``quotedSymbolArray:''
and the string arrays are each a literal Array.  An IR backend implements each
pair once.  The layout-only operations (``newline'', ``space'') are no-ops for
it.  None of that is normalised away here, because the text backend's contract
is that the generated text does not change.

OPEN / CLOSE PAIRS (``openValueBlock:'' / ``closeValueBlock'',
``openIfTrue:'' / ``closeIfTrue'') bracket constructs whose body is hundreds of
lines of the emitter apart -- the block the class is built in, the canonical
guard -- so they are a stack rather than a block argument.  Both backends keep
the stack and refuse a close that does not match the open; ``depth'' and
``assertDepth:'' let an emit check that it closed what it opened.

ONE ESCAPE.  ``expressionNode:'' / ``parenthesizedNode:'' / ``statementNode:''
embed a CHILD AST node, which has its own text and IR emitters.  Nothing else
hands the text stream out: every helper the class build calls -- the per-class
tables, the header, the closure cells, the class-body ``if'', the decorator
chains, the annotate function -- writes through this protocol too (P3.1's
second PR retired the ``unrouted:'' escape that stood in for them).

BLOCKS.  ``block:'' and ``blockWithArgs:temps:do:'' are real block LITERALS
(not sent ``value'' -- a closure cell, a default's thunk, the annotate
function); the conditionals ``ifTrue:do:'', ``ifFalse:do:'' and
``ifTrue:do:ifFalse:'' take their bodies as blocks the backend inlines.  In a
body, a construct written with ``statement:'' / ``statementWithoutNewline:'' is
a statement; what the body block itself answers last, unterminated, is the
block's value (``[x]'', ``[:v | x := v]'', ``... ___annotations___]'')."
Class {
	#name : 'ClassBuildEmitter',
	#superclass : 'Object',
	#category : 'Grail-Parser'
}

{ #category : 'Grail-structure' }
ClassBuildEmitter >> assertDepth: anInteger [
	"Refuse unless exactly anInteger open/close pairs are open: an emit that
	took ``depth'' on entry asserts it on exit, so a pair it left open (or
	closed twice) fails where it happened."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> assign: aName from: aBlock [
	"``<aName> := <aBlock's expression>''.  aName is a temp of the build (the
	class variable, a header temp) or of the enclosing method."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> block: bodyBlock [
	"A zero-argument block LITERAL, ``[<body>]'' -- not sent ``value'': a
	closure cell's reader, a default's thunk, an annotation's value.  The body
	is usually one expression, which is the block's value."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> blockWithArgs: argNames temps: tempNames do: bodyBlock [
	"A block LITERAL with arguments and (possibly no) temps,
	``[:a :b | | t | <body>]'' -- a closure cell's setter, the annotate
	function.  What the body answers last, unterminated, is its value."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> boolean: aBoolean [
	"The literal ``true'' or ``false''."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> braceArray: elementBlocks [
	"``{ e1. e2 }'' -- an Array built at run time."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> braceArrayOnNextLine: elementBlocks [
	"braceArray: in a third spelling, its elements starting a line of their own
	-- a decorator call's argument, which the text's line scan must see on the
	line after the receiver's position store (FunctionDefAst >>
	printDecoratorCallOn:line:receiver:argument:)."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> cascadeTo: rcvrBlock sends: specs [
	"``rcvr sel1: a; sel2''.  specs are ``{ selector. argBlocks. envOrNil }''
	triples -- PyMethodIRBuilder >> cascade:specs:'s shape."

	^ self subclassResponsibility

]

{ #category : 'Grail-class cells' }
ClassBuildEmitter >> classCell: aName [
	"The read of aName, a variable of a function beyond the class whose method
	holds this class statement: ``self @env1:___classCell___:
	#'___cell_<aName>___' of: ___grailDefiningClass___'' (Object >>
	___classCell___:of:)."

	^ self send: #'___classCell___:of:' env: 1 to: [self var: 'self'] with: {
		[self symbol: '___cell_' , aName asString , '___'].
		[self definingClass]}

]

{ #category : 'Grail-class cells' }
ClassBuildEmitter >> classCellSetter: aName [
	"The one-argument block that writes aName, a variable classCell: reads."

	^ self send: #'___classCellSetter___:of:' env: 1 to: [self var: 'self'] with: {
		[self symbol: '___cellSetter_' , aName asString , '___'].
		[self definingClass]}

]

{ #category : 'Grail-structure' }
ClassBuildEmitter >> closeIfTrue [
	"Close the statement openIfTrue: opened."

	^ self subclassResponsibility

]

{ #category : 'Grail-structure' }
ClassBuildEmitter >> closeValueBlock [
	"Close the block openValueBlock: opened and send it ``@env0:value'', as a
	statement."

	^ self subclassResponsibility

]

{ #category : 'Grail-structure' }
ClassBuildEmitter >> closeValueBlockLine [
	"Close the block openValueBlockLine: opened, as closeValueBlock does."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> compactBraceArray: elementBlocks [
	"``{e1. e2}'' -- braceArray: in its other spelling."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> compactStringArray: strings [
	"A literal Array of Strings, ``#('a' 'b' )''."

	^ self subclassResponsibility

]

{ #category : 'Grail-statements' }
ClassBuildEmitter >> curPos: aLine [
	"Note that what follows runs at Python line aLine: the text's
	``___curPos___ := <aLine>.'' statement, a source position for IR."

	^ self subclassResponsibility

]

{ #category : 'Grail-class cells' }
ClassBuildEmitter >> definingClass [
	"The class whose method holds this class statement, as a literal of the
	method (PyMethodIRBuilder >> definingClassNode)."

	^ self subclassResponsibility

]

{ #category : 'Grail-structure' }
ClassBuildEmitter >> depth [
	"How many open/close pairs are open."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> emptyArray [
	"The literal ``#()''."

	^ self subclassResponsibility

]

{ #category : 'Grail-children' }
ClassBuildEmitter >> expressionNode: anAst [
	"A child node's expression, as the node emits it."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> ifFalse: condBlock do: bodyBlock [
	"The expression ``<cond> ifFalse: [<body>]''."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> ifNil: rcvrBlock env: anEnvOrNil temps: tempNames do: bodyBlock [
	"The expression ``<rcvr> [@envN:]ifNil: [ | t1 t2 | <body>]'' -- the
	receiver when it is not nil, else the body's value, with block TEMPS.
	Without temps it is the plain ``send: #ifNil: ... with: {[e block: ...]}''.
	The class-body read of a same-module function memoises its BoundMethod
	through one (NameAst >> ___emitModuleFunctionReadWith___:)."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> ifTrue: condBlock do: bodyBlock [
	"The expression ``<cond> ifTrue: [<body>]'' -- ifTrue:inline: without the
	statement around it, so it can stand inside a block or another statement."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> ifTrue: condBlock do: thenBlock ifFalse: elseBlock [
	"The expression ``<cond> ifTrue: [<then>] ifFalse: [<else>]'' -- a
	class-body ``if'', whose branches are statements."

	^ self subclassResponsibility

]

{ #category : 'Grail-statements' }
ClassBuildEmitter >> ifTrue: condBlock inline: bodyBlock [
	"The statement ``<cond> ifTrue: [<body>]'', body one expression."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> integer: anInteger [
	"An integer literal."

	^ self subclassResponsibility

]

{ #category : 'Grail-children' }
ClassBuildEmitter >> leavesDecoratorsToCaller [
	"Does the CALLER of the class build apply the class's decorators (#2387)?
	Only an IR helper's emitter can say yes (ClassBuildIREmitter): the text
	builds the class inline in the statement's own frame, which is where the
	decorators run, so its walk applies them itself."

	^ false

]

{ #category : 'Grail-children' }
ClassBuildEmitter >> leavesModuleStatementToCaller [
	"Does the CALLER of the class build make a module-level class statement's
	own machinery -- the canonical-class probe and its guard, the end-of-build
	mark, the register, the overlay reset and the module binding (P4.4b)?
	Only a module-level class's IR helper's emitter can say yes
	(ClassBuildIREmitter): the text builds the class inline in the module
	body, so its walk makes them itself."

	^ false

]

{ #category : 'Grail-children' }
ClassBuildEmitter >> mapDecorator: aNode of: anOwner do: aBlock [
	"Evaluate aBlock, which emits a decorator's application, attributing it to
	aNode for the frame's line (AbstractLocationNode >> ___mapDecorator___:on:do:)."

	^ self subclassResponsibility

]

{ #category : 'Grail-layout' }
ClassBuildEmitter >> newline [
	"End the line: layout only."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> nilLiteral [
	"The literal ``nil''."

	^ self subclassResponsibility

]

{ #category : 'Grail-structure' }
ClassBuildEmitter >> openIfTrue: condBlock [
	"Open the statement ``<cond> ifTrue: [ ... ]'', whose body is the
	statements emitted until the matching closeIfTrue."

	^ self subclassResponsibility

]

{ #category : 'Grail-structure' }
ClassBuildEmitter >> openValueBlock: tempNames [
	"Open a REAL block declaring tempNames, whose body is the statements emitted
	until the matching closeValueBlock -- the block a class is built in."

	^ self subclassResponsibility

]

{ #category : 'Grail-structure' }
ClassBuildEmitter >> openValueBlockLine: tempNames [
	"openValueBlock: in its other spelling, closed by closeValueBlockLine."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> paren: aBlock [
	"``( <aBlock's expression> )''.  Grouping only: an IR backend answers the
	expression itself."

	^ self subclassResponsibility

]

{ #category : 'Grail-children' }
ClassBuildEmitter >> parenthesizedNode: anAst [
	"A child node's expression, parenthesised where its text needs it."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> plainSymbol: aString [
	"A Symbol literal in its bare spelling, ``#new'' or ``#withAll:'' --
	symbol: in its other spelling."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> quotedSymbolArray: names [
	"A literal Array of Symbols, ``#( #'a' #'b' )''."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> send: aSelector env: anEnvOrNil to: rcvrBlock [
	"A unary send.  anEnvOrNil names the environment to dispatch in; nil is the
	enclosing method's own (no ``@env'' prefix in the text)."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> send: aSelector env: anEnvOrNil to: rcvrBlock with: argBlocks [
	"A binary or keyword send, one argument block per argument.  A binary
	selector takes an environment like any other (``a @env0:-> b'')."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> sendOnNextLine: aSelector env: anEnvOrNil to: rcvrBlock with: argBlocks [
	"A keyword send whose keywords start a new line: send:env:to:with: in the
	spelling a decorator call needs, so that the text's line scan attributes the
	call to the decorator's line (FunctionDefAst >>
	printDecoratorCallOn:line:receiver:argument:).  Layout only: an IR
	backend implements it as send:env:to:with:."

	^ self subclassResponsibility

]

{ #category : 'Grail-layout' }
ClassBuildEmitter >> space [
	"A space between statements: layout only."

	^ self subclassResponsibility

]

{ #category : 'Grail-statements' }
ClassBuildEmitter >> statement: aBlock [
	"One statement: aBlock's expression, terminated, on a line of its own."

	^ self subclassResponsibility

]

{ #category : 'Grail-children' }
ClassBuildEmitter >> statementNode: anAst [
	"A child node's statement(s), as the node emits them."

	^ self subclassResponsibility

]

{ #category : 'Grail-statements' }
ClassBuildEmitter >> statementWithoutNewline: aBlock [
	"statement: with the line left open, for a layout that continues it."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> string: aString [
	"A String literal."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> stringArray: strings [
	"A literal Array of Strings, ``#( 'a' 'b' )''."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> stringIndentedByStream: aString [
	"A String literal in the spelling AbstractNode >> emitStringLiteral:on: has
	always written: a character at a time, so the text stream indents a newline
	INSIDE it.  That changes the value -- a known text-arm defect (P3.1 design
	note, section 8) -- and is kept only so the generated text does not change.
	An IR backend answers the plain literal, as string: does; moving the
	callers to string: fixes the text arm too."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> symbol: aString [
	"A Symbol literal."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> symbolArray: names [
	"A literal Array of Symbols, ``#( a b )''."

	^ self subclassResponsibility

]

{ #category : 'Grail-literals' }
ClassBuildEmitter >> symbolPairArray: pairs [
	"A literal Array of two-Symbol Arrays, ``#( #( a b ) #( c d ) )''."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> tempVar: aName [
	"A read of the helper temp spelled aName AS A TEMP, never redirected: what
	a carried ``nonlocal'' write-back pushes out is the value the class body
	just stored in its copy (ClassDefAst >> ___emitCarriedNonlocalWriteBack___:
	on:).  The text has only the one spelling; the IR backend reads every
	other mention of a carried capture through its cell (ClassBuildIREmitter
	>> var:)."

	^ self var: aName

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> terminatedBraceArray: elementBlocks [
	"braceArray: in the spelling with every element terminated, ``{ a. b. }''."

	^ self subclassResponsibility

]

{ #category : 'Grail-expressions' }
ClassBuildEmitter >> var: aName [
	"A read of the variable, global or pseudo-variable spelled aName."

	^ self subclassResponsibility

]
