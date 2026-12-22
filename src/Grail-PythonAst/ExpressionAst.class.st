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
ExpressionAst >> ___compTargetNamesOf___: aComp into: aSet [
	"Add every target name aComp's clauses bind to aSet."

	(self ___nodeInstVar___: aComp named: #generators) ifNotNil: [:gens |
		gens do: [:g | self ___addCompTargetLeafNames___: g target into: aSet]]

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
