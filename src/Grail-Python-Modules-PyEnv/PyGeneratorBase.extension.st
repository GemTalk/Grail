Extension { #name : 'PyGeneratorBase' }

{ #category : 'Grail-Instance Creation' }
PyGeneratorBase class >> ___withBlock___: aBlock [
	"withBlock: under a Grail-internal selector, for the generated code that
	wraps a generator / coroutine body without a def to name (generator
	expressions, a generator lambda, a closure-form def).  Generated code must
	not send its own plumbing in env 1 under a selector that decodes as a
	Python name (issue #1155).  Sent to self, so PythonCoroutine's and
	PythonAsyncGenerator's own withBlock: still apply."

	^ self withBlock: aBlock

]

{ #category : 'Grail-Introspection' }
PyGeneratorBase class >> __dir__ [
	"dir(generator) without ``withBlock''.  withBlock: is the Smalltalk
	constructor (the senders are Grail's own Smalltalk; generated code uses
	___withBlock___:), compiled in env 1, so it decodes as a Python method
	name and the class-side scan listed it -- in dir() of every generator,
	coroutine and async generator, since an instance's dir() includes its
	type's (test_generators' email doctest)."

	^ super __dir__ @env0:reject: [:each | each @env0:asString @env0:= 'withBlock']

]

{ #category : 'Grail-Instance Creation' }
PyGeneratorBase class >> withBlock: aBlock [
	"Wrap aBlock as a fresh generator.  No work happens until the
	first advance — Python semantics."

	| gen |
	gen := self @env0:new.
	gen @env0:_initWithBlock: aBlock.
	^ gen

]

{ #category : 'Grail-Private' }
PyGeneratorBase class >> withBlock: aBlock name: aName qualname: aQualname code: aCodeThunk [
	"withBlock:, carrying the identity CPython stamps on the object at call
	time: the def's name and qualified name (stored as the dynamic instVars
	__name__ / __qualname__, so they read AND reassign through the ordinary
	attribute path), and a niladic block that builds the code object on the
	first gi_code read -- a thunk because most generators are never asked for
	their code, so the per-call cost stays three pointer stores.

	aCodeThunk may be nil (Smalltalk-built helpers): those have no source to
	describe, and gi_code answers the honest AttributeError rather than
	inventing a code object.  A generator expression passes one: its code
	is CPython's ``<genexpr>'' code object (#2822)."

	| gen |
	gen := self withBlock: aBlock.
	aName @env0:ifNotNil: [gen @env0:dynamicInstVarAt: #'__name__' put: aName].
	aQualname @env0:ifNotNil: [gen @env0:dynamicInstVarAt: #'__qualname__' put: aQualname].
	gen ___setCodeThunk___: aCodeThunk.
	^ gen

]

{ #category : 'Grail-Private' }
PyGeneratorBase class >> withBlock: aBlock name: aName qualname: aQualname nestedCode: aCodeThunk [
	"withBlock:name:qualname:code: for a def that IS A BLOCK -- a
	function-local or exec'd def, which codegen compiles to a closure rather
	than a method.

	CPython takes a generator's names and code from the FUNCTION OBJECT at call
	time: a renamed ``func.__name__'' names the next generator, and
	``g.gi_code is f.__code__''.  The literals are the def's, so a rename was
	ignored and gi_code built a second code object (test_generators' test_name
	and its syntax doctest).  Codegen emits this send directly in the
	function's block, so the frame above this one is that block's activation,
	and its receiver is the function.  Reading it costs ~135ns per generator
	created; a def compiled to a method still sends code:, and no other call
	pays anything."

	| gen |
	gen := self withBlock: aBlock name: aName qualname: aQualname code: aCodeThunk.
	gen ___adoptFunction___: ((GsProcess @env0:_frameContentsAt: 2) @env0:at: 10).
	^ gen

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___addCapturedLocalsTo___: aDict [
	"Add to aDict, a started body's locals as its stack levels show them, the
	bound ones they do not show (#3632); answer aDict.

	The body's variables belong to the def that made the generator, and the body
	block closes over them.  A level shows only the variables its own code
	names.  So one that only an ``except'' clause, a loop or a try inside the
	body names was missing whenever that code was not running, and the name of
	an ``except ... as e'' even while it was, because the clause runs in a block
	with an argument.  So was a generator expression's free variable that only an
	expression nested in it reads (#4124)."

	block @env0:isNil ifTrue: [^ aDict].
	(self ___capturedSlots___: self ___localNameFilter___ free: self ___expressionFreeNames___) @env0:do: [:each | | nm v |
		nm := each @env0:at: 3.
		v := (each @env0:at: 1) @env0:at: (each @env0:at: 2).
		(v @env0:notNil @env0:and: [(aDict @env0:includesKey: nm) @env0:not])
			ifTrue: [aDict @env0:at: nm put: v]].
	"The free variables, as for an unstarted body (___unstartedLocals___)."
	self ___freeVariablesDo___: [:nm :cell | | v |
		v := cell @env0:___readOrMarker___.
		(v @env0:== PyCell @env0:___emptyMarker___ @env0:or: [aDict @env0:includesKey: nm])
			ifFalse: [aDict @env0:at: nm put: v]].
	^ aDict

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___adoptFunction___: aFunction [
	"Record aFunction, the block whose call made this generator (see
	withBlock:name:qualname:nestedCode:), and take its names if they are not
	the def's.

	CHEAP UNLESS THE FUNCTION WAS CHANGED.  Reading all three of its names and
	code eagerly cost ~1.7us on a ~660ns generator call.  An unchanged
	function's names ARE the def's literals, already stored, so the one probe
	made here is whether it has per-object slots at all -- a rename, or
	functools.update_wrapper's writes -- and the names are re-read only then.
	Its code waits for the first gi_code read (___functionCode___)."

	| attrs n q |
	(aFunction @env0:isKindOf: ExecBlock) ifFalse: [^ self].
	codeFunction := aFunction.
	attrs := ExecBlockAttrs.
	((attrs @env0:slotTable) @env0:includesKey: aFunction) ifFalse: [^ self].
	self ___functionCode___ @env0:isNil ifTrue: [^ self].
	n := attrs @env0:slotAt: aFunction attr: '__name__'.
	n @env0:isNil ifFalse: [self @env0:dynamicInstVarAt: #'__name__' put: n].
	q := attrs @env0:slotAt: aFunction attr: '__qualname__'.
	q @env0:isNil ifFalse: [self @env0:dynamicInstVarAt: #'__qualname__' put: q]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___bodyMethod___ [
	"The compiled method of the body block, or nil once the body has finished."

	^ block @env0:isNil ifTrue: [nil] ifFalse: [block @env0:method]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___captureConsumerState___ [
	"The consumer's exception bookkeeping, saved across a resume of the generator
	body: its ``currently-handled exception'' (CPython sys.exc_info()) AND the
	handler depth / try-token stack.

	All of it lives in SESSION-wide SessionTemps slots, but all of it is really a
	property of one thread of execution, and a generator is a second one: the body
	runs on a forked process and can SUSPEND while an exception of its own is
	being handled -- inside an ``except'', or inside a ``finally'' that yields.
	Whatever it left in those slots then belongs to the generator, not to the
	consumer that just got control back.

	Without the save/restore pair the leak is visible in both halves:

	  * the CURRENT EXCEPTION -- a body that yields from inside its ``finally''
	    during close() leaves the GeneratorExit installed, so the ``generator
	    ignored GeneratorExit'' RuntimeError that close() then raises picks it up
	    as __context__, where CPython chains nothing at all (PEP 342,
	    test_close_and_throw_yield);

	  * the HANDLER STACK -- two coroutines both parked inside
	    ``except BlockingIOError: await ...'' (the canonical asyncio retry idiom,
	    and the shape of every socket coroutine in the event loop) unwind each
	    other's bookkeeping.  One is then left with its own try token still on the
	    stack, so every later clause of that try is shielded from then on and the
	    next exception escapes UNCAUGHT -- ``except BaseException'' included.  See
	    BaseException >> ___captureHandlerState___.

	___yield___: does the mirror-image save/restore for the body, so each side
	keeps its own."

	^ BaseException @env0:___captureThreadState___

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___capturedArgsOf___: aMethod [
	"The arguments of aMethod that a block nested in it refers to, in order:
	the ones the kernel copies into aMethod's context, where no offset of
	aMethod's own names them.  A reference is a name some nested block holds
	at a context offset (___referencedNamesUnder___:into:).  Grail's generated
	blocks do not reuse an enclosing argument's name, so the name identifies
	the argument."

	| used names |
	used := Set @env0:new.
	self ___referencedNamesUnder___: aMethod into: used.
	names := aMethod @env0:argsAndTemps.
	^ ((1 @env0:to: aMethod @env0:numArgs)
		@env0:select: [:k | used @env0:includes: (names @env0:at: k) @env0:asString])
			@env0:collect: [:k | names @env0:at: k]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___capturedSlots___: allowed [
	"___capturedSlots___:free:, for the generator function's own variables."

	^ self ___capturedSlots___: allowed free: #()

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___capturedSlots___: ownNames free: freeNames [
	"{ context . slot . f_locals name } for each variable the body block closed
	over, innermost context first, kept to the names in ``ownNames'', or all of
	them when it is nil.  ___unstartedSlots___ says how they are found.

	Past the generator function's boundary are the enclosing functions'
	variables, kept to the ones in freeNames."

	| vc meth home m out allowed |
	allowed := ownNames.
	vc := block @env0:staticLink.
	meth := block @env0:method.
	home := meth @env0:homeMethod.
	out := OrderedCollection @env0:new.
	m := self ___enclosingMethodOf___: meth in: home.
	[m @env0:notNil @env0:and: [vc @env0:notNil]] whileTrue: [
		((self ___ownsContext___: m) @env0:and: [allowed @env0:~~ freeNames
			@env0:or: [self ___declaresAContext___: m in: home]]) ifTrue: [
			(self ___slotNamesOf___: vc from: m) @env0:doWithIndex: [:nm :i |
				(nm @env0:notNil @env0:and: [allowed @env0:isNil @env0:or: [allowed @env0:includes: nm]])
					ifTrue: [out @env0:add: { vc . i . nm }]].
			vc := vc @env0:parent].
		(m @env0:isMethodForBlock @env0:not @env0:or: [m @env0:numArgs @env0:> 0])
			ifTrue: [
				freeNames @env0:isEmpty ifTrue: [^ out].
				allowed := freeNames].
		m := self ___enclosingMethodOf___: m in: home].
	^ out

]

{ #category : 'Grail-Yield Protocol' }
PyGeneratorBase >> ___chainingToOwnException___: aBlock [
	"Evaluate aBlock, which throws into the sub-iterator of this generator.  An
	exception that comes out of it gets what this generator is handling as its
	__context__, in place of any it had: CPython's _gen_throw raises it again in
	the delegating generator, whose _PyErr_ChainStackItem does that.  A
	StopIteration is the sub-iterator's return and is not raised here."

	| own |
	own := BaseException @env0:___currentException___.
	own @env0:isNil ifTrue: [^ aBlock @env0:value].
	^ aBlock
		@env0:on: AbstractException
		do: [:ex | | payload |
			payload := BaseException @env0:___payloadOf___: ex.
			((payload @env0:isKindOf: BaseException)
				and: [payload ~~ own
				and: [(payload @env0:isKindOf: StopIteration) @env0:not]]) ifTrue: [
					payload @env0:dynamicInstVarAt: #'___context___' put: nil.
					payload ___applyImplicitContext___].
			ex @env0:pass]

]

{ #category : 'Grail-Coroutine Protocol' }
PyGeneratorBase >> ___checkedAwaitIterator___: anIterator [
	"What __await__ answered, validated as CPython's GET_AWAITABLE validates
	it: a coroutine is rejected by name (its own message, and checked FIRST,
	because a Grail coroutine responds to __next__ and would slip past the
	iterator test), then anything that is not an iterator is rejected naming
	its type.  Both messages verbatim from CPython 3.14."

	(anIterator @env0:isKindOf: PythonCoroutine) ifTrue: [
		^ TypeError ___signal___: '__await__() returned a coroutine'].
	(self ___isRealIterator___: anIterator) ifFalse: [
		^ TypeError ___signal___:
			('__await__() returned non-iterator of type '''
				@env0:, (bytes ___pyTypeNameOf___: anIterator) @env0:, '''')].
	^ anIterator

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___checkNotRunning___ [
	"Guard every consumer entry point against re-entering a generator that is
	already executing -- Python's ``ValueError: generator already executing''.

	Without it the re-entry DEADLOCKED rather than raising: the consumer
	signalled producerSem and then waited on consumerSem, but the ``producer''
	it was waiting for is the very process doing the waiting, so nothing could
	ever signal back and the scheduler reported the whole session deadlocked.
	``yield from gi'' inside gi is the direct case (test_attempted_yield_from_loop),
	and delegation makes it easy to reach indirectly: one() delegates to two(),
	which delegates back to one() (test_delegating_generators_claim_to_be_running)."

	running @env0:ifTrue: [
		^ ValueError ___signal___:
			(self ___pyKindWords___ @env0:, ' already executing')]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___clearFromFrame___ [
	"frame.clear() on this generator's frame -- CPython 3.14's frame_clear for a
	generator-owned frame: refused while the body runs or is parked at a yield,
	and otherwise the generator is finalized, as its destructor would."

	running == true ifTrue: [
		^ RuntimeError ___signal___: 'cannot clear an executing frame'].
	(started == true and: [done ~~ true]) ifTrue: [
		^ RuntimeError ___signal___: 'cannot clear a suspended frame'].
	self ___finalizeFromFrameClear___

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___close___ [
	"Politely shut the generator down by injecting GeneratorExit
	at the suspended yield point.  No-op if not started or already
	finished.  Raises RuntimeError if the body catches GeneratorExit
	and yields again — per Python."

	| ___savedState___ result |
	started ifFalse: [
		done := true.
		self @env0:___releaseBody___.
		^ None
	].
	done ifTrue: [^ None].
	self ___checkNotRunning___.
	___savedState___ := self ___captureConsumerState___.
	self @env0:___bindToResumer___.
	injectedException := GeneratorExit @env0:new.
	sentValue := nil.
	running := true.
	producerSem @env0:signal.
	[consumerSem @env0:wait] @env0:ensure: [running := false. self ___restoreConsumerState___: ___savedState___].
	self @env0:___unrootParkedProducer___.
	done ifFalse: [
		RuntimeError ___signal___:
			(self ___pyKindWords___ @env0:, ' ignored GeneratorExit')
	].
	"PEP 342: close() SUPPRESSES a StopIteration, so a body that caught the
	GeneratorExit and returned a value leaves an exhausted generator, not one
	holding that value.  Dropping it here makes the later next() report
	``StopIteration'' with value None, as CPython does
	(test_close_and_throw_return).

	close() ANSWERS that value instead (CPython 3.13): a body that catches the
	GeneratorExit and returns 0 makes gen.close() 0, once -- a second close()
	finds the generator finished and answers None (test_close_return_value,
	test_close_closed).  A body that let an exception out returned nothing."
	result := (escapedException @env0:isNil and: [returnValue @env0:notNil])
		ifTrue: [returnValue]
		ifFalse: [None].
	returnValue := None.
	"The body is now finished.  Absorb the GeneratorExit this method itself
	injected -- close() answers None rather than re-raising what it asked for --
	but let any OTHER exception the body raised on its way out propagate, which
	is what CPython's gen.close() does (test_close_and_throw_raise_exception
	throws from a ``finally'' during the close and expects to see it).
	_forkBody no longer discriminates, so the choice is made here."
	escapedException @env0:isNil ifFalse: [
		(escapedException @env0:isKindOf: GeneratorExit)
			ifTrue: [
				"Absorbed, so nothing will ever walk its traceback -- and the
				body-side frames _forkBody stashed for it hold the body's block
				as a frame receiver and through it every local.  When that
				stash was a session-wide registry, a closed generator kept its
				locals for the rest of the session
				(test_close_releases_frame_locals); it is on the exception now,
				and dropping it still frees them as soon as close() returns."
				BaseException @env0:___dropGeneratorStack___:
					(BaseException @env0:___payloadOf___: escapedException).
				escapedException := nil]
			ifFalse: [^ self ___signalEscapedException___]].
	^ result

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___closeDelegate___: anIterator [
	"Close the sub-iterator of a delegation that is being shut down -- CPython's
	gen_close_iter.

	PEP 380 writes the close half as ``try: _c = _i.close / except
	AttributeError: pass / else: _c()'', so a sub-iterator without a close is
	simply skipped.  What the PEP does not say, and CPython's implementation
	does, is what happens when that ATTRIBUTE LOOKUP raises something other than
	AttributeError -- an object with a __getattr__ hook that fails.

	It cannot propagate.  We are here because a GeneratorExit is already
	unwinding the delegating generator, and that GeneratorExit has to carry on
	out of this body for close() to answer None; replacing it would turn
	``gen.close()'' into a raise.  Nor can the exception simply be dropped:
	silence is what test_yield_from's test_broken_getattr_handling saw, and it
	is a failure the user has no way to learn about.

	So CPython calls PyErr_FormatUnraisable, and so does this: the exception goes
	to sys.unraisablehook -- reported by default, observable by a test that
	installs its own hook -- and the close is skipped.

	The FORMAT variant, not the plain one, is what 3.14 uses here, and the two
	fill the hook's argument differently: PyErr_FormatUnraisable puts the message
	in ``err_msg'' and leaves ``object'' None, where PyErr_WriteUnraisable does
	the reverse.  A hook that prints ``args.object'' would print None either way
	if this got it backwards, so the message carries the sub-iterator's repr."

	| closer |
	"Fast path: a sub-iterator with a real Smalltalk-visible close, which is
	every generator and every Grail-compiled Python class defining one."
	(anIterator ___respondsTo___: #'close') ifTrue: [^ anIterator @env1:close].
	closer := [self ___probeDelegationAttr___: anIterator named: 'close']
		@env0:on: AbstractException
		do: [:ex |
			(sys instance)
				@env1:___callUnraisableHook___: ex
				object: nil
				errMsg: ('Exception ignored while closing generator '
					@env0:, (self ___safeReprOf___: anIterator)).
			ex @env0:return: nil].
	closer @env0:isNil ifTrue: [^ nil].
	^ closer @env1:value: #() value: nil

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___codeObjectOrSignal___: anAttrName [
	"The code object the call site described, built on first read and then
	memoized — CPython's gi_code is one object for the generator's lifetime,
	and inspect masks flags off it repeatedly.  With no thunk there is no def
	to describe, so the read raises the same AttributeError an object without
	the attribute would, named for the SPELLING the caller used (gi_code /
	cr_code / ag_code).

	It is the function's own __code__ whenever that can be found -- from the
	function block for a def compiled to a block (___functionCode___), from
	its class's code table for one compiled to a method (___methodCode___) --
	because CPython's gi_code IS f.__code__, and the body's frame reports
	that object too.  The thunk's own code, which agrees with it field by
	field, is the answer only when neither is found."

	codeObject @env0:ifNil: [
		codeThunk @env0:ifNil: [
			^ AttributeError ___signal___:
				('''' @env0:, (bytes ___pyTypeNameOf___: self)
					@env0:, ''' object has no attribute '''
					@env0:, anAttrName @env0:, '''')].
		codeObject := self ___functionCode___ @env0:ifNil: [
			self ___methodCode___ @env0:ifNil: [codeThunk @env0:value]]].
	^ codeObject

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___coercedThrowArg___: anException [
	"The single-arg throw form accepts an exception CLASS as well as an
	instance -- ``gen.throw(SyntaxError)'' instantiates it bare,
	un-deprecated and used by test_asyncgen's anext crosstests.  Anything
	that is neither is CPython's TypeError.  Shared with PyAsyncGenASend,
	whose own guards must see the coerced form (its unstarted-aclose special
	case tests isKindOf: GeneratorExit, which a CLASS argument would dodge)."

	(anException @env0:isKindOf: BaseException) ifTrue: [^ anException].
	((anException @env0:isKindOf: Behavior)
		@env0:and: [anException @env0:inheritsFrom: BaseException])
		ifTrue: [^ anException @env1:___pyCallValue___: { } kw: nil].
	^ TypeError @env1:___signal___:
		('exceptions must be classes or instances deriving from BaseException, not '
			@env0:, (bytes ___pyTypeNameOf___: anException))

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___declaresAContext___: aMethod in: aRoot [
	"Whether the context aMethod names at lexical level 0 is its own, for a
	method that names one (___ownsContext___:).

	The kernel lists a variable a block only refers to like one it declares, and
	gives both level 0 when the block runs in its enclosing context.  A block
	with no arguments is a part of some def's body, and a def declares a variable
	once: if the code around it, out to the def's own block, has each of these
	names, that code built the context.  The receiver, which a method's own list
	leaves out, is never a block's."

	| names ofs outer known |
	aMethod @env0:numArgs @env0:> 0 ifTrue: [^ true].
	aMethod @env0:isMethodForBlock ifFalse: [^ true].
	known := Set @env0:with: 'self'.
	outer := aMethod.
	[outer := self ___enclosingMethodOf___: outer in: aRoot.
	outer @env0:notNil @env0:and: [
		names := outer @env0:argsAndTemps.
		ofs := outer @env0:_argsAndTempsOffsets.
		1 @env0:to: (ofs @env0:size @env0:min: names @env0:size) do: [:j |
			(j @env0:<= outer @env0:numArgs @env0:or: [(ofs @env0:at: j) @env0:> 0
				@env0:and: [((ofs @env0:at: j) @env0:bitAnd: 16rFF) @env0:= 0]])
					ifTrue: [known @env0:add: (names @env0:at: j) @env0:asString]].
		outer @env0:numArgs @env0:= 0 @env0:and: [outer @env0:isMethodForBlock]]] whileTrue.
	names := aMethod @env0:argsAndTemps.
	ofs := aMethod @env0:_argsAndTempsOffsets.
	1 @env0:to: (ofs @env0:size @env0:min: names @env0:size) do: [:j | | o nm |
		o := ofs @env0:at: j.
		nm := (names @env0:at: j) @env0:asString.
		((o @env0:> 0 @env0:and: [(o @env0:bitAnd: 16rFF) @env0:= 0])
			@env0:and: [(known @env0:includes: nm) @env0:not])
				ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___delegationTargetWhenParked___ [
	^ (started == true
		and: [done ~~ true
		and: [running ~~ true
		and: [delegationTarget ~~ nil]]])
		@env0:ifTrue: [delegationTarget] ifFalse: [None]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___delegationTargetWhileAlive___ [
	"ag_await's wider gate: CPython reports the awaited object through the
	whole asend-in-flight window, running included (measured: mid-await the
	generator's state is AGEN_RUNNING and ag_await is the generator)."

	^ (done ~~ true and: [delegationTarget ~~ nil])
		@env0:ifTrue: [delegationTarget] ifFalse: [None]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___enclosingMethodOf___: aMethod in: aRoot [
	"The method or block method among aRoot and the block methods nested in it
	whose own block literals include aMethod, or nil: the code whose
	activation built aMethod's block, and so the one that names what it
	captured."

	(aRoot @env0:_blockLiterals @env0:ifNil: [#()]) @env0:do: [:each | | m found |
		m := (each @env0:isKindOf: ExecBlock) ifTrue: [each @env0:method] ifFalse: [each].
		(m @env0:isKindOf: GsNMethod) ifTrue: [
			m == aMethod ifTrue: [^ aRoot].
			found := self ___enclosingMethodOf___: aMethod in: m.
			found @env0:notNil ifTrue: [^ found]]].
	^ nil

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___expressionFreeNames___ [
	"The co_freevars of a generator with no function of its own, as Strings: a
	generator expression's (#3155).  Empty for one that has a function, whose
	cells answer for them (___freeVariablesDo___:)."

	| code names |
	(codeFunction @env0:notNil @env0:or: [codeThunk @env0:isNil]) ifTrue: [^ #()].
	code := [self ___codeObjectOrSignal___: 'gi_code']
		@env0:on: Error do: [:ex | ex @env0:return: nil].
	code @env0:isNil ifTrue: [^ #()].
	names := [code @env0:dynamicInstVarAt: #'___freevars___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	names @env0:isNil ifTrue: [^ #()].
	^ names @env0:collect: [:each | each @env0:asString]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___finalizeFromFrameClear___ [
	"_PyGen_Finalize for a generator that is not suspended: one never started
	is closed; a finished one has nothing left to do."

	started == true ifFalse: [done := true. self @env0:___releaseBody___]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___frameCode___ [
	"The code the body's frame runs on, when this generator was made by a def
	compiled to a BLOCK -- a nested def, a PEP 695 generic one (its def sits
	in the type-parameter scope), an exec'd one -- and that code is the
	function's own __code__; nil otherwise.

	The frame walks cannot find it themselves (#2914).  The body is a block
	of its own, passed to withBlock:, so the block a frame runs is not the
	function block ExecBlock >> ___pyCode___: recorded, and its HOME is the
	method enclosing the def: the outer function for a nested generator, the
	scope function for a generic one, the class-body helper for a generic
	method under IR.  Named from that home, the frame took the enclosing
	function's name, or kept the right name but lost the qualname, and its
	f_code was a stand-in built from the name.  The generator knows its
	function (___adoptFunction___:), so it says which code it is.

	A def compiled to a METHOD answers nil: its frame already finds the
	function's code from its home, which IS the def, and its gi_code is that
	same object (___methodCode___).  Read through the memoized gi_code, so a
	frame walk builds nothing after the first."

	| code |
	codeFunction @env0:isNil ifTrue: [^ nil].
	codeThunk @env0:isNil ifTrue: [^ nil].
	code := self ___codeObjectOrSignal___: 'gi_code'.
	^ code @env0:== (ExecBlockAttrs @env0:slotAt: codeFunction attr: '__code__')
		ifTrue: [code]
		ifFalse: [nil]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___freeVariablesDo___: aBlock [
	"Evaluate aBlock with the name and cell of each of the body's free
	variables, in co_freevars order.  An unstarted frame reports them, as
	CPython's does (test_inspect's test_getcoroutinelocals): its function
	copies its closure into the frame before the generator is made.

	The cells are the function's own __closure__, which reads the binding as
	it is now (ExecBlockAttrs class >> ___closureFor___:).  The unstarted body
	captured these variables too, but in the enclosing def's context, whose
	slots only that def's code names, and only when the body reads them
	itself rather than through a nested def.  The closure is the one record
	that has each of them, by name.

	Nothing for a generator with no function of its own, which includes a
	def compiled to a method: its __class__ cell is not reported."

	| code names cells |
	codeFunction @env0:isNil ifTrue: [^ self].
	code := self ___functionCode___.
	code @env0:isNil ifTrue: [^ self].
	names := [code @env0:dynamicInstVarAt: #'___freevars___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(names @env0:isNil @env0:or: [names @env0:isEmpty]) ifTrue: [^ self].
	cells := ExecBlockAttrs @env0:slotAt: codeFunction attr: '__closure__'.
	(cells @env0:isNil @env0:or: [cells == None]) ifTrue: [^ self].
	1 to: (names @env0:size @env0:min: cells @env0:size) do: [:i | | c |
		c := cells @env0:at: i.
		(c @env0:isKindOf: PyCell) ifTrue: [
			aBlock @env0:value: (names @env0:at: i) @env0:asString value: c]]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___functionCode___ [
	"The __code__ of the function block that made this generator, when that
	block is this generator's own def; nil otherwise, and for a def compiled to
	a method, which records no function.

	The block above a nestedCode: send is always the def's own, but the check
	is cheap here -- gi_code is rarely read -- and keeps a stray caller from
	lending its code: the def's co_name must match, which a rename leaves
	alone."

	| code coName defName |
	(codeFunction @env0:isNil @env0:or: [codeThunk @env0:isNil]) ifTrue: [^ nil].
	code := ExecBlockAttrs @env0:slotAt: codeFunction attr: '__code__'.
	code @env0:isNil ifTrue: [^ nil].
	coName := [code @env0:dynamicInstVarAt: #'co_name']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	defName := [codeThunk @env0:value @env0:dynamicInstVarAt: #'co_name']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(coName @env0:notNil @env0:and: [coName @env0:asString @env0:= defName @env0:asString])
		ifFalse: [^ nil].
	^ code

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___genexpSource___: anObject [
	"A generator expression's outermost iterator, as its loop is about to take
	it -- CPython's ``.0''.  It was acquired with __iter__ at construction, so
	it is an iterator unless something replaced it since: a write through the
	unstarted frame's f_locals (test_generators' test_modify_f_locals).
	CPython's loop does not call iter() again and raises from FOR_ITER, so
	neither does this; without the check the loop's __next__ send would fail
	as a missing attribute instead."

	(self ___isRealIterator___: anObject) ifTrue: [^ anObject].
	^ TypeError ___signal___: ('''' @env0:, anObject ___pyTypeNameForError___
		@env0:, ''' object is not an iterator')

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___genFrame___ [
	"Python's ``gen.gi_frame'' — None once the body has finished, a frame
	object until then.  CPython's tests lean on exactly that None-flip
	(test_cr_frame_after_close), and inspect's state functions read only the
	None-ness, never the contents.

	The frame is Grail's lightweight PyFrame carrier: f_code the real code
	object, f_lineno the def's first line, f_back None — which is also what
	CPython answers for a SUSPENDED frame, whose back-pointer exists only
	while the frame is on a stack.  What it does not carry is a locals
	mapping or the advancing line of the parked body; that is live-frame
	work (BaseException's stack machinery) and belongs with it."

	done @env0:ifTrue: [frameObject := nil. ^ None].
	frameObject @env0:ifNil: [ | code lineno |
		code := codeThunk @env0:ifNil: [None] ifNotNil: [self ___codeObjectOrSignal___: 'gi_code'].
		lineno := code == None
			ifTrue: [0]
			ifFalse: [(code @env0:dynamicInstVarAt: #'co_firstlineno')
				@env0:ifNil: [0]].
		frameObject := PyFrame @env0:code: code lineno: lineno back: None globals: None.
		"A WEAK way back, for frame.clear() (PyFrame>>clear): CPython's frame
		 finds its generator from the frame's own memory and does not own it, so
		 a frame kept after its generator is dropped must not keep it alive."
		frameObject @env0:dynamicInstVarAt: #'___generator___'
			put: (WeakReference @env0:on: self)].
	^ frameObject

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___genRunning___ [
	"Python's ``gen.gi_running'' — True while this generator's body is
	executing.  A debugger reads it, and so does test_yield_from's
	test_delegating_generators_claim_to_be_running_with_close, which checks it
	from inside a sub-iterator's close() while the delegator is mid-resume."

	^ running @env0:ifTrue: [True] ifFalse: [False]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___genSuspended___ [
	"Python's ``gen.gi_suspended'' (3.12+) — True when the body has started,
	is not currently executing, and has not finished: parked at a yield.
	inspect.getgeneratorstate consults this BEFORE gi_frame, which is what
	lets the four states come out right without a real interpreter frame."

	^ (started == true and: [running ~~ true and: [done ~~ true]])
		@env0:ifTrue: [True] ifFalse: [False]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___genYieldFrom___ [
	"Python's ``gen.gi_yieldfrom'' -- the iterator this generator is
	suspended delegating to, None otherwise (fresh, running, finished, or
	parked at a plain yield).  Identity is CPython's contract:
	``og.gi_yieldfrom is inner_gen'' while suspended inside the yield-from
	(measured)."

	^ self ___delegationTargetWhenParked___

]

{ #category : 'Grail-Coroutine Protocol' }
PyGeneratorBase >> ___grailAwait___: anObject [
	"``await anObject'' from inside a coroutine body.  CPython's GET_AWAITABLE
	followed by its send/yield loop -- which is PEP 492's own definition of
	await: it REUSES yield-from's delegation machinery rather than having any of
	its own.  So this is a two-line method over ___yieldFrom___:, and that is
	the point.

	WHAT IT FIXES, and it is the difference between having an event loop and not
	being able to have one.  ``await'' used to be driven by the CLASS-side
	PythonCoroutine >> ___grailAwait___:, which had no reference to the awaiting
	coroutine and so could only run the awaited thing INLINE to completion.  It
	also drove only objects that were already generator-shaped and passed
	everything else through untouched, so a custom awaitable never had its
	__await__ consulted at all:

	    class Sleeper:
	        def __await__(self):
	            yield ''suspend-me''      # how a loop parks a task
	            return ''resumed''

	    async def f():
	        return await Sleeper()      # evaluated to the Sleeper OBJECT

	``self'' here is the AWAITING coroutine -- AwaitAst passes ``___gen___'',
	the same wrapper parameter ``yield'' uses -- so delegating makes a
	suspension inside anObject suspend THIS coroutine too, handing the yielded
	value out to whoever is driving.  That is the whole mechanism an event loop
	runs on: asyncio.Future.__await__ is ``yield self'', the loop receives the
	future at its own send() and resumes the coroutine when it resolves.  A
	runtime that cannot propagate that yield out through nested awaits cannot
	host a loop no matter how much of asyncio sits on top, which is why nothing
	suspended before this and why vendoring asyncio would not have helped.

	Delegation also gets send / throw / close forwarding for free, and those are
	not optional decoration: cancellation is throw() arriving at the innermost
	suspension point, and a loop shutting down is close() running each
	coroutine''s ``finally''.  ___yieldFrom___: already implements all of it,
	faithfully, and reusing it is what keeps await and yield-from from drifting
	apart.

	A COROUTINE IS ITS OWN AWAITABLE -- PythonCoroutine >> __await__ answers
	self, as a generator''s __iter__ does -- so the first branch could route
	through __await__ too.  It is kept separate because it is the hot path (an
	ordinary ``await other_coro()'') and because it must not depend on a
	subclass leaving __await__ alone.

	ANYTHING ELSE IS NOW CPython's TypeError -- ``'X' object can't be
	awaited''.  The pass-through this replaces was deliberate and RECORDED:
	shipped library code (jinja2, asgiref, flask) awaited values Grail
	resolved synchronously, back when the inspect predicates were stubs and
	the libraries' own isawaitable guards took the wrong branches.  The
	predicates are honest now (PR #661), the guards work, and the canaries --
	Flask / asgi SUnit suites, the full curated corpus -- run clean with the
	strict clause.  Same lesson as the predicates themselves: the leniency
	outlived its reason.

	The one leniency KEPT, deliberately: a plain generator is accepted where
	CPython wants CO_ITERABLE_COROUTINE.  Grail's types.coroutine is an
	identity decorator (see its docstring), so a decorated and an undecorated
	generator are indistinguishable here, and rejecting both would break
	every legitimate @types.coroutine user in the corpus.

	The __await__ RESULT is validated on the way through -- CPython's two
	messages, coroutine first, because a Grail coroutine IS iterator-shaped
	and the non-iterator test alone would let it through."

	(anObject @env0:isKindOf: PyGeneratorBase) ifTrue: [
		"An async generator is not awaitable -- CPython:
		''async_generator'' object can't be awaited -- and must be told apart
		HERE, before the family branch delegates: ___yieldFrom___: would
		refuse it too, but with iteration's wording, and await's is the one
		this expression earns."
		(anObject @env0:isKindOf: PythonAsyncGenerator) ifTrue: [
			^ TypeError @env1:___signal___:
				'''async_generator'' object can''t be awaited'].
		((anObject @env0:isKindOf: PythonCoroutine)
			and: [anObject ___isMidAwait___])
			ifTrue: [
				"issue 25887's OTHER half: a coroutine parked at a suspension
				point belongs to whoever is driving it, so a second await must
				refuse rather than steal the resume (test_await_15).  A
				RUNNING one falls through -- send: answers CPython's
				'coroutine already executing' for that."
				^ RuntimeError ___signal___: 'coroutine is being awaited already'].
		^ self ___yieldFrom___: anObject].
	(anObject ___respondsTo___: #'__await__') ifTrue: [
		^ self ___yieldFrom___:
			(self ___checkedAwaitIterator___: (anObject @env1:__await__))].
	^ TypeError ___signal___:
		('''' @env0:, (bytes ___pyTypeNameOf___: anObject)
			@env0:, ''' object can''t be awaited')

]

{ #category : 'Grail-Coroutine Protocol' }
PyGeneratorBase >> ___grailAwaitAenter___: anObject [
	^ self ___grailAwaitAwith___: anObject from: '__aenter__'

]

{ #category : 'Grail-Coroutine Protocol' }
PyGeneratorBase >> ___grailAwaitAexit___: anObject [
	^ self ___grailAwaitAwith___: anObject from: '__aexit__'

]

{ #category : 'Grail-Coroutine Protocol' }
PyGeneratorBase >> ___grailAwaitAnext___: anObject [
	"Await what __anext__ answered, inside an ``async for''.  AsyncForAst emits
	this rather than ___grailAwait___:, and the ONLY difference is that this one
	REFUSES a non-awaitable instead of passing it through.

	WHY THE PERMISSIVENESS HAS TO STOP HERE, and it is not a matter of taste.
	___grailAwait___: answers a non-awaitable unchanged, deliberately: shipped
	library code awaits values Grail resolves synchronously, and a TypeError
	there would break working paths.  In an ``async for'' the same leniency is
	fatal, because the loop's only exit is StopAsyncIteration -- so an
	__anext__ that answers something inert makes the loop spin forever,
	allocating every turn:

	    class I:
	        def __aiter__(self): return self
	        def __anext__(self): return ()     # not an awaitable

	CPython raises TypeError.  Grail bound ``()'' as the item and went round
	again, and test_coroutines' test_for_4 took the whole module from FAILING to
	CRASHING -- ``VM temporary object memory is full, too many markSweeps since
	last successful scavenge'', 0 tests reported.  A quiet wrong value is a bug;
	an unbounded loop is a different kind of thing, and it is worth one extra
	check on the iteration path to make it impossible.

	Message is CPython's verbatim."

	(anObject @env0:isKindOf: PyGeneratorBase) ifTrue: [
		^ self ___yieldFrom___: anObject].
	(anObject ___respondsTo___: #'__await__') ifTrue: [ | it |
		"An __await__ that RAISES makes the __anext__ result just as invalid
		as one that is missing, and CPython says so with the same TypeError,
		chaining what actually went wrong as __cause__ -- test_for_11 divides
		by zero inside __await__ and asserts both the wording and the cause."
		it := [anObject @env1:__await__]
			@env0:on: AbstractException
			do: [:ex | | payload terr msg |
				payload := BaseException @env0:___payloadOf___: ex.
				msg := '''async for'' received an invalid object from __anext__: '
					@env0:, (bytes ___pyTypeNameOf___: anObject).
				terr := TypeError ___new___.
				terr ___args___: { msg }.
				terr ___setCause___: payload context: payload.
				terr ___signal___: msg].
		^ self ___yieldFrom___: (self ___checkedAwaitIterator___: it)].
	^ TypeError ___signal___:
		('''async for'' received an invalid object from __anext__: '
			@env0:, (bytes ___pyTypeNameOf___: anObject))

]

{ #category : 'Grail-Coroutine Protocol' }
PyGeneratorBase >> ___grailAwaitAwith___: anObject from: aMethodName [
	"``async with'' awaiting what __aenter__ / __aexit__ answered.  The same
	acceptance as ___grailAwait___: -- a coroutine or generator-shaped result
	delegates, an __await__-bearing one is validated and driven -- but the
	rejection is CPython's async-with wording, naming the METHOD whose result
	was not awaitable, because by the __aexit__ case the body has already run
	and ``'int' object can't be awaited'' would point at nothing the reader
	can see.  AsyncWithAst emits the two spellings below; message verbatim
	from CPython 3.14 (test_with_6 / test_with_8)."

	(anObject @env0:isKindOf: PyGeneratorBase) ifTrue: [
		^ self ___yieldFrom___: anObject].
	(anObject ___respondsTo___: #'__await__') ifTrue: [
		^ self ___yieldFrom___:
			(self ___checkedAwaitIterator___: (anObject @env1:__await__))].
	^ TypeError ___signal___:
		('''async with'' received an object from ' @env0:, aMethodName
			@env0:, ' that does not implement __await__: '
			@env0:, (bytes ___pyTypeNameOf___: anObject))

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___grailIsIterableCoroutine___ [
	"Was this generator made by a function @types.coroutine flagged?  CPython
	reads CO_ITERABLE_COROUTINE off gi_code; types._grail_is_iterable_coroutine
	asks that and, for a def compiled to a method (whose generators each build a
	fresh code object), the registry the decorator writes.  False when types or
	the answer cannot be had: the flag only ever widens what is accepted."

	^ [((((importlib @env0:___instance___) @env1:import_module: 'types')
			@env1:___pyAttrLoad___: #'_grail_is_iterable_coroutine')
				@env1:___pyCallValue___: { self } kw: nil) @env1:___isTruthy___]
		@env0:on: AbstractException do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: false]

]

{ #category : 'Grail-Yield Protocol' }
PyGeneratorBase >> ___handOver___: aValue [
	"The first half of ``yield aValue'': put the value where the consumer takes
	it from, and answer the generator for ___suspend___.  Two sends, because a
	suspended generator must not keep what it yielded (#3966): once this one has
	returned, nothing on the body's stack refers to aValue."

	value := aValue.
	^ self

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___isNameAttr___: aName [
	"Is aName ``__name__'' or ``__qualname__''?"

	| n |
	n := aName @env0:asString.
	^ (n @env0:= '__name__') or: [n @env0:= '__qualname__']

]

{ #category : 'Grail-Coroutine Protocol' }
PyGeneratorBase >> ___isRealIterator___: anObject [
	"CPython's PyIter_Check is a TYPE-SLOT test, and ___respondsTo___: cannot
	stand in for it here: PythonInstance defines a FALLBACK __next__/__iter__
	pair that every user-class instance inherits, so the presence probe
	answers true about EVERYTHING -- which is how test_await_13's
	self-returning awaitable (a class defining only __await__) slipped past
	the non-iterator check and failed later with the wrong message.  Real
	means the class chain defines __next__ BELOW the PythonInstance fallback,
	or a class attribute supplies one (the _operator_fallbacks idiom).

	Known edge, accepted: a user class defining __next__ but not __iter__
	passes here (as in CPython, which needs only tp_iternext of an __await__
	result), but the delegation's PEP 380 iter() step will still ask it for
	__iter__.  No corpus code and no CPython test exercises that shape."

	| defining |
	defining := anObject @env0:class
		@env0:whichClassIncludesSelector: #'__next__' environmentId: 1.
	defining @env0:isNil ifTrue: [^ false].
	(defining @env0:name @env0:asString @env0:= 'PythonInstance') ifTrue: [
		^ (anObject ___classAttrDunder___: #'__next__') @env0:notNil].
	^ true

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___localNameFilter___ [
	"The names of the body's own variables: co_varnames and co_cellvars, or
	``.0'' for a body with no code object, as in ___unstartedNameFilter___."

	| code out |
	codeThunk @env0:isNil ifTrue: [^ #('.0')].
	code := [self ___codeObjectOrSignal___: 'gi_code']
		@env0:on: Error do: [:ex | ex @env0:return: nil].
	out := Set @env0:new.
	code @env0:isNil ifTrue: [^ out].
	#(#'___varnames___' #'___cellvars___') @env0:do: [:each |
		([code @env0:dynamicInstVarAt: each]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil])
				@env0:ifNotNil: [:names |
					names @env0:do: [:nm | out @env0:add: nm @env0:asString]]].
	^ out

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___methodCode___ [
	"The __code__ of the def that made this generator when that def is
	compiled to a METHOD -- at module level, in a class body, a classmethod or
	staticmethod -- or nil.

	Such a def sends withBlock:name:qualname:code:, and its function's
	__code__ is the entry its class's code table holds for it, which is also
	what the body's frame reports (BaseException class >>
	___realCodeForMethod___:name:).  The thunk built a second code object that
	agreed with it field for field, so ``g.gi_code is f.__code__'' was false
	(#3560).

	The def's method is the HOME of the code thunk: the thunk is a literal
	block of that method, and the generator keeps it for its whole life, so
	the lookup works before, during and after the body runs.  The name has to
	be the def's: a generator expression's thunk is a block of the method
	AROUND it, whose code is not the generator's.  And a generator that
	records a function (a def compiled to a block) is never answered from a
	method: its home is the enclosing def.

	MEMOIZED PER SESSION, by method and name.  The table lookup cost about
	7us, where building the thunk's code had cost 3.5us, and it is paid on
	the first gi_code read of every generator -- each ``await'' of a
	@types.coroutine generator reads it (asyncio.sleep(0)).  A method is
	replaced, not changed, when its def is recompiled, so a stale entry is
	never found, and a miss is remembered as false."

	| home name memo byName code |
	codeFunction @env0:isNil ifFalse: [^ nil].
	codeThunk @env0:isNil ifTrue: [^ nil].
	home := [codeThunk @env0:method @env0:homeMethod]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	home @env0:isNil ifTrue: [^ nil].
	name := [self @env0:dynamicInstVarAt: #'__name__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(name @env0:isKindOf: CharacterCollection) ifFalse: [^ nil].
	name := name @env0:asString.
	"No def is named ``<...>'': a generator expression's code is its own."
	(name @env0:isEmpty @env0:or: [(name @env0:at: 1) @env0:= $<]) ifTrue: [^ nil].
	memo := SessionTemps @env0:current @env0:at: #GrailGeneratorMethodCodes otherwise: nil.
	memo @env0:isNil ifTrue: [
		memo := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current @env0:at: #GrailGeneratorMethodCodes put: memo].
	byName := memo @env0:at: home otherwise: nil.
	byName @env0:isNil ifTrue: [
		byName := KeyValueDictionary @env0:new.
		memo @env0:at: home put: byName].
	code := byName @env0:at: name otherwise: nil.
	code @env0:isNil ifTrue: [
		code := [BaseException @env0:___realCodeForMethod___: home name: name]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		code @env0:isNil ifTrue: [code := false].
		byName @env0:at: name put: code].
	^ code == false ifTrue: [nil] ifFalse: [code]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___mustRunInline___ [
	"Must this generator's body run INLINE rather than on a forked process?
	Yes when it is started inside a C extension's callback -- pydantic_core
	calling a model's __repr__, whose ``''.join(... for ...)'' is a generator.
	The body cannot fork there: the VM refuses any process switch while a user
	action is active, uncontinuably, so the first next() ended the thread
	(FastAPI's ResponseValidationError, whose message reprs the model).

	Plain generators only.  A coroutine or async generator is driven by an
	event loop, which cannot run inside a callback either, so it keeps its
	process and its error."

	^ self @env0:class == PythonGenerator
		and: [CPythonShim @env0:___userActionActiveHere]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___nextInline___ [
	^ self ___nextInline___: StopIteration

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___nextInline___: anEndClass [
	"The next value an inline-run body yielded; once they are spent, what it
	ended with -- its exception, or StopIteration with its return value -- and
	from then on the ordinary finished-generator answers."

	inlineYields @env0:isEmpty ifFalse: [^ inlineYields @env0:removeFirst].
	inlineYields := nil.
	escapedException == nil ifFalse: [^ self ___signalEscapedException___].
	^ self ___signalExhausted___: anEndClass

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___normalizedLegacyExc___: aType value: aValue [
	"CPython's normalisation for the deprecated multi-arg signatures
	(_gen_throw, then PyErr_NormalizeException).

	An exception INSTANCE travels as-is, and may not come with a value of its
	own.  An exception CLASS is called: with no arguments for value None, with
	the elements of a tuple value, and with the value as its one argument
	otherwise -- unless the value is ALREADY an instance of that class, which
	travels as-is.  An instance of some OTHER exception class is just an
	argument: ``throw(ValueError, TypeError(1))'' raises ValueError(TypeError(1)).
	Anything else is the single-arg form's TypeError."

	^ self ___normalizedLegacyExc___: aType value: aValue tb: None

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___normalizedLegacyExc___: aType value: aValue tb: aTb [
	"___normalizedLegacyExc___:value:, after CPython's first check: a
	traceback argument must be None or a traceback.  CPython makes it after
	the deprecation warning, so the callers warn first."

	(aTb == None or: [aTb @env0:isKindOf: PyTraceback]) ifFalse: [
		^ TypeError ___signal___: 'throw() third argument must be a traceback object'].
	(aType @env0:isKindOf: BaseException) ifTrue: [
		aValue == None ifFalse: [
			^ TypeError ___signal___: 'instance exception may not have a separate value'].
		^ aType].
	((aType @env0:isKindOf: Behavior)
		@env0:and: [aType @env0:inheritsFrom: BaseException])
			ifFalse: [^ self ___coercedThrowArg___: aType].
	aValue == None ifTrue: [^ aType @env1:___pyCallValue___: { } kw: nil].
	(aValue @env0:isKindOf: aType) ifTrue: [^ aValue].
	(aValue @env0:isKindOf: tuple) ifTrue: [
		^ aType @env1:___pyCallValue___: (Array @env0:withAll: aValue) kw: nil].
	^ aType @env1:___pyCallValue___: { aValue } kw: nil

]

{ #category : 'Grail-Finalization' }
PyGeneratorBase >> ___noteFirstSuspension___ [
	"The body has just parked at its first yield.  Nothing to do for the
	family as a whole: a coroutine is watched from creation for the
	never-awaited warning, and an async generator is finalized through its
	PEP 525 hook.  PythonGenerator watches for being abandoned here."

	^ self

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___ownsContext___: aMethod [
	"Whether an activation of aMethod builds a VariableContext of its own:
	it has temps at a context offset of lexical level 0, or a nested block
	refers to one of its arguments, which the kernel then copies into one.  A
	method or block that does neither runs in its enclosing context, and the
	next context out belongs to code further out."

	| ofs |
	ofs := aMethod @env0:_argsAndTempsOffsets.
	(aMethod @env0:numArgs @env0:+ 1 @env0:to: ofs @env0:size) @env0:do: [:j | | o |
		o := ofs @env0:at: j.
		(o @env0:> 0 @env0:and: [(o @env0:bitAnd: 16rFF) @env0:= 0]) ifTrue: [^ true]].
	^ (self ___capturedArgsOf___: aMethod) @env0:isEmpty @env0:not

]

{ #category : 'Grail-Yield Protocol' }
PyGeneratorBase >> ___park___ [
	"Give the consumer the value ___handOver___: stored, block until the next
	resume, and put the body's own exception state back.  The resume has left
	what it brought in injectedException or sentValue: ___suspend___ raises or
	answers it, and ___yieldFrom___: passes it on."

	| st bodyState bodyExc bodyHandlers |
	"The body's own exception bookkeeping, kept across the suspension -- the
	mirror of ___captureConsumerState___.  A generator may yield from inside an
	``except'' or a ``finally'', and the consumer that runs meanwhile will install
	(and restore) its own; without this the body would resume seeing the
	consumer's.

	Both halves matter, and the handler stack is the half that bites hardest,
	because a coroutine IS a generator: ``except BlockingIOError: await ...'' is
	an ordinary suspension inside a handler, so two coroutines doing it at once
	unwind each other's token stacks and one of them ends up permanently shielded
	against its own later clauses.  See BaseException >> ___captureHandlerState___.

	Captured BEFORE the signal and restored immediately after the wait, so the
	window in which the other side is running is exactly the window in which its
	own state is installed."
	"Read through excState, which ___bindToResumer___ keeps pointing at the
	running thread's state, rather than resolved from this process each time."
	st := excState == nil ifTrue: [BaseException @env0:___threadExceptionState___] ifFalse: [excState].
	bodyState := BaseException @env0:___captureThreadStateIn___: st.
	bodyExc := bodyState @env0:at: 1.
	bodyHandlers := bodyState @env0:at: 2.
	consumerSem @env0:signal.
	producerSem @env0:wait.
	self ___stackOnResumersException___: bodyExc.
	"Re-read: the resume that woke the body may have come from another thread,
	and ___bindToResumer___ re-pointed excState before signalling."
	st := excState == nil ifTrue: [BaseException @env0:___threadExceptionState___] ifFalse: [excState].
	BaseException @env0:___restoreHandlerState___: bodyHandlers in: st

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___probeDelegationAttr___: anIterator named: aName [
	"Look aName up on a sub-iterator through the PYTHON attribute protocol,
	purely for its side effects.

	PEP 380's expansion writes ``_m = _i.throw'' / ``_i.send'' -- a genuine
	getattr -- and the distinction from a Smalltalk method-dictionary probe
	matters for an object with a __getattr__ hook: the hook RUNS, and an
	exception it raises propagates instead of being read as ``no such
	attribute''.  test_broken_getattr_handling's sub-iterator raises
	ZeroDivisionError from __getattr__ and expects to see it.

	___respondsTo___ cannot see any of that, so callers use it as the fast path
	and fall back here when it misses.  A genuine absence is swallowed: the
	caller already knows what to do about it, and the two cases differ (a
	missing ``send'' is an AttributeError, a missing ``throw'' re-raises in the
	delegator)."

	^ [anIterator @env1:___pyAttrLoad___: aName @env0:asSymbol]
		@env0:on: AttributeError
		do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___pyAttrDelete___: aName [
	"CPython routes ``del gen.__name__'' through the same setter with no value,
	so it is refused with the setter's own message.  See ___pyAttrStore___:put:."

	((aName @env0:size @env0:between: 8 and: 12)
		and: [self ___isNameAttr___: aName])
			ifTrue: [
				^ TypeError ___signal___:
					aName @env0:asString @env0:, ' must be set to a string object'].
	self ___refuseReadOnlyAttr___: aName.
	^ super ___pyAttrDelete___: aName

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___pyAttrStore___: aName put: aValue [
	"__name__ and __qualname__ are getsets in CPython, and their setter takes
	only a string: ``gen.__name__ = 123'' is a TypeError.  Grail keeps them as
	dynamic instVars, so the write was accepted, and a delete removed the name
	altogether, after which reading it was an AttributeError
	(test_generators test_name).  The size test keeps every other store at one
	compare."

	((aName @env0:size @env0:between: 8 and: 12)
		and: [self ___isNameAttr___: aName])
			ifTrue: [
				(aValue @env0:isKindOf: CharacterCollection) ifFalse: [
					^ TypeError ___signal___:
						aName @env0:asString @env0:, ' must be set to a string object']].
	self ___refuseReadOnlyAttr___: aName.
	^ super ___pyAttrStore___: aName put: aValue

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___pyHasStarted___ [
	"Whether the BODY has ever been resumed -- PyAsyncGenASend's just-started
	guard reads this on its generator."

	^ started == true

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___pyKindWords___ [
	"How CPython's runtime messages name this kind of object: 'generator',
	'coroutine', 'async generator' — the SPACED spelling; the underscored
	``async_generator'' is the type name, this is the prose.  Measured against
	CPython 3.14 for all four families this feeds: the just-started send
	TypeError, 'already executing', 'ignored GeneratorExit', and PEP 479's
	'raised StopIteration'."

	^ 'generator'

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___raiseThrown___: ex [
	"Raise ex on THIS process -- the consumer -- keeping the object Python holds.

	Every generator path that has to surface an exception the consumer will see
	comes through here: one thrown in with gen.throw(), one that escaped the
	body, and one re-raised at a suspension point.

	This used to be ``(self ___resignalable___: ex) signal'', which COPIED an
	exception that still carried live handler frames, because the VM refuses to
	signal one that does (6011).  The copy signalled cleanly and matched the same
	``except'', so it looked right -- and silently broke object identity, which
	CPython requires and which contextlib depends on:
	_GeneratorContextManager.__exit__ is ``if exc is not value: raise'', so a
	copy made every @contextmanager decide the exception was a NEW one and
	re-raise it. That is test_with's ExceptionalTestCase cluster, and it reached
	every ``with'' over a @contextmanager that sees an exception.

	A CARRIER settles it: the payload is never signalled, so it never acquires
	frames and identity is free.  ___payloadOf___: keeps a re-raise of an
	already-carried exception flat instead of nesting carriers.

	It also removes the cross-PROCESS half of the problem.  #pass -- the other
	identity-preserving option -- is an operation on the current process's
	handler chain, and a generator body runs on a forked producer, so there was
	nothing in flight on the consumer to continue.  A carrier is an ordinary
	#signal here, so the process boundary stops being special.

	A CLASS is not carried: ``gen.throw(ValueError)'' passes a class, and
	a class has no identity to preserve and cannot carry a payload.  It is
	CALLED, though, rather than signalled bare: ``raise Cls'' is ``raise
	Cls()'', so a user __new__ or __init__ has to run, and a __new__ that
	answers a non-exception is CPython's TypeError (test_except_throw_bad_exception,
	whose unstarted half raises in the caller through here)."

	"The exception thrown in may be the session's first (issue #3901)."
	BaseException @env0:___ensureStackCapture___.
	(ex @env0:isKindOf: Behavior) ifTrue: [
		^ self ___raiseThrown___: (BaseException ___exceptionFromClass___: ex)].
	^ BaseException @env0:___signalCarrying___: (BaseException @env0:___payloadOf___: ex)

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___raiseThrownOnTop___: ex [
	"Raise ex where gen.throw() injects it -- at the suspended yield, or in the
	caller of a generator that never started -- adding this raise's frames ON
	TOP of the traceback ex already has.

	That is CPython's rule for throw(), the same as for ``raise exc'': the
	exception arrives with the frames of wherever it was first raised and
	caught, and each frame it unwinds through from here is prepended.  So it
	takes the same road as ___pyRaise___:cause:'s re-raise of an instance with
	a traceback: the mark tells the next catch to prepend, and the earlier
	capture and generator stash are dropped so that the carrier's capture --
	taken HERE, on this process -- is the one that catch walks.

	Without it the next catch read the chain as a partial unwind record (its
	head names the function that first caught it, not the catcher) and rebuilt
	it from the earlier capture.  That capture was taken on ANOTHER process --
	the consumer's -- so the catcher inside the body was never on it: the walk
	ran on to the consumer's outermost frame, and the next catch out could not
	find where to put the earlier chain back and dropped it.  pytest throws
	every test's exception into its hook wrappers this way, and lost the
	failing test's own frames from every report (#1539)."

	((ex @env0:isKindOf: BaseException) and: [ex __traceback__ ~~ None]) ifTrue: [
		ex @env0:dynamicInstVarAt: #'___tbUserAttached___' put: true.
		ex @env0:_gsStack: nil.
		BaseException @env0:___dropGeneratorStack___: ex].
	^ self ___raiseThrown___: ex

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___readOnlyGetsetNames___ [
	"Each kind lists its own; see ___refuseReadOnlyAttr___:."

	^ #()

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___readOnlyMemberNames___ [
	^ #()

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___referencedNamesUnder___: aMethod into: aSet [
	"Add to aSet every name a block nested in aMethod, at any depth, holds at
	a context offset of lexical level 1 or more -- a variable of some
	enclosing context that the block reads or writes."

	(aMethod @env0:_blockLiterals @env0:ifNil: [#()]) @env0:do: [:each | | m names ofs |
		m := (each @env0:isKindOf: ExecBlock) ifTrue: [each @env0:method] ifFalse: [each].
		(m @env0:isKindOf: GsNMethod) ifTrue: [
			names := m @env0:argsAndTemps.
			ofs := m @env0:_argsAndTempsOffsets.
			1 @env0:to: (names @env0:size @env0:min: ofs @env0:size) do: [:j | | o |
				o := ofs @env0:at: j.
				(o @env0:> 0 @env0:and: [(o @env0:bitAnd: 16rFF) @env0:> 0])
					ifTrue: [aSet @env0:add: (names @env0:at: j) @env0:asString]].
			self ___referencedNamesUnder___: m into: aSet]]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___refuseReadOnlyAttr___: aName [
	"gi_running, gi_frame and the rest are read-only in CPython, for a set and
	a delete alike.  Grail's are reader methods, and a store beside one made a
	dynamic instVar that the reader then ignored, so ``gen.gi_running = 42''
	silently did nothing (test_generators' email doctest).

	Two messages, because CPython has two kinds: a getset with no setter says
	``attribute 'gi_running' of 'generator' objects is not writable'', a plain
	read-only member just ``readonly attribute'' (cr_origin, ag_running).
	Measured on 3.14 for every gi_ / cr_ / ag_ attribute."

	| n |
	((aName @env0:size @env0:between: 7 and: 12)
		and: [(aName @env0:at: 3) == $_]) ifFalse: [^ self].
	n := aName @env0:asString.
	(self ___readOnlyGetsetNames___ @env0:includes: n) ifTrue: [
		^ AttributeError ___signal___: 'attribute ''' @env0:, n
			@env0:, ''' of ''' @env0:, (bytes ___pyTypeNameOf___: self)
			@env0:, ''' objects is not writable'].
	(self ___readOnlyMemberNames___ @env0:includes: n) ifTrue: [
		^ AttributeError ___signal___: 'readonly attribute']

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___replaceEscaped___: ex message: msg [
	"PEP 479's replacement: raise RuntimeError(msg) from ex, where ex is the
	StopIteration (or StopAsyncIteration) that left the body.

	ex goes no further, so no except clause will give it a traceback, and as
	the RuntimeError's __cause__ it had none (#3649).  It gets here what
	unwinding the body gave it in CPython, the frames from the raise out to the
	body's own, from the capture _forkBody kept: as if the body caught it."

	| err |
	[ex @env0:___pushCatchingFrame___: (self ___codeObjectOrSignal___: 'gi_code') pos: nil]
		@env0:on: AbstractException do: [:e |
			(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
			e @env0:return: nil].
	err := RuntimeError ___new___.
	err ___args___: { msg }.
	err ___setCause___: ex context: ex.
	^ err ___signal___: msg

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___resignalable___: ex [
	"``ex'' if it can be signaled again, else a clean copy of it.

	An exception instance carries its live handler frames in INDEXED slots
	appended to its named ones, and the VM refuses -- uncontinuably, error
	6011 ``Exception has already been signaled'' -- to signal one that still
	has them.  Catching an exception and returning normally pops them, so the
	usual stow-then-re-signal works on the same object.  But an exception that
	was PASSED on its way out (``[...] on: X do: [:e | e pass]'') keeps one
	frame's worth, and Grail emits exactly that: RaiseAst compiles a bare
	Python ``raise'' inside an ``except'' to ``___ex pass'', and
	ComprehensionAst re-passes anything that is not StopIteration.  So

	    def g():
	        try:    raise ValueError('boom')
	        except ValueError:  raise
	        yield 1

	stowed a passed ValueError, and re-signaling it on the consumer replaced
	the user's catchable ValueError with an UncontinuableError that no Python
	``except'' -- and no SUnit test -- could handle.

	``copy'' answers an instance of the same class with the named AND dynamic
	instance variables (messageText, args, __cause__, __context__, ...) but
	none of the stale frames, so it signals cleanly and still matches the same
	``except'' clauses.  It is a last resort, not the default: Python
	propagates the identical object, and every path that can keep it does.

	The isKindOf: guard keeps this to exception INSTANCES: throw: also accepts
	an exception CLASS (Python's ``gen.throw(ValueError)''), and a class must
	never be copied."

	^ ((ex @env0:isKindOf: AbstractException)
		@env0:and: [ex @env0:_basicSize @env0:> 0])
			ifTrue: [ex @env0:copy]
			ifFalse: [ex]

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___restoreConsumerState___: anArray [
	"Reinstate the consumer's exception bookkeeping after the generator body has
	yielded control back.  See ___captureConsumerState___."

	BaseException @env0:___restoreThreadState___: anArray

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___resumeFinishedWith___: anExceptionOrNil [
	"A consumer resuming a body that has ALREADY finished -- send/next with
	nil, throw with the exception it wanted injected.  Generators answer the
	iterator protocol: a bare StopIteration for a send (value None -- the
	return value was delivered by the FIRST completion only, see
	___signalExhausted___), the thrown exception for a throw.

	PythonCoroutine overrides BOTH answers into one RuntimeError -- CPython
	issue 25887's 'cannot reuse already awaited coroutine' -- because a
	coroutine is awaited once, and silently re-answering StopIteration is
	exactly how a double-await bug turns into a truncated result instead of
	an error.  close() does not come through here; closing a finished body
	stays quiet for every kind."

	anExceptionOrNil @env0:ifNil: [^ StopIteration ___signalReturn___: returnValue].
	^ self ___raiseThrown___: anExceptionOrNil

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___runInline___ [
	^ self ___runInline___: StopIteration

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___runInline___: anEndClass [
	"Run the whole body now, on this process, buffering what it yields, and
	answer the first value -- see ___mustRunInline___.

	The approximation is CPython-visible only to a body that relies on being
	suspended: its side effects all happen at the first next(), a value sent
	in is not seen (yield answers None), and throw()/close() find it finished.
	The consumer in a callback is a join, a list() or a for loop, for which
	none of that is observable.  An exception the body raises is held back
	until the values before it have been handed out, which IS what CPython
	does.  A body that never finishes is stopped -- see ___yieldInline___:."

	| savedState |
	started := true.
	inlineYields := OrderedCollection @env0:new.
	self @env0:___bindToResumer___.
	savedState := self ___captureConsumerState___.
	running := true.
	"No unwind can leave this block -- every exception is caught and held --
	so the ensure: never runs across the user action's C frames."
	[[returnValue := block @env0:value: self]
		@env0:on: AbstractException
		do: [:ex | escapedException := ex. ex @env0:return: nil]]
			@env0:ensure: [
				running := false.
				done := true.
				self @env0:___releaseBody___.
				self ___restoreConsumerState___: savedState].
	^ self ___nextInline___: anEndClass

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___safeReprOf___: anObject [
	"repr(anObject) for a message that is being built DURING an unwind.

	Guarded because the object we are describing is one whose attribute access
	has already failed once: __repr__ is found on the type rather than through
	__getattr__, so it normally still works, but a class that breaks it too must
	not turn a report into a second exception."

	^ [(((Python @env0:at: #builtins) instance) @env1:repr: anObject) @env0:asString]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: '<unprintable object>']

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___send___: aValue [
	"Resume the generator with aValue.  See ___send___:end:."

	^ self ___send___: aValue end: StopIteration

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___send___: aValue end: anEndClass [
	"Resume the generator.  The yielded expression in the suspended
	body evaluates to ``aValue`` (so Python ``x = yield`` receives
	the sent value).  Raises StopIteration when the body finishes.

	Python rule: sending a non-None value to a just-started generator
	is a TypeError — the first ``yield`` has nothing to return into.

	anEndClass is StopIteration, or PythonLoopDrained for a loop that has no use
	for the return value (PythonGenerator >> ___nextOrDrained___)."

	| ___savedState___ first |
	self ___checkNotRunning___.
	___savedState___ := self ___captureConsumerState___.
	"Recorded on EVERY resume, because the resumer can differ from one to the
	next, and recorded HERE rather than after the fork: from this point on this
	process does not yield until it blocks on consumerSem, so the body can never
	observe a stale value."
	self @env0:___bindToResumer___.
	"close() before the first resume finishes the generator without starting
	it (``done'', not ``started''), so the body must never run: CPython's next()
	on it is StopIteration.  It forked the body instead, which then read from
	whatever close() had released -- ElementTree's iterparse read a closed
	file (test_xml_etree's IterparseTest.test_close_not_exhausted)."
	(started not and: [done]) ifTrue: [
		anEndClass == StopIteration ifFalse: [^ anEndClass @env0:___signalEnd___].
		^ self ___resumeFinishedWith___: nil].
	inlineYields @env0:notNil ifTrue: [^ self ___nextInline___: anEndClass].
	started ifFalse: [
		aValue == None ifFalse: [
			TypeError ___signal___:
				('can''t send non-None value to a just-started '
					@env0:, self ___pyKindWords___)
		].
		self ___mustRunInline___ ifTrue: [^ self ___runInline___: anEndClass].
		first := true.
		running := true.
		self @env0:_forkBody.
	] ifTrue: [
		done ifTrue: [
		anEndClass == StopIteration ifFalse: [^ anEndClass @env0:___signalEnd___].
		^ self ___resumeFinishedWith___: nil].
		sentValue := aValue.
		injectedException := nil.
		running := true.
		producerSem @env0:signal.
	].
	[consumerSem @env0:wait] @env0:ensure: [running := false. self ___restoreConsumerState___: ___savedState___].
	self @env0:___unrootParkedProducer___.
	done ifTrue: [
		escapedException == nil ifFalse: [^ self ___signalEscapedException___].
		^ self ___signalExhausted___: anEndClass].
	first == true ifTrue: [self ___noteFirstSuspension___].
	^ self ___takeValue___

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___setCodeThunk___: aBlockOrNil [
	codeThunk := aBlockOrNil

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___setSuspendedLocal___: aName to: aValue [
	"Store aValue into the parked body's variable named aName, in the innermost
	level of the body's Python frame that has one; answer whether one did.
	gi_frame.f_locals[name] = value on a suspended generator (PEP 667).

	The levels are the ones PyFrame >> ___liveLocalsFromLevels___ reads the
	same frame from: the body block and, inward of it, the zero-argument blocks
	of the same home, with the Smalltalk runtime's env-0 levels in between
	skipped.  Innermost first, because that is the binding a read reports.

	Stored the way GsProcess >> _frameAt:tempNamed:put: stores, through the
	holder and offset _frameContentsAt: reports for each name, but without its
	refusal to replace an ExecBlock: that guards a debugger against clobbering
	a block's own plumbing, and every Python function is an ExecBlock."

	| where parked bodyLevel home |
	where := self ___suspendedBodyLevel___.
	where @env0:isNil ifTrue: [^ false].
	parked := where @env0:at: 1.
	bodyLevel := parked @env0:stackDepth @env0:- (where @env0:at: 2).
	home := (where @env0:at: 3) @env0:homeMethod.
	1 @env0:to: bodyLevel do: [:i | | fc m names |
		fc := parked @env0:_frameContentsAt: i.
		m := fc @env0:isNil ifTrue: [nil] ifFalse: [fc @env0:at: 1].
		(m @env0:notNil @env0:and: [i @env0:= bodyLevel @env0:or: [
				m @env0:environmentId @env0:= 1 @env0:and: [
					m @env0:selector @env0:isNil @env0:and: [
						m @env0:numArgs @env0:= 0 @env0:and: [m @env0:homeMethod == home]]]]])
			ifTrue: [
				names := (fc @env0:at: 9) @env0:ifNil: [#()].
				names @env0:doWithIndex: [:each :k | | detail |
					((PyFrame @env0:___pythonNameForTemp___: each) @env0:= aName @env0:asString)
						ifTrue: [
							detail := (fc @env0:at: 3) @env0:atOrNil: k.
							(detail @env0:notNil
								@env0:and: [(#(#arg #temp #vcTemp) @env0:includes: (detail @env0:at: 2))
								@env0:and: [(detail @env0:at: 3) @env0:notNil]])
									ifTrue: [
										"A VariableContext refuses at:put:, and its offset here is
										already the _primitiveAt: one; the stack is a plain Array."
										((detail @env0:at: 3) @env0:class == VariableContext)
											ifTrue: [(detail @env0:at: 3) @env0:_primitiveAt: (detail @env0:at: 4) put: aValue]
											ifFalse: [(detail @env0:at: 3) @env0:at: (detail @env0:at: 4) put: aValue].
										^ true]]]]].
	"A variable none of the parked levels mentions (___addCapturedLocalsTo___:)."
	(self ___capturedSlots___: self ___localNameFilter___) @env0:do: [:each | | vc |
		(each @env0:at: 3) @env0:= aName @env0:asString ifTrue: [
			vc := each @env0:at: 1.
			vc @env0:_primitiveAt: (each @env0:at: 2) @env0:+ vc @env0:class @env0:instSize
				put: aValue.
			^ true]].
	^ false

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___setUnstartedLocal___: aName to: aValue [
	"Store aValue into the unstarted body's captured variable named aName --
	``.0'' for a generator expression's iterator -- and answer whether there
	was one: gi_frame.f_locals[name] = value before the first next (PEP 667,
	test_generators' test_modify_f_locals).  See ___unstartedSlots___ for
	where the variables are.

	A free variable is written through its cell, as CPython's frame proxy
	does: the enclosing scope, and every other closure over it, see the new
	value."

	| key |
	key := aName @env0:asString.
	(self ___unstartedSlots___ @env0:ifNil: [#()]) @env0:do: [:each | | vc |
		(each @env0:at: 3) @env0:= key ifTrue: [
			"_primitiveAt:put: and not at:put:, which VariableContext refuses;
			the index counts the named instVars, as _frameContentsAt:'s reads do."
			vc := each @env0:at: 1.
			vc @env0:_primitiveAt: (each @env0:at: 2) @env0:+ vc @env0:class @env0:instSize
				put: aValue.
			^ true]].
	self ___freeVariablesDo___: [:nm :cell |
		(nm @env0:= key @env0:and: [cell @env0:___setter___ @env0:notNil]) ifTrue: [
			cell @env0:___setter___ @env0:value: aValue.
			^ true]].
	^ false

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___signalEscapedException___ [
	"Re-signal, on the CONSUMER process, the exception that escaped the generator
	body (stowed by _forkBody, which runs on the forked producer) -- applying
	PEP 479.

	A StopIteration that escapes a generator BODY is a bug: it is
	indistinguishable from the generator's own ``I am exhausted'' signal, so it
	would silently truncate the consumer's loop instead of surfacing.  PEP 479
	replaces it with RuntimeError('generator raised StopIteration'), chained onto
	the StopIteration as both __cause__ and __context__ with
	__suppress_context__ set -- exactly ``raise RuntimeError(...) from ex''
	(test_generator_stop TestPEP479).

	The generator's NORMAL termination does NOT come through here: send: / throw:
	signal that themselves with ``StopIteration ___signalReturn___: returnValue'' when
	no exception escaped.  Nor does a StopIteration that the body CATCHES, or the
	one ``yield from'' consumes to end a delegation -- neither escapes the body."

	| ex |
	"UNWRAP FIRST.  What escaped may be a CARRIER -- the throwaway
	___signalCarrying___: raises when the payload cannot be signalled directly,
	which is exactly the case here: gen.throw(value) is normally called while
	value is IN FLIGHT (contextlib's __exit__ runs inside the with-statement's
	own handler), so the payload has live frames and travels wrapped.
	Both uses below need the payload, and the __cause__ one is load-bearing:

	    except RuntimeError as exc:
	        if isinstance(value, StopIteration) and exc.__cause__ is value:
	            return False

	is how _GeneratorContextManager.__exit__ recognises the PEP 479 wrapper
	around the very StopIteration it threw in, and declines to swallow it.
	Chaining the carrier made that test False, so __exit__ re-raised the
	RuntimeError and ``with cm(): raise StopIteration('x')'' surfaced
	``generator raised StopIteration'' instead of the StopIteration.
	The isKindOf: test needs it too -- a carrier for a StopIteration payload is
	itself a StopIteration, but relying on that would be relying on an
	implementation detail of how carriers pick their class."
	ex := BaseException @env0:___payloadOf___: escapedException.
	escapedException := nil.
	"The body's capture is in the stash (_forkBody), and the raise below has to
	make one of THIS process.  Clear it once more: the body unwound after the
	stash, and any carrier it handled on the way handed its own copy back
	(___payloadOf___:).  Then the consumer's frames were never captured, and the
	traceback had the body's twice (#3657)."
	(ex @env0:isKindOf: BaseException) ifTrue: [ex @env0:_gsStack: nil].
	(ex @env0:isKindOf: StopIteration) ifFalse: [^ self ___raiseThrown___: ex].
	^ self ___replaceEscaped___: ex
		message: self ___pyKindWords___ @env0:, ' raised StopIteration'

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___signalExhausted___ [
	"Raise the StopIteration that reports the body has finished, carrying its
	return value -- ONCE.

	CPython delivers a generator's return value with the first StopIteration
	only; the generator is exhausted afterwards, so every later next() raises a
	bare ``StopIteration()'' whose value is None.  Grail kept answering the
	stored returnValue forever, so a second next() on a finished generator
	re-reported the value -- which is what
	TestInterestingEdgeCases.assert_stop_iteration checks after each close /
	throw (``self.assertIsNone(caught.exception.value)'')."

	| rv |
	rv := returnValue.
	returnValue := None.
	^ StopIteration ___signalReturn___: rv

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___signalExhausted___: anEndClass [
	"The body has finished: report it as ___send___:end: was asked to.  A loop
	drops the return value, so the next StopIteration does not carry it."

	anEndClass == StopIteration ifTrue: [^ self ___signalExhausted___].
	returnValue := None.
	^ anEndClass @env0:___signalEnd___

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___slotNamesOf___: aContext from: aMethod [
	"The f_locals names of aContext's slots, slot for slot (nil for a slot
	that is not one of the program's variables, or that no name is known
	for), where aContext was built by an activation of aMethod.

	The kernel's rule, as ExecBlock >> vcTempNames applies it to a block's
	own context: a temp at a positive offset of lexical level 0 is slot
	offset + 1 - instSize.  The slots no temp reaches are the arguments the
	kernel copied in (___capturedArgsOf___:), in order -- after the receiver,
	when a METHOD captured that too, as the IR path's generator methods do;
	it is reported under the name the def gave it (PyFrame class >>
	___receiverNameForMethod___), as CPython reports ``self''.  When the
	count does not come out exactly, those slots stay unnamed rather than
	guessed."

	| names ofs res base reached unnamed args |
	names := aMethod @env0:argsAndTemps.
	ofs := aMethod @env0:_argsAndTempsOffsets.
	res := Array @env0:new: aContext @env0:size.
	base := aContext @env0:class @env0:instSize.
	reached := IdentitySet @env0:new.
	aMethod @env0:numArgs @env0:+ 1 @env0:to: (ofs @env0:size @env0:min: names @env0:size) do: [:j | | o slot |
		o := ofs @env0:at: j.
		(o @env0:> 0 @env0:and: [(o @env0:bitAnd: 16rFF) @env0:= 0]) ifTrue: [
			slot := (o @env0:bitShift: -8) @env0:+ 1 @env0:- base.
			(slot @env0:between: 1 and: res @env0:size) ifTrue: [
				reached @env0:add: slot.
				res @env0:at: slot put: (PyFrame @env0:___pythonNameForTemp___: (names @env0:at: j))]]].
	"Unnamed means no temp's offset reached the slot -- not a nil entry, which
	is also what a temp that is not the program's translates to."
	unnamed := (1 @env0:to: res @env0:size) @env0:reject: [:i | reached @env0:includes: i].
	args := (self ___capturedArgsOf___: aMethod) @env0:collect: [:each |
		PyFrame @env0:___pythonNameForTemp___: each].
	(aMethod @env0:isMethodForBlock @env0:not
		@env0:and: [unnamed @env0:size @env0:= (args @env0:size @env0:+ 1)])
			ifTrue: [
				args := (Array @env0:with: ((PyFrame @env0:___receiverNameForMethod___: aMethod)
					@env0:ifNotNil: [:nm | nm @env0:asString])) @env0:, args].
	unnamed @env0:size @env0:= args @env0:size ifTrue: [
		unnamed @env0:doWithIndex: [:slot :k | res @env0:at: slot put: (args @env0:at: k)]].
	^ res

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___stackOnResumersException___: ownExceptionOrNil [
	"Install the body's own handled exception (nil at the start, otherwise what
	it was handling when it last yielded), stacked on the one its resumer is
	handling.  Sent on the body's process, as the body starts or wakes, while
	the resumer's state is still the installed state.

	CPython keeps a handled-exception slot per generator and links it onto the
	resumer's for as long as the body runs, so sys.exception() inside the body
	answers the generator's own exception if it has one and the resumer's
	otherwise.  Restoring only the body's own value made a body resumed from
	inside ``except ValueError'' see nothing; installing only the resumer's
	would leave the body's own except clauses restoring the RESUMER's exception
	on exit, which then travelled with the body to its next suspension and
	answered for it after the resumer had moved on.  Keeping the two in separate
	slots is what gets both right -- BaseException >> ___handledException___
	reads them in order."

	"excState: the resumer's thread's, recorded by ___bindToResumer___ on the
	resume that got the body here."
	excState == nil
		ifTrue: [BaseException @env0:___stackOwnException___: ownExceptionOrNil]
		ifFalse: [BaseException @env0:___stackOwnException___: ownExceptionOrNil in: excState]

]

{ #category : 'Grail-Yield Protocol' }
PyGeneratorBase >> ___subIterAdvance___: it [
	"One next() on a delegation sub-iterator.  For the generator family this
	is ``send: None'' directly -- __next__ IS send(None) for a generator, and
	its coroutine/async-generator siblings have no __next__ (they are not
	iterators), while delegation must still drive them.  Everything else gets
	the ordinary protocol send."

	^ (it @env0:isKindOf: PyGeneratorBase)
		ifTrue: [it @env1:___send___: None]
		ifFalse: [it @env1:__next__]

]

{ #category : 'Grail-Yield Protocol' }
PyGeneratorBase >> ___suspend___ [
	"The second half of ``yield'': hand control to the consumer, which takes the
	value ___handOver___: stored, and block until the next resume.

	Resume semantics:
	  * ``injectedException`` set (by throw / close) → re-raise here
	    so the yield-expression call site sees the exception.
	  * ``sentValue`` set (by send: with a non-None value) → return
	    it as the yield-expression value.
	  * otherwise → return None (the implicit value for plain next)."

	| sent |
	inlineYields @env0:notNil ifTrue: [^ self ___yieldInline___: self ___takeValue___].
	self ___park___.
	injectedException ifNotNil: [
		| ex |
		ex := injectedException.
		injectedException := nil.
		sentValue := nil.
		^ self ___raiseThrownOnTop___: (self ___thrownInstanceFor___: ex)
	].
	sent := sentValue ifNil: [None].
	sentValue := nil.
	^ sent

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___suspendedBodyLevel___ [
	"Where this generator's body is parked, as a live frame needs to find it
	again: { its process . the body's level counted from that process's OUTER
	end . the body block's method } -- or nil unless it is suspended at a yield.
	Read by PyFrame >> ___adoptSuspendedGenerator___ for gi_frame's f_locals.

	Counted from the outer end because that is the end that does not move:
	the frames above the body -- the yield's wait -- are the ones a later read
	may find different."

	| meth depth |
	(started == true and: [running ~~ true and: [done ~~ true]]) ifFalse: [^ nil].
	(proc @env0:isNil or: [block @env0:isNil]) ifTrue: [^ nil].
	meth := block @env0:method.
	depth := proc @env0:stackDepth.
	depth @env0:to: 1 by: -1 do: [:i | | fc |
		fc := proc @env0:_frameContentsAt: i.
		(fc @env0:notNil @env0:and: [(fc @env0:at: 1) == meth])
			ifTrue: [^ { proc . depth @env0:- i . meth }]].
	^ nil

]

{ #category : 'Grail-Yield Protocol' }
PyGeneratorBase >> ___takeValue___ [
	"The value just yielded, which the generator lets go of: from here on it is
	the consumer's."

	| taken |
	taken := value.
	value := nil.
	^ taken

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___throw___: anException [
	"Inject anException at the suspended yield point.  If the
	generator''s body catches it and yields again, return that
	value; if the exception bubbles out, propagate it; if the
	body completes normally, raise StopIteration."

	| ___savedState___ ___exc___ |
	"A class is passed through as a class: it is called where it is injected
	(___thrownInstanceFor___:), not here."
	___exc___ := ((anException @env0:isKindOf: Behavior)
		@env0:and: [anException @env0:inheritsFrom: BaseException])
			ifTrue: [anException]
			ifFalse: [self ___coercedThrowArg___: anException].
	self ___checkNotRunning___.
	started ifFalse: [
		"Throwing on a not-yet-started generator just raises in the
		caller — the body hasn''t reached a yield point to inject at."
		done := true.
		self @env0:___releaseBody___.
		^ self ___raiseThrownOnTop___: ___exc___
	].
	done ifTrue: [^ self ___resumeFinishedWith___: ___exc___].
	___savedState___ := self ___captureConsumerState___.
	self @env0:___bindToResumer___.
	injectedException := ___exc___.
	sentValue := nil.
	running := true.
	producerSem @env0:signal.
	[consumerSem @env0:wait] @env0:ensure: [running := false. self ___restoreConsumerState___: ___savedState___].
	self @env0:___unrootParkedProducer___.
	done ifTrue: [
		"Body finished — normal completion raises StopIteration; an
		exception that bubbled out of the body (stowed by _forkBody)
		re-signals on THIS (consumer) process, PEP 479 applied."
		escapedException == nil ifFalse: [^ self ___signalEscapedException___].
		"A GeneratorExit that was THROWN and that the body then swallowed by
		returning still propagates: PEP 342 suppresses the StopIteration, not
		the GeneratorExit.  ``inner'' catching the exit and returning a value
		must therefore surface as the thrown GeneratorExit, not as
		StopIteration(returned) -- test_close_and_throw_return's ``throw
		GeneratorExit'' subtest.  The return value is discarded with it, so a
		later next() reports a plain exhausted generator."
		((___exc___ @env0:isKindOf: GeneratorExit)
			or: [(___exc___ @env0:isKindOf: Behavior)
				and: [(___exc___ == GeneratorExit)
					or: [___exc___ @env0:inheritsFrom: GeneratorExit]]]) ifTrue: [
			returnValue := None.
			^ self ___raiseThrown___: ___exc___].
		^ self ___signalExhausted___
	].
	^ self ___takeValue___

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___throwLegacy___: aType value: aValue [
	"``gen.throw(type, value, tb)'' -- the pre-3.12 spelling, still honoured
	by CPython with a DeprecationWarning (measured, 3.14: 'the (type, exc,
	tb) signature of throw() is deprecated, use the single-arg signature
	instead.').  Normalisation is CPython's -- see
	___normalizedLegacyExc___:value:.

	The warning goes through the vendored warnings machinery UNGUARDED, so
	assertWarns sees it (test_func_10) and -- just as important -- a
	``simplefilter('error')'' promotion RAISES it out of throw() exactly as
	CPython's does.  A blanket rescue here would silently swallow that
	promotion.  Only the module lookup is defensive, for the bootstrap
	window before warnings exists."

	self ___warnLegacySignatureOf___: 'throw'.
	^ self ___throw___: (self ___normalizedLegacyExc___: aType value: aValue)

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___throwLegacy___: aType value: aValue tb: aTb [
	"The deprecated three-arg signature of throw() (and athrow()).  The traceback argument is checked
	(___normalizedLegacyExc___:value:tb:) and otherwise ignored -- CPython
	attaches it to the raised exception, but the exception's own travel
	through the generator machinery rebuilds the traceback either way."

	self ___warnLegacySignatureOf___: 'throw'.
	^ self ___throw___: (self ___normalizedLegacyExc___: aType value: aValue tb: aTb)

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___thrownInstanceFor___: aClassOrException [
	"What throw() injects at the suspended yield, as an instance, with its
	__context__ set the way CPython sets it.  Sent on the body's process, after
	the body's own exception state is back in place.

	A CLASS is called here, in the body, not by throw() in the caller: CPython
	builds it at the injection point, so a __new__ that answers something other
	than an exception raises its TypeError INSIDE the generator, where an
	``except'' around the yield can catch it (test_except_throw_bad_exception).

	The context comes from the generator's OWN handled exception only --
	___currentException___, not ___handledException___.  CPython's throw chains
	with _PyErr_ChainStackItem, which reads just the generator's slot: measured
	on 3.14, ``g.throw(ValueError)'' from inside ``except KeyError'' leaves
	__context__ None when the body is not itself handling anything, and sets it
	when the body yielded from inside its own ``except''
	(test_exception_context_with_yield)."

	| inst |
	inst := (aClassOrException @env0:isKindOf: Behavior)
		ifTrue: [BaseException ___exceptionFromClass___: aClassOrException]
		ifFalse: [aClassOrException].
	(BaseException @env0:___currentException___) @env0:isNil ifFalse: [
		inst ___applyImplicitContext___].
	^ inst

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___unstartedLocals___ [
	"Name -> value for the variables an unstarted body has captured, as a
	PyDict: an unstarted gi_frame's f_locals.  An unbound (nil) slot is left
	out, as for any frame; where two contexts name the same variable the
	innermost is the one the body will read, and wins.

	In co_varnames order, as CPython's is: ``def f(p, *args, k, **kw)'' lists
	p, k, args, kw.  The slots come in the order the method declared its
	temps, which puts *args before k.

	The closure's free variables follow, in co_freevars order, as CPython's
	frame lists them after its own variables (___freeVariablesDo___:)."

	| found out order |
	found := PyDict @env0:new.
	(self ___unstartedSlots___ @env0:ifNil: [#()]) @env0:do: [:each | | nm v |
		nm := each @env0:at: 3.
		v := (each @env0:at: 1) @env0:at: (each @env0:at: 2).
		(v @env0:notNil @env0:and: [(found @env0:includesKey: nm) @env0:not])
			ifTrue: [found @env0:at: nm put: v]].
	order := self ___unstartedNameFilter___.
	order @env0:isNil
		ifTrue: [out := found]
		ifFalse: [
			out := PyDict @env0:new.
			(order @env0:, self ___expressionFreeNames___) @env0:do: [:nm |
				(found @env0:includesKey: nm) ifTrue: [out @env0:at: nm put: (found @env0:at: nm)]].
			found @env0:keysAndValuesDo: [:nm :v |
				(out @env0:includesKey: nm) ifFalse: [out @env0:at: nm put: v]]].
	self ___freeVariablesDo___: [:nm :cell | | v |
		v := cell @env0:___readOrMarker___.
		(v @env0:== PyCell @env0:___emptyMarker___ @env0:or: [out @env0:includesKey: nm])
			ifFalse: [out @env0:at: nm put: v]].
	^ out

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___unstartedNameFilter___ [
	"The names an unstarted frame reports, or nil for no limit: the def's
	parameters -- the first ___parameterCount___ of co_varnames, which goes on
	to the body's other locals; for a generator expression that is ``.0''
	alone, which is also the answer without a code object.
	CPython's unstarted frame binds nothing else, and the contexts
	___unstartedSlots___ reads hold codegen's own temps and, on the text path,
	a method's copy of each argument under a second name."

	| code names |
	codeThunk @env0:isNil ifTrue: [^ #('.0')].
	code := [self ___codeObjectOrSignal___: 'gi_code']
		@env0:on: Error do: [:ex | ex @env0:return: nil].
	code @env0:isNil ifTrue: [^ nil].
	names := [code @env0:dynamicInstVarAt: #'___varnames___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	names @env0:isNil ifTrue: [^ nil].
	names := names @env0:copyFrom: 1
		to: (code ___parameterCount___ @env0:min: names @env0:size).
	^ names @env0:collect: [:each | each @env0:asString]

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> ___unstartedSlots___ [
	"Where an UNSTARTED body's variables are: { context . slot . f_locals
	name } for each, innermost context first -- or nil before there is a body
	block, or once it has started.

	Before the first next there is no body frame on any stack: what the
	generator function bound -- its arguments, and for a generator expression
	the iterator CPython calls ``.0'' -- is in the contexts the body block
	closed over.  The kernel names a context's slots only from the code that
	BUILT it (___slotNamesOf___:from:), and the body block's own method names
	only its argument, so the code is found by walking out from the body
	block through the methods that enclose it: each one that builds a context
	(___ownsContext___:) names the next context out.  The walk stops at the
	generator function's own boundary -- a method, or a block with arguments
	(a nested def's, a generator expression's wrapper) -- because past it are
	the enclosing function's variables, not this frame's.

	Names are kept to ___unstartedNameFilter___'s.  A closure's free
	variables are not found here: they are in a context past the boundary, or
	copied into one without a name.  ___unstartedLocals___ takes them from the
	function's cells instead (___freeVariablesDo___:).  A generator expression
	has no function to ask, so for its free variables, and for no other name,
	the walk goes on past the boundary (___expressionFreeNames___)."

	(started == true @env0:or: [block @env0:isNil]) ifTrue: [^ nil].
	^ self ___capturedSlots___: self ___unstartedNameFilter___
		free: self ___expressionFreeNames___

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___warnLegacySignatureOf___: aMethodName [
	"CPython 3.14's wording, parameterised only by the method name --
	athrow's is identical text with 'athrow' in it (measured)."

	(Python @env0:at: #warnings otherwise: nil) @env0:ifNotNil: [:wm |
		wm @env1:instance
			___warn___: ('the (type, exc, tb) signature of ' @env0:, aMethodName
				@env0:, '() is deprecated, use the single-arg signature instead.')
			category: (Python @env0:at: #DeprecationWarning otherwise: nil)
			stacklevel: 1]

]

{ #category : 'Grail-Yield Protocol' }
PyGeneratorBase >> ___yield___: aValue [
	"``yield aValue'' as one send, for a body written in Smalltalk (os.walk's).
	Compiled Python sends the two halves itself: this frame holds aValue until
	the generator is resumed, and a Smalltalk argument cannot be cleared."

	^ (self ___handOver___: aValue) ___suspend___

]

{ #category : 'Grail-Yield Protocol' }
PyGeneratorBase >> ___yieldFrom___: anIterable [
	"Called from the generator body for ``yield from anIterable'' -- PEP 380
	delegation.  Answers the sub-iterator's return value, which is what the
	``yield from'' EXPRESSION evaluates to.

	This is PEP 380's own formal expansion, transcribed.  ``self'' is the
	DELEGATING generator, so ``self ___yield___: y'' is the expansion's
	``yield _y'': it suspends this generator and hands y straight to the
	consumer.  Everything the consumer then does at that suspension point --
	send, throw, close -- arrives back here when this generator is resumed, and
	is forwarded to the sub-iterator.  That
	forwarding is the whole point of delegation, and is what makes the
	delegating generator TRANSPARENT.

	What it replaces: YieldFromAst used to open-code ``for x in it: yield x''.
	That forwards values outward and nothing inward, so the four ways a
	delegation is observable all failed --

	  * send()  resumed the DELEGATOR and dropped the value; the sub-generator
	    saw None (test_delegation_of_send).
	  * throw() raised in the delegator instead of at the sub-generator's
	    suspension point (test_delegating_throw).
	  * close() closed the delegator without closing the sub-generator, so its
	    ``finally'' never ran (test_delegating_close).
	  * the expression's value was hardcoded None instead of the
	    sub-generator's return (test_generator_return_value).

	Sub-iterators need not be generators: ``yield from [1, 2]'' is legal, so
	send/throw/close are forwarded only when the sub-iterator actually has
	them.  Per PEP 380 a missing ``close'' is ignored, while a missing
	``throw'' re-raises in the delegator, and a non-None send() to something
	with no ``send'' raises AttributeError -- which is precisely
	test_attempting_to_send_to_non_generator's contract."

	| it y result finished sent thrown thrower |
	"TWO REFUSALS AT THE DELEGATION BOUNDARY, both measured against CPython
	3.14 and both keyed on WHO is delegating:

	  * ``yield from <coroutine>'' inside a generator that is neither a
	    coroutine nor @types.coroutine-marked is CPython's
	    'cannot ''yield from'' a coroutine object in a non-coroutine
	    generator' (test_func_7).  The marked case is legal -- it is how
	    await is built -- and Grail reads the mark the decorator's wrapper
	    stamps on each result generator (types.py).  await itself arrives
	    here with SELF the awaiting coroutine, so it passes untouched.
	  * an ASYNC GENERATOR operand is not sync-iterable at all --
	    ''async_generator'' object is not iterable -- for every delegator;
	    the family-direct fast path below would otherwise bypass the
	    __iter__ refusal and hand out PyAsyncYield carriers."
	(anIterable @env0:isKindOf: PythonAsyncGenerator) ifTrue: [
		^ TypeError @env1:___signal___:
			'''async_generator'' object is not iterable'].
	(anIterable @env0:isKindOf: PythonCoroutine) ifTrue: [
		"The allowed delegators: a coroutine (await is BUILT on this path), an
		ASYNC GENERATOR (its body's own awaits arrive here with self the
		asyncgen), and a @types.coroutine-marked generator.  Only a plain
		unmarked generator is refused, which is exactly CPython's flag test."
		((self @env0:isKindOf: PythonCoroutine)
			@env0:or: [(self @env0:isKindOf: PythonAsyncGenerator)
			@env0:or: [self ___grailIsIterableCoroutine___]])
			ifFalse: [
				^ TypeError @env1:___signal___:
					'cannot ''yield from'' a coroutine object in a non-coroutine generator']].
	"A generator-family operand IS its own sub-iterator, taken directly --
	NOT through __iter__.  This mirrors CPython, where GET_AWAITABLE never
	calls iter() on a coroutine and iter(gen) is gen: PythonCoroutine and
	PythonAsyncGenerator refuse Python-protocol __iter__/__next__ (a
	coroutine is not iterable), and this delegation path must keep working
	underneath that refusal -- it is what ``await'' and the @types.coroutine
	``yield from coro'' pattern run on.  ___subIterAdvance___: makes the same
	distinction for each advance."
	"Anything else goes through iter()'s checks (GET_YIELD_FROM_ITER): a
	non-iterable is ``'NoneType' object is not iterable'', an __iter__ that
	answers a non-iterator is ``iter() returned non-iterator''.  A bare
	__iter__ send let both through, and the first advance sent __next__ to
	whatever came back -- an uncatchable MessageNotUnderstood (FastAPI's
	test_multi_body_errors, when a misdispatched __iter__ answered None)."
	it := (anIterable @env0:isKindOf: PyGeneratorBase)
		ifTrue: [anIterable]
		ifFalse: [(builtins @env0:___instance___) @env1:___pyIter___: anIterable].
	"The delegation TARGET, recorded for introspection: cr_await /
	gi_yieldfrom / ag_await read it back, gated on the generator being
	PARKED (or, for ag_await, merely unfinished) -- CPython's cr_await is
	None while the body executes and the chain while it is suspended
	(test_cr_await asserts both).  Cleared at normal completion below; an
	ABNORMAL exit leaves it stale but invisible, because every abnormal
	route marks the generator done and the accessors gate on that."
	delegationTarget := it.
	result := None.
	finished := false.
	"The priming advance.  An already-empty sub-iterator finishes the
	delegation before this generator ever suspends -- ``yield from ()'' must
	not yield."
	[y := self ___subIterAdvance___: it]
		@env0:on: StopIteration
		do: [:ex | finished := true. result := ex @env1:value. ex @env0:return: nil].
	[finished] @env0:whileFalse: [
		"Suspend, and take what the consumer sent or threw.  A thrown
		exception is not raised here first: as in CPython it goes to the
		sub-iterator as it came, a class still a class.  Raised and caught here
		it brought along the frames of this generator, which the traceback then
		showed in place of the inner one's (#4120)."
		thrown := nil.
		self ___handOver___: y.
		y := nil.
		inlineYields @env0:isNil
			ifTrue: [
				self ___park___.
				thrown := injectedException.
				injectedException := nil.
				sent := sentValue ifNil: [None].
				sentValue := nil]
			ifFalse: [sent := self ___yieldInline___: self ___takeValue___].
		thrown @env0:isNil ifTrue: [
			"Resumed normally: advance the sub-iterator, forwarding the sent
			value.  next() and send(None) are distinct in CPython only in that
			send(None) requires a send method; PEP 380 uses next() for None."
			[sent == None
				ifTrue: [y := self ___subIterAdvance___: it]
				ifFalse: [
					"PEP 380 forwards a non-None send() with _i.send(_s), so a
					sub-iterator without one raises AttributeError naming
					``send'' -- ``yield from range(3)'' then gi.send(42) is
					test_attempting_to_send_to_non_generator.  Raised
					explicitly, because the bare env-1 send would otherwise
					surface as an uncatchable MessageNotUnderstood."
					(it ___respondsTo___: #'send:')
						ifTrue: [y := it @env1:send: sent]
						ifFalse: [ | sender |
							"Found only as an ATTRIBUTE -- a ``def send(self,
							*args)'' compiles to no send: selector, and a
							__getattr__ can supply one -- it is still the
							method PEP 380 calls."
							sender := self ___probeDelegationAttr___: it named: 'send'.
							sender @env0:isNil ifTrue: [
								^ AttributeError ___signal___: '''' @env0:,
									(bytes ___pyTypeNameOf___: it) @env0:,
									''' object has no attribute ''send'''].
							y := sender @env1:value: { sent } value: nil]]]
				@env0:on: StopIteration
				do: [:ex |
					finished := true.
					result := ex @env1:value.
					ex @env0:return: nil]
		] ifFalse: [
			((thrown @env0:isKindOf: GeneratorExit)
				or: [(thrown @env0:isKindOf: Behavior)
					and: [thrown == GeneratorExit
						or: [thrown @env0:inheritsFrom: GeneratorExit]]]) ifTrue: [
				"close(): shut the sub-iterator down first (running its
				``finally''), then let GeneratorExit carry on out of this body so
				_forkBody can retire the delegator."
				self ___closeDelegate___: it.
				^ self ___raiseThrownOnTop___: (self ___thrownInstanceFor___: thrown)].
			"throw(): re-raise at the SUB-generator's suspension point.  If it
			catches and yields again, that value becomes the next value we
			yield; if it returns, the delegation ends with its return value; if
			it does not catch, the exception propagates out of here."
			thrower := nil.
			(it ___respondsTo___: #'throw:') ifFalse: [
				"PEP 380 looks ``throw'' up as an ATTRIBUTE and re-raises in the
				delegator only when that lookup says AttributeError.  Consulting
				the attribute protocol (rather than stopping at the Smalltalk
				probe above) is what lets a __getattr__ hook run and its own
				exception propagate -- test_broken_getattr_handling.

				What the lookup FINDS is then the method to call.  It used to be
				discarded and the exception re-raised here regardless, so a
				sub-iterator whose throw is ``def throw(self, *args)'' -- no
				throw: selector -- never saw it
				(test_throw_with_yield_from_custom_generator)."
				thrower := self ___probeDelegationAttr___: it named: 'throw'.
				thrower @env0:isNil ifTrue: [
					^ self ___raiseThrownOnTop___: (self ___thrownInstanceFor___: thrown)]].
			[y := self ___chainingToOwnException___: [
				thrower @env0:isNil
					ifTrue: [it @env1:throw: thrown]
					ifFalse: [thrower @env1:value: { thrown } value: nil]]]
				@env0:on: StopIteration
				do: [:ex |
					finished := true.
					result := ex @env1:value.
					ex @env0:return: nil]]].
	delegationTarget := nil.
	^ result

]

{ #category : 'Grail-Private' }
PyGeneratorBase >> ___yieldInline___: aValue [
	"``yield aValue'' in a body running inline: buffer it and carry on, as if
	resumed by next().  A body that yields without end would never return, so
	past a bound it is stopped with RuntimeError -- raised in the body, so the
	values before it still reach the consumer first."

	(inlineYields @env0:size) @env0:>= 1000000 ifTrue: [
		^ RuntimeError ___signal___:
			'a generator started inside a C extension''s callback runs to completion at once (no process switch is possible there), and this one yielded more than 1000000 values'].
	inlineYields @env0:addLast: aValue.
	^ None

]

{ #category : 'Grail-Introspection' }
PyGeneratorBase >> __dict__ [
	"A generator and a coroutine are built-in objects without a __dict__."

	^ AttributeError @env0:___signalMissing___: '__dict__' on: self

]

{ #category : 'Grail-Generator Protocol' }
PyGeneratorBase >> __reduce_ex__: aProtocol [
	"copy.copy, copy.deepcopy and pickle all funnel through
	``x.__reduce_ex__(protocol)'', and CPython refuses the whole lazy-call
	family with ``TypeError: cannot pickle 'coroutine' object'' (measured;
	generator / async_generator / coroutine_wrapper spell their own names).
	A generator IS its suspended state -- a forked GsProcess here -- and no
	reduction can be honest about that, so the refusal is the contract
	(test_coroutines' test_copy).  Inherited by the coroutine and
	async-generator subclasses; the type name makes each message right."

	^ TypeError ___signal___:
		('cannot pickle ''' @env0:, (bytes ___pyTypeNameOf___: self)
			@env0:, ''' object')

]

{ #category : 'Grail-String Representation' }
PyGeneratorBase >> __repr__ [
	"CPython: ``<generator object f at 0x...>'' — the TYPE name (so the
	coroutine and async-generator subclasses read right through the type-name
	remap), the QUALIFIED name, and id() in hex.  The qualname — not __name__:
	reassigning __name__ alone leaves the repr unchanged, measured on CPython
	3.14 — is read from the same dynamic instVar assignment writes, so
	``g.__qualname__ = 'x''' shows up here, as upstream.  A generator with no
	stamped identity (a Smalltalk-built helper) omits the name part; the
	``<generator object at 0x...>'' that leaves still satisfies every shape
	CPython's tests match reprs with."

	| stream q |
	stream := AppendStream @env0:on: (Unicode7 ___new___).
	stream @env0:nextPut: $<.
	stream @env0:nextPutAll: (bytes ___pyTypeNameOf___: self).
	stream @env0:nextPutAll: ' object'.
	q := self @env0:dynamicInstVarAt: #'__qualname__'.
	(q @env0:isKindOf: CharacterCollection) @env0:ifTrue: [
		stream @env0:nextPutAll: ' '.
		stream @env0:nextPutAll: q @env0:asString].
	stream @env0:nextPutAll: ' at 0x'.
	stream @env0:nextPutAll:
		(self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase.
	stream @env0:nextPut: $>.
	^ stream @env0:contents

]
