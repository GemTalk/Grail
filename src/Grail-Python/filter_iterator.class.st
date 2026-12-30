"Python filter type: the LAZY iterator returned by filter(func, iterable).

Pulls from the source iterator on demand, keeping items for which
func(item) is truthy (or the item itself is truthy when func is None).
Laziness matters: filter(pred, itertools.count()) over an infinite
source must not materialize (test_itertools OOM-killed the session
when filter was eager).

Instance variables:
  func   - the predicate (a callable, or None for truthiness)
  source - the underlying iterator (already __iter__-ed)

"
Class {
	#name : 'filter_iterator',
	#superclass : 'iterator',
	#instVars : [
		'func',
		'source'
	],
	#category : 'Grail-Collections-Iterators'
}

{ #category : 'Grail-Iterator Protocol' }
filter_iterator >> ___nextOrDrained___ [
	"See Object >> ___nextOrDrained___.  A StopIteration from the predicate ends
	the filter too, as it does in __next__.  A subclass may override __next__."

	self class == filter_iterator ifFalse: [^ super ___nextOrDrained___].
	[true] whileTrue: [
		| item keep |
		item := source ___nextOrDrained___.
		keep := [func == None
				ifTrue: [item @env1:___isTruthy___]
				ifFalse: [(func @env1:value: { item } value: nil) @env1:___isTruthy___]]
			on: StopIteration do: [:ex | PythonLoopDrained ___signal___].
		keep ifTrue: [^ item]]

]
