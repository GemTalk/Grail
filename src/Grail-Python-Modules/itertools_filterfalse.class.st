"Python itertools.filterfalse (filterfalse_next)."
Class {
	#name : 'itertools_filterfalse',
	#superclass : 'itertools_iterator',
	#instVars : [
		'function',
		'source'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_filterfalse class >> ___construct___: positional kw: keywords [
	| arguments instance |
	arguments := self ___arguments___: positional kw: keywords atLeast: 2 atMost: 2.
	instance := self @env1:___new___.
	instance ___function___: (arguments at: 1) source: (self ___iter___: (arguments at: 2)).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_filterfalse class >> ___docText___ [
	^ 'Return those items of iterable for which function(item) is false.

If function is None, return the items that are false.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_filterfalse >> ___advance___ [
	"None, and bool too, ask each item itself."

	| item |
	[true] whileTrue: [
		item := source ___nextOrDrained___.
		((function == None or: [function == Boolean])
			ifTrue: [item @env1:___isTruthy___]
			ifFalse: [(function @env1:value: { item } value: nil) @env1:___isTruthy___])
				ifFalse: [^ item]]

]

{ #category : 'Grail-Initialization' }
itertools_filterfalse >> ___function___: aFunction source: anIterator [
	function := aFunction.
	source := anIterator

]
