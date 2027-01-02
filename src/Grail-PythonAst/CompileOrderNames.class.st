"
The names one function's code refers to by name rather than by slot -- its
``co_names'' -- in the order CPython lists them, each marked with how the
code loads it.

CPython adds a name to co_names the first time code generation emits an
operation that takes it by name (Python/codegen.c, codegen_nameop and
codegen_addop_name): a global's load, store or delete, an attribute's load,
store or delete, an import's module and its ``from'' names, and a
``super().x'''s attribute.  A fast local, a cell or a free variable is taken
by slot and never appears.  The walk is CompileOrderLocals', in compile order
and within the one scope, so the first meeting of each name is where CPython
meets it.

Two of those operations are what inspect.getclosurevars reads from the
bytecode (dis.get_instructions): a LOAD_GLOBAL, which names a global or a
builtin, and a LOAD_ATTR, which it reports as unbound.  Grail has no
bytecode, so each name carries that as a kind: 1 when the code loads it as a
global, 2 when it loads it as an attribute, both when it does both (``C.x''
and ``x'' in one body), 0 when it only stores, deletes or imports it.

A name is global when the function declares it ``global'', or when neither
it nor an enclosing function scope binds it (a class body binds nothing for a
nested scope).  An inlined comprehension's targets are fast locals of the
function while the comprehension runs (PEP 709).

Instance variables:
scope    - the FunctionDefAst or LambdaAst whose code this is
names    - co_names so far, as Strings, first meeting first
kinds    - each name's kind bits, by name
claimed  - the ids the comprehensions being walked have claimed
"
Class {
	#name : 'CompileOrderNames',
	#superclass : 'CompileOrderLocals',
	#instVars : [
		'scope',
		'names',
		'kinds',
		'claimed'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-co_names' }
CompileOrderNames class >> literalFor: aPair [
	"The source of ONE literal holding aPair, as the text emits it:
	``#( #( 'print' 'x' ) #( 1 2 ) )''."

	| ws |
	ws := WriteStream on: String new.
	ws nextPutAll: '#( #('.
	(aPair at: 1) do: [:n |
		ws nextPutAll: ' '''.
		n do: [:c | c = $' ifTrue: [ws nextPut: $']. ws nextPut: c].
		ws nextPut: $'].
	ws nextPutAll: ' ) #('.
	(aPair at: 2) do: [:k | ws space; print: k].
	ws nextPutAll: ' ) )'.
	^ ws contents

]

