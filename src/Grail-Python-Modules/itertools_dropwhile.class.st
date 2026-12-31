"Python itertools.dropwhile (dropwhile_next)."
Class {
	#name : 'itertools_dropwhile',
	#superclass : 'itertools_iterator',
	#instVars : [
		'function',
		'source',
		'started'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_dropwhile class >> ___construct___: positional kw: keywords [
	| arguments instance |
	arguments := self ___arguments___: positional kw: keywords atLeast: 2 atMost: 2.
	instance := self @env1:___new___.
	instance ___function___: (arguments at: 1) source: (self ___iter___: (arguments at: 2)).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_dropwhile class >> ___docText___ [
	^ 'Drop items from the iterable while predicate(item) is true.

Afterwards, return every element until the iterable is exhausted.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_dropwhile >> ___advance___ [
	| item |
	[true] whileTrue: [
		item := source ___nextOrDrained___.
		started ifTrue: [^ item].
		(function @env1:value: { item } value: nil) @env1:___isTruthy___ ifFalse: [
			started := true.
			^ item]]

]

{ #category : 'Grail-Initialization' }
itertools_dropwhile >> ___function___: aFunction source: anIterator [
	function := aFunction.
	source := anIterator.
	started := false

]
