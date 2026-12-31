"Python itertools.zip_longest (zip_longest_next).  iterators holds nil in the place
of one that has ended, and active counts the others."
Class {
	#name : 'itertools_zip_longest',
	#superclass : 'itertools_iterator',
	#instVars : [
		'active',
		'fillvalue',
		'iterators'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_zip_longest class >> ___construct___: positional kw: keywords [
	| fillvalue iterators instance |
	fillvalue := None.
	(keywords isNil or: [keywords isEmpty]) ifFalse: [
		(keywords size = 1 and: [keywords includesKey: 'fillvalue']) ifFalse: [
			^ TypeError @env1:___signal___: 'zip_longest() got an unexpected keyword argument'].
		fillvalue := keywords at: 'fillvalue'].
	iterators := Array new: positional size.
	1 to: positional size do: [:i | iterators at: i put: (self ___iter___: (positional at: i))].
	instance := self @env1:___new___.
	instance ___iterators___: iterators fillvalue: fillvalue.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_zip_longest class >> ___docText___ [
	^ 'Return a zip_longest object whose .__next__() method returns a tuple where
the i-th element comes from the i-th iterable argument.  The .__next__()
method continues until the longest iterable in the argument sequence
is exhausted and then it raises StopIteration.  When the shorter iterables
are exhausted, the fillvalue is substituted in their place.  The fillvalue
defaults to None or can be specified by a keyword argument.
'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_zip_longest >> ___advance___ [
	"An iterator that raises ends the whole for good."

	| result |
	active = 0 ifTrue: [PythonLoopDrained ___signal___].
	result := tuple new: iterators size.
	1 to: iterators size do: [:i | | from item ended |
		from := iterators at: i.
		from == nil
			ifTrue: [item := fillvalue]
			ifFalse: [
				ended := false.
				item := [from ___nextOrDrained___] on: BaseException do: [:ex |
					ex class == PythonLoopDrained ifFalse: [
						active := 0.
						ex pass].
					ended := true.
					nil].
				ended ifTrue: [
					active := active - 1.
					active <= 0 ifTrue: [
						active := 0.
						PythonLoopDrained ___signal___].
					iterators at: i put: nil.
					item := fillvalue]].
		result at: i put: item].
	^ result immediateInvariant

]

{ #category : 'Grail-Initialization' }
itertools_zip_longest >> ___iterators___: anArray fillvalue: anObject [
	iterators := anArray.
	active := anArray size.
	fillvalue := anObject

]
