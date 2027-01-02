"Defers an ``except <expr>:' target until an exception is actually raised.

``block' evaluates the (already validated) handler expression; the result
is memoised in ``selector' so re-entering the same handler search does not
re-run a side-effecting expression.  Instances are produced by TryAst's
code generation and are never seen by Python code."
Class {
	#name : 'PyLazyExceptSelector',
	#superclass : 'Object',
	#instVars : [
		'block',
		'selector',
		'evaluated',
		'shieldToken',
		'tryToken'
	],
	#category : 'Grail-Runtime'
}

{ #category : 'Grail-Private' }
PyLazyExceptSelector class >> on: aBlock [
	"aBlock answers the handler target (an exception class or ExceptionSet),
	already passed through BaseException class >> ___pyExceptType___:."

	^ self new _setBlock: aBlock

]

{ #category : 'Grail-Private' }
PyLazyExceptSelector class >> on: aBlock firstFor: aToken [
	"As on:, for the first of several clauses of the try activation aToken
	stands for.  Nothing shields it, but it tells the later ones what it was
	asked about (handles:)."

	^ self new _setBlock: aBlock firstFor: aToken

]

{ #category : 'Grail-Private' }
PyLazyExceptSelector class >> on: aBlock shieldedFor: aToken [
	"As on:, plus the TRY ACTIVATION this clause belongs to.

	Python's except clauses are alternatives for the try BODY only, so an
	exception raised inside one clause's handler must not be caught by a later
	clause of the same try.  They compile to nested protected blocks, where the
	later handlers' on:do: enclose the earlier handlers' bodies, so the shield
	has to say no explicitly.

	The token identifies the try ACTIVATION -- a fresh object each time the try
	is entered, shared by that try's clauses through a temp of the enclosing
	frame (TryAst >> ___tryTokenTempName___).  handles: says what it holds."

	^ self @env0:new _setBlock: aBlock shieldFor: aToken

]

{ #category : 'Grail-Exception Selector' }
PyLazyExceptSelector >> ___handlesForOldToken___: anException [
	"handles: for a try whose token is a plain object, as they were compiled
	before the token kept what the first clause was asked about.

	Keyed to the try ACTIVATION (shieldToken), not to a global handler depth: a
	depth cannot tell a handler of this try from one in a function that the body
	called."

	(shieldToken notNil
		and: [(BaseException ___handlerTokenActive___: shieldToken)
			or: [BaseException ___isEnteringTry___: shieldToken]])
			ifTrue: [^ self ___passOn___: anException for: nil].
	(self _selector handles: anException) ifFalse: [
		^ self ___passOn___: anException for: nil].
	BaseException ___atItsTry___: anException.
	BaseException ___enteringTry___: tryToken.
	^ true

]

{ #category : 'Grail-Exception Selector' }
PyLazyExceptSelector >> ___passOn___: anException for: aClause [
	"This clause does not handle anException: answer false, so that on:do: asks
	the next one out.

	Not for ever, though (#3458).  on:do: with a selector that is no class or
	ExceptionSet asks from inside a handler of its own and then sends #pass, so
	every clause asked leaves four frames on the stack and five slots in the
	exception.  A stack overflow has only the reserve to search in, and ran out
	of it before any RecursionError existed; any exception at all ended the
	session with error 6011 once it had passed a few hundred clauses.

	So after some clauses the stack is unwound to this try and the same
	exception is signalled from there.  Nothing can tell: a Python exception
	is never resumed, and the frames between the raise and this try are done
	for once no clause among them handles it.  BaseException class >>
	___ensureFinally___:finally: propagates one the same way.

	aClause is the receiver when it may take anException when asked again, and
	nil when it is shielded from it."

	anException _basicSize < 100 ifTrue: [^ false].
	(BaseException ___isPythonPropagation___: anException) ifFalse: [^ false].
	^ BaseException ___unwindToTry___: anException past: false for: aClause

]

{ #category : 'Grail-Exception Selector' }
PyLazyExceptSelector >> ___toBeAskedAgain___ [
	"The stack was unwound to the receiver's try, and an exception is about to be
	signalled from there: see handles:."

	tryToken at: 1 put: self

]

{ #category : 'Grail-Private' }
PyLazyExceptSelector >> _selector [
	"Evaluate the handler expression once, on first use."

	evaluated ifTrue: [^ selector].
	selector := block value.
	evaluated := true.
	^ selector

]

{ #category : 'Grail-Private' }
PyLazyExceptSelector >> _setBlock: aBlock [
	block := aBlock.
	evaluated := false.
	^ self

]

{ #category : 'Grail-Private' }
PyLazyExceptSelector >> _setBlock: aBlock firstFor: aToken [
	block := aBlock.
	evaluated := false.
	tryToken := aToken.
	^ self

]

{ #category : 'Grail-Private' }
PyLazyExceptSelector >> _setBlock: aBlock shieldFor: aToken [
	block := aBlock.
	evaluated := false.
	shieldToken := aToken.
	tryToken := aToken.
	^ self

]

{ #category : 'Grail-Exception Selector' }
PyLazyExceptSelector >> handles: anException [
	"Sent by on:do: only while searching for a handler for a signalled
	exception -- which is precisely when Python evaluates the clause.

	The clauses of one try are alternatives for its BODY only.  They compile to
	nested protected blocks, so the later ones enclose the earlier ones: their
	handlers, and also the code that asks them.  What is raised in there, a
	stack overflow among them, is not for a later clause.

	What the body raises is asked of the first clause first.  So the try's token
	holds the exception that one was last asked about, and a later clause takes
	no other.  A clause that takes it empties the token, which leaves nothing for
	the others.  When the stack was unwound to the try, the exception is signalled
	from there, past the clauses that were done with it, and the token holds the
	clause to be asked first.

	The token stands for one ENTRY of the try (TryAst >>
	___tryTokenTempName___).  Code compiled before it was an Array is asked as it
	was then: ___handlesForOldToken___:."

	| asked |
	tryToken == nil ifTrue: [
		(self _selector handles: anException) ifFalse: [
			^ self ___passOn___: anException for: nil].
		BaseException ___atItsTry___: anException.
		^ true].
	tryToken class == Array ifFalse: [^ self ___handlesForOldToken___: anException].
	shieldToken == nil
		ifTrue: [tryToken at: 1 put: anException]
		ifFalse: [
			asked := tryToken at: 1.
			asked == anException ifFalse: [
				asked == self ifFalse: [
					^ self ___passOn___: anException for: nil].
				tryToken at: 1 put: anException]].
	(self _selector handles: anException) ifFalse: [
		^ self ___passOn___: anException for: self].
	tryToken at: 1 put: nil.
	BaseException ___atItsTry___: anException for: self.
	^ true

]
