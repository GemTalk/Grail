"Python itertools._tee: one of the iterators tee() answers (tee_next).

data is the itertools__tee_dataobject the iterator stands in, and index how many
of its items it has given out.  Iterators of one tee share the chain of them, and
what every one of them has passed is garbage."
Class {
	#name : 'itertools__tee',
	#superclass : 'itertools_iterator',
	#instVars : [
		'data',
		'index'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools__tee class >> ___construct___: positional kw: keywords [
	| arguments instance |
	arguments := self ___arguments___: positional kw: keywords atLeast: 1 atMost: 1.
	instance := self ___iter___: (arguments at: 1).
	^ self ___on: instance

]

{ #category : 'Grail-Introspection' }
itertools__tee class >> ___docText___ [
	^ 'Iterator wrapped to make it copyable.'

]

{ #category : 'Grail-Instance Creation' }
itertools__tee class >> ___on: anIterator [
	"An iterator over anIterator, or a copy of it when it is one of these
	(tee_fromiterable)."

	| instance |
	anIterator class == self ifTrue: [^ anIterator ___copy___].
	instance := self new.
	instance ___data___: (itertools__tee_dataobject ___on: anIterator) index: 0.
	^ instance

]

{ #category : 'Grail-Iterator Protocol' }
itertools__tee >> ___advance___ [
	| item |
	index >= itertools__tee_dataobject ___capacity___ ifTrue: [
		data := data ___link___.
		index := 0].
	item := data ___itemAt___: index.
	index := index + 1.
	^ item

]

{ #category : 'Grail-Copying' }
itertools__tee >> ___copy___ [
	| copy |
	copy := self class new.
	copy ___data___: data index: index.
	^ copy

]

{ #category : 'Grail-Initialization' }
itertools__tee >> ___data___: aDataObject index: anInteger [
	data := aDataObject.
	index := anInteger

]
