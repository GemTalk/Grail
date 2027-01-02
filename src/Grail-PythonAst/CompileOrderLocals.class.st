"
The locals of one function, other than its parameters, in the order CPython's
``co_varnames'' lists them (#1698).

CPython adds a local to co_varnames the first time code generation emits a
fast-local operation for it -- a load, a store or a delete (Python/codegen.c,
codegen_nameop).  So the order is COMPILE order, which is neither source order
nor the symbol table's: an assignment compiles its value before its targets, a
``for'' its iterable before its target, a ``try'' its ``else'' before its
handlers, a ``def'' or ``class'' its decorators, defaults and bases before the
name is stored.  A bare annotation (``t: int'') emits nothing.  An inlined
list, set or dict comprehension (PEP 709) evaluates its first iterable, then
claims all its targets at once (push_inlined_comprehension_state), then runs
its conditions, later iterables and element in the function itself.  Nothing
inside a nested def, lambda, class body or generator expression is visited,
only the parts of it evaluated where it stands.

An instance walks one function body (localsOf:), one lambda body
(localsOfLambda:) or one generator expression's own scope (localsOfGenexp:).  It records every name the walk meets, then keeps the ones
that are fast locals of the function, less the parameters, which
___coParameterNames___ lists first.  A name is one when the function binds it
and it is neither global, nonlocal nor a cell variable (co_cellvars reports
those).  An inlined comprehension's target is ALWAYS one, from the point the
comprehension claims it: PEP 709 gives it a fast slot of the function's even
when the function's own name of that spelling is a global or a cell, or the
comprehension's is captured by a closure, which makes it a cell and a fast
local at once.

Instance variables:
order                 - each meeting worth keeping, first meeting first, as
                        id -> whether it was a comprehension claiming its
                        target; an id appears at most once each way
spelling              - each id's name as CPython reports it: the wildcard
                        ``_'' the parser renamed to ___unused___ is ``_''
                        again; a mangled private name stays mangled
comprehensionTargets  - the ids an inlined comprehension has claimed
plainNames            - the ids met any other way
capturedTargets       - the ids of the targets of the inlined comprehensions
                        that a scope nested in one reads, or nil before a walk
"
Class {
	#name : 'CompileOrderLocals',
	#superclass : 'Object',
	#instVars : [
		'order',
		'spelling',
		'comprehensionTargets',
		'plainNames',
		'capturedTargets'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> cellsAmong: aSetOrNil in: varnames [
	"The names ``co_cellvars'' reports for the scope just walked, as Strings:
	those in aSetOrNil, its own cells, and the targets its inlined
	comprehensions' closures capture (PEP 709, #2881).  Those in varnames come
	first, in its order, and the rest by code point -- Python's string order,
	where GemStone's own compares by collation.  That is CPython's order: a
	cell that is a fast local too, as a parameter or such a target is, keeps
	its slot among them, and the others come after them sorted
	(Python/compile.c, dictbytype).  Measured: ``def f(zz, aa): yy = 1; bb = 2;
	def g(): return bb, yy, zz'' has co_cellvars ('zz', 'bb', 'yy')."

	| cells out rest |
	cells := IdentitySet new.
	{ aSetOrNil. capturedTargets } do: [:names |
		(names ifNil: [#()]) do: [:each |
			cells add: (NameAst ___writtenSpellingOf___: each) asSymbol]].
	cells isEmpty ifTrue: [^ #()].
	out := OrderedCollection new.
	varnames do: [:each | | name |
		name := (NameAst ___writtenSpellingOf___: each) asSymbol.
		(cells includes: name) ifTrue: [
			cells remove: name.
			out add: name asString]].
	rest := (cells asArray collect: [:each | each asString])
		asSortedCollection: [:a :b | (a @env1:___codePointCompare___: b) <= 0].
	^ out asArray , rest asArray

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> localsIn: aNode binding: boundNames parameters: parameterNames [
	"Walk aNode, a function's body, and answer as Strings, in co_varnames'
	order, the names it uses that are fast locals: those in boundNames (the
	function's own, already less its globals, nonlocals and cells) and every
	comprehension target, less parameterNames."

	| bound params out |
	order := OrderedCollection new.
	spelling := IdentityDictionary new.
	comprehensionTargets := IdentitySet new.
	plainNames := IdentitySet new.
	capturedTargets := IdentitySet new.
	self visit: aNode.
	bound := IdentitySet new.
	boundNames do: [:each | bound add: each asSymbol].
	params := IdentitySet new.
	parameterNames do: [:each | params add: each asSymbol].
	out := OrderedCollection new.
	order do: [:meeting |
		((meeting value or: [bound includes: meeting key])
			and: [(params includes: meeting key) not]) ifTrue: [
				| name |
				name := spelling at: meeting key.
				(out includes: name) ifFalse: [out add: name]]].
	^ out asArray

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> localsOf: aFunctionDefAst [
	"The locals of aFunctionDefAst other than its parameters, as Strings, in
	co_varnames' order (see the class comment)."

	| block bound |
	block := aFunctionDefAst body.
	block isNil ifTrue: [^ #()].
	bound := IdentitySet new.
	(block variables ifNil: [#()]) do: [:each | bound add: each asSymbol].
	{ block globalNames. block nonlocalNames. block cellNames } do: [:names |
		(names ifNil: [#()]) do: [:each | bound remove: each asSymbol ifAbsent: []]].
	^ self localsIn: block body
		binding: bound
		parameters: aFunctionDefAst ___coParameterNames___

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> localsOfGenexp: aGeneratorExpAst [
	"The locals of aGeneratorExpAst other than ``.0'', as Strings, in
	co_varnames' order.  Its code runs each clause in turn -- the iterable
	(but the first, which runs outside and arrives as ``.0''), the store of
	the target, the conditions -- and the element last, so that is the walk.
	Its clauses' targets are its fast locals, less its cells; a comprehension
	inlined in it claims its own targets as it would in a function.
	Measured on CPython 3.14: ``((a, b) for a, b in xs if a for c in ys)''
	has ('.0', 'a', 'b', 'c')."

	| bound parts |
	bound := aGeneratorExpAst ___targetNamesOf___: aGeneratorExpAst.
	aGeneratorExpAst ___capturedTargets___ do: [:each |
		bound remove: each ifAbsent: []].
	parts := OrderedCollection new.
	aGeneratorExpAst generators doWithIndex: [:g :i |
		i > 1 ifTrue: [parts add: g iter].
		parts add: g target; add: g ifs].
	parts add: aGeneratorExpAst elt.
	^ self localsIn: parts asArray binding: bound parameters: #()

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> localsOfLambda: aLambdaAst [
	"The locals of aLambdaAst other than its parameters, as Strings, in
	co_varnames' order: its walrus targets (``writes''), less its cells, and
	the targets of the comprehensions it inlines."

	| bound |
	bound := IdentitySet new.
	(aLambdaAst writes ifNil: [#()]) do: [:each | bound add: each asSymbol].
	(aLambdaAst cellNames ifNil: [#()]) do: [:each |
		bound remove: each asSymbol ifAbsent: []].
	^ self localsIn: aLambdaAst body
		binding: bound
		parameters: aLambdaAst ___coParameterNames___

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> noteName: aNameAst [
	"A load, store or delete of the name aNameAst reads or binds."

	self record: aNameAst id asSymbol
		as: (aNameAst writtenId == #'_'
			ifTrue: ['_']
			ifFalse: [aNameAst id asString])
		claimed: false

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> noteSymbol: aSymbol [
	"A store of aSymbol, a name a statement or pattern binds without a NameAst
	(an import, an ``except ... as'', a def or class, a capture pattern) --
	or with one, which some of those nodes hold instead."

	aSymbol isNil ifTrue: [^ self].
	(aSymbol isKindOf: NameAst) ifTrue: [^ self noteName: aSymbol].
	self record: aSymbol asSymbol
		as: ((aSymbol asString beginsWith: '___unused___')
			ifTrue: ['_']
			ifFalse: [aSymbol asString])
		claimed: false

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> noteTargetNamesIn: aTarget [
	"Record, as claimed by an inlined comprehension, the names aTarget binds:
	a name, or the names in a tuple, list or starred target."

	aTarget isNil ifTrue: [^ self].
	(aTarget isKindOf: NameAst) ifTrue: [
		^ self record: aTarget id asSymbol
			as: (aTarget writtenId == #'_'
				ifTrue: ['_']
				ifFalse: [aTarget id asString])
			claimed: true].
	(aTarget isKindOf: StarredAst) ifTrue: [^ self noteTargetNamesIn: aTarget value].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		aTarget elts do: [:each | self noteTargetNamesIn: each]]

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> record: anId as: aName claimed: isClaimed [
	"Note a meeting with anId, reported as aName: a comprehension claiming
	its target when isClaimed, any other use otherwise.  Only the first
	meeting of each kind counts."

	| seen |
	(spelling includesKey: anId) ifFalse: [spelling at: anId put: aName].
	seen := isClaimed ifTrue: [comprehensionTargets] ifFalse: [plainNames].
	(seen includes: anId) ifTrue: [^ self].
	seen add: anId.
	order add: anId -> isClaimed

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> visit: aNode [
	"Visit aNode, a node or a collection of them, in compile order."

	aNode isNil ifTrue: [^ self].
	(aNode isKindOf: AbstractNode) ifFalse: [
		((aNode isKindOf: SequenceableCollection) and: [aNode isString not])
			ifTrue: [aNode do: [:each | self visit: each]].
		^ self].
	(aNode isKindOf: NameAst) ifTrue: [^ self noteName: aNode].
	((aNode isKindOf: AssertAst) and: [aNode ___grailOptimizeLevel___ >= 1])
		ifTrue: ["Not compiled at all." ^ self].
	(aNode isKindOf: FunctionDefAst) ifTrue: [^ self visitDef: aNode].
	(aNode isKindOf: ClassDefAst) ifTrue: [
		self visitDecorators: aNode decorator_list; visit: aNode bases; visit: aNode keywords.
		^ self noteSymbol: aNode name].
	(aNode isKindOf: LambdaAst) ifTrue: [^ self visitDefaultsOf: aNode args].
	(aNode isKindOf: GeneratorExpAst) ifTrue: [
		"Only its first iterable is evaluated here; the rest is its own scope."
		^ aNode generators isEmpty ifFalse: [self visit: aNode generators first iter]].
	((aNode isKindOf: ListCompAst) or: [aNode isKindOf: SetCompAst]) ifTrue: [
		^ self visitComprehension: aNode elements: aNode elt].
	(aNode isKindOf: DictCompAst) ifTrue: [
		^ self visitComprehension: aNode elements: { aNode key. aNode value }].
	(aNode isKindOf: AssignAst) ifTrue: [^ self visit: aNode value; visit: aNode targets].
	(aNode isKindOf: AugAssignAst) ifTrue: [^ self visit: aNode target; visit: aNode value].
	(aNode isKindOf: AnnAssignAst) ifTrue: [^ self visitAnnAssign: aNode].
	(aNode isKindOf: NamedExprAst) ifTrue: [^ self visit: aNode value; visit: aNode target].
	(aNode isKindOf: ForAst) ifTrue: [
		^ self visit: aNode iter; visit: aNode target; visit: aNode body; visit: aNode orelse].
	(aNode isKindOf: TryAst) ifTrue: [
		"The ``else'' is compiled with the body it follows, before the handlers."
		^ self visit: aNode body; visit: aNode orelse; visit: aNode handlers;
			visit: aNode finalbody].
	(aNode isKindOf: ExceptHandlerAst) ifTrue: [
		self visit: aNode type.
		self noteSymbol: aNode name.
		^ self visit: aNode body].
	(aNode isKindOf: ImportAst) ifTrue: [
		"``import a.b'' binds ``a''."
		^ aNode names do: [:alias |
			self noteSymbol: (alias asName ifNil: [
				(alias name asString subStrings: '.') first])]].
	(aNode isKindOf: ImportFromAst) ifTrue: [
		^ aNode names do: [:alias |
			alias name asString = '*' ifFalse: [
				self noteSymbol: (alias asName ifNil: [alias name])]]].
	((aNode isKindOf: GlobalAst) or: [aNode isKindOf: NonlocalAst]) ifTrue: [^ self].
	(aNode isKindOf: DictAst) ifTrue: [
		"Each key with its value; a ``**'' entry has no key."
		1 to: (aNode values ifNil: [#()]) size do: [:i |
			self visit: ((aNode keys ifNil: [#()]) at: i ifAbsent: [nil]).
			self visit: (aNode values at: i)].
		^ self].
	(aNode isKindOf: CompareAst) ifTrue: [^ self visit: aNode left; visit: aNode comparatorList].
	(aNode isKindOf: MatchAsAst) ifTrue: [
		self visit: aNode pattern.
		^ self noteSymbol: aNode name].
	(aNode isKindOf: MatchStarAst) ifTrue: [^ self noteSymbol: aNode name].
	(aNode isKindOf: MatchMappingAst) ifTrue: [
		self visit: aNode keys; visit: aNode patterns.
		^ self noteSymbol: aNode rest].
	(aNode isKindOf: MatchClassAst) ifTrue: [
		^ self visit: aNode cls; visit: aNode patterns; visit: aNode kwdPatterns].
	(aNode isKindOf: TypeAliasAst) ifTrue: [
		"Its value is evaluated lazily, in a scope of its own."
		^ (aNode name isKindOf: NameAst)
			ifTrue: [self noteName: aNode name]
			ifFalse: [self noteSymbol: aNode name]].
	aNode class allInstVarNames doWithIndex: [:ivName :i |
		ivName == #parent ifFalse: [self visit: (aNode instVarAt: i)]]

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> visitAnnAssign: aNode [
	"With a value: the value, then the target.  Without one, a name emits
	nothing, while an attribute or subscript target still evaluates its
	object (and the subscript), as CPython checks them."

	| target |
	target := aNode target.
	aNode value notNil ifTrue: [^ self visit: aNode value; visit: target].
	(target isKindOf: AttributeAst) ifTrue: [^ self visit: target value].
	(target isKindOf: SubscriptAst) ifTrue: [^ self visit: target value; visit: target slice]

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> visitComprehension: aComprehension elements: elements [
	"An inlined comprehension: its first iterable, then all its targets at
	once, then the first clause's conditions, each later clause's iterable,
	target and conditions, and the element."

	| generators first |
	generators := aComprehension generators.
	generators isEmpty ifTrue: [^ self visit: elements].
	capturedTargets isNil
		ifFalse: [capturedTargets addAll: aComprehension ___capturedTargets___].
	first := generators first.
	self visit: first iter.
	generators do: [:g | self noteTargetNamesIn: g target].
	self visit: first ifs.
	(generators copyFrom: 2 to: generators size) do: [:g |
		self visit: g iter; visit: g target; visit: g ifs].
	self visit: elements

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> visitDecorators: aList [
	"A def's or class's decorators, first to last.  The parser keeps a
	decorator that is a bare name as its Symbol, not a NameAst."

	(aList ifNil: [#()]) do: [:each |
		(each isKindOf: Symbol)
			ifTrue: [self noteSymbol: each]
			ifFalse: [self visit: each]]

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> visitDef: aFunctionDefAst [
	"A nested def: its decorators and defaults, evaluated here, then the store
	of its name.  Its annotations are evaluated lazily, in a scope of their
	own, and its body is its own scope."

	self visitDecorators: aFunctionDefAst decorator_list.
	self visitDefaultsOf: aFunctionDefAst args.
	self noteSymbol: aFunctionDefAst name

]

{ #category : 'Grail-co_varnames' }
CompileOrderLocals >> visitDefaultsOf: anArgumentsAst [
	"The positional defaults, then the keyword-only ones."

	anArgumentsAst isNil ifTrue: [^ self].
	self visit: anArgumentsAst defaults; visit: anArgumentsAst kw_defaults

]
