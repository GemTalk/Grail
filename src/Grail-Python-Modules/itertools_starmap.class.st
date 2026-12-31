"Python itertools.starmap (starmap_next)."
Class {
	#name : 'itertools_starmap',
	#superclass : 'itertools_iterator',
	#instVars : [
		'function',
		'source'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_starmap class >> ___construct___: positional kw: keywords [
	| arguments instance |
	arguments := self ___arguments___: positional kw: keywords atLeast: 2 atMost: 2.
	instance := self @env1:___new___.
	instance ___function___: (arguments at: 1) source: (self ___iter___: (arguments at: 2)).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_starmap class >> ___docText___ [
	^ 'Return an iterator whose values are returned from the function evaluated with an argument tuple taken from the given sequence.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_starmap >> ___advance___ [
	| arguments |
	arguments := source ___nextOrDrained___.
	arguments class == tuple ifFalse: [
		arguments := itertools_iterator ___pool___: arguments].
	^ function @env1:value: (Array withAll: arguments) value: nil

]

{ #category : 'Grail-Initialization' }
itertools_starmap >> ___function___: aFunction source: anIterator [
	function := aFunction.
	source := anIterator

]
