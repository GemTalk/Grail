"Python iterator base type.

An iterator is an object representing a stream of data. Repeated calls to the
iterator's __next__() method return successive items in the stream. When no
more data are available, a StopIteration exception is raised.

Iterators are required to have an __iter__() method that returns the iterator
object itself, so every iterator is also iterable.

This is the abstract base class for all Python iterators. Concrete iterator
types (list_iterator, tuple_iterator, etc.) inherit from this class.

"
Class {
	#name : 'iterator',
	#superclass : 'object',
	#category : 'Grail-Collections-Iterators'
}

{ #category : 'Grail-Iterator Protocol' }
iterator >> ___remaining___ [
	"A Python list of what this iterator has still to give, read from a copy of
	it so that this one stays where it is -- how CPython reduces a dict's and a
	set's iterator (dictiter_reduce, setiter_reduce).  The copy checks the
	collection as this one would, so a dict that has grown raises here too.

	In environment 0 for the reason Object >> ___nextOrDrained___ gives."

	| copy result |
	copy := self shallowCopy.
	result := list @env1:___new___.
	[[true] whileTrue: [result add: copy ___nextOrDrained___]]
		on: PythonLoopDrained do: [:ex | ex return: nil].
	^ result

]
