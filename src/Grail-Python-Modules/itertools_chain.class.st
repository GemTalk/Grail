"Python itertools.chain: the items of each iterable in turn (chain_next).

source answers the iterables, and is nil once they are used up; active is the
iterator of the current one."
Class {
	#name : 'itertools_chain',
	#superclass : 'itertools_iterator',
	#instVars : [
		'active',
		'source'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_chain class >> ___construct___: positional kw: keywords [
	self @env1:___grailInheritsPythonInit___ ifFalse: [
		TypeError ___refuseKeywordsIn___: keywords for: 'chain'].
	^ self ___on: (tuple withAll: positional) @env1:__iter__

]

{ #category : 'Grail-Introspection' }
itertools_chain class >> ___docText___ [
	^ 'Return a chain object whose .__next__() method returns elements from the
first iterable until it is exhausted, then elements from the next
iterable, until all of the iterables are exhausted.'

]

{ #category : 'Grail-Instance Creation' }
itertools_chain class >> ___on: anIteratorOfIterables [
	| instance |
	instance := self @env1:___new___.
	instance ___source___: anIteratorOfIterables.
	^ instance

]

{ #category : 'Grail-Iterator Protocol' }
itertools_chain >> ___advance___ [
	| item ended |
	[source == nil] whileFalse: [
		active == nil ifTrue: [
			active := [itertools_iterator ___iter___: source ___nextOrDrained___]
				on: BaseException do: [:ex |
					source := nil.
					ex pass]].
		ended := false.
		item := [active ___nextOrDrained___] on: PythonLoopDrained do: [:ex |
			ended := true.
			nil].
		ended ifFalse: [^ item].
		active := nil].
	PythonLoopDrained ___signal___

]

{ #category : 'Grail-Initialization' }
itertools_chain >> ___source___: anIterator [
	source := anIterator

]
