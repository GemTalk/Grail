"The session's shared weak references: for each object, the weak reference
without a callback that every weakref.ref(object) answers while it lives --
CPython's ``basic ref'', which heads the object's list of weak references
and is what object.__weakref__ reads (Objects/weakrefobject.c:330-354,
try_reuse_basic_ref; :376-399, insert_weakref).

Keyed by the referent's oop, not by the referent, so the table holds no
referent alive; a reused oop is told apart by the reference's own value.
The session has a second table, ``proxies'', of the weakref.proxy without a
callback of each object, which CPython shares the same way.

The table holds each reference's HOLDER, and answers the reference the holder
knows.  The holder is dbTransient: once a reference has been committed and only
the repository refers to it, a collection drops a holder that nothing in memory
holds, and the next read brings it back empty, which says ``dead'' of an object
that is there (#3929).

A reference whose referent died stays until the next sweep, which runs once
the table has doubled since the last one.
"
Class {
	#name : 'SharedWeakReferences',
	#superclass : 'Object',
	#instVars : [
		'references',
		'sweepSize'
	],
	#category : 'Grail-Weak'
}

{ #category : 'Grail-Weak-accessing' }
SharedWeakReferences class >> current [
	"The session's: a weak reference is session state (its holder is
	 dbTransient)."

	^ SessionTemps current at: #'GrailSharedWeakReferences' ifAbsent: [
		SessionTemps current at: #'GrailSharedWeakReferences' put: self empty]

]

{ #category : 'Grail-Weak-constructors' }
SharedWeakReferences class >> empty [

	^ self new initializeSweepSize: self initialSweepSize

]

{ #category : 'Grail-Weak-private' }
SharedWeakReferences class >> initialSweepSize [

	^ 64

]

{ #category : 'Grail-Weak-accessing' }
SharedWeakReferences class >> proxies [
	"The session's references inside shared proxies."

	^ SessionTemps current at: #'GrailSharedWeakProxies' ifAbsent: [
		SessionTemps current at: #'GrailSharedWeakProxies' put: self empty]

]

{ #category : 'Grail-Weak-private' }
SharedWeakReferences >> add: aWeakReference on: anObject [

	references size >= sweepSize ifTrue: [self forgetDead].
	references at: (self keyFor: anObject) put: aWeakReference _holder.
	^ aWeakReference

]

{ #category : 'Grail-Weak-private' }
SharedWeakReferences >> forget: anObject [
	"Drop anObject's entry, so that only what the program holds keeps its
	 reference alive (WeakReference class >> ___referencesTo___:)."

	references removeKey: (self keyFor: anObject) ifAbsent: [nil]

]

{ #category : 'Grail-Weak-private' }
SharedWeakReferences >> forgetDead [

	| deadKeys |

	deadKeys := references keys select: [:key | (references at: key) isDead].
	deadKeys do: [:key | references removeKey: key].
	sweepSize := references size * 2 max: self class initialSweepSize

]

{ #category : 'Grail-Weak-private' }
SharedWeakReferences >> initializeSweepSize: aSize [

	references := IdentityKeyValueDictionary new.
	sweepSize := aSize

]

{ #category : 'Grail-Weak-private' }
SharedWeakReferences >> keyFor: anObject [

	^ anObject asOop

]

{ #category : 'Grail-Weak-accessing' }
SharedWeakReferences >> referenceTo: anObject ifNone: aBlock [

	"No non-local return: one taken with a stack overflow pending has the VM
	 report the overflow twice, and the second escapes the except clause
	 (#2480)."

	| holder |

	holder := references at: (self keyFor: anObject) otherwise: nil.
	^ (holder ~~ nil and: [holder value == anObject])
		ifTrue: [holder _ephemeron _holderReference]
		ifFalse: [aBlock value]

]

{ #category : 'Grail-Weak-accessing' }
SharedWeakReferences >> referenceTo: anObject ifNonePut: aBlock [

	^ self referenceTo: anObject ifNone: [self add: aBlock value on: anObject]

]
