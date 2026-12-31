"Python itertools.combinations_with_replacement (cwr_next)."
Class {
	#name : 'itertools_combinations_with_replacement',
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
itertools_combinations_with_replacement class >> ___construct___: positional kw: keywords [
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
itertools_combinations_with_replacement class >> ___docText___ [
	^ 'Return successive r-length combinations of elements in the iterable allowing individual elements to have successive repeats.

combinations_with_replacement(''ABC'', 2) --> (''A'',''A''), (''A'',''B''), (''A'',''C''), (''B'',''B''), (''B'',''C''), (''C'',''C'')'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_combinations_with_replacement >> ___advance___ [
	"The rightmost index not yet at the last item moves on, and those after it
	take its value."

	| i index |
	stopped ifTrue: [PythonLoopDrained ___signal___].
	current == nil ifTrue: [
		current := Array new: length.
		1 to: length do: [:k | current at: k put: (pool at: (indices at: k))].
		^ self ___tupleOf___: current].
	i := length.
	[i >= 1 and: [(indices at: i) = pool size]] whileTrue: [i := i - 1].
	i < 1 ifTrue: [
		stopped := true.
		PythonLoopDrained ___signal___].
	index := (indices at: i) + 1.
	i to: length do: [:k |
		indices at: k put: index.
		current at: k put: (pool at: index)].
	^ self ___tupleOf___: current

]

{ #category : 'Grail-Initialization' }
itertools_combinations_with_replacement >> ___pool___: aTuple length: anInteger [
	"indices are positions in the pool, from 1.  A length no combination has is
	never allocated for."

	pool := aTuple.
	length := anInteger.
	stopped := pool isEmpty and: [length > 0].
	stopped ifTrue: [^ self].
	indices := Array new: length.
	1 to: length do: [:i | indices at: i put: 1]

]
