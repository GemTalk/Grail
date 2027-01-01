Class {
	#name : 'WeakReferenceHolder',
	#superclass : 'Object',
	#instVars : [
		'ephemeron',
		'callback',
		'dead'
	],
	#gs_options : [
		'dbTransient'
	],
	#category : 'Grail-Weak'
}

{ #category : 'Grail-Weak-private' }
WeakReferenceHolder >> _ephemeron [
	"nil once the referent died, or in a later session."

	^ ephemeron

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceHolder >> _ephemeronFired [
	"The referent died (WeakReferenceEphemeron >> _die).  The callback runs
	 later, once every reference of the batch is dead, and so observes
	 #value == nil (Python's 'referent is None inside the callback')."

	dead := true.
	ephemeron := nil

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceHolder >> _hasCallback [

	^ callback ~~ nil

]

{ #category : 'Grail-Weak-finalization' }
WeakReferenceHolder >> _runCallback [
	"Run the callback, once, and release it."

	| block |
	block := callback.
	callback := nil.
	block == nil ifFalse: [block value: self]

]

{ #category : 'Grail-Weak-private' }
WeakReferenceHolder >> _setEphemeron: anEphemeron callback: aBlock [
	"Initialise an unfired holder. The caller wires #beEphemeron: true on
	 the inner ephemeron separately so it can fall back gracefully when the
	 referent is ineligible (immediate / committed)."

	ephemeron := anEphemeron.
	callback := aBlock.
	dead := false.
	^self

]

{ #category : 'Grail-Weak-testing' }
WeakReferenceHolder >> isAlive [
	dead == true ifTrue: [^false].
	ephemeron ifNil: [^false].
	^ephemeron referent ~~ nil

]

{ #category : 'Grail-Weak-testing' }
WeakReferenceHolder >> isDead [
	^self isAlive not

]

{ #category : 'Grail-Weak-accessing' }
WeakReferenceHolder >> value [
	"Answer the referent if still alive, or nil if reclaimed or post-commit.
	 nil-tolerant: after commit + read-back, `dead` is nil rather than
	 false; treating nil-dead-with-nil-ephemeron as dead handles that path."

	dead == true ifTrue: [^nil].
	ephemeron ifNil: [^nil].
	^ephemeron referent

]
