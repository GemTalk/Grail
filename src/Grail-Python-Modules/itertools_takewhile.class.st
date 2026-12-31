"Python itertools.takewhile (takewhile_next)."
Class {
	#name : 'itertools_takewhile',
	#superclass : 'itertools_iterator',
	#instVars : [
		'function',
		'source',
		'stopped'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_takewhile class >> ___construct___: positional kw: keywords [
	| arguments instance |
	arguments := self ___arguments___: positional kw: keywords atLeast: 2 atMost: 2.
	instance := self @env1:___new___.
	instance ___function___: (arguments at: 1) source: (self ___iter___: (arguments at: 2)).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_takewhile class >> ___docText___ [
	^ 'Return successive entries from an iterable as long as the predicate evaluates to true for each entry.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_takewhile >> ___advance___ [
	| item |
	stopped ifTrue: [PythonLoopDrained ___signal___].
	item := source ___nextOrDrained___.
	(function @env1:value: { item } value: nil) @env1:___isTruthy___ ifTrue: [^ item].
	stopped := true.
	PythonLoopDrained ___signal___

]

{ #category : 'Grail-Initialization' }
itertools_takewhile >> ___function___: aFunction source: anIterator [
	function := aFunction.
	source := anIterator.
	stopped := false

]