{ #category : 'Grail-co_names' }
CompileOrderNames class >> namesOf: aFunctionDefOrLambdaAst [
	"aFunctionDefOrLambdaAst's co_names and how it loads each, as
	{ names . kinds }: two Arrays of one size, the names as Strings in
	co_names' order and each one's kind bits (see the class comment)."

	^ self new namesOf: aFunctionDefOrLambdaAst

]

{ #category : 'Grail-co_names' }
CompileOrderNames class >> stampFor: aFunctionDefOrLambdaAst [
	"namesOf:'s pair when the code takes any name by name, else nil: what
	the emitters stamp on the code object with ___setNames___:."

	| pair |
	pair := self namesOf: aFunctionDefOrLambdaAst.
	^ (pair at: 1) isEmpty ifTrue: [nil] ifFalse: [pair]

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> attrName: aString load: isLoad [
	"An attribute taken by name; a load is what getclosurevars reports as
	unbound."

	self record: aString kind: (isLoad ifTrue: [2] ifFalse: [0])

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> enclosingScopeBinds: anId [
	"Does a function scope around this one bind anId, so that this code reads
	it as a free variable?  False when the nearest one to mention it declares
	it ``global''.  Class bodies are skipped, as Python skips them."

	| node |
	node := scope parent.
	[node notNil] whileTrue: [
		(node isKindOf: FunctionDefAst) ifTrue: [
			node body ifNotNil: [:b |
				((b globalNames ifNil: [#()]) includes: anId) ifTrue: [^ false].
				((b variables ifNil: [#()]) includes: anId) ifTrue: [^ true]].
			(node ___coParameterNames___ includes: anId asString) ifTrue: [^ true]].
		(node isKindOf: LambdaAst) ifTrue: [
			((node writes ifNil: [#()]) includes: anId) ifTrue: [^ true].
			(node ___coParameterNames___ includes: anId asString) ifTrue: [^ true]].
		node := node parent].
	^ false

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> isGlobal: anId [
	"Does this code take anId by name, as a global or builtin?"

	(claimed includes: anId) ifTrue: [^ false].
	(scope isKindOf: FunctionDefAst) ifTrue: [ | block |
		block := scope body.
		block ifNotNil: [
			((block globalNames ifNil: [#()]) includes: anId) ifTrue: [^ true].
			((block variables ifNil: [#()]) includes: anId) ifTrue: [^ false].
			((block nonlocalNames ifNil: [#()]) includes: anId) ifTrue: [^ false]]].
	(scope isKindOf: LambdaAst) ifTrue: [
		((scope writes ifNil: [#()]) includes: anId) ifTrue: [^ false]].
	(scope ___coParameterNames___ includes: anId asString) ifTrue: [^ false].
	^ (self enclosingScopeBinds: anId) not

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> isSuperAttribute: anAttributeAst [
	"Is anAttributeAst a ``super().x'' that CPython loads with LOAD_SUPER_ATTR
	rather than LOAD_ATTR (Python/codegen.c, can_optimize_super_call)?  The
	builtin super, called with no keyword, and not for ``__class__'': with
	two arguments, neither starred; with none, from a function that takes a
	positional parameter and has the ``__class__'' cell -- one written inside
	a class.  Any other super call is an ordinary call and LOAD_ATTR."

	| call fn arguments node |
	call := anAttributeAst value.
	(call isKindOf: CallAst) ifFalse: [^ false].
	fn := call function.
	((fn isKindOf: NameAst) and: [fn id asSymbol == #'super']) ifFalse: [^ false].
	anAttributeAst attr asString = '__class__' ifTrue: [^ false].
	(call keywords ifNil: [#()]) isEmpty ifFalse: [^ false].
	(self isGlobal: #'super') ifFalse: [^ false].
	arguments := call arguments ifNil: [#()].
	arguments size = 2 ifTrue: [
		^ (arguments anySatisfy: [:a | a isKindOf: StarredAst]) not].
	arguments isEmpty ifFalse: [^ false].
	(scope isKindOf: FunctionDefAst) ifFalse: [^ false].
	((scope args posonlyargs ifNil: [#()]) size + (scope args args ifNil: [#()]) size) = 0
		ifTrue: [^ false].
	node := scope parent.
	[node notNil] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> name: anId spelled: aString load: isLoad [
	"A name met in this code: taken by name when it is a global.
	``__debug__'' is a constant to the compiler, as the three literals are."

	(#(#'True' #'False' #'None' #'__debug__') includes: anId) ifTrue: [^ self].
	"A name spelled ___x___ is one the parser made up (``___fformat___'' for
	an f-string's format spec); no Python name is spelled so."
	((aString beginsWith: '___') and: [aString endsWith: '___']) ifTrue: [^ self].
	(self isGlobal: anId) ifFalse: [^ self].
	self record: aString kind: (isLoad ifTrue: [1] ifFalse: [0])

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> namesOf: aNode [
	"See the class-side namesOf:."

	| body |
	scope := aNode.
	names := OrderedCollection new.
	kinds := Dictionary new.
	claimed := IdentitySet new.
	body := aNode body.
	(aNode isKindOf: FunctionDefAst) ifTrue: [body := body ifNotNil: [:b | b body]].
	self visit: body.
	^ { names asArray. (names collect: [:n | kinds at: n]) asArray }

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> noteName: aNameAst [
	"A load, store or delete of a name: a store or delete only when ctx says
	so, since a node built without one is read."

	| ctx |
	ctx := aNameAst ctx.
	self name: aNameAst id asSymbol
		spelled: (aNameAst writtenId == #'_' ifTrue: ['_'] ifFalse: [aNameAst id asString])
		load: ((ctx isKindOf: StoreAst) or: [ctx isKindOf: DelAst]) not

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> noteSymbol: aSymbol [
	"A store of a name a statement binds without a NameAst."

	aSymbol isNil ifTrue: [^ self].
	(aSymbol isKindOf: NameAst) ifTrue: [^ self noteName: aSymbol].
	self name: aSymbol asSymbol
		spelled: ((aSymbol asString beginsWith: '___unused___')
			ifTrue: ['_']
			ifFalse: [aSymbol asString])
		load: false

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> noteTargetNamesIn: aTarget [
	"An inlined comprehension claims its targets as fast locals."

	aTarget isNil ifTrue: [^ self].
	(aTarget isKindOf: NameAst) ifTrue: [^ claimed add: aTarget id asSymbol].
	(aTarget isKindOf: StarredAst) ifTrue: [^ self noteTargetNamesIn: aTarget value].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		aTarget elts do: [:each | self noteTargetNamesIn: each]]

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> record: aString kind: bits [
	"Add aString to co_names at its first meeting, and the kind bits to it."

	(kinds includesKey: aString) ifFalse: [
		names add: aString.
		kinds at: aString put: 0].
	kinds at: aString put: ((kinds at: aString) bitOr: bits)

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> visit: aNode [
	"CompileOrderLocals' walk, with the nodes that take a name other than as a
	NameAst: an attribute, an augmented assignment (which loads its target
	before it stores it), and the two imports."

	(aNode isKindOf: AttributeAst) ifTrue: [ | ctx |
		self visit: aNode value.
		(self isSuperAttribute: aNode) ifTrue: [^ self record: aNode ___mangledAttr___ asString kind: 0].
		ctx := aNode ctx.
		^ self attrName: aNode ___mangledAttr___ asString
			load: ((ctx isKindOf: StoreAst) or: [ctx isKindOf: DelAst]) not].
	(aNode isKindOf: AugAssignAst) ifTrue: [ | target |
		target := aNode target.
		(target isKindOf: AttributeAst) ifTrue: [
			self visit: target value.
			self attrName: target ___mangledAttr___ asString load: true.
			^ self visit: aNode value].
		(target isKindOf: NameAst) ifTrue: [
			self name: target id asSymbol spelled: target id asString load: true.
			^ self visit: aNode value]].
	(aNode isKindOf: ImportAst) ifTrue: [
		"``import a.b'' takes ``a.b''; ``import a.b as c'' then takes ``b''
		from it (IMPORT_FROM) before it binds ``c''."
		^ aNode names do: [:alias | | parts |
			parts := alias name asString subStrings: '.'.
			self record: alias name asString kind: 0.
			alias asName ifNotNil: [:as |
				(parts copyFrom: 2 to: parts size) do: [:p | self record: p kind: 0]].
			self noteSymbol: (alias asName ifNil: [parts first])]].
	(aNode isKindOf: ImportFromAst) ifTrue: [
		self record: (aNode module ifNil: ['']) asString kind: 0.
		^ aNode names do: [:alias |
			alias name asString = '*' ifFalse: [
				self record: alias name asString kind: 0.
				self noteSymbol: (alias asName ifNil: [alias name])]]].
	^ super visit: aNode

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> visitComprehension: aComprehension elements: elements [
	"An inlined comprehension's targets are fast locals while it runs, and
	no longer once it is done."

	| saved |
	saved := claimed copy.
	[super visitComprehension: aComprehension elements: elements]
		ensure: [claimed := saved]

]

{ #category : 'Grail-co_names' }
CompileOrderNames >> visitDecorators: aList [
	"A decorator is a load, the bare-name ones the parser keeps as Symbols
	included."

	(aList ifNil: [#()]) do: [:each |
		(each isKindOf: Symbol)
			ifTrue: [self name: each spelled: each asString load: true]
			ifFalse: [self visit: each]]

]
