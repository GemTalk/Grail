Class {
	#name : 'FinalizerEphemeron',
	#superclass : 'Object',
	#instVars : [
		'referent',
		'action',
		'argument'
	],
	#category : 'Grail-Weak'
}

{ #category : 'Grail-Weak-finalization' }
FinalizerEphemeron class >> _elementsOf: anObject upTo: aLimit do: aBlock [
	"Evaluate aBlock with each element of anObject when it is a collection
	 that holds objects -- a list, tuple, dict (its values) or set -- of at most
	 aLimit elements, for _referrerFirst:, and answer how many that was.  A
	 string or bytes holds none worth the walk, and anything else answers 0."

	^ [((anObject isKindOf: Collection)
		and: [(anObject isKindOf: CharacterCollection) not
		and: [(anObject isKindOf: ByteArray) not
		and: [anObject size <= aLimit]]])
			ifTrue: [anObject do: aBlock. anObject size]
			ifFalse: [0]]
		on: Error
		do: [:ex | ex return: 0]

]

{ #category : 'Grail-Weak-private' }
FinalizerEphemeron class >> _pendingCount [
	"How many objects are being watched -- for tests."

	^ (SessionTemps current at: #'GrailFinalizerEphemerons' ifAbsent: [^ 0]) size

]

{ #category : 'Grail-Weak-private' }
FinalizerEphemeron class >> _queue [
	"Hooks whose objects have died, waiting for a safe point: triples of
	 { action. object. argument }."

	^ SessionTemps current at: #'GrailFinalizerQueue' ifAbsent: [
		SessionTemps current at: #'GrailFinalizerQueue' put: OrderedCollection new]

]

{ #category : 'Grail-Weak-private' }
FinalizerEphemeron class >> _queuedCount [
	"How many hooks are waiting for a safe point -- for tests."

	^ (SessionTemps current at: #'GrailFinalizerQueue' ifAbsent: [^ 0]) size

]

{ #category : 'Grail-Weak-finalization' }
FinalizerEphemeron class >> _referencesOf: anObject do: aBlock [
	"Evaluate aBlock with each object anObject refers to directly, for
	 _referrerFirst:: its named and dynamic instVars and, when it is a pointer
	 object, its indexed slots, the first 10000 of them.  An object that
	 cannot be read this way answers nothing: all it costs is an order."

	| cls |
	anObject isSpecial ifTrue: [^ self].
	[cls := anObject class.
	1 to: cls instSize do: [:i | aBlock value: (anObject instVarAt: i)].
	anObject dynamicInstanceVariables do: [:name |
		aBlock value: (anObject dynamicInstVarAt: name)].
	(cls isPointers and: [cls isIndexable]) ifTrue: [
		1 to: (anObject _basicSize min: 10000) do: [:i |
			aBlock value: (anObject _basicAt: i)]]]
		on: Error
		do: [:ex | ex return: nil]

]

{ #category : 'Grail-Weak-finalization' }
FinalizerEphemeron class >> _referrerFirst: jobs [
	"jobs, in the order their hooks should run: after the hook of every queued
	 object that refers to its object (#3413).  CPython frees an owner first,
	 and only that frees what it owned, so the owner's __del__ finds what it
	 owns intact.  The queue follows the order the watches were set, which put
	 the owned object first whenever it was made first: the raw file under a
	 BufferedWriter, or the Inner of ``Outer(Inner())'', was finalized before
	 the object that would still have used it.

	 A reference counts when it is direct (_referencesOf:do:), or one level
	 down through a list, tuple, dict or set the object holds
	 (_elementsOf:upTo:do:) -- an owner keeping its resources in a list --
	 for at most 10000 elements an object.  Otherwise the
	 queue's order stands: each job runs as early as its referrers allow, a
	 cycle -- in which PEP 442 promises no order -- is broken at the job
	 queued first, and a batch with no references between its objects, which
	 is nearly every batch, is answered as it came.  The walk keeps its own
	 stack, so a long chain of owners does not deepen the process's."

	| n index preds any order emitted onStack cursor |
	n := jobs size.
	n < 2 ifTrue: [^ jobs].
	index := IdentityKeyValueDictionary new.
	1 to: n do: [:i | index at: ((jobs at: i) at: 2) put: i].
	preds := Array new: n.
	any := false.
	1 to: n do: [:i | | note budget |
		budget := 10000.
		note := [:ref | | j |
			j := index at: ref otherwise: nil.
			(j ~~ nil and: [j ~~ i]) ifTrue: [
				(preds at: j) == nil ifTrue: [preds at: j put: OrderedCollection new].
				(preds at: j) add: i.
				any := true].
			j].
		self _referencesOf: ((jobs at: i) at: 2) do: [:ref |
			((note value: ref) == nil and: [budget > 0]) ifTrue: [
				budget := budget - (self _elementsOf: ref upTo: budget do: note)]]].
	any ifFalse: [^ jobs].
	order := OrderedCollection new: n.
	emitted := Array new: n.
	onStack := Array new: n.
	cursor := Array new: n.
	1 to: n do: [:i |
		(emitted at: i) == true ifFalse: [ | stack |
			stack := OrderedCollection with: i.
			onStack at: i put: true.
			[stack isEmpty] whileFalse: [ | top ps next |
				top := stack last.
				ps := preds at: top.
				next := nil.
				ps == nil ifFalse: [
					[next == nil and: [((cursor at: top) ifNil: [0]) < ps size]] whileTrue: [ | k p |
						k := ((cursor at: top) ifNil: [0]) + 1.
						cursor at: top put: k.
						p := ps at: k.
						((emitted at: p) == true or: [(onStack at: p) == true])
							ifFalse: [next := p]]].
				next == nil
					ifTrue: [
						stack removeLast.
						onStack at: top put: nil.
						emitted at: top put: true.
						order add: (jobs at: top)]
					ifFalse: [
						stack addLast: next.
						onStack at: next put: true]]]].
	^ order

]

{ #category : 'Grail-Weak-private' }
FinalizerEphemeron class >> _registry [
	"The session's pending watches -- see the class section for why there has
	 to be one, and why it is session-local."

	^ SessionTemps current at: #'GrailFinalizerEphemerons' ifAbsent: [
		SessionTemps current at: #'GrailFinalizerEphemerons' put: IdentitySet new]

]

{ #category : 'Grail-Weak-finalization' }
FinalizerEphemeron class >> _runPending [
	"Run every queued hook, including any a hook queues while this runs:
	 oldest first, except that an object's hook waits for those of the queued
	 objects that refer to it (_referrerFirst:).  Not reentrant: a hook that
	 registers a watch (asyncio's finalizer creates an aclose() step) reaches
	 here again, and the nested call leaves the rest to the loop already
	 running.

	 Each hook is guarded -- one that raises must not stop the others, or
	 escape into the code that happened to reach this safe point.  The guard
	 is deliberately not a bare AbstractException handler: the VM's stack
	 warning has to reach whoever can act on it, so it passes."

	| temps |
	temps := SessionTemps current.
	(temps at: #'GrailFinalizerQueue' ifAbsent: [^ self]) isEmpty ifTrue: [^ self].
	(temps at: #'GrailFinalizerRunning' ifAbsent: [false]) ifTrue: [^ self].
	temps at: #'GrailFinalizerRunning' put: true.
	"Take the whole batch and leave an empty queue behind for the hooks to add
	 to, round after round.  NOT removeFirst per job: measured, it made the
	 queue cost ~7 us a hook against ~0.06 us for this -- it dominated an
	 async for loop, which queues one hook per step."
	[[(temps at: #'GrailFinalizerQueue') isEmpty] whileFalse: [
		| jobs |
		jobs := self _referrerFirst: (temps at: #'GrailFinalizerQueue').
		temps at: #'GrailFinalizerQueue' put: OrderedCollection new.
		jobs do: [:job |
			[(job at: 1) value: (job at: 2) value: (job at: 3)]
				on: AbstractException
				do: [:ex |
					((ex isKindOf: AlmostOutOfStack) or: [ex isKindOf: AlmostOutOfStackError])
						ifTrue: [ex pass].
					ex return: nil]]]]
		ensure: [temps at: #'GrailFinalizerRunning' put: false]

]

{ #category : 'Grail-Weak-constructors' }
FinalizerEphemeron class >> on: anObject do: aTwoArgBlock with: anArgument [
	"Evaluate aTwoArgBlock with anObject and anArgument once anObject has been
	 reclaimed (at the next safe point -- see the class section).  Answers the
	 ephemeron, or nil when anObject cannot be watched: an immediate or a
	 committed object, on which beEphemeron: silently has no effect, so the
	 watch would sit in the registry forever and never fire.

	 Registering is itself a safe point, so the hooks queued since the last
	 one run first."

	| ep |
	self _runPending.
	(anObject isSpecial or: [anObject isCommitted]) ifTrue: [^ nil].
	ep := self new _setReferent: anObject action: aTwoArgBlock argument: anArgument.
	[ep beEphemeron: true] on: Error do: [:ex |
		BaseException ___passStackOverflow___: ex.
		^ nil].
	self _registry add: ep.
	^ ep

]

{ #category : 'Grail-Weak-private' }
FinalizerEphemeron >> _setReferent: anObject action: aTwoArgBlock argument: anArgument [

	referent := anObject.
	action := aTwoArgBlock.
	argument := anArgument.
	^ self

]

{ #category : 'Grail-Weak-testing' }
FinalizerEphemeron >> isWatching [
	"Still waiting for its object to die -- for tests."

	^ (SessionTemps current at: #'GrailFinalizerEphemerons' ifAbsent: [^ false])
		includes: self

]

{ #category : 'Grail-Weak-finalization' }
FinalizerEphemeron >> mourn [
	"Sent by the finalization process once GC finds the referent reachable only
	 through ephemerons.  Leave the registry, hand the hook to the queue -- the
	 queue's strong reference is what keeps the object alive until its hook
	 runs -- and release every slot.  Nothing here runs the hook: this can be
	 ANY point in the session, a compile included (see the class section)."

	(SessionTemps current at: #'GrailFinalizerEphemerons' ifAbsent: [nil])
		ifNotNil: [:reg | reg remove: self ifAbsent: []].
	action == nil ifFalse: [
		FinalizerEphemeron _queue add: { action. referent. argument }].
	referent := nil.
	action := nil.
	argument := nil

]

{ #category : 'Grail-Weak-accessing' }
FinalizerEphemeron >> referent [
	"The watched object while it lives -- asked by a caller deciding whether a
	 collection is worth running (PythonCoroutine class >>
	 ___closeCapture___:).  Reading it holds it only as long as the
	 caller's temp does."

	^ referent

]
