Extension { #name : 'WeakReference' }

{ #category : 'Grail-Weak-finalization' }
WeakReference class >> ___callBack___: aCallback with: aReference [
	"Call the Python callback of aReference, whose referent has died: CPython's
	handle_callback (Objects/weakrefobject.c).  What it raises cannot propagate
	into the code the collection interrupted, or out of gc.collect().  It goes
	to sys.unraisablehook in CPython's words: the message names the callback,
	and there is no object."

	^ [aCallback ___pyCallValue___: { aReference } kw: nil]
		@env0:on: AbstractException
		do: [:ex |
			((ex @env0:isKindOf: AlmostOutOfStack)
				or: [ex @env0:isKindOf: AlmostOutOfStackError])
					ifTrue: [ex @env0:pass].
			(sys instance)
				___callUnraisableHook___: (BaseException @env0:___payloadOf___: ex)
				object: nil
				errMsg: ('Exception ignored while calling weakref callback '
					@env0:, ([(builtins instance repr: aCallback) @env0:asString]
						@env0:on: AbstractException
						do: [:reprEx | reprEx @env0:return: '<unprintable object>'])).
			ex @env0:return: nil]

]

{ #category : 'Grail-Error Messages' }
WeakReference class >> ___cannotReferenceMessageFor: anObject [

	^ 'cannot create weak reference to ''' @env0:, anObject ___pyTypeNameForError___ @env0:asString
		@env0:, ''' object'

]

{ #category : 'Grail-Instance Creation' }
WeakReference class >> ___clsFirstTypeFor___: cls [
	"See Object class >> ___clsFirstTypeFor___:."

	^ WeakReference

]

{ #category : 'Grail-Weak-Python' }
WeakReference class >> ___collectUnreachable___ [
	"Collect, so that every weak reference whose referent nothing else
	reaches answers nil.  This is how Grail answers what CPython reads off a
	refcount -- whether a buffer view is still alive (BytesIO >>
	___checkExports, ByteArray >> ___isHeldByAKeptView___:).

	weakref._collect()'s steps without its last one: queued finalizers are
	left to run at their usual safe points, not inside the operation that
	asked.

	A mark-sweep, so it costs more the more temporary objects are live.
	Measured on 4.0.0.a8, Darwin arm64, 2026-12-14: 4 ms in a bare session,
	25 to 30 ms with Flask loaded, about 120 ms once Django is set up."

	WeakReference @env0:_flushProcessStackAreas.
	System @env0:_generationScavenge_vmMarkSweep.
	GcFinalizeNotification @env0:new @env0:_finalizeEphemerons

]

{ #category : 'Grail-Weak-Python' }
WeakReference class >> ___isRootedAtObject___: aClass [
	"Is aClass a Python class whose first built-in ancestor is object itself?
	Only there does the __slots__ rule decide alone: a built-in base can carry
	weak-reference support of its own that Grail's slot table does not record
	-- GenericAlias does, which collections.abc's Callable alias subclasses
	with ``__slots__ = ()''."

	| walker |
	walker := aClass.
	[walker ~~ nil and: [walker ___grailIsPythonClass___]]
		@env0:whileTrue: [walker := walker @env0:superclass].
	^ walker == PythonInstance or: [walker == Object]

]

{ #category : 'Grail-Instance Creation' }
WeakReference class >> ___newOf___: cls args: args kw: kwargs [
	"weakref___new__ reads the referent and the callback itself
	(Objects/weakrefobject.c)."

	| n |
	n := args @env0:size.
	(n @env0:< 1 or: [n @env0:> 2]) ifTrue: [
		^ TypeError ___signal___: '__new__ expected at ' @env0:,
			(n @env0:< 1 ifTrue: ['least 1 argument'] ifFalse: ['most 2 arguments'])
			@env0:, ', got ' @env0:, n @env0:printString].
	^ n @env0:= 1
		ifTrue: [cls @env1:__new__: (args @env0:at: 1)]
		ifFalse: [cls @env1:__new__: (args @env0:at: 1) _: (args @env0:at: 2)]

]

{ #category : 'Grail-Weak-Python' }
WeakReference class >> ___refuseUnreferenceable___: anObject [
	"CPython refuses a weak reference to an object whose type has no
	__weakref__ slot, ``cannot create weak reference to 'NoWeak' object''
	(Objects/weakrefobject.c:413-417, get_or_create_weakref).  Asked here of an
	instance of a Python class, whose __slots__ and whose bases' grant no
	__weakref__ (Object >> ___grailProvidesInstanceSlot___:): Grail took the
	reference (test_descr test_weakrefs, test_dataclasses
	test_slots_no_weakref).  An instance of a built-in type keeps the
	references it took, and so does an instance of a class over one
	(___isRootedAtObject___:)."

	| referentClass |
	referentClass := anObject @env0:class.
	(referentClass ___grailIsPythonClass___
		and: [(self ___isRootedAtObject___: referentClass)
		and: [(referentClass ___grailProvidesInstanceSlot___: '__weakref__') @env0:not]])
			ifTrue: [^ TypeError ___signal___: (self ___cannotReferenceMessageFor: anObject)]

]

{ #category : 'Grail-Weak-Python' }
WeakReference class >> __new__: anObject [
	"weakref.ref(obj) — the weak reference every such call shares while it
	 lives (WeakReference class >> sharedOn:); a subclass's are never shared,
	 as CPython reuses only an exact weakref.ref
	 (Objects/weakrefobject.c:330-354, try_reuse_basic_ref)."

	self ___refuseUnreferenceable___: anObject.
	self == WeakReference ifTrue: [^ self @env0:sharedOn: anObject].
	^self @env0:on: anObject

]

{ #category : 'Grail-Weak-Python' }
WeakReference class >> __new__: anObject _: aCallback [
	"weakref.ref(obj, callback) — create a weak reference whose callback runs
	 when obj is reclaimed.  aCallback is any Python callable; the block here
	 is what the holder evaluates (___callBack___:with:)."

	aCallback == None ifTrue: [^self __new__: anObject].
	self ___refuseUnreferenceable___: anObject.
	^self @env0:on: anObject
		callback: [:r | WeakReference ___callBack___: aCallback with: r]

]

{ #category : 'Grail-Weak-Python' }
WeakReference class >> _collect [
	"Grail extension exposed to Python as `weakref._collect()`. Force GemStone
	 in-memory collection and drain the ephemeron finalization queue so weak
	 refs fire and callbacks run synchronously. The Python equivalent of
	 CPython's `gc.collect()` for the purpose of weakref tests.

	 Classes this session made and no longer uses go too, which the ordinary
	 collection (___collectUnreachable___) cannot do: ClassRecordEphemeron."

	ClassRecordEphemeron @env0:collect.
	FinalizerEphemeron @env0:_runPending

]

{ #category : 'Grail-String Representation' }
WeakReference >> ___hexAddress___: anObject [
	"anObject's address as reprs print it, as object.__repr__ does."

	^ (anObject ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase

]

{ #category : 'Grail-String Representation' }
WeakReference >> ___referentName___: aReferent [
	"The name weakref_repr shows after the referent, or nil.  CPython looks
	__name__ up on the referent's TYPE, which only a class, a function or a
	module answers -- an instance's own ``__name__'' attribute is not seen --
	so only those are asked here."

	| name |
	((aReferent @env0:isBehavior)
		or: [(aReferent @env0:isKindOf: ExecBlock)
		or: [(aReferent @env0:isKindOf: BoundMethod)
		or: [aReferent @env0:isKindOf: module]]]) ifFalse: [^ nil].
	name := [aReferent @env1:___pyAttrLoad___: #'__name__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ (name @env0:isKindOf: CharacterCollection)
		ifTrue: [name @env0:asString]
		ifFalse: [nil]

]

{ #category : 'Grail-Weak-Python' }
WeakReference >> __call__ [
	"r() — return the referent or None."

	| v |
	v := self @env0:value.
	v == nil ifTrue: [^None].
	^v

]

{ #category : 'Grail-Introspection' }
WeakReference >> __class_getitem__: item [
	"``weakref.ref[int]'' -- a types.GenericAlias, as CPython's weakref.ref
	answers through its own __class_getitem__.  Grail answered the class
	unchanged.  Run with the CLASS as receiver by Metaclass3 >>
	___grailClassGetitemDispatch___:, as set's is."

	^ (Python @env0:at: #'PyGenericAlias') ___fromSubscript___: item origin: self

]

{ #category : 'Grail-Weak-Python' }
WeakReference >> __eq__: other [
	^self @env0:= other

]

{ #category : 'Grail-Weak-Python' }
WeakReference >> __hash__ [
	^self @env0:hash

]

{ #category : 'Grail-Weak-Python' }
WeakReference >> __ne__: other [
	^(self @env0:= other) @env0:not

]

{ #category : 'Grail-String Representation' }
WeakReference >> __repr__ [
	"CPython's weakref_repr (Objects/weakrefobject.c): ``<weakref at 0x...; to
	'Target' at 0x...>'', with the referent's own name after it when it has
	one -- a class, a function -- or ``<weakref at 0x...; dead>''.  Grail had
	none, so a weakref printed as an object of its own type."

	| referent repr name |
	referent := self @env0:value.
	repr := '<weakref at 0x' @env0:, (self ___hexAddress___: self).
	referent == nil ifTrue: [^ repr @env0:, '; dead>'].
	repr := repr @env0:, '; to ''' @env0:, (referent ___pyTypeNameForError___) @env0:asString
		@env0:, ''' at 0x' @env0:, (self ___hexAddress___: referent).
	name := self ___referentName___: referent.
	name == nil ifFalse: [repr := repr @env0:, ' (' @env0:, name @env0:, ')'].
	^ repr @env0:, '>'

]

{ #category : 'Grail-Weak-Python' }
WeakReference >> value: positional value: kwargs [
	"Python `r()` — legacy callable form. CallAst falls back to
	 `obj value: {args} value: kwargs` for instance calls, so route to
	 __call__ here. (Python's weakref.ref(obj)() expects to return the
	 referent or None; we ignore args since ref calls take no arguments.)"

	^self @env1:__call__

]
