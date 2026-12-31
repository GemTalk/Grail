"Python itertools.cycle (cycle_next).  index is nil until the source ends, and
then the place in saved of the next item."
Class {
	#name : 'itertools_cycle',
	#superclass : 'itertools_iterator',
	#instVars : [
		'index',
		'saved',
		'source'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_cycle class >> ___construct___: positional kw: keywords [
	| arguments instance |
	arguments := self ___arguments___: positional kw: keywords atLeast: 1 atMost: 1.
	instance := self @env1:___new___.
	instance ___source___: (self ___iter___: (arguments at: 1)).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_cycle class >> ___docText___ [
	^ 'Return elements from the iterable until it is exhausted. Then repeat the sequence indefinitely.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_cycle >> ___advance___ [
	| item ended |
	index == nil ifTrue: [
		ended := false.
		item := [source ___nextOrDrained___] on: PythonLoopDrained do: [:ex |
			ended := true.
			nil].
		ended ifFalse: [^ saved addLast: item].
		index := 1.
		source := nil].
	saved isEmpty ifTrue: [PythonLoopDrained ___signal___].
	item := saved at: index.
	index := index >= saved size ifTrue: [1] ifFalse: [index + 1].
	^ item

]

{ #category : 'Grail-Initialization' }
itertools_cycle >> ___source___: anIterator [
	source := anIterator.
	saved := OrderedCollection new

]
