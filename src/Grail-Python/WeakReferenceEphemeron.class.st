"
What the VM watches for a weak reference: an ephemeron keyed by the referent.
It is never committed (WeakReferenceHolder says how).

``reference'' is what Python holds -- a weakref.ref, or the proxy made around
one -- and ``callback'' the Python callable it was made with; both are nil for
a reference Grail makes for itself (WeakReference class >> on:).  ``serial''
numbers the session's references in the order they were made.

EVERY REFERENCE DIES BEFORE ANY CALLBACK RUNS, and the callbacks then run
newest first, as CPython's do (Objects/weakrefobject.c, PyObject_ClearWeakRefs;
Python/gc.c, handle_weakref_callbacks).  The VM sends #mourn to one ephemeron
at a time, so the first of a batch does the work of all of them (_mournBatch:).
"
Class {
	#name : 'WeakReferenceEphemeron',
	#superclass : 'Object',
	#instVars : [
		'referent',
		'holder',
		'reference',
		'callback',
		'serial',
		'weakReference'
	],
	#category : 'Grail-Weak'
}

{ #category : 'Grail-Weak-finalization' }
WeakReferenceEphemeron class >> _firedWith: anEphemeron [
	"anEphemeron, being mourned, and every other weak reference's in the VM's
	finalization queue: GcFinalizeNotification >> _finalizeEphemerons walks the
	same chunks, whose last element is the next chunk."

	| fired chunk |
	fired := OrderedCollection with: anEphemeron.
	chunk := System __sessionStateAt: 2.
	[chunk ~~ nil] whileTrue: [ | size |
		size := chunk size.
		1 to: size - 1 do: [:i | | each |
			each := chunk at: i.
			(each class == self and: [each ~~ anEphemeron and: [each _isMourned not]])
				ifTrue: [fired add: each]].
		chunk := chunk at: size].
	^ fired

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceEphemeron class >> _mournBatch: anEphemeron [

	| jobs |
	jobs := OrderedCollection new.
	(self _firedWith: anEphemeron) do: [:each | | holder serial |
		holder := each _holder.
		serial := each serial.
		each _die.
		holder _hasCallback ifTrue: [jobs add: { serial. holder }]].
	jobs size = 0 ifTrue: [^ self].
	jobs size = 1 ifTrue: [^ self _runCallbackOf: (jobs at: 1)].
	self _runCallbacksOf: (jobs asSortedCollection: [:a :b | (a at: 1) >= (b at: 1)]) asArray

]

{ #category : 'Grail-Weak-private' }
WeakReferenceEphemeron class >> _nextSerial [

	| temps next |
	temps := SessionTemps current.
	next := (temps at: #'GrailWeakReferenceSerial' otherwise: 0) + 1.
	temps at: #'GrailWeakReferenceSerial' put: next.
	^ next

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceEphemeron class >> _runCallbackOf: aJob [
	"aJob is { serial. holder }.  gc.collect() has the records of the session's
	classes put aside, and the callback, which is Python, waits for them
	(ClassRecordEphemeron)."

	(ClassRecordEphemeron _deferCallbackOf: (aJob at: 2))
		ifFalse: [(aJob at: 2) _runCallback]

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceEphemeron class >> _runCallbacksOf: jobs [
	"One callback that unwinds past here -- a stack overflow does -- must not
	lose the others: they run at the next safe point."

	| done |
	done := 0.
	[[done < jobs size] whileTrue: [
		done := done + 1.
		self _runCallbackOf: (jobs at: done)]]
			ifCurtailed: [
				done + 1 to: jobs size do: [:i |
					FinalizerEphemeron _queue add:
						{ [:holder :unused | holder _runCallback]. (jobs at: i) at: 2. nil }]]

]

{ #category : 'Grail-Weak-private' }
WeakReferenceEphemeron >> _callback [
	"The Python callable the reference was made with, or nil."

	^ callback

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceEphemeron >> _die [
	"Mark the holder dead and release every slot."

	holder _ephemeronFired.
	holder := nil.
	referent := nil.
	reference := nil.
	callback := nil.
	weakReference := nil

]

{ #category : 'Grail-Weak-private' }
WeakReferenceEphemeron >> _holder [

	^ holder

]

{ #category : 'Grail-Weak-private' }
WeakReferenceEphemeron >> _holderReference [
	"The WeakReference: _reference, or the one inside it when that is a proxy."

	^ weakReference

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceEphemeron >> _isMourned [

	^ holder == nil

]

{ #category : 'Grail-Weak-private' }
WeakReferenceEphemeron >> _reference [
	"What Python holds, or nil for one of Grail's own references."

	^ reference

]

{ #category : 'Grail-Weak-private' }
WeakReferenceEphemeron >> _setReference: aReference callback: aCallable for: aWeakReference [
	"aWeakReference is me as WeakReference knows me: aReference itself, or the
	reference inside the proxy aReference is."

	reference := aReference.
	callback := aCallable.
	weakReference := aWeakReference

]

{ #category : 'Grail-Weak-private' }
WeakReferenceEphemeron >> _setReferent: anObject holder: aHolder [

	referent := anObject.
	holder := aHolder.
	serial := self class _nextSerial.
	^self

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceEphemeron >> mourn [
	"Sent by the finalization process after GC fires this ephemeron, unless an
	 earlier one of its batch has already seen to it."

	holder == nil ifTrue: [^ self].
	self class _mournBatch: self

]

{ #category : 'Grail-Weak-accessing' }
WeakReferenceEphemeron >> referent [
	"Answer the weakly-held referent (nil once mourned)."

	^referent

]

{ #category : 'Grail-Weak-accessing' }
WeakReferenceEphemeron >> serial [

	^ serial

]
