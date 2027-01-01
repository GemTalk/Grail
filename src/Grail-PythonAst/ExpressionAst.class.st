"https://docs.python.org/3/library/ast.html#ast.expr

Base class for all expression nodes in the AST.

Expressions are nodes that can be evaluated to produce a value.
All expression nodes inherit from this class.

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst

"
Class {
	#name : 'ExpressionAst',
	#superclass : 'AbstractLocationNode',
	#category : 'Grail-Parser'
}

{ #category : 'Grail-other' }
ExpressionAst class >> isAbstract [

	^self == ExpressionAst

]

{ #category : 'Grail-Code Generation' }
ExpressionAst >> ___addDeletedTargetsTo___: aCollection [
	"A name, attribute or subscript ``del'' target deletes itself; a tuple
	or list deletes its elements instead."

	aCollection add: self

]

{ #category : 'Grail-scoping' }
ExpressionAst >> ___bindingsOf___: aTarget into: aSet [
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

{ #category : 'Grail-generator code' }
ExpressionAst >> ___capturedTargets___ [
	"The targets of this comprehension or generator expression that a scope
	nested in it reads, as Symbols: a lambda's body, or a generator
	expression's own scope.  Each is a cell of the scope that holds them,
	which for a list, set or dict comprehension is the one around it (PEP
	709).  Measured on CPython 3.14: ``def f(r): return [lambda: x for x in
	r]'' has co_cellvars ('x',), and ``[x for x in r], (lambda: x)'' none."

	| captured |
	captured := IdentitySet new.
	self ___ownScopeNodesDo___: [:n |
		(n isKindOf: LambdaAst) ifTrue: [ | params |
			params := IdentitySet new.
			n ___coParameterNames___ do: [:p | params add: p asSymbol].
			(n writes ifNil: [#()]) do: [:w | params add: w asSymbol].
			self ___readsIn___: n body bound: params into: captured].
		(n isKindOf: GeneratorExpAst) ifTrue: [
			self ___readsInScopeOf___: n bound: IdentitySet new into: captured]].
	^ (self ___targetNamesOf___: self) select: [:each | captured includes: each]

]

{ #category : 'Grail-scoping' }
ExpressionAst >> ___compTargetNamesOf___: aComp into: aSet [
	"Add every target name aComp's clauses bind to aSet."

	(self ___nodeInstVar___: aComp named: #generators) ifNotNil: [:gens |
		gens do: [:g | self ___addCompTargetLeafNames___: g target into: aSet]]

]

{ #category : 'Grail-scoping' }
ExpressionAst >> ___isComprehension___: aNode [
	"Is aNode a comprehension or generator expression -- a node whose clauses'
	targets bind in a scope of its own (or, inlined, in the function's)?"

	^ (aNode isKindOf: ListCompAst)
		or: [(aNode isKindOf: SetCompAst)
		or: [(aNode isKindOf: DictCompAst)
		or: [aNode isKindOf: GeneratorExpAst]]]

]

{ #category : 'Grail-scoping' }
ExpressionAst >> ___namesBoundBy___: aNode holding: aChild [
	"The names aNode binds for a scope nested in it through aChild, as that
	scope's free variables see them: a lambda's parameters and walrus targets
	when aChild is its body, a comprehension's targets, and a def's parameters
	and locals when aChild is in its body.  Empty for anything else, a class
	body included.  A lambda's free-variable walk asks it of every scope
	around the lambda; a generator expression's asks it of a def or a lambda,
	and answers a comprehension itself (GeneratorExpAst >>
	___freeVariableSymbols___)."

	| names |
	names := IdentitySet new.
	((aNode isKindOf: LambdaAst) and: [aNode body == aChild]) ifTrue: [
		"The PARAMETERS, not ___coVarnames___: that also lists the targets of
		a comprehension inlined in aNode, which are scoped to the comprehension
		and bind nothing for a sibling scope (#1698)."
		aNode ___coParameterNames___ do: [:n | names add: n asSymbol].
		(aNode writes ifNil: [#()]) do: [:n | names add: n asSymbol]].
	((aNode isKindOf: ListCompAst)
		or: [(aNode isKindOf: DictCompAst)
		or: [(aNode isKindOf: SetCompAst)
		or: [aNode isKindOf: GeneratorExpAst]]]) ifTrue: [
			self ___compTargetNamesOf___: aNode into: names].
	((aNode isKindOf: FunctionDefAst) and: [aNode ___bodyHolds___: aChild]) ifTrue: [
		aNode body ifNotNil: [:b |
			(b respondsTo: #variables) ifTrue: [
				(b variables ifNil: [#()]) do: [:v | names add: v asSymbol]]].
		aNode allParameterNames do: [:p | names add: p asSymbol]].
	^ names

]

{ #category : 'Grail-scoping' }
ExpressionAst >> ___namesDeclaredGlobalBy___: aNode holding: aChild [
	"The names aNode declares ``global'' for a scope nested in it through
	aChild: a def's global declarations when aChild is in its body, else
	none.  Such a name is a global in every scope nested there that does not
	bind it, so it is no free variable of theirs."

	| b |
	((aNode isKindOf: FunctionDefAst) and: [aNode ___bodyHolds___: aChild])
		ifFalse: [^ #()].
	b := aNode body.
	(b isNil or: [(b respondsTo: #globalNames) not]) ifTrue: [^ #()].
	^ (b globalNames ifNil: [#()]) collect: [:n | n asSymbol]

]

{ #category : 'Grail-scoping' }
ExpressionAst >> ___ownScopeNodesDo___: aBlock [
	"Evaluate aBlock with every node that runs in the OWN scope of this
	comprehension or generator expression: its clauses but the first iterable,
	which runs outside it, and its elements (___scopeNodesIn___:do:)."

	| ivars |
	self generators doWithIndex: [:g :i |
		i > 1 ifTrue: [self ___scopeNodesIn___: g iter do: aBlock].
		self ___scopeNodesIn___: g target do: aBlock.
		self ___scopeNodesIn___: g ifs do: aBlock].
	ivars := self class allInstVarNames.
	1 to: ivars size do: [:i | | iv |
		iv := ivars at: i.
		(iv == #'parent' or: [iv == #'generators']) ifFalse: [
			self ___scopeNodesIn___: (self instVarAt: i) do: aBlock]]

]

{ #category : 'Grail-scoping' }
ExpressionAst >> ___readsIn___: aNode bound: boundNames into: aSet [
	"Add to aSet, as Symbols, the names read (or stored) anywhere in aNode that
	no scope between this comprehension and the mention binds;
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
ExpressionAst >> ___readsInScopeOf___: aComprehension bound: boundNames into: aSet [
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
ExpressionAst >> ___scopeNodesIn___: aNode do: aBlock [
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

{ #category : 'Grail-scoping' }
ExpressionAst >> ___targetNamesOf___: aComprehension [
	"The names aComprehension's clauses bind, as an IdentitySet of Symbols
	(___bindingsOf___:into:)."

	| names |
	names := IdentitySet new.
	(aComprehension generators ifNil: [#()]) do: [:g |
		self ___bindingsOf___: g target into: names].
	^ names

]
