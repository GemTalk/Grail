"https://docs.python.org/3/library/ast.html#ast.While

A while loop.

test holds the condition.
body is a list of nodes.
orelse is a list of nodes for the else clause.

Example:
>>> print(ast.dump(ast.parse('while x:\\n    ...\\nelse:\\n    ...'), indent=4))
Module(
    body=[
        While(
            test=Name(id='x', ctx=Load()),
            body=[Expr(value=Constant(value=Ellipsis))],
            orelse=[Expr(value=Constant(value=Ellipsis))])])

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      StatementAst
        WhileAst(test body orelse)

"
Class {
	#name : 'WhileAst',
	#superclass : 'StatementAst',
	#instVars : [
		'test',
		'body',
		'orelse'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Annotations' }
WhileAst >> ___addScopeAnnotationsTo___: aCollection [

	body ___addScopeAnnotationsTo___: aCollection.
	orelse ifNotNil: [:suite | suite ___addScopeAnnotationsTo___: aCollection]

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___emitIRStatementOn___: aBuilder [
	"The text path's exception-based loop, shape for shape:

	  [[(test) ___isTruthy___] whileTrue: [
	      [body] @env0:on: PythonContinue do: [:___ex___ | nil].
	  ]] @env0:on: PythonBreak do: [:___ex___ | nil].

	The whileTrue: is inlined (COMPAR_WHILE_TRUE); the on:do: sends are real
	env-0 sends over real blocks, so PythonBreak / PythonContinue signalled in
	the body unwind exactly as they do for a text-compiled loop."

	| outerBlk |
	aBuilder atNode: self.
	outerBlk := aBuilder inBlockDo: [
		| condBlk iterBlk |
		condBlk := aBuilder inBlockDo: [
			aBuilder add: (aBuilder
				send: #'___isTruthy___'
				to: (test ___emitIRValueOn___: aBuilder)
				with: { })].
		iterBlk := aBuilder inBlockDo: [
			| bodyBlk |
			bodyBlk := aBuilder inBlockDo: [body ___emitIRStatementsOn___: aBuilder].
			aBuilder add: (aBuilder
				send: #on:do:
				to: bodyBlk
				with: { aBuilder globalNamed: #PythonContinue.
					aBuilder handlerBlockNamed: #'___ex___' }
				env: 0)].
		aBuilder add: (aBuilder whileTrue: condBlk do: iterBlk).
		"while-else (cut 68): the block answers false when the test ran out,
		and the else clause runs after the handler; see
		___emitIRBreakHandlerFor___:else:on:."
		self ___irElseStatements___ isEmpty ifFalse: [aBuilder add: aBuilder falseLit]].
	self ___emitIRBreakHandlerFor___: outerBlk else: self ___irElseStatements___ on: aBuilder.
	^ self

]

{ #category : 'Grail-compile warnings' }
WhileAst >> ___finallyContextFor___: anInstVarName in: aContext [
	"The loop body is a loop context: a ``break'' or ``continue'' in it leaves
	the loop, not an enclosing finally.  The else clause is not."

	^ anInstVarName == #'body' ifTrue: [#loop] ifFalse: [aContext]

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___irEligibleStatementLocals___: localNames [
	"A while loop with no else clause, an emittable test, and an all-emittable
	body.  while-else stays on text (its break-skips-else placement is its own
	shape)."

	"An else clause (cut 68) is emittable when its statements are: it runs
	after the PythonBreak handler, when no break ended the loop, as the text
	places it."
	((self ___irElseStatements___) allSatisfy: [:s | s ___irEligibleStatementLocals___: localNames])
		ifFalse: [^ false].
	(test ___irEligibleValueLocals___: localNames) ifFalse: [^ false].
	((body isKindOf: BlockAst) or: [body isKindOf: SuiteAst]) ifFalse: [^ false].
	^ body ___irEligibleStatementsWithLocals___: localNames

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___irElseStatements___ [
	"The else clause's statements -- an Array or a SuiteAst, or nil."

	orelse isNil ifTrue: [^ #()].
	(orelse isKindOf: SuiteAst) ifTrue: [^ orelse body ifNil: [#()]].
	^ orelse

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___irFlowBound___: boundIn locals: localSet [
	"The test's reads must be bound at entry (it runs before any iteration).
	The body walks from boundIn: a name bound late in one iteration is not
	known bound at the top of the next, so a read there is refused.  The loop
	may run zero times, so nothing the body binds survives it."

	| entry bodyOut breakSets after |
	(self ___irFlowReadsBound___: test in: boundIn locals: localSet)
		ifFalse: [^ nil].
	"A walrus in the test (``while (chunk := read()):'', cut 69) is bound
	before the body, the else and whatever follows: the test runs at least
	once."
	entry := boundIn copy.
	(test ___irWalrusTargetNames___: localSet) do: [:n | entry add: n].
	breakSets := AbstractNode ___irCollectBreakSetsDuring___: [
		bodyOut := body ___irFlowBound___: entry locals: localSet].
	bodyOut isNil ifTrue: [^ nil].
	"The else clause (cut 68): from the entry set, its bindings not surviving
	(a break skips it)."
	(self ___irFlowBoundElse___: entry locals: localSet) isNil ifTrue: [^ nil].
	"``while True:'' (cut 71) never exits through its test: what is bound after
	it is what EVERY break had bound (a body ending in return answers all
	locals and cannot reach here); no break means nothing after the loop is
	reachable.  Any other test can be false on the first evaluation, so only
	the entry set survives."
	self ___irTestIsConstantTrue___ ifFalse: [^ entry].
	breakSets isEmpty ifTrue: [^ localSet copy].
	after := breakSets first.
	breakSets allButFirst do: [:s | after := self ___irFlowMeet___: after with: s].
	^ after

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___irFlowBoundElse___: boundIn locals: localSet [
	| bound |
	bound := boundIn.
	(self ___irElseStatements___) do: [:s |
		bound := s ___irFlowBound___: bound locals: localSet.
		bound isNil ifTrue: [^ nil]].
	^ bound

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	test ___irReadLocalNamesInto___: aSet locals: localSet.
	body ___irReadLocalNamesInto___: aSet locals: localSet.
	(self ___irElseStatements___) do: [:s | s ___irReadLocalNamesInto___: aSet locals: localSet].
	^ self

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___irRefusalDetail___: localSet [
	"Every other exit of the predicate is a child the walk names first -- the
	test, a body or else statement -- so what is left is an INVARIANT (P1.3):
	parseWhile wraps the body in a SuiteAst, and when it did the predicate and
	the walk have drifted."

	((body isKindOf: BlockAst) or: [body isKindOf: SuiteAst])
		ifFalse: [^ #'invariant:WhileAst-bodyShape'].
	^ #'invariant:WhileAst-noReason'

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___irTestIsConstantTrue___ [
	"``while True:'' / ``while 1:'' -- a literal that is truthy."

	(test isKindOf: ConstantAst) ifFalse: [^ false].
	test value == true ifTrue: [^ true].
	^ (test value isKindOf: Integer) and: [test value ~= 0]

]

{ #category : 'Grail-IR Codegen' }
WhileAst >> ___irWriteLocalNamesInto___: aSet locals: localSet [
	body ___irWriteLocalNamesInto___: aSet locals: localSet.
	(self ___irElseStatements___) do: [:s | s ___irWriteLocalNamesInto___: aSet locals: localSet].
	^ self

]

{ #category : 'Grail-other' }
WhileAst >> body [
	^body

]

{ #category : 'Grail-other' }
WhileAst >> body: newValue [
	body := newValue

]

{ #category : 'Grail-other' }
WhileAst >> orelse [
	^orelse

]

{ #category : 'Grail-other' }
WhileAst >> orelse: newValue [
	orelse := newValue

]

{ #category : 'Grail-other' }
WhileAst >> printSmalltalkOn: aStream [
	"Wrap the per-iteration body in a PythonContinue handler and the
	whole loop in a PythonBreak handler, mirroring ForAst's structure
	so `break` / `continue` inside the loop body behave correctly
	without escaping the enclosing method."

	| hasElse |
	hasElse := orelse notNil and: [orelse size > 0].
	hasElse ifTrue: [aStream nextPut: $(].
	aStream nextPutAll: '['; lf; increaseIndent.
	aStream nextPut: $[.
	test printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: ' ___isTruthy___] whileTrue: ['; increaseIndent; lf.
	aStream nextPutAll: '['; lf; increaseIndent.
	body printSmalltalkOn: aStream.
	aStream decreaseIndent; nextPutAll: '] @env0:on: PythonContinue do: [:___ex___ | nil].'; lf.
	aStream decreaseIndent; nextPutAll: '].'; lf.
	hasElse ifFalse: [
		aStream decreaseIndent; nextPutAll: '] @env0:on: PythonBreak do: [:___ex___ | nil].'.
		^ self].
	"Python while-else: the else body runs only when the loop terminates
	WITHOUT break -- and OUTSIDE this loop's PythonBreak handler.  The
	block answers false when the test ran out, the handler true when a
	break ended the loop, the same structure ForAst uses for for-else.  (It
	used to run unconditionally, after the handler, and then inside it,
	where a ``break'' IN the else clause was caught by this loop instead of
	leaving the enclosing one.)

	orelse may be either an Array of statements or a SuiteAst -- the parser
	produces both shapes depending on context.  Both respond to
	printSmalltalkOn:, so route through that rather than iterating
	directly."
	aStream nextPutAll: 'false'; lf.
	aStream decreaseIndent;
		nextPutAll: '] @env0:on: PythonBreak do: [:___ex___ | true]) ifFalse: ['; lf;
		increaseIndent.
	(orelse isKindOf: SuiteAst)
		ifTrue: [orelse printSmalltalkOn: aStream]
		ifFalse: [orelse do: [:stmt |
			stmt printSmalltalkOn: aStream.
			aStream lf]].
	aStream lf; decreaseIndent; nextPutAll: '].'

]

{ #category : 'Grail-other' }
WhileAst >> test [
	^test

]

{ #category : 'Grail-other' }
WhileAst >> test: newValue [
	test := newValue

]
