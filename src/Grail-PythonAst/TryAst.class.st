"https://docs.python.org/3/library/ast.html#ast.Try

A try statement.

body is a list of nodes.
handlers is a list of ExceptHandler nodes.
orelse is a list of nodes for the else clause.
finalbody is a list of nodes for the finally clause.

Example:
>>> print(ast.dump(ast.parse('try:\\n    ...\\nexcept Exception:\\n    ...\\nelse:\\n    ...\\nfinally:\\n    ...'), indent=4))
Module(
    body=[
        Try(
            body=[Expr(value=Constant(value=Ellipsis))],
            handlers=[ExceptHandler(type=Name(id='Exception', ctx=Load()), body=[...])],
            orelse=[...],
            finalbody=[...])])

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      StatementAst
        TryAst(body handlers orelse finalbody)

"
Class {
	#name : 'TryAst',
	#superclass : 'StatementAst',
	#instVars : [
		'body',
		'handlers',
		'orelse',
		'finalbody'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Annotations' }
TryAst >> ___addScopeAnnotationsTo___: aCollection [

	body ___addScopeAnnotationsTo___: aCollection.
	handlers do: [:handler | handler ___addScopeAnnotationsTo___: aCollection].
	orelse ifNotNil: [:suite | suite ___addScopeAnnotationsTo___: aCollection].
	finalbody ifNotNil: [:suite | suite ___addScopeAnnotationsTo___: aCollection]

]

{ #category : 'Grail-codegen helpers' }
TryAst >> ___catchTargetIsAModuleDef___: aName [
	"Whether the module being compiled has a top-level def called aName.  Code for
	exec() stores in the mapping it was given, which has no methods."

	| names |
	(self ___storesInDoitNames___ or: [self ___storesInDoitGlobals___]) ifTrue: [^ false].
	names := CallAst moduleFunctionNames.
	^ names notNil and: [names includes: aName asSymbol]

]

{ #category : 'Grail-codegen helpers' }
TryAst >> ___emitCatchTargetDeleteOf___: aName on: aStream [
	"PEP 3110's implicit ``del NAME'' at the end of an ``except E as NAME'' or
	``except* E as NAME'' handler, for whichever of the three homes the
	handler's store (___emitModuleScopeStoreOf___:from:on:) bound NAME in.
	Emitted into the handler's ensure block, so a return, a ``break'' or
	``continue'', or a re-raise out of the handler unbinds too, exactly as
	CPython's does.  The IR twin is ___emitIRCatchTargetDeleteOf___:on:.

	A LOCAL.  The ordinary handler's ``___unbindCatchingTarget___:'' scrubs
	the f_locals SNAPSHOT of the exception it caught, which is the only frame
	it can reach.  But the target is a Smalltalk temp that still holds the
	exception, so every LATER capture of this frame -- a second exception
	raised after the handler, which is exactly what ``raise
	ExceptionGroup(...)'' after an ``except ... as'' does -- re-derives
	f_locals live off the temps and reports the name again.  Assigning nil is
	the real ``del'': an unassigned temp reads as Smalltalk nil and PyFrame
	omits it, and Python's None is never Smalltalk nil, so a local explicitly
	set to None still reports.  A read after the handler already raises
	UnboundLocalError through the ifNil: guard NameAst emits, which is what
	CPython does too.

	A ``global''-declared or module-level target is a MODULE binding, and
	PEP 3110's ``del'' removes it from the module, exactly as an explicit
	``del e'' of a global does (DeleteAst's removeDynamicInstVar:).  It was
	left bound, so ``'e' in globals()'' after the handler answered True where
	CPython answers False.
	When NAME is also a top-level def of the module, its method would answer the
	emptied name, so the def came back: ___unbindDeletedDef___: marks it, as the
	explicit ``del'' does.

	A CLASS-BODY target is a class attribute, and CPython's cleanup (``NAME =
	None; del NAME'' on the class namespace) removes it from the class:
	``___classBodyExceptTargetDelete___:''.  It was left bound, so
	``hasattr(C, 'e')'' answered True (#2305).  The name is the one the store
	wrote."

	(self ___catchTargetUnbindsALocal___: aName asSymbol) ifTrue: [
		aStream nextPutAll: (NameAst ___transportIdentifierFor___: aName); nextPutAll: ' := nil. '].
	(self ___catchTargetUnbindsAModuleName___: aName asSymbol) ifTrue: [
		aStream
			nextPutAll: self ___moduleStoreReceiverExpr___;
			nextPutAll: ' @env0:removeDynamicInstVar: #''';
			nextPutAll: (NameAst ___bindingKeyFor___: aName);
			nextPutAll: '''. '.
		(self ___catchTargetIsAModuleDef___: aName) ifTrue: [
			aStream
				nextPutAll: self ___moduleStoreReceiverExpr___;
				nextPutAll: ' @env0:___unbindDeletedDef___: #''';
				nextPutAll: (NameAst ___bindingKeyFor___: aName);
				nextPutAll: '''. ']].
	(self ___catchTargetUnbindsAClassBodyName___: aName asSymbol) ifTrue: [
		aStream
			nextPutAll: CallAst classBodyRuntimeClass;
			nextPutAll: ' @env1:___classBodyExceptTargetDelete___: #''';
			nextPutAll: aName asString;
			nextPutAll: '''. '].
	"A ``nonlocal'' target past a method-local class is the enclosing
	function's variable, and the store went through the class's setter cell
	(#2332), so the ``del'' does too, as DeleteAst's does: nil, which is
	unbound in the function's temp."
	(self ___catchTargetUnbindsAClassCell___: aName asSymbol) ifTrue: [
		self ___printClassCellStoreOf___: aName asSymbol from: 'nil' on: aStream.
		aStream nextPutAll: '. ']

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRBlindHandler___: h ex: exLeaf payload: payload on: aBuilder [
	"What is left of a handler whose clause cannot look at the exception
	(ExceptHandlerAst >> ___cannotSeeItsException___): its statements, and the
	traceback only when somebody else may want it."

	(self ___emitIRCatchingCodeOn___: aBuilder) ifNotNil: [:pyCode |
		aBuilder
			if: (aBuilder send: #'___isSeen___:' to: (aBuilder globalNamed: #BaseException)
				with: { aBuilder var: exLeaf } env: 0)
			then: [aBuilder add: (aBuilder
				send: #'___pushCatchingFrame___:pos:'
				to: payload value
				with: { pyCode. aBuilder nilLit }
				env: 0)]].
	"In a block of its own: nothing may follow a return, and something can follow
	the clause's statements here."
	aBuilder add: (aBuilder
		send: #value
		to: (aBuilder inBlockDo: [h body ___emitIRStatementsOn___: aBuilder])
		with: { } env: 0)

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRCatchTargetDeleteOf___: aName on: aBuilder [
	"The IR twin of ___emitCatchTargetDeleteOf___:on: (see it for each arm):
	PEP 3110's implicit ``del NAME'', added to the CURRENT builder context --
	a handler's ensure block -- for whichever home the handler's store
	(___emitIRModuleScopeStoreOf___:from:on:) bound NAME in."

	(self ___catchTargetUnbindsALocal___: aName asSymbol) ifTrue: [
		aBuilder add: (self
			___emitIRLocalStoreOf___: aName from: aBuilder nilLit on: aBuilder)].
	(self ___catchTargetUnbindsAModuleName___: aName asSymbol) ifTrue: [
		aBuilder add: (aBuilder
			send: #removeDynamicInstVar:
			to: (self ___emitIRModuleReceiverOn___: aBuilder)
			with: { aBuilder obj: (NameAst ___bindingKeyFor___: aName) } env: 0).
		(self ___catchTargetIsAModuleDef___: aName) ifTrue: [
			aBuilder add: (aBuilder
				send: #'___unbindDeletedDef___:'
				to: (self ___emitIRModuleReceiverOn___: aBuilder)
				with: { aBuilder obj: (NameAst ___bindingKeyFor___: aName) } env: 0)]].
	(self ___catchTargetUnbindsAClassBodyName___: aName asSymbol) ifTrue: [
		aBuilder add: (aBuilder
			send: #'___classBodyExceptTargetDelete___:'
			to: (self ___emitIRClassBodyRuntimeClassOn___: aBuilder)
			with: { aBuilder obj: aName asSymbol } env: 1)].
	(self ___catchTargetUnbindsAClassCell___: aName asSymbol) ifTrue: [
		aBuilder add: (self
			___emitIRClassCellStoreOf___: aName asSymbol from: aBuilder nilLit on: aBuilder)]

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRExceptElement___: aNode on: aBuilder [
	"One class of an ``except (A, B)'' tuple, validated before it joins the
	ExceptionSet, as the text path validates it: GemStone's #, refuses a
	non-class with an uncatchable ArgumentTypeError, where CPython raises the
	TypeError ___pyExceptType___: does."

	| value |
	value := aNode ___emitIRValueOn___: aBuilder.
	^ aBuilder
		send: #'___pyExceptType___:'
		to: (aBuilder globalNamed: #BaseException)
		with: { value }

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRExceptStarBodyOn___: aBuilder ex: exLeaf rest: restLeaf norm: normLeaf reraised: rrLeaf answersFalse: answersFalse [
	"The statements inside the single ``except*'' handler block -- see
	___emitIRExceptStarPartOn___: for the shape and for what it deliberately
	leaves to the IR position machinery."

	| beg heldLeaf |
	beg := aBuilder globalNamed: #BaseExceptionGroup.
	"What a clause's body uses for ___ex: see ___emitIRHandlerBlockFor___:..."
	heldLeaf := aBuilder addBlockTemp: #'___heldExc'.
	"A return, break or continue out of the body is no exception."
	aBuilder
		if: (self ___emitIRControlSignalGuard___: exLeaf on: aBuilder)
		then: [aBuilder add: (aBuilder send: #pass to: (aBuilder var: exLeaf) with: { } env: 0)].
	aBuilder add: (aBuilder
		send: #'___atItsTry___:' to: (aBuilder globalNamed: #BaseException)
		with: { aBuilder var: exLeaf } env: 0).
	self ___emitIRPushCatchingFrameOn___: aBuilder ex: exLeaf.
	aBuilder add: (aBuilder assign: heldLeaf from: (aBuilder var: exLeaf)).
	aBuilder add: (aBuilder assign: normLeaf from: (aBuilder
		send: #'___exceptStarNormalize___:' to: beg
		with: { aBuilder var: exLeaf } env: 1)).
	aBuilder add: (aBuilder assign: restLeaf from: (aBuilder var: normLeaf)).
	aBuilder add: (aBuilder assign: rrLeaf from: (aBuilder
		send: #new to: (aBuilder globalNamed: #OrderedCollection) with: { } env: 0)).
	handlers do: [:h |
		| typeVal clauseBlk |
		"The type is handed over WHOLE, as the text prints it: a tuple stays a
		Python tuple and ___exceptStarClause___:type: matches against it.  No
		ExceptionSet join and no PyLazyExceptSelector -- neither is in the text's
		star emit, because this clause is not an on:do: selector."
		typeVal := h type ___emitIRValueOn___: aBuilder.
		clauseBlk := aBuilder blockWithArg: #'___estar_g___' do: [:gLeaf |
			| clauseBody |
			h name ifNotNil: [:n |
				"The SAME module-scope-aware store the ordinary handler uses: a
				``global''-declared as-name binds the MODULE variable, not a
				method local that globals() cannot see.  Before the block below,
				not in it: a function defined in the clause would hold the group."
				aBuilder add: (self
					___emitIRModuleScopeStoreOf___: n
					from: (aBuilder var: gLeaf)
					on: aBuilder)].
			clauseBody := [
				"A bare ``raise'' in the clause body names this exception."
				aBuilder pushHandlerEx: heldLeaf.
				[h body ___emitIRStatementsOn___: aBuilder]
					ensure: [aBuilder popHandlerEx]].
			"With a name, PEP 3110's cleanup: the clause runs in a block whose
			ensure deletes the name -- the text's shape (printExceptStarOn:)."
			h name isNil
				ifTrue: [clauseBody value]
				ifFalse: [
					aBuilder add: (aBuilder
						send: #ensure:
						to: (aBuilder inBlockDo: clauseBody)
						with: { aBuilder inBlockDo: [
							self ___emitIRCatchTargetDeleteOf___: h name on: aBuilder] }
						env: 0)]].
		aBuilder at: self ___irTryStampPosition___.
		aBuilder add: (aBuilder assign: restLeaf from: (aBuilder
			send: #'___exceptStarClause___:type:reraised:do:' to: beg
			with: { aBuilder var: restLeaf. typeVal. aBuilder var: rrLeaf. clauseBlk }
			env: 1))].
	aBuilder add: (aBuilder assign: heldLeaf from: aBuilder nilLit).
	aBuilder at: self ___irTryStampPosition___.
	aBuilder add: (aBuilder
		send: #'___exceptStarFinish___:original:reraised:' to: beg
		with: { aBuilder var: restLeaf. aBuilder var: exLeaf. aBuilder var: rrLeaf }
		env: 1).
	"The position the two finish calls are blamed at differs, and this is the
	IR spelling of that difference -- see ___emitIRExceptStarPartOn___:."
	(CallAst functionBeingCompiled notNil and: [handlers size = 1]) ifTrue: [
		| span |
		"Guarded the way every other reader of the column accessors is: a node
		 that cannot say where it is costs PRECISION here, not the compile."
		span := [self ___irExceptStarClauseSpanFor___: (handlers at: 1)]
			on: Error do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: nil].
		span isNil
			ifTrue: [aBuilder at: (handlers at: 1) beginPosition]
			ifFalse: [aBuilder at: (handlers at: 1) beginPosition span: span]].
	aBuilder add: (aBuilder
		send: #'___exceptStarFinishReraised___:original:reraised:normalized:' to: beg
		with: { aBuilder var: restLeaf. aBuilder var: exLeaf.
			aBuilder var: rrLeaf. aBuilder var: normLeaf }
		env: 1).
	answersFalse ifTrue: [aBuilder add: aBuilder falseLit].
	^ self

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRExceptStarPartOn___: aBuilder [
	"printExceptStarOn:'s shape as IR nodes:

	    [ body ] on: BaseException do: [:___ex | | rest norm rr |
	        <push catching frame>
	        norm := BaseExceptionGroup ___exceptStarNormalize___: ___ex.
	        rest := norm.  rr := OrderedCollection new.
	        rest := BaseExceptionGroup ___exceptStarClause___: rest type: (T1)
	                    reraised: rr do: [:___estar_g___ | n1 := g. body1].
	        ... one per clause ...
	        BaseExceptionGroup ___exceptStarFinish___: rest original: ___ex reraised: rr.
	        BaseExceptionGroup ___exceptStarFinishReraised___: rest original: ___ex
	                    reraised: rr normalized: norm ]

	ONE handler block, not a nest.  The remainder is THREADED through the
	clauses -- each takes its matching subgroup out and passes the rest on --
	which is what makes all of them run rather than just the first match, and
	it is why this cannot be expressed as the ordinary path's chain of on:do:.

	THE NORMALIZED GROUP IS KEPT SEPARATELY from the remainder, because the
	remainder is consumed clause by clause and the final merge needs the whole
	group back to project onto.

	THE TWO FINISH CALLS ARE BLAMED ON DIFFERENT SOURCE, and reproducing that is
	this emit's one subtlety.  The text stores a literal PEP 657 span in
	___curPos___ between them, so its backwards scan blames the ``except*''
	CLAUSE for a re-raise and the try body for an unhandled remainder.

	THIS USED TO SAY THE IR PATH OWED NOTHING HERE -- that ``pos: nil'' plus
	lines derived from the captured ips was the same distinction expressed
	differently.  It is not, and test_traceback's
	test_exception_group_wrapped_naked is the measurement: deriving from an ip
	works for a real frame, and the frame in question is a SYNTHESISED catching
	frame, which has no ip of its own.  The builder stamp alone is a POINT, and
	the reader answers a point with the smallest recorded RANGE containing it --
	the enclosing def's, since no node carries the clause's extent.  So the
	stamp now comes with an explicit position-map entry
	(___irExceptStarClauseSpanFor___:, over the scan the text's literal uses),
	which is the narrowest range containing it.

	Still under the text's own condition (one clause, in a function), because
	CPython's answer is which clause actually re-raised -- a runtime fact that
	one compile-time span cannot name per run."

	| hasElse protectedBlk handlerBlk nest |
	hasElse := orelse notNil and: [orelse size > 0].
	protectedBlk := aBuilder inBlockDo: [
		body ___emitIRStatementsOn___: aBuilder.
		hasElse ifTrue: [aBuilder add: aBuilder trueLit]].
	handlerBlk := aBuilder
		blockWithArgs: { #'___ex' }
		temps: { #'___estar_rest___'. #'___estar_norm___'. #'___estar_rr___' }
		do: [:argLeaves :tempLeaves |
			self ___emitIRExceptStarBodyOn___: aBuilder
				ex: (argLeaves at: 1)
				rest: (tempLeaves at: 1)
				norm: (tempLeaves at: 2)
				reraised: (tempLeaves at: 3)
				answersFalse: hasElse].
	aBuilder at: self ___irTryStampPosition___.
	nest := aBuilder
		send: #on:do: to: protectedBlk
		with: {
			aBuilder send: #'___catchAll___' to: (aBuilder globalNamed: #BaseException)
				with: { } env: 0.
			handlerBlk } env: 0.
	hasElse
		ifTrue: [aBuilder if: nest then: [orelse ___emitIRStatementsOn___: aBuilder]]
		ifFalse: [aBuilder add: nest].
	^ self

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRExceptType___: aTypeNode on: aBuilder [
	"The value handed to ___pyExceptType___:.  A tuple ``except (A, B, C)''
	becomes ``(A @env0:, B) @env0:, C'' -- the ExceptionSet join the text path
	emits, because on:do: asks its argument #handles: and a tuple/Array does not
	implement it.  Left-folded in source order, as the text prints it."

	| v |
	"``except ():'' -- an EMPTY tuple has nothing to join, and CPython's
	matcher, handed no classes, matches nothing.  The tuple VALUE does exactly
	that: tuple >> handles: answers whether any element handles, which for no
	elements is false -- the same run-time object ``except excs:'' gets for
	``excs = ()''."
	((aTypeNode isKindOf: TupleAst) and: [aTypeNode elts notEmpty]) ifFalse: [
		^ aTypeNode ___emitIRValueOn___: aBuilder].
	v := self ___emitIRExceptElement___: aTypeNode elts first on: aBuilder.
	2 to: aTypeNode elts size do: [:i |
		| next |
		next := self ___emitIRExceptElement___: (aTypeNode elts at: i) on: aBuilder.
		aBuilder atNode: aTypeNode.
		v := aBuilder send: #, to: v with: { next } env: 0].
	^ v

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRHandlerBlockFor___: h token: aTokenOrNil answersFalse: answersFalse on: aBuilder [
	"One handler's do: block -- printSmalltalkOn:'s shape:

	  [:___ex | | ___savedExc ___heldExc |
	    ((___ex isKindOf: PythonReturn) or: [(___ex isKindOf: PythonBreak)
	        or: [___ex isKindOf: PythonContinue]]) ifTrue: [___ex @env0:pass].
	    (payload) ___pushCatchingFrame___: (PyCode ...) pos: nil.
	    ___heldExc := ___ex.
	    ___savedExc := BaseException @env0:___beginHandler___: (payload) token: tok-or-nil.
	    [ <name := payload.>  handler body...
	    ] @env0:ensure: [BaseException @env0:___endHandler___: ___savedExc. <del name>.
	        ___savedExc := nil. ___heldExc := nil].
	    [false] ]

	A FUNCTION DEFINED IN THE BODY HOLDS THIS BLOCK'S VARIABLES for as long as it
	lives, so both exceptions are let go when the handler ends, as CPython lets
	them go: the one handled outside it, and its own.  A block's argument cannot
	be assigned, so the nested blocks use ___heldExc and not ___ex, which then
	stays out of what a function holds.

	The control-flow pass-guard keeps a Python ``except'' from swallowing a
	pending return/break/continue.  The catch-site frame push is what BUILDS
	the exception's traceback chain from the VM's raise-time stack capture
	(without it __traceback__ stays None); text passes ___curPos___ as pos:,
	which only REFINES the catcher frame's span -- nil makes the builder derive
	every line from the captured ips, which the IR-aware line machinery answers
	natively.  The trailing ``false'' is emitted only for a try with an else,
	so a handler that RAN can never read as a body that fell through."

	^ aBuilder blockWithArg: #'___ex' temp: #'___savedExc'
		do: [:exLeaf :savedLeaf |
			| base guard innerBlk ensureBlk payload heldLeaf heldPayload |
			heldLeaf := aBuilder addBlockTemp: #'___heldExc'.
			base := aBuilder globalNamed: #BaseException.
			payload := [aBuilder
				send: #'___payloadOf___:' to: base
				with: { aBuilder var: exLeaf } env: 0].
			heldPayload := [aBuilder
				send: #'___payloadOf___:' to: base
				with: { aBuilder var: heldLeaf } env: 0].
			guard := aBuilder
				send: #or:
				to: (aBuilder send: #isKindOf: to: (aBuilder var: exLeaf)
					with: { aBuilder globalNamed: #PythonReturn } env: 0)
				with: { aBuilder inBlockDo: [aBuilder add: (aBuilder
					send: #or:
					to: (aBuilder send: #isKindOf: to: (aBuilder var: exLeaf)
						with: { aBuilder globalNamed: #PythonBreak } env: 0)
					with: { aBuilder inBlockDo: [aBuilder add: (aBuilder
						send: #isKindOf: to: (aBuilder var: exLeaf)
						with: { aBuilder globalNamed: #PythonContinue } env: 0)] }
					env: 0)] }
				env: 0.
			aBuilder if: guard then: [
				aBuilder add: (aBuilder
					send: #pass to: (aBuilder var: exLeaf) with: { } env: 0)].
			"A clause with a type asks in PyLazyExceptSelector >> handles:."
			h type isNil ifTrue: [aBuilder add: (aBuilder
				send: #'___atItsTry___:' to: base
				with: { aBuilder var: exLeaf } env: 0)].
			h ___cannotSeeItsException___
				ifTrue: [self ___emitIRBlindHandler___: h ex: exLeaf payload: payload on: aBuilder]
				ifFalse: [
			"The function's frame, or ``<module>'' at module scope (P4.3b): the
			frame the text names (___emitPushCatchingFrameOn___:target:)."
			(self ___emitIRCatchingCodeOn___: aBuilder) ifNotNil: [:pyCode |
				"``except X as NAME'' also binds NAME in the catching frame's f_locals
				(target:), because Grail's f_locals is a snapshot taken while the
				exception propagates -- before the handler stores the name -- where
				CPython's is read live.  The matching removal is in the ensure:."
				h name
					ifNil: [aBuilder add: (aBuilder
						send: #'___pushCatchingFrame___:pos:'
						to: payload value
						with: { pyCode. aBuilder nilLit }
						env: 0)]
					ifNotNil: [:n | aBuilder add: (aBuilder
						send: #'___pushCatchingFrame___:pos:target:'
						to: payload value
						with: { pyCode. aBuilder nilLit. aBuilder obj: n asString }
						env: 0)]].
			aBuilder add: (aBuilder assign: heldLeaf from: (aBuilder var: exLeaf)).
			aBuilder add: (aBuilder assign: savedLeaf from: (aBuilder
				send: #'___beginHandler___:token:' to: base
				with: {
					payload value.
					aTokenOrNil isNil
						ifTrue: [aBuilder nilLit]
						ifFalse: [aBuilder var: aTokenOrNil] }
				env: 0)).
			innerBlk := aBuilder inBlockDo: [
				h name ifNotNil: [:n |
					"Through the module-scope-aware store, as the text routes it:
					a ``global''-declared as-name binds the MODULE variable, not
					a method local that globals() cannot see."
					aBuilder add: (self
						___emitIRModuleScopeStoreOf___: n
						from: heldPayload value
						on: aBuilder)].
				"A bare ``raise'' in the handler body names this exception."
				aBuilder pushHandlerEx: heldLeaf.
				[h body ___emitIRStatementsOn___: aBuilder]
					ensure: [aBuilder popHandlerEx]].
			ensureBlk := aBuilder inBlockDo: [
				"PEP 3110: the ``as'' target is deleted when the handler ends, and
				f_locals follows -- in the ensure: so a return, break or re-raise
				out of the handler unbinds too.  After the exception has stopped
				being the current one, as CPython does it."
				aBuilder add: (aBuilder
					send: #'___endHandler___:' to: base
					with: { aBuilder var: savedLeaf } env: 0).
				h name ifNotNil: [:n |
					aBuilder add: (aBuilder
						send: #'___unbindCatchingTarget___:' to: heldPayload value
						with: { aBuilder obj: n asString } env: 0).
					"And the binding itself: PEP 3110's implicit ``del NAME''."
					self ___emitIRCatchTargetDeleteOf___: n on: aBuilder].
				aBuilder add: (aBuilder assign: savedLeaf from: aBuilder nilLit).
				aBuilder add: (aBuilder assign: heldLeaf from: aBuilder nilLit)].
			aBuilder add: (aBuilder
				send: #ensure: to: innerBlk with: { ensureBlk } env: 0)].
			answersFalse ifTrue: [aBuilder add: aBuilder falseLit]]

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRProtectedPartOn___: aBuilder [
	"The statement inside any finally wrapper: the bare body statements when
	there is no except clause, else printSmalltalkOn:'s handler NEST

	    [[[ body ] on: sel1 do: [h1]] on: sel2 do: [h2]] on: sel3 do: [h3]

	added in the CURRENT builder context.  Two things the text does for a try
	with more than one clause, both reproduced here:

	THE SHIELD.  H1's body runs INSIDE H2's protected block, but Python's except
	clauses are alternatives for the try BODY only -- a raise inside a handler
	must leave the whole statement.  So every clause after the first gets a
	``shieldedFor: tok'' selector and every handler calls ``___beginHandler___:
	payload token: tok'' (nil when there is a single clause), where tok is a fresh
	object made as the try is entered and held in a temp of the enclosing
	method or closure (___tryTokenTempName___ says why per activation, and why
	a temp).  A bare ``except:'' after the first clause wraps BaseException in
	the lazy selector so the shield has somewhere to live.

	THE ELSE.  It sits OUTSIDE the nest and INSIDE the finally, because it is
	precisely the code this statement's own handlers must NOT protect.  Whether
	the body fell through is the VALUE of the nest: the body block ends in
	``true'', every handler in ``false'', and on:do: answers whichever ran; the
	else is ``(nest) ifTrue: [orelse]''.  Emitted only with an else, so a plain
	try/except is node-for-node what it was."

	| hasElse useToken tokLeaf nest |
	handlers isEmpty ifTrue: [
		body ___emitIRStatementsOn___: aBuilder.
		^ self].
	"PEP 654 is a different statement shape, not a variation on this one -- one
	handler block that dispatches every clause, rather than a nest of on:do:.
	The finally wrapper is shared, which is why the split is here and not in
	___emitIRStatementOn___:, exactly as printSmalltalkOn: splits it."
	(handlers at: 1) isStar ifTrue: [^ self ___emitIRExceptStarPartOn___: aBuilder].
	hasElse := orelse notNil and: [orelse size > 0].
	useToken := handlers size > 1.
	useToken ifTrue: [
		| tokSym |
		tokSym := self ___tryTokenTempName___ asSymbol.
		tokLeaf := (aBuilder leafFor: tokSym) ifNil: [aBuilder tempNamed: tokSym].
		aBuilder at: self ___irTryStampPosition___.
		aBuilder add: (aBuilder assign: tokLeaf from: (aBuilder
			send: #new to: (aBuilder globalNamed: #Object) with: { } env: 0))].
	nest := aBuilder inBlockDo: [
		body ___emitIRStatementsOn___: aBuilder.
		hasElse ifTrue: [aBuilder add: aBuilder trueLit]].
	handlers doWithIndex: [:h :index |
		| selArg handlerBlk |
		selArg := self ___emitIRSelectorFor___: h index: index token: tokLeaf on: aBuilder.
		handlerBlk := self ___emitIRHandlerBlockFor___: h
			token: tokLeaf
			answersFalse: hasElse
			on: aBuilder.
		"on:do: installs a handler only on a BLOCK receiver, so every clause after
		the first protects a block WRAPPING the inner on:do: -- the text's
		``[[body] on: T1 do: [H1]] on: T2 do: [H2]'' outer brackets.  Sending the
		outer on:do: to the inner send's VALUE would never install the second
		clause: the body's exception propagates out of the receiver evaluation."
		index > 1 ifTrue: [
			| inner |
			inner := nest.
			nest := aBuilder inBlockDo: [aBuilder add: inner]].
		aBuilder at: self ___irTryStampPosition___.
		nest := aBuilder send: #on:do: to: nest with: { selArg. handlerBlk } env: 0].
	hasElse
		ifTrue: [aBuilder if: nest then: [orelse ___emitIRStatementsOn___: aBuilder]]
		ifFalse: [aBuilder add: nest].
	^ self

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRPushCatchingFrameOn___: aBuilder ex: exLeaf [
	"``(BaseException ___payloadOf___: ___ex) ___pushCatchingFrame___: (PyCode
	name: ... filename: ... firstlineno: ...) pos: nil'' -- the star emit's half
	of what ___emitPushCatchingFrameOn___: does for the text.

	It is a FALLBACK: ___pushCatchingFrame___ no-ops when a deeper frame already
	exists, so this only matters where there is none.  Without it an ``except*''
	that re-raises hands its sub-exceptions on with __traceback__ still None,
	which is test_traceback's test_exception_group_wrapped_naked.

	``pos: nil'' rather than the text's ___curPos___, as every IR catching-frame
	push does: the builder derives the line from the captured ips.  Skipped
	where there is no frame to name (___emitIRCatchingCodeOn___:).  At module
	scope the frame is ``<module>'' (P4.3b), as the text's; in a class body,
	the class (P4.4b)."

	| payload pyCode |
	self ___irCatchingFrame___ isNil ifTrue: [^ self].
	payload := aBuilder
		send: #'___payloadOf___:' to: (aBuilder globalNamed: #BaseException)
		with: { aBuilder var: exLeaf } env: 0.
	pyCode := self ___emitIRCatchingCodeOn___: aBuilder.
	aBuilder add: (aBuilder
		send: #'___pushCatchingFrame___:pos:' to: payload
		with: { pyCode. aBuilder nilLit } env: 0).
	^ self

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRSelectorFor___: aHandler index: anIndex token: aToken on: aBuilder [
	"The on: argument for one clause.  First clause: BaseException for a bare
	``except:'', else the lazily-evaluated validated type (PyLazyExceptSelector
	on: [BaseException ___pyExceptType___: (T)]) -- evaluated only when an
	exception reaches the clause, as Python evaluates ``except <expr>:''.  Later
	clauses take the same thing shieldedFor: the try activation's token (aToken,
	the temp ___emitIRProtectedPartOn___: holds it in), the bare form wrapping
	BaseException in a block so the shield has a selector to live on."

	| lazy typeBlk |
	lazy := aBuilder globalNamed: #PyLazyExceptSelector.
	aHandler type isNil ifTrue: [
		"BaseException ___catchAll___, not the class: a class selector takes
		on:do:'s VM fast path, which never asks #handles:, so a raw stack
		overflow would pass a bare except by (see ___catchAll___)."
		anIndex = 1 ifTrue: [
			^ aBuilder send: #'___catchAll___' to: (aBuilder globalNamed: #BaseException)
				with: { } env: 0].
		typeBlk := aBuilder inBlockDo: [
			aBuilder add: (aBuilder globalNamed: #BaseException)].
		^ aBuilder send: #on:shieldedFor: to: lazy
			with: { typeBlk. aBuilder var: aToken } env: 0].
	typeBlk := aBuilder inBlockDo: [
		aBuilder add: (aBuilder
			send: #'___pyExceptType___:'
			to: (aBuilder globalNamed: #BaseException)
			with: { self ___emitIRExceptType___: aHandler type on: aBuilder })].
	"The type emit above moved the builder to the ``except T'' header; the
	selector construction itself runs on ENTRY to the try, before the body, so
	it carries the try-body position (___irTryStampPosition___) -- the block's
	contents keep the header's line for a failing type expression."
	aBuilder at: self ___irTryStampPosition___.
	anIndex = 1 ifTrue: [
		^ aToken isNil
			ifTrue: [aBuilder send: #on: to: lazy with: { typeBlk } env: 0]
			ifFalse: [aBuilder send: #on:firstFor: to: lazy
				with: { typeBlk. aBuilder var: aToken } env: 0]].
	^ aBuilder send: #on:shieldedFor: to: lazy
		with: { typeBlk. aBuilder var: aToken } env: 0

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___emitIRStatementOn___: aBuilder [
	"printSmalltalkOn:'s shape: the handler nest (see ___emitIRProtectedPartOn___:
	for the nest, the shield and the else), with a finally clause wrapping it.

	With a finally clause the whole nest sits inside
	``BaseException @env0:___ensureFinally___: [ ... ] finally: [ final ]'' --
	the helper (not a bare ensure:) so sys.exc_info() inside the finally sees a
	propagating exception, exactly as the text emits for every non-generator
	scope (and a generator def is never IR-eligible)."

	| protectedBlk finallyBlk |
	aBuilder at: self ___irTryStampPosition___.
	self ___irHasFinally___ ifFalse: [
		self ___emitIRProtectedPartOn___: aBuilder.
		^ self].
	protectedBlk := aBuilder inBlockDo: [
		self ___emitIRProtectedPartOn___: aBuilder].
	finallyBlk := aBuilder inBlockDo: [
		finalbody ___emitIRStatementsOn___: aBuilder].
	aBuilder add: (aBuilder
		send: #'___ensureFinally___:finally:'
		to: (aBuilder globalNamed: #BaseException)
		with: { protectedBlk. finallyBlk } env: 0).
	^ self

]

{ #category : 'Grail-code generation' }
TryAst >> ___emitPushCatchingFrameOn___: aStream [
	"``target:'' nil -- the ``except*'' emit, which pushes ONE frame before
	dispatching to whichever handler matches, so there is no single ``as''
	name to bind."

	^ self ___emitPushCatchingFrameOn___: aStream target: nil

]

{ #category : 'Grail-code generation' }
TryAst >> ___emitPushCatchingFrameOn___: aStream target: aTargetName [
	"Give the caught exception a frame for the function catching it, at
	___curPos___ (the try-body statement it propagated from) -- but only as a
	FALLBACK (___pushCatchingFrame___ no-ops if a deeper frame already exists),
	so a plain wrapper-less module-level def/method still yields a non-empty
	traceback.  At module scope the frame is CPython's ``<module>''; before the
	body had a ___curPos___ temp there was no store to read and this was skipped
	entirely, which is why an exception caught at module scope had no traceback
	at all.

	BOTH except emits owe this, and the star one did not do it.  The omission
	is invisible until the group PROPAGATES: an ``except*'' that re-raises
	hands its sub-exceptions on with __traceback__ still None, so
	test_traceback's test_exception_group_wrapped_naked printed a bare
	``Exception: 42'' where CPython prints it under its own traceback."

	| frame |
	CallAst functionBeingCompiled
		ifNil: [
			"Module scope.  CPython names this frame ``<module>'' and starts its
			first line at 1; the body declares a ___curPos___ of its own now, so
			the store this reads is there to read."
			CallAst moduleBodyBeingCompiled ifFalse: [^ self].
			frame := { '<module>'. 1. '<module>' }]
		ifNotNil: [:___func | frame := ___func ___catchingFrame___].
	aStream
		nextPutAll: '(BaseException @env0:___payloadOf___: ___ex) @env0:___pushCatchingFrame___: (PyCode @env0:name: ''';
		nextPutAll: (frame at: 1);
		nextPutAll: ''' qualname: ''';
		nextPutAll: (frame at: 3);
		nextPutAll: ''' filename: '.
	self emitSourceFilenameLiteralOn: aStream.
	aStream
		nextPutAll: ' firstlineno: ';
		print: (frame at: 2);
		nextPutAll: ') pos: ___curPos___'.
	"``except X as e'' BINDS e IN THE CATCHING FRAME, and CPython's f_locals
	 shows it -- test_traceback's TestColorizedTraceback reads a
	 capture_locals=True rendering line for line and expects the ``e = ...''
	 entry.  Grail cannot see it the way CPython does: f_locals there is read
	 LIVE at format time, while Grail snapshots the frame while the exception is
	 still propagating, which is before the handler runs at all.
	 So the name is handed over HERE, where it is a compile-time literal, and
	 the value is the exception the frame is being pushed for.  No runtime work
	 and no extra send: it is one more keyword on a call the handler already
	 makes."
	aTargetName ifNotNil: [:n |
		aStream nextPutAll: ' target: '''; nextPutAll: n asString; nextPut: $'].
	aStream nextPutAll: '.'; lf.

]

{ #category : 'Grail-code generation' }
TryAst >> ___exceptStarClauseSpanFieldsFor___: aHandler [
	"``{ beginLine. beginColumn. endLine. endColumn }'' for a whole ``except*''
	CLAUSE -- the keyword through the last character of its body.

	SHARED BY BOTH PATHS deliberately.  The text turns it into the PEP 657
	literal it stores in ___curPos___; the IR path turns it into a position-map
	entry.  They have to agree, because CPython blames the clause for a re-raise
	out of it and both paths are answering the same question -- so the scan
	lives here once rather than being reproduced on the IR side.

	The extent is read from the SOURCE TEXT rather than from the AST, because
	neither node that looks like it should know it does.  The handler's own
	endPosition is wherever the clause is followed by, which is the next line
	for a def at column 0 and the next STATEMENT for anything indented; and its
	last statement's is no better -- a bare ``raise'' answers one character past
	its START.  Where an indented block ends is a fact about the text."

	| spanLine spanCol spanEndLine src lineCount probe text |
	spanLine := aHandler beginLine.
	spanCol := aHandler column.
	src := aHandler sourceString.
	lineCount := (src occurrencesOf: Character lf) + 1.
	spanEndLine := spanLine.
	probe := spanLine + 1.
	[probe <= lineCount
		and: [text := self ___sourceLineAt___: probe in: src.
			text trimSeparators isEmpty
				or: [(self ___indentOf___: text) > spanCol]]] whileTrue: [
		text trimSeparators isEmpty ifFalse: [spanEndLine := probe].
		probe := probe + 1].
	^ { spanLine. spanCol. spanEndLine.
		self ___rstrippedSizeOf___: (self ___sourceLineAt___: spanEndLine in: src) }

]

{ #category : 'Grail-code generation' }
TryAst >> ___exceptStarClauseSpanLiteralFor___: aHandler [
	"A literal PEP 657 position array covering a whole ``except*'' clause -- the
	keyword through the last character of its body -- which is what CPython
	blames for a re-raise out of that clause.

	The extent is read from the SOURCE TEXT rather than from the AST, because
	neither node that looks like it should know it does.  The handler's own
	endPosition is wherever the clause is followed by, which is the next line
	for a def at column 0 and the next STATEMENT for anything indented; and its
	last statement's is no better -- a bare ``raise'' answers one character past
	its START, so the span stopped six columns short and drew carets CPython
	does not draw.  Where an indented block ends is a fact about the text, and
	scanning for it is both shorter and right: the clause runs to the last
	non-blank line indented past the keyword."

	| spanLine spanCol spanEndLine src ws fields text |
	fields := self ___exceptStarClauseSpanFieldsFor___: aHandler.
	spanLine := fields at: 1.
	spanCol := fields at: 2.
	spanEndLine := fields at: 3.
	src := aHandler sourceString.
	ws := WriteStream on: String new.
	ws nextPutAll: '#('; print: spanLine; space; print: spanCol; space;
		print: spanEndLine; space;
		print: (fields at: 4); space.
	text := [aHandler sourceLine] on: Error do: [:ex | nil].
	text isNil
		ifTrue: [ws nextPutAll: 'nil']
		ifFalse: [
			ws nextPut: $'.
			text do: [:c | c == $' ifTrue: [ws nextPut: $']. ws nextPut: c].
			ws nextPut: $'].
	ws nextPut: $).
	^ ws contents

]

{ #category : 'Grail-compile warnings' }
TryAst >> ___finallyContextFor___: anInstVarName in: aContext [
	"The finally block is the context PEP 765 warns in; the body, the
	handlers and the else clause stay in the one the statement is in."

	^ anInstVarName == #'finalbody' ifTrue: [#finally] ifFalse: [aContext]

]

{ #category : 'Grail-code generation' }
TryAst >> ___indentOf___: aLine [
	"Leading whitespace of aLine, in characters."

	| i |
	i := 1.
	[i <= aLine size and: [(aLine at: i) isSeparator]] whileTrue: [i := i + 1].
	^ i - 1

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irCatchTargetEligible___: aName locals: localNames [
	"May ``except E as aName'' be emitted?  A body local, or a name whose store
	routes to the MODULE -- ``global e'' -- which the handler stores through
	___emitIRModuleScopeStoreOf___:from:on: and unbinds with
	removeDynamicInstVar:, ImportAst's rule for the same question.  The parser
	normally records a global-declared as-name among the body's variables as
	well, so the second arm is what keeps the answer right when it does not."

	(localNames includes: aName asString) ifTrue: [^ true].
	"...or a handler of a class-body RUNTIME ``try'' (P3.4), whose as-name
	___emitIRModuleScopeStoreOf___:from:on: binds on the class."
	(self ___isClassBodyRuntimeStoreOf___: aName) ifTrue: [^ true].
	"...or a ``nonlocal'' name past a method-local class, bound and unbound
	through the class's setter cell (#2332)."
	(self ___nameStoreRoutesToClassCell___: aName asSymbol) ifTrue: [^ true].
	^ self ___nameStoreRoutesToModule___: aName asSymbol

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irEligibleStatementLocals___: localNames [
	"try with any number of except clauses (typed, ``except (A, B)'' tuples, or
	bare; optionally ``as name'' binding a local; never ``except*''), an
	optional else (only meaningful with handlers -- Python rejects the other
	spelling), and an optional finally.  A bare try/finally (no except)
	qualifies too.  Every body must be a statement block of emittable
	statements."

	handlers isEmpty
		ifTrue: [
			"try/finally with no except: only meaningful with a finally; ``else''
			without ``except'' is a SyntaxError and cannot occur."
			self ___irHasFinally___ ifFalse: [^ false].
			(orelse isNil or: [orelse size = 0]) ifFalse: [^ false]]
		ifFalse: [
			"Python does not let the two mix in one statement, and the emits are
			different shapes, so the whole statement is one or the other."
			((handlers allSatisfy: [:h | h isStar == true])
				or: [handlers allSatisfy: [:h | h isStar ~~ true]]) ifFalse: [^ false].
			handlers do: [:h |
				h type ifNotNil: [:t |
					"An ``except*'' type is handed to ___exceptStarClause___:type:
					WHOLE -- the text prints it with printSmalltalkOn:, so a tuple
					stays a Python tuple and the helper matches against it.  The
					ordinary clause instead JOINS a tuple into a GemStone
					ExceptionSet with #, because on:do: asks its argument
					#handles:.  Different rules, so different tests."
					h isStar == true
						ifTrue: [(t ___irEligibleValueLocals___: localNames) ifFalse: [^ false]]
						ifFalse: [(self ___irExceptTypeEligible___: t locals: localNames)
							ifFalse: [^ false]]].
				"``except*:'' with no type is a SyntaxError, so a star clause always
				has one; guarded anyway rather than assumed."
				(h isStar == true and: [h type isNil]) ifTrue: [^ false].
				h name ifNotNil: [:n |
					(self ___irCatchTargetEligible___: n locals: localNames)
						ifFalse: [^ false]].
				((h body isKindOf: BlockAst) or: [h body isKindOf: SuiteAst])
					ifFalse: [^ false].
				(h body ___irEligibleStatementsWithLocals___: localNames)
					ifFalse: [^ false]].
			(orelse notNil and: [orelse size > 0]) ifTrue: [
				((orelse isKindOf: BlockAst) or: [orelse isKindOf: SuiteAst])
					ifFalse: [^ false].
				(orelse ___irEligibleStatementsWithLocals___: localNames)
					ifFalse: [^ false]]].
	self ___irHasFinally___ ifTrue: [
		((finalbody isKindOf: BlockAst) or: [finalbody isKindOf: SuiteAst])
			ifFalse: [^ false].
		(finalbody ___irEligibleStatementsWithLocals___: localNames)
			ifFalse: [^ false]].
	((body isKindOf: BlockAst) or: [body isKindOf: SuiteAst]) ifFalse: [^ false].
	^ body ___irEligibleStatementsWithLocals___: localNames

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irExceptStarClauseSpanFor___: aHandler [
	"The clause span as a POSITION-MAP ENTRY --
	``{ beginOffset. endOffset. beginLine. beginColumn. endLine. endColumn }'',
	module offsets -- which is the IR spelling of the literal the text stores in
	___curPos___ for the same frame.

	A single offset cannot say this.  ``at:'' stamps a point, and the reader
	then answers with the smallest RECORDED range containing it; no node has the
	clause's extent (that is what ___exceptStarClauseSpanFieldsFor___: exists to
	work out), so the point fell inside the enclosing def's range and the frame
	rendered the whole def.  An explicit entry is the narrowest range containing
	the stamp, so it wins the innermost contest and draws the two lines CPython
	draws."

	"``lastLine'' rather than ``endLine'': AbstractLocationNode already declares
	 instance variables of that name, and a temp shadowing one is CompileError
	 1030 rather than a shadow."
	| fields srcText lastLine lastCol lineStart |
	fields := self ___exceptStarClauseSpanFieldsFor___: aHandler.
	srcText := aHandler sourceString.
	lastLine := fields at: 3.
	lastCol := fields at: 4.
	"The offset of the character BEFORE the line's first, the way
	 ___sourceLineAt___:in: walks to it; the line then starts at lineStart + 1
	 and its last code character is at lineStart + lastCol."
	lineStart := 0.
	lastLine - 1 timesRepeat: [
		lineStart := srcText indexOf: Character lf startingAt: lineStart + 1].
	^ { aHandler beginPosition. lineStart + lastCol.
		fields at: 1. fields at: 2. lastLine. lastCol }

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irExceptTypeEligible___: aTypeNode locals: localNames [
	"An ``except T'' type is a single emittable value, or an ``except (A, B)''
	tuple of them (non-empty; the text joins the classes into a GemStone
	ExceptionSet with #, and so does the IR emit)."

	"An empty tuple is emitted as the tuple value (see ___emitIRExceptType___:on:),
	so it is judged as one."
	((aTypeNode isKindOf: TupleAst) and: [aTypeNode elts notEmpty]) ifFalse: [
		^ aTypeNode ___irEligibleValueLocals___: localNames].
	^ aTypeNode elts allSatisfy: [:e | e ___irEligibleValueLocals___: localNames]

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irFlowBound___: boundIn locals: localSet [
	"Every path through a try statement, each walked from the set that holds on
	entry to it:
	  * the body walks from boundIn, and the else from what the body LEFT -- an
	    else runs only after the body completed, so the body's bindings hold
	    there (the refinement cut 26 deferred);
	  * each handler walks from boundIn plus its ``as'' name (the payload store
	    precedes its body): the body may have raised before binding anything.
	    Its type expression's reads must be bound at entry too;
	  * the finally walks from boundIn as well -- it also runs when the body
	    raised and no handler matched.
	Afterwards a local is bound if EVERY completing path bound it: the else
	path meets each handler path (a handler ending in raise / return answers
	every local and so drops out of the meet), then the finally's own bindings
	are added, since it runs last on each of those paths.  The ``as'' name is
	left out of its handler's contribution: the text keeps the temp where
	CPython unbinds it, and no read after the statement should rely on either
	-- such a def stays on text."

	| bodyOut elseOut result finalOut |
	bodyOut := body ___irFlowBound___: boundIn locals: localSet.
	bodyOut isNil ifTrue: [^ nil].
	elseOut := (orelse notNil and: [orelse size > 0])
		ifTrue: [orelse ___irFlowBound___: bodyOut locals: localSet]
		ifFalse: [bodyOut].
	elseOut isNil ifTrue: [^ nil].
	result := elseOut.
	handlers do: [:h | | entry hOut |
		h type ifNotNil: [:t |
			(self ___irFlowReadsBound___: t in: boundIn locals: localSet)
				ifFalse: [^ nil]].
		entry := boundIn copy.
		h name ifNotNil: [:n | entry add: n asString].
		hOut := h body ___irFlowBound___: entry locals: localSet.
		hOut isNil ifTrue: [^ nil].
		h name ifNotNil: [:n |
			hOut := hOut copy.
			hOut remove: n asString ifAbsent: []].
		result := self ___irFlowMeet___: result with: hOut].
	self ___irHasFinally___ ifFalse: [^ result].
	finalOut := finalbody ___irFlowBound___: boundIn locals: localSet.
	finalOut isNil ifTrue: [^ nil].
	result := result copy.
	finalOut do: [:n | result add: n].
	^ result

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irHasFinally___ [
	^ finalbody notNil and: [finalbody size > 0]

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	"Each handler's reads of its ``as'' name are satisfied by the payload store
	that precedes its body, like a for target; everything else -- body, every
	handler type and body, else, finally -- is a real read."

	body ___irReadLocalNamesInto___: aSet locals: localSet.
	(orelse notNil and: [orelse size > 0]) ifTrue: [
		orelse ___irReadLocalNamesInto___: aSet locals: localSet].
	(finalbody notNil and: [finalbody size > 0]) ifTrue: [
		finalbody ___irReadLocalNamesInto___: aSet locals: localSet].
	handlers do: [:h | | sub |
		h type ifNotNil: [:t | t ___irReadLocalNamesInto___: aSet locals: localSet].
		sub := Set new.
		h body ___irReadLocalNamesInto___: sub locals: localSet.
		h name ifNotNil: [:n | sub remove: n asString ifAbsent: []].
		sub do: [:r | aSet add: r]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irRefusalDetail___: localSet [
	"IN ___irEligibleStatementLocals___'S ORDER, which is the order the refusal
	actually happens in.  Without this override every refusing try/except
	censused as the bare class name ``shape:TryAst'' -- 25 rows that named the
	statement and not one thing to fix.  TryAst has NINE distinct exits and they
	are not one cut: ``except*'' is exception-group machinery, an ineligible
	except TYPE is an expression problem, and an ``as'' target that is not a
	known local is a scope-collection problem.

	Census only (FunctionDefAst>>___irRefusalIn___:locals:), so it changes no
	generated code; it changes what the board says to work on next.

	Most of these exits are PARSER INVARIANTS and carry the ``invariant:''
	prefix (P1.3): parseTry raises ``expected 'except' or 'finally' block''
	for a try with neither, parses ``else'' only after handlers, raises for a
	mixed or typeless ``except*'', and wraps every block in a SuiteAst.  The
	final row is reached only if this method and the predicate drift apart.
	What can fire on parsed source is an except type, an ``as'' target, or a
	statement inside one of the blocks -- and the walk names a refusing
	statement or type before this runs."

	handlers isEmpty ifTrue: [
		self ___irHasFinally___ ifFalse: [^ #'invariant:TryAst-noHandlersNoFinally'].
		(orelse isNil or: [orelse size = 0])
			ifFalse: [^ #'invariant:TryAst-elseWithoutExcept']].
	((handlers allSatisfy: [:h | h isStar == true])
		or: [handlers allSatisfy: [:h | h isStar ~~ true]])
			ifFalse: [^ #'invariant:TryAst-exceptStarMixed'].
	handlers do: [:h |
		"``except*'' is emitted now (___emitIRExceptStarPartOn___:).  What is
		still refused is a statement MIXING star and non-star clauses, which
		Python rejects anyway, and a star clause with no type, which is a
		SyntaxError -- both named so a future parser change cannot make this row
		reappear without saying which shape it is."
		(h isStar == true and: [h type isNil])
			ifTrue: [^ #'invariant:TryAst-exceptStarNoType'].
		h type ifNotNil: [:t |
			(h isStar == true
				ifTrue: [t ___irEligibleValueLocals___: localSet]
				ifFalse: [self ___irExceptTypeEligible___: t locals: localSet])
					ifFalse: [^ #'shape:TryAst-exceptType']].
		h name ifNotNil: [:n |
			(self ___irCatchTargetEligible___: n locals: localSet)
				ifFalse: [^ #'shape:TryAst-asTargetNotLocal']].
		((h body isKindOf: BlockAst) or: [h body isKindOf: SuiteAst])
			ifFalse: [^ #'invariant:TryAst-handlerBodyShape'].
		(h body ___irEligibleStatementsWithLocals___: localSet)
			ifFalse: [^ #'shape:TryAst-handlerBodyStatement']].
	(orelse notNil and: [orelse size > 0]) ifTrue: [
		((orelse isKindOf: BlockAst) or: [orelse isKindOf: SuiteAst])
			ifFalse: [^ #'invariant:TryAst-elseShape'].
		(orelse ___irEligibleStatementsWithLocals___: localSet)
			ifFalse: [^ #'shape:TryAst-elseStatement']].
	self ___irHasFinally___ ifTrue: [
		((finalbody isKindOf: BlockAst) or: [finalbody isKindOf: SuiteAst])
			ifFalse: [^ #'invariant:TryAst-finallyShape'].
		(finalbody ___irEligibleStatementsWithLocals___: localSet)
			ifFalse: [^ #'shape:TryAst-finallyStatement']].
	((body isKindOf: BlockAst) or: [body isKindOf: SuiteAst])
		ifFalse: [^ #'invariant:TryAst-bodyShape'].
	(body ___irEligibleStatementsWithLocals___: localSet)
		ifFalse: [^ #'shape:TryAst-bodyStatement'].
	^ #'invariant:TryAst-noReason'

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irTryStampPosition___ [
	"The source position the ``on:do:'' (and ``___ensureFinally___:'') send is
	stamped at: the FIRST try-body statement's, as the text's ___curPos___ names
	the try-body statement an exception propagated from.  A frame whose ip is
	at that send -- a stack overflow on entering the protected block, cut 62's
	recursion_chain fixture -- then reports the try body's line (``1 / 0'')
	rather than the statement's own position, which for this node is the
	``except'' header: with the IR-built ``f'' the RecursionError block rendered
	``except ZeroDivisionError:'' as its innermost line, and the fixture's
	one-block-per-link count picked the extra ``ZeroDivisionError:'' up."

	| stmts |
	stmts := [body body] on: Error do: [:e | e return: nil].
	(stmts notNil and: [stmts notEmpty]) ifTrue: [^ stmts first beginPosition].
	^ self beginPosition

]

{ #category : 'Grail-IR Codegen' }
TryAst >> ___irWriteLocalNamesInto___: aSet locals: localSet [
	"Body, handler-body and else writes are all conditional-nested (the body
	may raise, so the else may not run); each ``as'' name's own store is
	self-contained with its handler body and contributes no binding after the
	statement."

	body ___irWriteLocalNamesInto___: aSet locals: localSet.
	(orelse notNil and: [orelse size > 0]) ifTrue: [
		orelse ___irWriteLocalNamesInto___: aSet locals: localSet].
	(finalbody notNil and: [finalbody size > 0]) ifTrue: [
		finalbody ___irWriteLocalNamesInto___: aSet locals: localSet].
	handlers do: [:h | | sub |
		sub := Set new.
		h body ___irWriteLocalNamesInto___: sub locals: localSet.
		h name ifNotNil: [:n | sub remove: n asString ifAbsent: []].
		sub do: [:w | aSet add: w]].
	^ self

]

{ #category : 'Grail-code generation' }
TryAst >> ___rstrippedSizeOf___: aLine [
	"aLine's length with trailing whitespace discounted -- the end column of the
	code on it, which is what a PEP 657 span wants."

	| i |
	i := aLine size.
	[i > 0 and: [(aLine at: i) isSeparator]] whileTrue: [i := i - 1].
	^ i

]

{ #category : 'Grail-code generation' }
TryAst >> ___sourceLineAt___: aLineNumber in: aString [
	"Line aLineNumber of aString, 1-based, without its terminator -- the same
	walk AbstractLocationNode>>sourceLine does, over a line this node does not
	itself begin on."

	| i j lf |
	lf := Character lf.
	i := 0.
	aLineNumber - 1 timesRepeat: [i := aString indexOf: lf startingAt: i + 1].
	j := aString indexOf: lf startingAt: i + 1.
	j == 0 ifTrue: [j := aString size + 1].
	^ aString copyFrom: i + 1 to: j - 1

]

{ #category : 'Grail-code generation' }
TryAst >> ___tryTokenTempName___ [
	"The temp that holds THIS try statement's token while it runs: a fresh
	object made each time the try is entered, which a later clause's shield
	(PyLazyExceptSelector >> handles:) and every handler's
	BaseException ___beginHandler___:token: share.  Only a try with two or more
	clauses has one.

	PER ACTIVATION, because a function may run this try again from inside one of
	its own handlers.  pathlib's Path.mkdir(parents=True) calls itself from its
	``except FileNotFoundError'' clause and relies on the inner call's ``except
	OSError'', and retrying by recursion has the same shape.  The token used to be
	a Symbol naming the try SITE, so the outer call's running handler shielded
	the inner call's later clauses, and an exception only they matched escaped
	both (#2928).

	A TEMP, and so no frame.  An enclosing block holding the token was tried once
	and rejected: the extra frame per try turned test_richcmp's test_recursion
	into a RecursionError (PyLazyExceptSelector class >> on:shieldedAbove:).  The
	IR arm declares it on the method, or on the closure a nested def runs in
	(PyMethodIRBuilder >> tempNamed:); the text arm declares it on an inlined
	``true ifTrue: [...]'', whose temps are slots of the enclosing frame.  Either
	way each activation of the method or closure has its own.

	Named by the try's line, which is unique: a ``try'' starts its own line, so
	two tries that are nested, or that sit in one method, get two temps."

	^ '___tryTok' , self beginLine printString , '___'

]

{ #category : 'Grail-other' }
TryAst >> body [
	^body

]

{ #category : 'Grail-other' }
TryAst >> body: newValue [
	body := newValue

]

{ #category : 'Grail-other' }
TryAst >> finalbody [
	^finalbody

]

{ #category : 'Grail-other' }
TryAst >> finalbody: newValue [
	finalbody := newValue

]

{ #category : 'Grail-other' }
TryAst >> handlers [
	^handlers

]

{ #category : 'Grail-other' }
TryAst >> handlers: newValue [
	handlers := newValue

]

{ #category : 'Grail-other' }
TryAst >> orelse [
	^orelse

]

{ #category : 'Grail-other' }
TryAst >> orelse: newValue [
	orelse := newValue

]

{ #category : 'Grail-code generation' }
TryAst >> printExceptStarOn: aStream [
	"Emit a PEP 654 try/except*.

	    [ body ] on: BaseException do: [:ex |
	        rest := normalize(ex).
	        rest := clause(rest, T1, [:g | n1 := g. body1]).
	        rest := clause(rest, T2, [:g | n2 := g. body2]).
	        finish(rest, ex) ]

	The remainder is THREADED through the clauses rather than each clause
	testing the original: every clause takes its matching subgroup out and
	passes the rest on, which is what makes all of them run instead of
	just the first match.

	finally still wraps the whole thing, so its emit is shared with the
	ordinary path."

	| useEnsureFinally exVar restVar normVar rrVar |
	"A bare ``raise'' inside a handler names the ___heldExc of the textually
	enclosing one, so this block must have one too, or the whole method fails to
	compile on an undefined symbol."
	exVar := '___ex'.
	restVar := '___estar_rest___'.
	"The normalized group is kept SEPARATELY from the remainder because the
	remainder is consumed clause by clause: once a clause has re-raised, the
	merge needs the whole group back to project onto.  ___estar_rr___ collects
	those re-raised subgroups -- see ___exceptStarClause___:type:reraised:do:."
	normVar := '___estar_norm___'.
	rrVar := '___estar_rr___'.
	useEnsureFinally := finalbody size > 0.
	useEnsureFinally ifTrue: [
		aStream nextPutAll: 'BaseException @env0:___ensureFinally___: '; nextPut: $[.
	].
	"``except*'' has the same else rule as ``except'': the else is NOT protected
	by this statement's own clauses.  There is only ONE clause block here
	(handlers are dispatched inside it), so the marker is carried the same way --
	the body block answers ``true'', the clause block ``false''."
	orelse size > 0 ifTrue: [aStream nextPut: $(].
	aStream nextPut: $[; increaseIndent; lf.
	body printSmalltalkOn: aStream.
	orelse size > 0 ifTrue: [aStream nextPutAll: 'true'; lf].
	aStream decreaseIndent.
	aStream nextPutAll: '] @env0:on: BaseException @env0:___catchAll___ do: [:'; nextPutAll: exVar;
		nextPutAll: ' | | '; nextPutAll: restVar; nextPut: $ ; nextPutAll: normVar;
		nextPut: $ ; nextPutAll: rrVar; nextPutAll: ' ___heldExc | '; increaseIndent; lf;
		"A return, break or continue out of the body is no exception."
		nextPutAll: '(BaseException @env0:___isControlFlowSignal___: '; nextPutAll: exVar;
		nextPutAll: ') ifTrue: ['; nextPutAll: exVar; nextPutAll: ' @env0:pass].'; lf;
		nextPutAll: 'BaseException @env0:___atItsTry___: '; nextPutAll: exVar; nextPut: $.; lf.
	self ___emitPushCatchingFrameOn___: aStream.
	aStream nextPutAll: '___heldExc := '; nextPutAll: exVar; nextPut: $.; lf.
	aStream nextPutAll: normVar;
		nextPutAll: ' := BaseExceptionGroup @env1:___exceptStarNormalize___: ';
		nextPutAll: exVar; nextPutAll: '.'; lf.
	aStream nextPutAll: restVar; nextPutAll: ' := '; nextPutAll: normVar;
		nextPutAll: '. '; nextPutAll: rrVar;
		nextPutAll: ' := OrderedCollection @env0:new.'; lf.
	handlers do: [:each |
		aStream nextPutAll: restVar;
			nextPutAll: ' := BaseExceptionGroup @env1:___exceptStarClause___: ';
			nextPutAll: restVar; nextPutAll: ' type: ('.
		each type printSmalltalkOn: aStream.
		aStream nextPutAll: ') reraised: '; nextPutAll: rrVar;
			nextPutAll: ' do: [:___estar_g___ | '; increaseIndent; lf.
		each name ifNotNil: [:n |
			"The SAME module-scope-aware store the ordinary handler uses.  A
			bare ``n := g'' breaks exactly where every other binding form
			did: a ``global''-declared name has no Smalltalk temp, so the
			assignment names an undefined symbol.  test_global's
			test_caught_exception_group is precisely that case."
			"PEP 3110's cleanup applies to ``except*'' too: the clause's body
			runs in a block whose ensure deletes the name however the clause
			ends -- the ordinary handler's ensure, minus the f_locals snapshot
			removal (nothing pushed a target for it).  Only with a name, so a
			clause without one is what it was.  The store comes before that
			block: in it, a function defined in the clause would hold the group."
			self ___emitModuleScopeStoreOf___: n from: '___estar_g___' on: aStream.
			aStream lf; nextPut: $[; lf].
		each body printSmalltalkOn: aStream.
		each name ifNotNil: [:n |
			aStream lf; nextPutAll: '] @env0:ensure: ['.
			self ___emitCatchTargetDeleteOf___: n on: aStream.
			aStream nextPut: $]].
		aStream decreaseIndent; nextPutAll: '].'; lf.
	].
	aStream nextPutAll: '___heldExc := nil.'; lf.
	"TWO calls, one for each way the statement can end, so that a ___curPos___
	store can sit BETWEEN them.  CPython blames different source for the two:
	an unhandled remainder is blamed on the try body the exception came from,
	which is where ___curPos___ already points, while a re-raise is blamed on
	the whole ``except*'' CLAUSE -- keyword through the end of its body, which
	is why test_exception_group_wrapped_naked expects two source lines under
	one frame.  Grail recovers a frame's position by scanning the emitted text
	backwards from the ip, so the store has to be textually between the call
	that must not see it and the call that must.

	Only with exactly ONE handler.  CPython's position is the clause that
	actually re-raised, which is a runtime fact, and a single store in the
	emitted text cannot name a different clause per run; with several the
	position stays what it was rather than being confidently wrong."
	aStream nextPutAll: 'BaseExceptionGroup @env1:___exceptStarFinish___: ';
		nextPutAll: restVar; nextPutAll: ' original: '; nextPutAll: exVar;
		nextPutAll: ' reraised: '; nextPutAll: rrVar; nextPutAll: '.'; lf.
	(CallAst functionBeingCompiled notNil and: [handlers size = 1]) ifTrue: [
		| lit |
		lit := [self ___exceptStarClauseSpanLiteralFor___: (handlers at: 1)]
			on: Error do: [:ex | ex return: nil].
		lit ifNotNil: [self ___emitCurPosStore___: lit on: aStream]].
	aStream nextPutAll: 'BaseExceptionGroup @env1:___exceptStarFinishReraised___: ';
		nextPutAll: restVar; nextPutAll: ' original: '; nextPutAll: exVar;
		nextPutAll: ' reraised: '; nextPutAll: rrVar;
		nextPutAll: ' normalized: '; nextPutAll: normVar.
	"Either finish re-raises anything still in flight; returning at all means a
	clause ran, so the else is not due."
	orelse size > 0 ifTrue: [aStream nextPutAll: '. false'].
	aStream decreaseIndent; lf; nextPutAll: ']'.
	orelse size > 0 ifTrue: [
		aStream nextPutAll: ') ifTrue: ['; increaseIndent; lf.
		orelse printSmalltalkOn: aStream.
		aStream decreaseIndent; nextPut: $]].
	useEnsureFinally ifTrue: [
		aStream nextPutAll: '] finally: ['; increaseIndent; lf.
		finalbody printSmalltalkOn: aStream.
		aStream decreaseIndent; nextPutAll: '].'; lf
	] ifFalse: [aStream nextPutAll: '.'; lf]

]

{ #category : 'Grail-other' }
TryAst >> printSmalltalkOn: aStream [
	"Emit this try/except/else/finally.

	Handlers compile to NESTED protected blocks:

		[[ body ] on: T1 do: [H1] ] on: T2 do: [H2]

	so H1's BODY runs inside H2's protected block.  Without the SHIELD below, an
	exception raised by the first handler was caught by the second -- but Python's
	except clauses are alternatives for the try BODY only, and a raise inside a
	handler leaves the whole statement.  Every handler but the last was exposed to
	every handler after it.

	The shield is a DEPTH.  Each handler body brackets itself with
	BaseException ___beginHandler___:token: / ___endHandler___: (through the ensure: that
	already restores sys.exc_info()), and the selectors of handlers 2..N record
	the depth at which they were INSTALLED and handle nothing once the depth has
	risen above it.  Nesting therefore works: a try inside a handler installs its
	selectors at the raised depth, so its own handlers still catch from its own
	body while this try's later handlers stay shielded.

	Two other designs were built and measured first, and both are worse.  Moving
	the handler bodies outside the on:do: (recording which matched, dispatching
	afterwards) is semantically exact and makes a bare ``raise'' impossible --
	GemStone will not signal an exception whose handler has unwound
	(UncontinuableError 6011), which test_listcomps' test_comp_in_try_except
	catches.  A per-statement flag in a block enclosing the whole try works, and
	costs a stack frame per try: test_richcmp's test_recursion became a
	RecursionError.  An integer captured in the selector costs neither.

	THE ELSE CLAUSE sits OUTSIDE the handler nest and INSIDE the ensure, which is
	the whole reason Python has one: ``else'' is the code that must NOT be
	protected by this statement's own ``except'' clauses.  Emitting it as a tail
	of the try body -- which is what this did -- made every handler catch its own
	else, so

	    try:    x = d[k]
	    except KeyError: handle_missing()
	    else:   use(x)

	reported a KeyError raised by ``use'' as a missing key.  CPython's
	test_exception_variations test_nested_exception_in_else is the case that
	names it.  ``finally'' still covers the else, so the else cannot move outside
	the ensure as well -- it belongs between the two.

	Whether the body fell through is carried as the VALUE of the handler nest:
	the body block ends in ``true'', every handler in ``false'', and ``on:do:''
	answers whichever one ran.  That is deliberately NOT the enclosing-block flag
	rejected above -- it reuses a frame that already exists, so try/except/else
	costs no stack depth that try/except did not."

	| useEnsureFinally emitElseOutside useTryToken |
	"``else'' without ``except'' is a SyntaxError in Python, so the guarded form
	is the only one that occurs.  Keep the inline emit for the impossible case
	rather than dropping the clause on the floor."
	emitElseOutside := orelse size > 0 and: [handlers notEmpty].
	"PEP 654 ``except*'' gets a WHOLLY SEPARATE emit.  The nested-on:do:
	shape below encodes ``first matching clause wins, the rest are
	alternatives''; except* means the opposite -- the raised group is
	SPLIT and every clause runs against its own share -- so there is
	nothing to thread through that shape."
	(handlers notEmpty and: [(handlers at: 1) isStar]) ifTrue: [
		^ self printExceptStarOn: aStream
	].
	"finally-during-propagation: route the finally through
	BaseException>>___ensureFinally___:finally: (instead of a bare ensure:) so
	sys.exc_info() inside the finally sees a propagating exception.  EVERY scope,
	generators included: the helper once re-raised with ``ex pass'', which was
	unsafe in a generator's forked process, and so a generator try/finally kept
	the plain ensure:.  The helper now returns from its handler and re-signals,
	which is safe anywhere, and this test lost its generator clause with it."
	useEnsureFinally := finalbody size > 0.
	"A TRY WITH TWO OR MORE CLAUSES needs a per-ACTIVATION token, shared by its
	clauses, so a later clause can tell ``my own earlier handler raised this''
	from ``something my body called raised it while handling its own
	exception''.  One clause has no sibling to shield, so it emits exactly what
	it always did."
	useTryToken := handlers size > 1.
	"The token lives in a temp of an INLINED block -- ``true ifTrue: [| tok |
	...]'' compiles to a jump, and its temp is a slot of the enclosing frame --
	so it costs no frame (___tryTokenTempName___)."
	useTryToken ifTrue: [
		aStream nextPutAll: 'true ifTrue: [| '; nextPutAll: self ___tryTokenTempName___;
			nextPutAll: ' | '; nextPutAll: self ___tryTokenTempName___;
			nextPutAll: ' := Object @env0:new.'; lf].

	"Open ensure wrapper for finally"
	finalbody size > 0 ifTrue: [
		useEnsureFinally ifTrue: [
			aStream nextPutAll: 'BaseException @env0:___ensureFinally___: '].
		aStream nextPut: $[.
	].

	"Open blocks for each handler.  With an else clause the whole nest is also
	parenthesised, because its value is what decides whether the else runs."
	emitElseOutside ifTrue: [aStream nextPut: $(].
	handlers do: [:each |
		aStream nextPut: $[.
	].

	"Indent body if we have handlers or finally"
	(handlers notEmpty or: [finalbody size > 0]) ifTrue: [
		aStream increaseIndent; lf.
	].

	"Print try body"
	body printSmalltalkOn: aStream.

	"Close the body block with ``true'' -- the value that says the body fell
	through, and so that the else is due.  Emitted only when there is an else to
	decide about, so an ordinary try/except is byte-for-byte what it was."
	emitElseOutside
		ifTrue: [aStream nextPutAll: 'true'; lf]
		ifFalse: [
			"No handlers to escape (``else'' without ``except'' -- not reachable
			from Python source), so the old inline emit is still correct."
			orelse size > 0 ifTrue: [orelse printSmalltalkOn: aStream]].

	"Close each handler"
	1 to: handlers size do: [:index |
		| handler |
		handler := handlers at: index.
		aStream decreaseIndent.
		index = 1
			ifTrue: [aStream nextPutAll: '] @env0:on: ']
			ifFalse: [aStream nextPutAll: ']] @env0:on: '].
		handler type
			ifNil: [
				"A bare ``except:''.  After the first handler it still needs a shield,
				and the shield lives on PyLazyExceptSelector, so the class has to be
				wrapped rather than emitted directly."
				index = 1
					ifTrue: [aStream nextPutAll: '(BaseException @env0:___catchAll___)']
					ifFalse: [
						aStream nextPutAll: '(PyLazyExceptSelector @env0:on: [BaseException] shieldedFor: ', self ___tryTokenTempName___, ')']]
			ifNotNil: [
				"Validate the handler through BaseException ___pyExceptType___:
				before ``on:do:'' sends it #handles:.  Catching a non-exception
				(a str, an instance, a class not derived from BaseException) must
				raise ``TypeError: catching classes that do not inherit from
				BaseException is not allowed'', not MNU on #handles:
				(test_baseexception test_catch_*).  The handler is passed as an
				ARGUMENT so it cannot MNU during the check.

				Both the expression AND that validation go inside a block, held
				by a PyLazyExceptSelector: ``on:do:'' evaluates its on: argument
				when the handler is INSTALLED, but Python evaluates an
				``except <expr>:'' clause only when an exception actually
				reaches it.  Evaluating eagerly made
				  try: ... / except json.decoder.JSONDecodeError: ...
				fail on the success path when the name did not resolve."
				aStream nextPutAll: '(PyLazyExceptSelector @env0:on: [BaseException @env1:___pyExceptType___: '.
				"``except ():'' is legal and catches nothing; an EMPTY tuple has no
				classes to join, and the join below printed ``()'' -- a Smalltalk
				CompileError that took the whole module down.  It takes the
				single-value branch instead: the tuple VALUE, whose handles:
				answers false for no elements, which is CPython's match."
				((handler type isKindOf: TupleAst) and: [handler type elts notEmpty])
					ifTrue: [
						"``except (A, B):`` — emit a GemStone ExceptionSet
						(classes joined with #,) rather than a Python tuple;
						``on:do:`` dispatches ``handles:`` on its argument,
						which a tuple/Array doesn't implement.  Each class is
						validated BEFORE it joins: #, refuses a non-class with an
						uncatchable ArgumentTypeError, where CPython raises the
						TypeError ___pyExceptType___: does
						(``except (ValueError, 42):'', test_exceptions
						test_except_star_invalid_exception_type)."
						aStream nextPut: $(.
						handler type elts doWithIndex: [:each :i |
							i > 1 ifTrue: [aStream nextPutAll: ' @env0:, '].
							aStream nextPutAll: '(BaseException @env1:___pyExceptType___: '.
							each printSmalltalkWithParenthesisOn: aStream.
							aStream nextPut: $)].
						aStream nextPut: $)]
					ifFalse: [
						"Parenthesize — a dotted class expression
						(``except http.client.HTTPException:``) prints as a
						keyword send (``x ___pyAttrLoad___: #...``); unparenthesized
						it merges with the surrounding ``on:...do:`` into one
						mashed selector."
						handler type printSmalltalkWithParenthesisOn: aStream].
				index = 1
					ifTrue: [aStream nextPutAll: (useTryToken
						ifTrue: ['] firstFor: ', self ___tryTokenTempName___, ')']
						ifFalse: ['])'])]
					ifFalse: [
						"Records the depth as it is INSTALLED, which is what makes the
						shield exact under nesting."
						aStream nextPutAll: '] shieldedFor: ', self ___tryTokenTempName___, ')']].
		aStream nextPutAll: ' do: [:___ex | | ___savedExc ___heldExc |'; increaseIndent; lf.
		"Always re-raise Grail's control-flow signals so a Python
		``except Exception`` doesn't swallow a pending ``return`` /
		``break`` / ``continue``.  Without this guard, jinja2's
		``try: ... except Exception: handle_exception()`` traps the
		PythonReturn that carries the render result and dispatches
		into the handler with a BoundMethod-shaped ``___ex``."
		aStream
			nextPutAll: '((___ex isKindOf: PythonReturn) or: [(___ex isKindOf: PythonBreak) or: [___ex isKindOf: PythonContinue]]) ifTrue: [___ex @env0:pass].';
			lf.
		"A clause with a type asks in PyLazyExceptSelector >> handles:."
		handler type ifNil: [
			aStream nextPutAll: 'BaseException @env0:___atItsTry___: ___ex.'; lf].
		"Traceback: give the exception a frame for the function catching it, at
		___curPos___ (the try-body statement it propagated from) -- but only as a
		FALLBACK (___pushCatchingFrame___ no-ops if a deeper frame already
		exists), so a plain wrapper-less module-level def/method still yields a
		non-empty traceback.  Only inside a function (module-level try has no
		___curPos___)."
		handler ___cannotSeeItsException___ ifTrue: [
			aStream nextPutAll: '(BaseException @env0:___isSeen___: ___ex) ifTrue: ['.
			self ___emitPushCatchingFrameOn___: aStream target: nil.
			aStream nextPutAll: ']. ['; lf.
			handler body printSmalltalkOn: aStream.
			aStream lf; nextPutAll: '] @env0:value'] ifFalse: [
		self ___emitPushCatchingFrameOn___: aStream target: handler name.
		"Record ___ex as this session's currently-handled exception (CPython
		sys.exc_info()), restoring the prior value when the handler exits --
		via ensure: so a return/break/continue or a re-raise still restores.
		Runs AFTER the control-flow guard so a pending signal never becomes
		'the current exception'."
		"``___ex'' may be a CARRIER -- a throwaway exception raised to deliver
		the real one without re-signalling it (BaseException
		___signalCarrying___:).  Everything from here on is Python-visible, so
		it must see the PAYLOAD: sys.exc_info(), the ``as e'' binding and a bare
		``raise'' in the body all read what these two lines record."
		"The nested blocks use ___heldExc, which the ensure: lets go of with
		___savedExc: a function defined in the body holds this block's variables
		(___emitIRHandlerBlockFor___:token:answersFalse:on:)."
		aStream
			nextPutAll: '___heldExc := ___ex. ';
			nextPutAll: '___savedExc := BaseException @env0:___beginHandler___: (BaseException @env0:___payloadOf___: ___ex) token: ';
			nextPutAll: (useTryToken ifTrue: [self ___tryTokenTempName___] ifFalse: ['nil']);
			nextPutAll: '. [';
			lf.
		handler name ifNotNil: [
			"Route ``except X as e'' through the module-scope-aware store so
			a module-level e binds the module variable rather than an
			undeclared temp."
			self ___emitModuleScopeStoreOf___: handler name
				from: '(BaseException @env0:___payloadOf___: ___heldExc)' on: aStream.
			aStream lf.
		].
		handler body printSmalltalkOn: aStream.
		aStream lf; nextPutAll: '] @env0:ensure: [BaseException @env0:___endHandler___: ___savedExc. '.
		"CPython DELETES the ``as'' target when the handler ends -- PEP 3110's
		 implicit ``del e'', which is why reading a caught exception after its
		 except block raises NameError.  f_locals has to follow: the sub-exception
		 frame in test_traceback's TestColorizedTraceback is one whose handler has
		 already returned, and CPython's live read shows no target there while the
		 OUTER frame, still inside its handler, does show one.  The binding is
		 pushed in ___pushCatchingFrame___:pos:target:; this is the matching
		 removal, and it is in the ensure: so a return, a break or a re-raise out
		 of the handler unbinds too, exactly as CPython's does."
		handler name ifNotNil: [:n |
			aStream
				nextPutAll: '(BaseException @env0:___payloadOf___: ___heldExc) @env0:___unbindCatchingTarget___: ''';
				nextPutAll: n asString;
				nextPutAll: '''. '.
			"And the binding itself: PEP 3110's implicit ``del NAME''."
			self ___emitCatchTargetDeleteOf___: n on: aStream].
		aStream nextPutAll: ' ___savedExc := nil. ___heldExc := nil]'].
		"Answer ``false'' so a handler that RAN can never be mistaken for a body
		that fell through -- otherwise the else would fire off whatever the
		handler's last statement happened to evaluate to."
		emitElseOutside ifTrue: [aStream nextPutAll: '. false'].
		aStream lf.
	].

	"Close final blocks.  With the helper the finally is the second keyword
	argument (``finally:''); without it, a bare ``@env0:ensure:''."
	handlers notEmpty ifTrue: [
		aStream decreaseIndent.
		"Close the last handler's do: block on its own, so the else clause can be
		hung off the nest's value before the ensure is closed.  Without an else
		this is the leading ``]'' of the old ``]]''/``].'' exactly."
		aStream nextPut: $].
		emitElseOutside ifTrue: [
			aStream nextPutAll: ') ifTrue: ['; increaseIndent; lf.
			orelse printSmalltalkOn: aStream.
			aStream decreaseIndent; nextPut: $]].
		finalbody size > 0
			ifTrue: [
				aStream nextPutAll: (useEnsureFinally ifTrue: ['] finally: ['] ifFalse: ['] @env0:ensure: [']);
					increaseIndent; lf.
				finalbody printSmalltalkOn: aStream.
				aStream decreaseIndent; nextPutAll: '].']
			ifFalse: [aStream nextPutAll: '.'].
	] ifFalse: [
		finalbody size > 0 ifTrue: [
			aStream decreaseIndent;
				nextPutAll: (useEnsureFinally ifTrue: ['] finally: ['] ifFalse: ['] @env0:ensure: [']);
				increaseIndent; lf.
			finalbody printSmalltalkOn: aStream.
			aStream decreaseIndent; nextPutAll: '].'.
		].
	].
	"Close the inlined block that holds the token."
	useTryToken ifTrue: [aStream lf; nextPutAll: '].'].

]
