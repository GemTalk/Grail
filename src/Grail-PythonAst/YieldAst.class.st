"https://docs.python.org/3/library/ast.html#ast.Yield

A yield expression.

value is what is yielded (can be None).

Example:
>>> print(ast.dump(ast.parse('yield x', mode='eval'), indent=4))
Expression(
    body=Yield(value=Name(id='x', ctx=Load())))

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        YieldAst(value)

"
Class {
	#name : 'YieldAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'value'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-validation' }
YieldAst >> ___annotationScopeOffender___ [
	^ self

]

{ #category : 'Grail-validation' }
YieldAst >> ___annotationScopeRefusalName___ [
	^ 'yield expression'

]

{ #category : 'Grail-IR Codegen' }
YieldAst >> ___emitIRValueOn___: aBuilder [
	"``((___gen___ @env1:___handOver___: v) @env1:___suspend___)'' -- the text's
	sends, to the wrapper block's argument.  Its value is what send() passed in (None for a plain
	next()).  Outside a wrapped body there is no ___gen___: the text falls to
	a compile error there, the IR build raises and the seam falls back."

	| gen v |
	gen := aBuilder genLeaf.
	gen isNil ifTrue: [
		^ Error signal: 'IR codegen: yield outside a generator body'].
	v := value isNil
		ifTrue: [aBuilder globalNamed: #None]
		ifFalse: [value ___emitIRValueOn___: aBuilder].
	aBuilder atNode: self.
	^ aBuilder
		send: #'___suspend___'
		to: (aBuilder send: self ___irYieldSelector___ to: (aBuilder var: gen) with: { v } env: 1)
		with: { } env: 1

]

{ #category : 'Grail-other' }
YieldAst >> ___emitSmalltalkOn___: aStream [
	"``yield expr`` — emits two sends to the surrounding generator
	proxy: ___handOver___: gives it ``expr`` for the consumer, and
	___suspend___ suspends the producer until the next ``__next__``
	resumes us.  Two, so the suspended body does not keep ``expr``.

	The ``___gen___`` name is the parameter bound by the wrapper
	block FunctionDefAst emits for generator functions (see
	``isGenerator`` / ``emitGeneratorWrapperOn:``).  Outside a
	generator function the surrounding codegen never wraps with
	that block, so ``yield`` at module top level (or in an
	expression context outside a def) will fall through to a
	Smalltalk compile error on the unbound ``___gen___`` — the
	closest analog of Python's ``SyntaxError: 'yield' outside
	function``."

	| fn selector |
	"An ASYNC generator's yield must be TAGGED.  Its body suspends for two
	unrelated reasons -- ``yield'' (which ends the current __anext__) and
	``await'' (which must travel past __anext__ out to the event loop) -- and
	both arrive at the consumer through ___suspend___, so the value is otherwise
	ambiguous and a suspension would be reported as an iteration item.
	___asyncHandOver___: wraps it; see PyAsyncYield and PythonAsyncGenerator.

	Gated on the ENCLOSING function rather than on the presence of ``await''
	anywhere, because the two questions are independent: a body with no await at
	all is still an async generator, and its yields still have to be
	distinguishable from any await a nested delegation might introduce later.

	CallAst functionBeingCompiled is nil at module scope, where ``yield'' is a
	Python SyntaxError anyway and the emitted ___gen___ is unbound -- the same
	Smalltalk compile error the synchronous path has always produced there."
	fn := CallAst functionBeingCompiled.
	selector := (fn notNil
		and: [(fn respondsTo: #'isAsync')
			and: [fn isAsync and: [fn isGenerator]]])
		ifTrue: ['___asyncHandOver___: ']
		ifFalse: ['___handOver___: '].
	aStream nextPutAll: '((___gen___ @env1:' , selector.
	value isNil
		ifTrue: [aStream nextPutAll: 'None']
		ifFalse: [value printSmalltalkWithParenthesisOn: aStream].
	aStream nextPutAll: ') @env1:___suspend___)'

]

{ #category : 'Grail-IR Codegen' }
YieldAst >> ___irEligibleValueLocals___: localNames [
	"``yield'' / ``yield v'' with an emittable operand.  Only reachable inside a
	def the seam admits as a generator (cut 53): the surrounding
	___emitIRWrappedBodyOn___: binds the ___gen___ leaf this sends to."

	^ value isNil or: [value ___irEligibleValueLocals___: localNames]

]

{ #category : 'Grail-IR Codegen' }
YieldAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	value ifNotNil: [value ___irReadLocalNamesInto___: aSet locals: localSet].
	^ self

]

{ #category : 'Grail-IR Codegen' }
YieldAst >> ___irYieldSelector___ [
	"printSmalltalkOn:'s selector choice: ___asyncHandOver___: inside an ASYNC
	generator (the yield must be distinguishable from an await travelling
	through the same suspension), ___handOver___: otherwise.  Gated on the
	enclosing function exactly as the text is."

	| fn |
	fn := CallAst functionBeingCompiled.
	^ (fn notNil
		and: [(fn respondsTo: #'isAsync')
			and: [fn isAsync and: [fn isGenerator]]])
		ifTrue: [#'___asyncHandOver___:']
		ifFalse: [#'___handOver___:']

]

{ #category : 'Grail-traceback' }
YieldAst >> printSmalltalkOn: aStream [
	"Recorded, then emitted -- see AbstractNode >> ___recordingPrintSmalltalkOn___:."

	^ self ___recordingPrintSmalltalkOn___: aStream

]

{ #category : 'Grail-other' }
YieldAst >> value [
	^value

]

{ #category : 'Grail-IR Codegen' }
YieldAst >> value: newValue [
	value := newValue

]
