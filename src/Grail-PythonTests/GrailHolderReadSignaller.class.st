"
A class whose attribute holder cannot be read: asking for it runs the block that
``signalling:'' was given.  It counts as a class written in Python, which has such
a holder, so builtins>>repr: looks there for a __repr__.
"
Class {
	#name : 'GrailHolderReadSignaller',
	#superclass : 'Object',
	#classInstVars : [
		'signal'
	],
	#category : 'Grail-Test-Support'
}

{ #category : 'Grail-Test-Support' }
GrailHolderReadSignaller class >> signalling: aBlock [
	signal := aBlock.
	^ self new

]
