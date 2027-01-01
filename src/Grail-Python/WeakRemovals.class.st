"
The entries of one weak container -- weakref's WeakSet, WeakValueDictionary or
WeakKeyDictionary -- whose object has died and which the container has still to
drop.  It is the callback of every reference the container makes.

CPython's callback removes the entry there and then.  In Grail a referent dies
at any message send, one in the middle of the container's own dict or set
included, and a removal there would change a table that is being changed.  So
the callback only notes the dead reference, and the container drops what is
noted when it is next used in a way that shows it, and at the next safe point
(FinalizerEphemeron class >> _runPending, which gc.collect() ends with).

The class is dbTransient: a commit stores an empty shell.  In a later session
every reference the container was committed with reads as dead, its callback
never to run, and the shell's nil ``session'' slot says so: ``take'' then
answers None, and the container looks through its entries once.
"
Class {
	#name : 'WeakRemovals',
	#superclass : 'Object',
	#instVars : [
		'container',
		'pending',
		'session'
	],
	#gs_options : [
		'dbTransient'
	],
	#category : 'Grail-Weak'
}

{ #category : 'Grail-Attribute Access' }
WeakRemovals class >> ___pythonValueAttrs___ [
	"``due'' is read, not called."

	^ #(#'due')

]

{ #category : 'Grail-Weak-constructors' }
WeakRemovals class >> on: aContainer [

	^ self new _setContainer: aContainer

]

{ #category : 'Grail-Weak-finalization' }
WeakRemovals >> _drain [
	"At a safe point: have the container drop what is noted, if it has not."

	(pending == nil or: [container == nil]) ifFalse: [container @env1:_commit_removals]

]

{ #category : 'Grail-Weak-private' }
WeakRemovals >> _setContainer: aContainer [

	container := aContainer.
	session := true

]

{ #category : 'Grail-Weak-finalization' }
WeakRemovals >> note: aReference [
	"aReference's object died.  A chain of pairs, stored without a message
	 send, so that a death noted while another is being noted loses neither."

	| isFirst |
	isFirst := pending == nil.
	pending := { aReference. pending }.
	isFirst ifTrue: [
		FinalizerEphemeron _queue add: { [:removals :unused | removals _drain]. self. nil }]

]
