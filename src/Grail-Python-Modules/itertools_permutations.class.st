"Python itertools.permutations (permutations_next)."
Class {
	#name : 'itertools_permutations',
	#superclass : 'itertools_iterator',
	#instVars : [
		'current',
		'cycles',
		'indices',
		'length',
		'pool',
		'stopped'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_permutations class >> ___construct___: positional kw: keywords [
	| arguments pool length instance |
	arguments := TypeError ___argumentsOf___: positional keywords: keywords
		named: #('iterable' 'r') positionalOnly: 0 required: 1 for: 'permutations'.
	pool := self ___pool___: (arguments at: 1).
	length := arguments at: 2.
	(length == nil or: [length == None])
		ifTrue: [length := pool size]
		ifFalse: [
			(itertools_count ___isInt___: length) ifFalse: [
				^ TypeError @env1:___signal___: 'Expected int as r'].
			length := self ___ssize___: length].
	length < 0 ifTrue: [^ ValueError @env1:___signal___: 'r must be non-negative'].
	instance := self @env1:___new___.
	instance ___pool___: pool length: length.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_permutations class >> ___docText___ [
	^ 'Return successive r-length permutations of elements in the iterable.

permutations(range(3), 2) --> (0,1), (0,2), (1,0), (1,2), (2,0), (2,1)'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_permutations >> ___advance___ [
	"The rightmost cycle counts down, and one that reaches zero starts again,
	turns the indices from its place on, and hands over to the one before it."

	| i n index j |
	stopped ifTrue: [PythonLoopDrained ___signal___].
	current == nil ifTrue: [
		current := Array new: length.
		1 to: length do: [:k | current at: k put: (pool at: (indices at: k))].
		^ self ___tupleOf___: current].
	n := pool size.
	i := length.
	[i >= 1] whileTrue: [
		j := (cycles at: i) - 1.
		cycles at: i put: j.
		index := indices at: i.
		j = 0
			ifTrue: [
				i to: n - 1 do: [:k | indices at: k put: (indices at: k + 1)].
				indices at: n put: index.
				cycles at: i put: n - i + 1.
				i := i - 1]
			ifFalse: [
				indices at: i put: (indices at: n - j + 1).
				indices at: n - j + 1 put: index.
				i to: length do: [:k | current at: k put: (pool at: (indices at: k))].
				^ self ___tupleOf___: current]].
	stopped := true.
	PythonLoopDrained ___signal___

]

{ #category : 'Grail-Initialization' }
itertools_permutations >> ___pool___: aTuple length: anInteger [
	"indices are positions in the pool, from 1.  A length no permutation has is
	never allocated for."

	| n |
	pool := aTuple.
	length := anInteger.
	n := pool size.
	stopped := length > n.
	stopped ifTrue: [^ self].
	indices := Array new: n.
	1 to: n do: [:i | indices at: i put: i].
	cycles := Array new: length.
	1 to: length do: [:i | cycles at: i put: n - i + 1]

]
