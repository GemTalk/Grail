"A dictionary keyed by functions -- the ExecBlocks nested defs and lambdas
compile to -- that does not keep a function alive.

A block has no instance variables, so what Python stores on a function
(ExecBlockAttrs) is kept beside it, in session tables keyed by the block.  Held
strongly, a function with one attribute lived until the session ended, with
everything the attribute and the closure reach: each functools.wraps wrapper
made in a function that runs often, and a NamedTemporaryFile whose write() had
been called, which was then never closed or removed (#3614).

So a function's entry is a GrailMethodTableEntry ephemeron, whichever class owns
its method: it lasts as long as the function does, even when a value stored on
the function leads back to it.

A COMMITTED function is held strongly, as before.  It is a deployed module's,
its entry is a copy of what the module's committed record holds
(ExecBlockAttrs class >> ___mergeCommittedSlots___), and the repository keeps it
whatever the session does.  A function keeps the half it was first filed in, so
one committed later in the session is still found.
"
Class {
	#name : 'GrailFunctionTable',
	#superclass : 'GrailMethodTable',
	#category : 'Grail-Weak'
}

{ #category : 'Grail-Weak-accessing' }
GrailFunctionTable >> at: aFunction ifAbsent: aBlock [
	"The session's own functions first: nearly every read is of one, and a
	 function is in one half only, so this needs no isOwned: test."

	| entry |
	entry := unowned at: aFunction asOop otherwise: nil.
	(entry ~~ nil and: [entry key == aFunction]) ifTrue: [^ entry value].
	^ owned at: aFunction ifAbsent: aBlock

]

{ #category : 'Grail-Weak-private' }
GrailFunctionTable >> isOwned: aFunction [
	"Is aFunction held strongly here?"

	| entry |
	(owned includesKey: aFunction) ifTrue: [^ true].
	entry := unowned at: aFunction asOop otherwise: nil.
	(entry ~~ nil and: [entry key == aFunction]) ifTrue: [^ false].
	^ aFunction isCommitted

]
