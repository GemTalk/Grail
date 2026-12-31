"Python itertools.compress: the data whose selector is true (compress_next)."
Class {
	#name : 'itertools_compress',
	#superclass : 'itertools_iterator',
	#instVars : [
		'data',
		'selectors'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_compress class >> ___construct___: positional kw: keywords [
	| arguments data instance |
	arguments := TypeError ___argumentsOf___: positional keywords: keywords
		named: #('data' 'selectors') positionalOnly: 0 required: 2 for: 'compress'.
	data := self ___iter___: (arguments at: 1).
	instance := self @env1:___new___.
	instance ___data___: data selectors: (self ___iter___: (arguments at: 2)).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_compress class >> ___docText___ [
	^ 'Return data elements corresponding to true selector elements.

Forms a shorter iterator from selected data elements using the selectors
to choose the data elements.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_compress >> ___advance___ [
	| datum |
	[true] whileTrue: [
		datum := data ___nextOrDrained___.
		selectors ___nextOrDrained___ @env1:___isTruthy___ ifTrue: [^ datum]]

]

{ #category : 'Grail-Initialization' }
itertools_compress >> ___data___: anIterator selectors: anotherIterator [
	data := anIterator.
	selectors := anotherIterator

]
