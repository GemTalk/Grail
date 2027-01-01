"https://docs.python.org/3/library/ast.html#ast.GeneratorExp

A generator expression.

elt is a single node representing the part that will be evaluated for each item.
generators is a list of comprehension nodes.

Example:
>>> print(ast.dump(ast.parse('(x for x in numbers)', mode='eval'), indent=4))
Expression(
    body=GeneratorExp(
        elt=Name(id='x', ctx=Load()),
        generators=[comprehension(...)]))

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        GeneratorExpAst(elt generators)

"
Class {
	#name : 'GeneratorExpAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'elt',
		'generators'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-validation' }
GeneratorExpAst >> ___annotationScopeOffender___ [
	"Only the outermost iterable runs in the enclosing scope; the rest is the
	comprehension's own, with its own rules."

	^ generators first iter ___annotationScopeOffender___

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___bindingsOf___: aTarget into: aSet [
	"Add to aSet, as Symbols, the names a clause's target binds: a name, or the
	names in a tuple, list or starred target.  The wildcard is one of them --
	CPython reports ``_'' in co_varnames like any other target -- which is why
	this is not ___addCompTargetLeafNames___:into:, which leaves the parser's
	``___unused___'' out of a locals() snapshot."

	aTarget isNil ifTrue: [^ self].
	(aTarget isKindOf: NameAst) ifTrue: [^ aSet add: aTarget id asSymbol].
	(aTarget isKindOf: StarredAst) ifTrue: [^ self ___bindingsOf___: aTarget value into: aSet].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		(aTarget elts ifNil: [#()]) do: [:each | self ___bindingsOf___: each into: aSet]]

]

{ #category : 'Grail-code generation' }
GeneratorExpAst >> ___cellVariableSymbols___ [
	"This generator expression's CELL VARIABLES, as Symbols: the names its own
	scope binds (___ownScopeBoundNames___) that a scope nested directly in it
	reads without binding -- a lambda's body, or another generator expression's
	own scope.  A comprehension inlined in it is not a scope of its own (PEP
	709), so its targets are this scope's, and a lambda that captures one makes
	it a cell here.  Measured on CPython 3.14: ``((lambda: x) for x in xs)''
	has co_cellvars ('x',) and co_varnames ('.0',)."

	| owned captured |
	owned := self ___ownScopeBoundNames___.
	captured := IdentitySet new.
	self ___ownScopeNodesDo___: [:n |
		(n isKindOf: LambdaAst) ifTrue: [ | params |
			params := IdentitySet new.
			n ___coParameterNames___ do: [:p | params add: p asSymbol].
			(n writes ifNil: [#()]) do: [:w | params add: w asSymbol].
			self ___readsIn___: n body bound: params into: captured].
		(n isKindOf: GeneratorExpAst) ifTrue: [
			self ___readsInScopeOf___: n bound: IdentitySet new into: captured]].
	^ owned select: [:each | captured includes: each]

]

{ #category : 'code generation' }
GeneratorExpAst >> ___checkedSourceFor___: aTempName [
	"The expression the loop takes a SYNC first clause's iterator through:
	``(___gen___ @env1:___genexpSource___: ___gxsrcN___)''.  It was
	acquired with __iter__ at construction, so this checks only for a
	replacement since -- a write to the unstarted frame's ``.0'' -- and
	raises CPython's FOR_ITER TypeError for a non-iterator (see
	PyGeneratorBase >> ___genexpSource___:)."

	^ '(___gen___ @env1:___genexpSource___: ' , aTempName , ')'

]

{ #category : 'Grail-code generation' }
GeneratorExpAst >> ___coCellvars___ [
	"``co_cellvars'': ___cellVariableSymbols___, as CPython spells and sorts
	them (___pythonSpellingsOf___:)."

	^ self ___pythonSpellingsOf___: self ___cellVariableSymbols___

]

{ #category : 'Grail-code generation' }
GeneratorExpAst >> ___coFlags___ [
	"``co_flags'' for this generator expression's code, as CPython 3.14 sets
	them (FunctionDefAst >> ___coFlags___ names the bits): OPTIMIZED and
	NEWLOCALS as for every function, GENERATOR -- or ASYNC_GENERATOR for an
	async one (___isAsyncGenexp___) -- and NESTED and METHOD by where it stands,
	the def's rules (___scopeIsNested___, ___scopeIsAClassBody___).  Measured:
	0x23 at module level, 0x33 in a def, 0x213 async in a def, and 0x8000023
	directly in a module-level class body."

	| flags |
	flags := 3 + (self ___isAsyncGenexp___ ifTrue: [512] ifFalse: [32]).
	self ___scopeIsNested___ ifTrue: [flags := flags + 16].
	self ___scopeIsAClassBody___ ifTrue: [flags := flags + 16r8000000].
	^ flags

]

{ #category : 'Grail-code generation' }
GeneratorExpAst >> ___coFreevars___ [
	"``co_freevars'': ___freeVariableSymbols___, as CPython spells and sorts
	them (___pythonSpellingsOf___:)."

	^ self ___pythonSpellingsOf___: self ___freeVariableSymbols___

]

{ #category : 'Grail-validation' }
GeneratorExpAst >> ___comprehensionScopeName___ [
	^ 'generator expression'

]

{ #category : 'Grail-code generation' }
GeneratorExpAst >> ___coVarnames___ [
	"``co_varnames'': ``.0'' -- the one parameter, the outermost iterator, which
	CPython evaluates outside and passes in -- then the names its own scope
	binds, in compile order and less its cells (CompileOrderLocals class >>
	localsOfGenexp:)."

	^ #('.0') , (CompileOrderLocals localsOfGenexp: self)

]

{ #category : 'Grail-IR Codegen' }
GeneratorExpAst >> ___emitIRPyCodeExprOn___: aBuilder qualname: aQualname [
	"emitPyCodeExprOn:qualname: as an IR value node: the PyCode the thunk
	builds on the first gi_code / ag_code read, field for field the text's."

	| code cells free |
	code := aBuilder
		send: #'genexprQualname:filename:firstlineno:'
		to: (aBuilder globalNamed: #PyCode)
		with: {
			aBuilder obj: aQualname asString.
			aBuilder obj: (CallAst sourcePath ifNil: ['<grail>']) asString.
			aBuilder obj: (self beginLine ifNil: [0]) }
		env: 0.
	code := aBuilder send: #'___setFlags___:' to: code
		with: { aBuilder obj: self ___coFlags___ } env: 0.
	code := aBuilder send: #'___setVarnames___:' to: code
		with: { aBuilder obj: self ___coVarnames___ } env: 0.
	cells := self ___coCellvars___.
	cells isEmpty ifFalse: [
		code := aBuilder send: #'___setCellvars___:' to: code
			with: { aBuilder obj: cells } env: 0].
	free := self ___coFreevars___.
	free isEmpty ifFalse: [
		code := aBuilder send: #'___setFreevars___:' to: code
			with: { aBuilder obj: free } env: 0].
	^ code

]

{ #category : 'Grail-IR Codegen' }
GeneratorExpAst >> ___emitIRValueOn___: aBuilder [
	"printSmalltalkOn:'s synchronous form, send for send:

	    ([:___gxsrcD___ |
	      (PythonGenerator @env1:withBlock: [:___gen___ |
	        [ <generators over ___gxsrcD___, innermost: (___gen___ @env1:___handOver___: (elt)) @env1:___suspend___.> ] value
	        ] @env0:on: Exception do: [ <traceback frame> ].
	        None
	      ] name: '<genexpr>' qualname: '<f>.<locals>.<genexpr>' code: [<PyCode>])
	    ] @env0:value: ((iter) __iter__))

	The outermost iterable is evaluated -- and __iter__'d -- at CONSTRUCTION,
	in the enclosing scope, through the depth-named wrapper-block parameter
	(a nested genexp gets ___gxsrc1___), and emitGenerators' outerSource path
	binds ___src1___ from it.  ``___gen___'' is the generator expression's OWN
	generator: the builder's genLeaf is swapped to it for the body and restored
	after, so a genexp inside a generator def yields to the right object.  The
	wrapper class and selectors are cut 53's; nothing here duplicates the
	wrapped-body emit because a genexp has no statements, only the clauses."

	| depth p gxSym qual outer firstIter |
	depth := 0.
	p := parent.
	[p notNil] whileTrue: [
		(p isKindOf: GeneratorExpAst) ifTrue: [depth := depth + 1].
		p := p parent].
	gxSym := ('___gxsrc' , depth printString , '___') asSymbol.
	qual := CallAst ___qualnameFor___: self name: '<genexpr>'.
	aBuilder atNode: self ___irPositionNode___.
	outer := aBuilder blockWithArg: gxSym do: [:gxLeaf |
		| genBlk |
		genBlk := aBuilder blockWithArg: #'___gen___' do: [:gLeaf |
			| saved savedDepth |
			saved := aBuilder genLeaf.
			aBuilder genLeaf: gLeaf.
			"Inside this genexpr's scope frame, as the text path emits it."
			savedDepth := CallAst ___pushScope___: self kind: #genexpr name: '<genexpr>'.
			[
				ComprehensionAst ___emitIRGenerators___: generators from: 1 on: aBuilder
					innerBody: [
						| v |
						v := elt ___emitIRValueOn___: aBuilder.
						aBuilder atNode: elt.
						aBuilder add: (aBuilder
							send: #'___suspend___'
							to: (aBuilder
								send: (self ___isAsyncGenexp___
									ifTrue: [#'___asyncHandOver___:'] ifFalse: [#'___handOver___:'])
								to: (aBuilder var: gLeaf) with: { v } env: 1)
							with: { } env: 1)]
					outerSource: [
						"A SYNC first clause's iterator is checked as the loop takes
						it (PyGeneratorBase >> ___genexpSource___:); an async one
						was aiter'd at construction and is awaited, not iterated."
						(generators at: 1) is_async = 1
							ifTrue: [aBuilder var: gxLeaf]
							ifFalse: [aBuilder
								send: #'___genexpSource___:' to: (aBuilder var: gLeaf)
								with: { aBuilder var: gxLeaf } env: 1]].
				aBuilder atNode: self ___irPositionNode___.
				aBuilder add: (aBuilder globalNamed: #None)
			] ensure: [
				CallAst ___restoreScopeDepth___: savedDepth.
				aBuilder genLeaf: saved]].
		aBuilder atNode: self ___irPositionNode___.
		aBuilder add: (aBuilder
			send: #withBlock:name:qualname:code:
			to: (aBuilder globalNamed: (self ___isAsyncGenexp___
				ifTrue: [#PythonAsyncGenerator] ifFalse: [#PythonGenerator]))
			with: { genBlk. aBuilder obj: '<genexpr>'. aBuilder obj: qual asString.
				aBuilder inBlockDo: [
					aBuilder add: (self ___emitIRPyCodeExprOn___: aBuilder qualname: qual)] }
			env: 1)].
	firstIter := (generators at: 1) iter ___emitIRValueOn___: aBuilder.
	aBuilder atNode: (generators at: 1) iter.
	"WHAT RUNS AT CONSTRUCTION, and it keys off the FIRST CLAUSE, not off the
	genexp being async overall -- three cases, not two:

	  * first clause async: ``PythonCoroutine ___grailAiter___: (iter)''.
	    CPython calls __aiter__ on the outermost iterable while the genexp is
	    BUILT, which is why ``(x async for x in None)'' raises from the
	    enclosing statement even when the genexp is never consumed
	    (test_async_gen_expression_incorrect).  The wrapper's value is then
	    already an async iterator, so the clause binds it directly rather than
	    aiter-ing a one-shot iterable twice;
	  * first clause SYNC, in an async genexp or a sync one: ``(iter)
	    __iter__'', so ``(x for x in None)'' raises from the enclosing
	    statement rather than from the first __next__ -- and so does
	    ``((a, b) for a in None async for b in ait())'', measured on 3.14.
	    It must be __iter__, not __aiter__: sending __aiter__ to a sync
	    clause's list is what ``((a, b) for a in [1, 2] async for b in ...)''
	    used to fail on.

	Either way the clause binds the wrapper's value directly and acquires
	nothing more: an iterator need not have __iter__ of its own, and CPython
	calls it once (test_genexpr_only_calls_dunder_iter_once)."
	^ aBuilder
		send: #value: to: outer
		with: { (generators at: 1) is_async = 1
			ifTrue: [aBuilder
				send: #'___grailAiter___:' to: (aBuilder globalNamed: #PythonCoroutine)
				with: { firstIter } env: 1]
			ifFalse: [aBuilder send: #'__iter__' to: firstIter with: { } env: 1] }
		env: 0

]

{ #category : 'Grail-code generation' }
GeneratorExpAst >> ___freeVariableSymbols___ [
	"This generator expression's FREE VARIABLES, as Symbols: the names read in
	its own scope, or in a scope nested in it that does not bind them, that it
	does not bind itself and that an enclosing FUNCTION scope does -- the
	nearest scope that binds or declares each name decides, as for a lambda
	(LambdaAst >> ___snapshotFreeVariableNames___).  A walrus target in it is
	one: it binds in the enclosing function.  A class body binds nothing for
	it, so the walk goes on past one, and a module-level name is a global.

	Two rules a lambda's walk does not need, both because a comprehension's
	FIRST iterable runs outside its scope: this one's own first iterable is not
	searched, and an enclosing comprehension binds nothing for a generator
	expression in its first iterable."

	| mentioned free prev child node |
	mentioned := IdentitySet new.
	self ___readsInScopeOf___: self bound: IdentitySet new into: mentioned.
	free := IdentitySet new.
	prev := nil.
	child := self.
	node := parent.
	[node notNil and: [mentioned notEmpty]] whileTrue: [
		| binds globals |
		binds := (self ___isComprehension___: node)
			ifTrue: [
				((child isKindOf: ComprehensionAst)
					and: [child ___isFirstGenerator___ and: [child iter == prev]])
						ifTrue: [#()]
						ifFalse: [self ___targetNamesOf___: node]]
			ifFalse: [self ___namesBoundBy___: node holding: child].
		globals := self ___namesDeclaredGlobalBy___: node holding: child.
		mentioned copy do: [:n |
			(globals includes: n)
				ifTrue: [mentioned remove: n]
				ifFalse: [
					(binds includes: n) ifTrue: [
						free add: n.
						mentioned remove: n]]].
		prev := child.
		child := node.
		node := node parent].
	^ free

]

{ #category : 'Grail-compile warnings' }
GeneratorExpAst >> ___inferredTypeName___ [
	^ 'generator'

]

{ #category : 'Grail-IR Codegen' }
GeneratorExpAst >> ___irChildLocals___: localSet [
	^ ComprehensionAst ___irScopeLocals___: localSet generators: generators

]

{ #category : 'Grail-IR Codegen' }
GeneratorExpAst >> ___irEligibleValueLocals___: localNames [
	"The SYNCHRONOUS form of printSmalltalkOn: (cut 59): ListCompAst's clause
	rules, the element judged in the comprehension's scope.  An ASYNC generator
	expression (PEP 530's wider rule, ___isAsyncGenexp___) stays on text: its
	wrapper is PythonAsyncGenerator over ___asyncHandOver___: with the outermost
	iterable aiter'd at construction, a fourth shape not emitted yet."

	(ComprehensionAst ___irRefusal___: generators) notNil ifTrue: [^ false].
	(ComprehensionAst ___irClausesEligible___: generators locals: localNames) ifFalse: [^ false].
	^ elt ___irEligibleValueLocals___:
		(ComprehensionAst ___irScopeLocals___: localNames generators: generators)

]

{ #category : 'Grail-IR Codegen' }
GeneratorExpAst >> ___irPositionNode___ [
	"The node this generator expression's own sends are positioned at on the IR
	arm: itself, or the call, when it is a call's only argument written without
	parentheses of its own.

	Such a genexp spans the CALL's parentheses, from the ``('' to the ``)'', as
	CPython's node does (#2950).  The IR builder stamps the call's own send at
	that ``('' (PyMethodIRBuilder >> atNode:), and a traceback blames the
	smallest recorded range containing a send's offset -- so the genexp's range
	took the call's send from it: through ``f(\n x for x in y)'' the call's
	frame was blamed from the ``('', column 12, where CPython and the text arm
	blame the whole call, from column 11.  No offset there is the call's alone,
	since the genexp covers everything from ``('' to ``)'', so the genexp
	records no range of its own and its construction is blamed on the call.
	Its clauses and element still record theirs.

	A parenthesized argument, ``f((x for x in y))'', ends before the call does,
	which is how the two are told apart."

	^ ((parent isKindOf: CallAst)
		and: [parent endPosition notNil
		and: [parent endPosition = self endPosition]])
			ifTrue: [parent]
			ifFalse: [self]

]

{ #category : 'Grail-IR Codegen' }
GeneratorExpAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	ComprehensionAst ___irReadsOf___: generators parts: { elt } into: aSet locals: localSet.
	^ self

]

{ #category : 'Grail-IR Codegen' }
GeneratorExpAst >> ___irRefusalDetail___: localSet [
	^ (ComprehensionAst ___irRefusal___: generators) ifNil: [#'GeneratorExpAst:other']

]

{ #category : 'code generation' }
GeneratorExpAst >> ___isAsyncGenexp___ [
	"PEP 530's actual rule, which is WIDER than the clauses: a generator
	expression is asynchronous if it contains ``async for'' or ``await''
	anywhere in its own scope -- including inside a nested LIST/SET/DICT
	comprehension in its element, which since the 3.12 inlining shares the
	scope.  test_nested_comp's run_list_inside_gen builds exactly that:
	``([... async for i in ait] for j in [10, 20])'' has a SYNC clause of
	its own, yet upstream makes it an async generator, and ``async for x in
	gen'' over it must work.  The clause-only test materialised it to a
	list, and the loop then said ``'async for' requires an object with
	__aiter__ method, got list''.

	A nested GENERATOR EXPRESSION is its own scope and does NOT leak
	asynchrony outward -- run_gen_inside_gen iterates the outer one with a
	plain sync clause and expects that to work -- so the walk stops at
	GeneratorExpAst, FunctionDefAst and LambdaAst boundaries."

	^ self ___subtreeHasAsyncConstruct___: (Array with: elt with: generators)

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___isComprehension___: aNode [
	"Is aNode a comprehension or generator expression -- a node whose clauses'
	targets bind in a scope of its own (or, inlined, in the function's)?"

	^ (aNode isKindOf: ListCompAst)
		or: [(aNode isKindOf: SetCompAst)
		or: [(aNode isKindOf: DictCompAst)
		or: [aNode isKindOf: GeneratorExpAst]]]

]

{ #category : 'Grail-declaration checks' }
GeneratorExpAst >> ___noteNamesIn___: aScope [

	aScope visitComprehension: self

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___ownScopeBoundNames___ [
	"The names this generator expression's own scope binds, as Symbols: its
	clauses' targets, and those of every list, set or dict comprehension
	inlined in it, which PEP 709 gives this scope's slots.  A walrus target is
	not one: it binds in the enclosing function."

	| names |
	names := self ___targetNamesOf___: self.
	self ___ownScopeNodesDo___: [:n |
		((self ___isComprehension___: n) and: [(n isKindOf: GeneratorExpAst) not])
			ifTrue: [names addAll: (self ___targetNamesOf___: n)]].
	^ names

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___ownScopeNodesDo___: aBlock [
	"Evaluate aBlock with every node that runs in this generator expression's
	OWN scope: its clauses but the first iterable, which runs outside it, and
	its element (___scopeNodesIn___:do:)."

	generators doWithIndex: [:g :i |
		i > 1 ifTrue: [self ___scopeNodesIn___: g iter do: aBlock].
		self ___scopeNodesIn___: g target do: aBlock.
		self ___scopeNodesIn___: g ifs do: aBlock].
	self ___scopeNodesIn___: elt do: aBlock

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___pythonSpellingsOf___: aCollection [
	"aCollection's names as Strings, as CPython spells them -- the parser's
	renamed wildcard (NameAst class >> ___isUnderscoreBinding___:) is ``_''
	again -- sorted by code point, as CPython sorts co_freevars and
	co_cellvars (#2821)."

	^ ((aCollection asArray collect: [:each |
		(NameAst ___isUnderscoreBinding___: each)
			ifTrue: ['_']
			ifFalse: [each asString]])
				asSortedCollection: [:a :b | (a @env1:___codePointCompare___: b) <= 0]) asArray

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___readsIn___: aNode bound: boundNames into: aSet [
	"Add to aSet, as Symbols, the names read (or stored) anywhere in aNode that
	no scope between this generator expression and the mention binds;
	boundNames are the ones bound on the way so far.  A lambda's defaults run
	where it stands and its body with its parameters and walrus targets bound;
	a comprehension's first iterable runs where it stands and the rest with its
	targets bound (___readsInScopeOf___:bound:into:)."

	| ivars |
	aNode isNil ifTrue: [^ self].
	(aNode isKindOf: AbstractNode) ifFalse: [
		((aNode isKindOf: Collection) and: [(aNode isKindOf: CharacterCollection) not])
			ifTrue: [aNode do: [:each | self ___readsIn___: each bound: boundNames into: aSet]].
		^ self].
	(aNode isKindOf: NameAst) ifTrue: [
		(boundNames includes: aNode id asSymbol) ifFalse: [aSet add: aNode id asSymbol].
		^ self].
	(aNode isKindOf: LambdaAst) ifTrue: [ | inner |
		aNode args ifNotNil: [:a |
			self ___readsIn___: a defaults bound: boundNames into: aSet.
			self ___readsIn___: a kw_defaults bound: boundNames into: aSet].
		inner := boundNames copy.
		aNode ___coParameterNames___ do: [:p | inner add: p asSymbol].
		(aNode writes ifNil: [#()]) do: [:w | inner add: w asSymbol].
		^ self ___readsIn___: aNode body bound: inner into: aSet].
	(self ___isComprehension___: aNode) ifTrue: [
		(aNode generators ifNil: [#()]) isEmpty ifFalse: [
			self ___readsIn___: aNode generators first iter bound: boundNames into: aSet].
		^ self ___readsInScopeOf___: aNode bound: boundNames into: aSet].
	ivars := aNode class allInstVarNames.
	1 to: ivars size do: [:i |
		(ivars at: i) == #'parent' ifFalse: [
			self ___readsIn___: (aNode instVarAt: i) bound: boundNames into: aSet]]

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___readsInScopeOf___: aComprehension bound: boundNames into: aSet [
	"___readsIn___:bound:into: over the parts of aComprehension that run in its
	own scope -- everything but its first iterable -- with its targets added to
	boundNames."

	| inner ivars |
	inner := boundNames copy.
	inner addAll: (self ___targetNamesOf___: aComprehension).
	(aComprehension generators ifNil: [#()]) doWithIndex: [:g :i |
		i > 1 ifTrue: [self ___readsIn___: g iter bound: inner into: aSet].
		self ___readsIn___: g target bound: inner into: aSet.
		self ___readsIn___: g ifs bound: inner into: aSet].
	ivars := aComprehension class allInstVarNames.
	1 to: ivars size do: [:i | | iv |
		iv := ivars at: i.
		(iv == #'parent' or: [iv == #'generators']) ifFalse: [
			self ___readsIn___: (aComprehension instVarAt: i) bound: inner into: aSet]]

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___scopeNodesIn___: aNode do: aBlock [
	"Evaluate aBlock with aNode and every node under it that runs in the same
	scope.  A nested lambda or generator expression is passed to aBlock, but
	only the parts of it that run where it stands are entered: a lambda's
	defaults, a generator expression's first iterable.  A list, set or dict
	comprehension is entered whole: it is inlined (PEP 709)."

	| ivars |
	aNode isNil ifTrue: [^ self].
	(aNode isKindOf: AbstractNode) ifFalse: [
		((aNode isKindOf: Collection) and: [(aNode isKindOf: CharacterCollection) not])
			ifTrue: [aNode do: [:each | self ___scopeNodesIn___: each do: aBlock]].
		^ self].
	aBlock value: aNode.
	(aNode isKindOf: LambdaAst) ifTrue: [
		^ aNode args ifNotNil: [:a |
			self ___scopeNodesIn___: a defaults do: aBlock.
			self ___scopeNodesIn___: a kw_defaults do: aBlock]].
	(aNode isKindOf: GeneratorExpAst) ifTrue: [
		^ (aNode generators ifNil: [#()]) isEmpty ifFalse: [
			self ___scopeNodesIn___: aNode generators first iter do: aBlock]].
	ivars := aNode class allInstVarNames.
	1 to: ivars size do: [:i |
		(ivars at: i) == #'parent' ifFalse: [
			self ___scopeNodesIn___: (aNode instVarAt: i) do: aBlock]]

]

{ #category : 'code generation' }
GeneratorExpAst >> ___subtreeHasAsyncConstruct___: node [
	| isScope |
	node isNil ifTrue: [^ false].
	node isString ifTrue: [^ false].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each |
			(self ___subtreeHasAsyncConstruct___: each) ifTrue: [^ true]].
		^ false].
	(node isKindOf: AbstractNode) ifFalse: [^ false].
	isScope := (node isKindOf: GeneratorExpAst)
		or: [(node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]].
	isScope ifTrue: [^ false].
	(node isKindOf: AwaitAst) ifTrue: [^ true].
	((node isKindOf: ComprehensionAst) and: [node is_async = 1]) ifTrue: [^ true].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___subtreeHasAsyncConstruct___: (node instVarAt: i))
				ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-scoping' }
GeneratorExpAst >> ___targetNamesOf___: aComprehension [
	"The names aComprehension's clauses bind, as an IdentitySet of Symbols
	(___bindingsOf___:into:)."

	| names |
	names := IdentitySet new.
	(aComprehension generators ifNil: [#()]) do: [:g |
		self ___bindingsOf___: g target into: names].
	^ names

]

{ #category : 'code generation' }
GeneratorExpAst >> elt [
	^elt

]

{ #category : 'code generation' }
GeneratorExpAst >> elt: newValue [
	elt := newValue

]

{ #category : 'Grail-code generation' }
GeneratorExpAst >> emitPyCodeExprOn: aStream qualname: aQualname [
	"The PyCode this generator expression's generator answers for gi_code (or
	an async one's ag_code), as LambdaAst >> printSmalltalkOn: spells a
	lambda's: PyCode class >> genexprQualname:filename:firstlineno: -- name
	``<genexpr>'', one positional parameter, CPython's ``.0'' -- with the
	qualname, file and line, then co_flags, co_varnames, and co_cellvars and
	co_freevars when there are any.  printSmalltalkOn: emits it inside the
	niladic block withBlock:name:qualname:code: takes, so it is built on the
	first read, not per generator (#2822).

	Not ``PyCode @env0:name:'', which the frame walk reads as a nested def:
	see that constructor's comment."

	| cells free |
	cells := self ___coCellvars___.
	free := self ___coFreevars___.
	"One parenthesis for the co_varnames setter, and one each for the
	co_cellvars and co_freevars setters there will be."
	aStream nextPut: $(.
	cells isEmpty ifFalse: [aStream nextPut: $(].
	free isEmpty ifFalse: [aStream nextPut: $(].
	aStream
		nextPutAll: '((PyCode @env0:genexprQualname: ''';
		nextPutAll: aQualname asString;
		nextPutAll: ''' filename: '.
	self emitSourceFilenameLiteralOn: aStream.
	aStream
		nextPutAll: ' firstlineno: '; nextPutAll: (self beginLine ifNil: [0]) printString;
		nextPutAll: ') @env0:___setFlags___: ';
		nextPutAll: self ___coFlags___ printString;
		nextPutAll: ') @env0:___setVarnames___: #('.
	self ___coVarnames___ do: [:each |
		aStream nextPutAll: ' '''; nextPutAll: each; nextPutAll: ''''].
	aStream nextPutAll: ' ))'.
	cells isEmpty ifFalse: [
		aStream nextPutAll: ' @env0:___setCellvars___: #('.
		cells do: [:each |
			aStream nextPutAll: ' '''; nextPutAll: each; nextPutAll: ''''].
		aStream nextPutAll: ' ))'].
	free isEmpty ifFalse: [
		aStream nextPutAll: ' @env0:___setFreevars___: #('.
		free do: [:each |
			aStream nextPutAll: ' '''; nextPutAll: each; nextPutAll: ''''].
		aStream nextPutAll: ' ))']

]

{ #category : 'code generation' }
GeneratorExpAst >> generators [
	^generators

]

{ #category : 'code generation' }
GeneratorExpAst >> generators: newValue [
	generators := newValue

]

{ #category : 'code generation' }
GeneratorExpAst >> printSmalltalkOn: aStream [
	"(expr for t in iter [if c]* ...) -- a real generator, both forms.

	BOTH branches below emit the same shape: a generator object whose body
	yields each element, wrapped in a block that binds the OUTERMOST
	iterable at construction.  They differ only in which generator class
	and which yield selector.

	HISTORY, because the two arrived years apart and the second is the
	whole point of this method.

	The synchronous form used to MATERIALISE, into an OrderedCollection:
	Grail had no first-class generator, and draining eagerly is right for
	every consumer that drains anyway -- ``sum(...)'', ``list(...)'',
	``for x in (...)'' -- which is most of them.  It is wrong for every
	consumer that does not, and the ways it was wrong were not subtle:

	  * ``any(p(x) for x in xs)'' ran p over ALL of xs instead of stopping
	    at the first true one, so a walrus in the element expression came
	    back holding the LAST value rather than the matching one
	    (test_named_expressions scope_03);
	  * a genexp over an unbounded source could not be written at all;
	  * ``type((x for x in [1]))'' answered ``list'';
	  * construction consumed a one-shot iterator to exhaustion;
	  * ``send''/``throw''/``close'' were absent.

	ASYNC came first, and not by choice.  ``(x async for x in ait)''
	answers an async generator upstream, and the eager OrderedCollection
	answered a LIST -- which worked only while ``async for'' was compiled
	as a synchronous ``for'', because a list is synchronously iterable.
	Once async iteration became real the accident ended: test_coroutines'
	test_comp_3 does

	    gen = (i + 1 async for i in f([10, 20]))
	    return [g + 100 async for g in gen]

	and the second comprehension raised ``'async for' requires an object
	with __aiter__ method, got list''.  So the async form was given a
	PythonAsyncGenerator -- which is not a workaround but the correct
	semantics -- and the synchronous form was left alone on purpose,
	because its blast radius is every genexp in the corpus and correcting
	it deserved to be its own change rather than a side effect.

	This is that change.  ``___gen___'' is rebound inside the block to the
	generator, and for the async case that is exactly right: an await in
	the expression's own clauses must suspend the GENERATOR, and its
	consumer awaits the generator in turn."
	| gxTemp depth p savedScopeDepth |
	"The clauses and the element are emitted inside this genexpr's scope frame,
	so a lambda or genexpr nested in them is named through it --
	``<genexpr>.<lambda>'' (#1522).  The outermost iterable is not: it is
	evaluated in the enclosing scope, and emitted outside the frame.

	Depth-named because nested genexps nest these wrappers and Smalltalk
	blocks may not shadow an outer block's parameter."
	depth := 0.
	p := parent.
	[p notNil] whileTrue: [
		(p isKindOf: GeneratorExpAst) ifTrue: [depth := depth + 1].
		p := p parent].
	gxTemp := '___gxsrc' , depth printString , '___'.
	self ___isAsyncGenexp___ ifTrue: [
		"The OUTERMOST iterable is evaluated AT CREATION, in the enclosing
		scope -- CPython's rule for every comprehension kind, and for a lazy
		genexp the only correct reading of a loop variable it references:

		    gens = [(i async for i in asynciter(range(j))) for j in [3, 5]]

		builds two generators over range(3) and range(5).  Evaluated inside
		the withBlock: body (as this emission used to), both closed over the
		SAME j temp and read it after the loop finished: range(5) twice
		(test_nested_comp's run_gen_inside_list).  So the iterable is bound
		into a wrapper-block parameter here, at construction; the parameter
		is depth-named -- see above."
		aStream nextPutAll: '([:'; nextPutAll: gxTemp; nextPutAll: ' |'; lf; increaseIndent.
		aStream nextPutAll: '(PythonAsyncGenerator @env1:withBlock: [:___gen___ |'; lf; increaseIndent.
		savedScopeDepth := CallAst ___pushScope___: self kind: #genexpr name: '<genexpr>'.
		[ComprehensionAst
				emitGenerators: generators
				from: 1
				on: aStream
				innerBody: [
					aStream nextPutAll: '(___gen___ @env1:___asyncHandOver___: ('.
					elt printSmalltalkOn: aStream.
					aStream nextPutAll: ')) @env1:___suspend___.'; lf.
				]
				outerSource: ((generators at: 1) is_async = 1
				ifTrue: [gxTemp]
				ifFalse: [self ___checkedSourceFor___: gxTemp])]
			ensure: [CallAst ___restoreScopeDepth___: savedScopeDepth].
		aStream nextPutAll: 'None'; lf.
		aStream decreaseIndent; nextPutAll: '] name: ''<genexpr>'' qualname: '''.
		aStream nextPutAll: (CallAst ___qualnameFor___: self name: '<genexpr>').
		aStream nextPutAll: ''' code: ['.
		self emitPyCodeExprOn: aStream qualname: (CallAst ___qualnameFor___: self name: '<genexpr>').
		aStream nextPutAll: '])'; lf.
		aStream decreaseIndent; nextPutAll: '] @env0:value: '.
		"When the FIRST clause is async, aiter() runs at CREATION -- CPython
		calls __aiter__ on the outermost iterable while the genexp is being
		built, which is why ``(x async for x in None)'' raises its TypeError
		from the enclosing statement even when the genexp is never consumed
		(test_async_gen_expression_incorrect).  The wrapper-block value is
		then already an ASYNC ITERATOR, and emitGenerators' outerSource path
		binds it directly rather than aiter-ing twice.  A SYNC first clause is
		iter()'d at creation the same way, and once: measured on 3.14,
		``((a, b) for a in None async for b in ait())'' raises at
		construction, and its iterable's __iter__ runs once in all."
		(generators at: 1) is_async = 1
			ifTrue: [
				aStream nextPutAll: '(PythonCoroutine @env1:___grailAiter___: '.
				(generators at: 1) iter printSmalltalkWithParenthesisOn: aStream.
				aStream nextPutAll: ')']
			ifFalse: [
				aStream nextPutAll: '('.
				(generators at: 1) iter printSmalltalkWithParenthesisOn: aStream.
				aStream nextPutAll: ' __iter__)'].
		aStream nextPutAll: ')'.
		^ self].
	"The SYNCHRONOUS form, the same shape one class down: a real
	PythonGenerator whose body yields each element.  The wrapper block
	binds the outermost iterable at CONSTRUCTION for the reason spelled
	out above, and calls __iter__ on it there too -- CPython's rule, and
	what makes ``(x for x in None)'' raise its TypeError from the
	enclosing statement rather than from the first next().  The body
	iterates that iterator as it is, without a second __iter__: an
	iterator need not have one (test_genexpr_only_calls_dunder_iter_once)."
	aStream nextPutAll: '([:'; nextPutAll: gxTemp; nextPutAll: ' |'; lf; increaseIndent.
	aStream nextPutAll: '(PythonGenerator @env1:withBlock: [:___gen___ |'; lf; increaseIndent.
	savedScopeDepth := CallAst ___pushScope___: self kind: #genexpr name: '<genexpr>'.
	[ComprehensionAst
			emitGenerators: generators
			from: 1
			on: aStream
			innerBody: [
				aStream nextPutAll: '(___gen___ @env1:___handOver___: ('.
				elt printSmalltalkOn: aStream.
				aStream nextPutAll: ')) @env1:___suspend___.'; lf.
			]
			outerSource: (self ___checkedSourceFor___: gxTemp)]
		ensure: [CallAst ___restoreScopeDepth___: savedScopeDepth].
	aStream nextPutAll: 'None'; lf.
	aStream decreaseIndent; nextPutAll: '] name: ''<genexpr>'' qualname: '''.
	aStream nextPutAll: (CallAst ___qualnameFor___: self name: '<genexpr>').
	aStream nextPutAll: ''' code: ['.
	self emitPyCodeExprOn: aStream qualname: (CallAst ___qualnameFor___: self name: '<genexpr>').
	aStream nextPutAll: '])'; lf.
	aStream decreaseIndent; nextPutAll: '] @env0:value: ('.
	(generators at: 1) iter printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: ' __iter__))'

]
