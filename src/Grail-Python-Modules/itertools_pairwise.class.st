"Python itertools.pairwise (pairwise_next).  old is the last item read, nil before
the first and after the end."
Class {
	#name : 'itertools_pairwise',
	#superclass : 'itertools_iterator',
	#instVars : [
		'old',
		'source'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_pairwise class >> ___construct___: positional kw: keywords [
	| arguments instance |
	arguments := self ___arguments___: positional kw: keywords atLeast: 1 atMost: 1.
	instance := self @env1:___new___.
	instance ___source___: (self ___iter___: (arguments at: 1)).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_pairwise class >> ___docText___ [
	^ 'Return an iterator of overlapping pairs taken from the input iterator.

    s -> (s0,s1), (s1,s2), (s2, s3), ...'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_pairwise >> ___advance___ [
	"The source may come back here and move the iterator on, so the pair is made
	of what this call read."

	| from first second |
	from := source.
	from == nil ifTrue: [PythonLoopDrained ___signal___].
	first := old.
	first == nil ifTrue: [
		first := [from ___nextOrDrained___] on: BaseException do: [:ex |
			source := nil.
			old := nil.
			ex pass].
		old := first.
		from := source.
		from == nil ifTrue: [
			old := nil.
			PythonLoopDrained ___signal___]].
	second := [from ___nextOrDrained___] on: BaseException do: [:ex |
		source := nil.
		old := nil.
		ex pass].
	old := second.
	^ tuple with: first with: second

]

{ #category : 'Grail-Initialization' }
itertools_pairwise >> ___source___: anIterator [
	source := anIterator

]
