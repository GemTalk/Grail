"https://docs.python.org/3/library/ast.html#ast.AsyncWith

An async with statement.

items is a list of WithItem nodes.
body is a list of nodes.
type_comment is an optional string with the type comment.

Example:
>>> print(ast.dump(ast.parse('async with x:\\n    ...'), indent=4))
Module(
    body=[
        AsyncWith(
            items=[WithItem(context_expr=Name(id='x', ctx=Load()))],
            body=[Expr(value=Constant(value=Ellipsis))])])

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      StatementAst
        AsyncWithAst(items body type_comment)

"
Class {
	#name : 'AsyncWithAst',
	#superclass : 'WithAst',
	#category : 'Grail-Parser'
}

{ #category : 'Grail-code generation' }
AsyncWithAst >> ___awaitPrefix___ [
	"``async with'' has to be able to SUSPEND in __aenter__ / __aexit__, so the
	call is driven through the AWAITING COROUTINE rather than through the
	class-side helper.

	This is the same two-emit rule AwaitAst applies, and for the same reason.
	The class-side ``PythonCoroutine ___grailAwait___:'' has no reference to the
	awaiter, so it can only send ``send: None'' ONCE and answer whatever comes
	back: if the coroutine RETURNS, that is StopIteration and the value is right,
	but if it SUSPENDS the helper answers nil and the statement carries on.  The
	instance-side form hands over ``___gen___'', so a yield from deep inside
	__aenter__ travels out through ___yieldFrom___: to whoever is driving.

	WHAT THAT COST BEFORE: ``async with lock:'' on a CONTENDED asyncio.Lock ran
	its body WITHOUT the lock -- __aenter__ parked on the acquire future, the
	helper answered nil, and the body proceeded -- and then __aexit__ raised
	``RuntimeError: Lock is not acquired''.  With no contention __aenter__ never
	suspends, which is why every existing test passed.  It took upstream's
	test_locks, where a Barrier makes contention the point, to show it: two of
	three tasks got None from ``async with barrier as i''.
	
	Outside a wrapped body there is no coroutine to suspend, so the inherited
	class-side form still applies -- ``async with'' outside an async def is a
	Python SyntaxError, but Grail has always compiled it."

	| fn |
	fn := CallAst functionBeingCompiled.
	(fn notNil
		and: [(fn respondsTo: #'___wrapsBody___') and: [fn ___wrapsBody___]])
		ifTrue: [^ '___gen___ @env1:___grailAwait___: '].
	^ self ___classSideAwaitPrefix___

]

{ #category : 'Grail-other' }
AsyncWithAst >> ___callsProtocolDirectly___ [

	^ false

]

{ #category : 'Grail-Code Generation' }
AsyncWithAst >> ___classSideAwaitPrefix___ [
	"``async with'' outside a wrapped body: there is no ___gen___ to suspend,
	so the class-side helper drives __aenter__ / __aexit__ once.  This used to
	be WithAst's own prefix, inherited through super; it is async knowledge,
	and a plain ``with'' must not await (WithAst >> ___awaitPrefix___)."

	^ 'PythonCoroutine @env0:___grailAwait___: '

]

{ #category : 'Grail-IR Codegen' }
AsyncWithAst >> ___emitIRAwait___: callNode site: aSiteSymbol on: aBuilder [
	"The ___enterAwaitPrefix___ / ___exitAwaitPrefix___ decision in IR: inside a
	wrapped body (aBuilder genLeaf set) ``___gen___ @env1:___grailAwaitAenter___:''
	/ ``___grailAwaitAexit___:'', which suspend through the awaiting coroutine
	and reject a non-awaitable result with CPython's wording naming the method;
	outside one the inherited class-side form, exactly as the text."

	| gen |
	gen := aBuilder genLeaf.
	gen isNil ifTrue: [^ self ___emitIRClassSideAwait___: callNode on: aBuilder].
	^ aBuilder
		send: (aSiteSymbol == #enter
			ifTrue: [#'___grailAwaitAenter___:'] ifFalse: [#'___grailAwaitAexit___:'])
		to: (aBuilder var: gen)
		with: { callNode } env: 1

]

{ #category : 'Grail-IR Codegen' }
AsyncWithAst >> ___emitIRClassSideAwait___: callNode on: aBuilder [
	"___classSideAwaitPrefix___'s IR twin: ``PythonCoroutine @env0:___grailAwait___:
	(call)'' for an ``async with'' outside a wrapped body."

	^ aBuilder
		send: #'___grailAwait___:' to: (aBuilder globalNamed: #PythonCoroutine)
		with: { callNode } env: 0

]

{ #category : 'Grail-IR Codegen' }
AsyncWithAst >> ___emitIRProtocolPreflightOn___: cmLeaf builder: aBuilder [
	"``PythonCoroutine @env0:___checkAsyncCM___: ___cm___.'' -- both protocol
	halves validated before either is called, missing __aexit__ named first
	(___emitProtocolPreflightOn___:)."

	aBuilder add: (aBuilder
		send: #'___checkAsyncCM___:' to: (aBuilder globalNamed: #PythonCoroutine)
		with: { aBuilder var: cmLeaf } env: 0).
	^ self

]

{ #category : 'Grail-Code Generation' }
AsyncWithAst >> ___emitProtocolPreflightOn___: aStream [
	"See WithAst's hook comment and PythonCoroutine class >>
	___checkAsyncCM___: -- both protocol halves validated before either is
	called, missing __aexit__ named first."

	aStream nextPutAll: 'PythonCoroutine @env0:___checkAsyncCM___: ___cm___.'; lf

]

{ #category : 'Grail-Code Generation' }
AsyncWithAst >> ___enterAwaitPrefix___ [
	"Inside a wrapped body, route through the async-with-specific await so a
	non-awaitable __aenter__ result is rejected with CPython's wording --
	``'async with' received an object from __aenter__ that does not implement
	__await__: int'' (test_with_6).  Outside one there is no ___gen___ to
	suspend, so the inherited class-side prefix applies, exactly as
	___awaitPrefix___ decides above."

	| fn |
	fn := CallAst functionBeingCompiled.
	(fn notNil
		and: [(fn respondsTo: #'___wrapsBody___') and: [fn ___wrapsBody___]])
		ifTrue: [^ '___gen___ @env1:___grailAwaitAenter___: '].
	^ super ___enterAwaitPrefix___

]

{ #category : 'Grail-Code Generation' }
AsyncWithAst >> ___enterSelector___ [
	^ '__aenter__'

]

{ #category : 'Grail-Code Generation' }
AsyncWithAst >> ___exitAwaitPrefix___ [
	"__aexit__'s twin of ___enterAwaitPrefix___ -- by this point the body has
	already run, which is why the message must name the method (test_with_8)."

	| fn |
	fn := CallAst functionBeingCompiled.
	(fn notNil
		and: [(fn respondsTo: #'___wrapsBody___') and: [fn ___wrapsBody___]])
		ifTrue: [^ '___gen___ @env1:___grailAwaitAexit___: '].
	^ super ___exitAwaitPrefix___

]

{ #category : 'Grail-Code Generation' }
AsyncWithAst >> ___exitSelector___ [
	^ '__aexit__'

]
