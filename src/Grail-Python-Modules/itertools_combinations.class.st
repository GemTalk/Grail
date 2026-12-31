"Python itertools.combinations (combinations_next)."
Class {
	#name : 'itertools_combinations',
	#superclass : 'itertools_iterator',
	#instVars : [
		'current',
		'indices',
		'length',
		'pool',
		'stopped'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_combinations class >> ___construct___: positional kw: keywords [
	"r is converted before the iterable is read, and its range checked after."

	| arguments length pool instance |
	arguments := TypeError ___argumentsOf___: positional keywords: keywords
		named: #('iterable' 'r') positionalOnly: 0 required: 2 for: self ___baseName___.
	length := self ___ssize___: (arguments at: 2).
	pool := self ___pool___: (arguments at: 1).
	length < 0 ifTrue: [^ ValueError @env1:___signal___: 'r must be non-negative'].
	instance := self @env1:___new___.
	instance ___pool___: pool length: length.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_combinations class >> ___docText___ [
	^ 'Return successive r-length combinations of elements in the iterable.

combinations(range(4), 3) --> (0,1,2), (0,1,3), (0,2,3), (1,2,3)'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_combinations >> ___advance___ [
	"The rightmost index not yet at its last place moves on, and those after it
	follow it."

	| i spare |
	stopped ifTrue: [PythonLoopDrained ___signal___].
	current == nil ifTrue: [
		current := Array new: length.
		1 to: length do: [:k | current at: k put: (pool at: (indices at: k))].
		^ self ___tupleOf___: current].
	spare := pool size - length.
	i := length.
	[i >= 1 and: [(indices at: i) = (i + spare)]] whileTrue: [i := i - 1].
	i < 1 ifTrue: [
		stopped := true.
		PythonLoopDrained ___signal___].
	indices at: i put: (indices at: i) + 1.
	i + 1 to: length do: [:j | indices at: j put: (indices at: j - 1) + 1].
	i to: length do: [:k | current at: k put: (pool at: (indices at: k))].
	^ self ___tupleOf___: current

]

{ #category : 'Grail-Initialization' }
itertools_combinations >> ___pool___: aTuple length: anInteger [
	"indices are positions in the pool, from 1.  A length no combination has is
	never allocated for."

	pool := aTuple.
	length := anInteger.
	stopped := length > pool size.
	stopped ifTrue: [^ self].
	indices := Array new: length.
	1 to: length do: [:i | indices at: i put: i]

]
