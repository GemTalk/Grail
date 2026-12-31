"Python itertools.product (product_next)."
Class {
	#name : 'itertools_product',
	#superclass : 'itertools_iterator',
	#instVars : [
		'current',
		'indices',
		'pools',
		'stopped'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_product class >> ___construct___: positional kw: keywords [
	"repeat=0 reads none of the iterables."

	| repeat pools count instance |
	repeat := (TypeError ___argumentsOf___: #() keywords: keywords
		named: #('repeat') positionalOnly: 0 required: 0 for: 'product') at: 1.
	repeat := repeat == nil ifTrue: [1] ifFalse: [self ___ssize___: repeat].
	repeat < 0 ifTrue: [^ ValueError @env1:___signal___: 'repeat argument cannot be negative'].
	count := repeat = 0 ifTrue: [0] ifFalse: [positional size].
	count > (9223372036854775807 // 8 // (repeat max: 1)) ifTrue: [
		^ OverflowError @env1:___signal___: 'repeat argument too large'].
	pools := Array new: count * repeat.
	1 to: count do: [:i | pools at: i put: (self ___pool___: (positional at: i))].
	count + 1 to: pools size do: [:i | pools at: i put: (pools at: i - count)].
	instance := self @env1:___new___.
	instance ___pools___: pools.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_product class >> ___docText___ [
	^ 'Cartesian product of input iterables.  Equivalent to nested for-loops.

For example, product(A, B) returns the same as:  ((x,y) for x in A for y in B).
The leftmost iterators are in the outermost for-loop, so the output tuples
cycle in a manner similar to an odometer (with the rightmost element changing
on every iteration).

To compute the product of an iterable with itself, specify the number
of repetitions with the optional repeat keyword argument. For example,
product(A, repeat=4) means the same as product(A, A, A, A).

product(''ab'', range(3)) --> (''a'',0) (''a'',1) (''a'',2) (''b'',0) (''b'',1) (''b'',2)
product((0,1), (0,1), (0,1)) --> (0,0,0) (0,0,1) (0,1,0) (0,1,1) (1,0,0) ...'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_product >> ___advance___ [
	"An odometer: the last place moves on, and one that runs out starts again and
	hands over to the one before it."

	| i pool index |
	stopped ifTrue: [PythonLoopDrained ___signal___].
	current == nil ifTrue: [
		current := Array new: pools size.
		1 to: pools size do: [:k |
			(pools at: k) isEmpty ifTrue: [
				stopped := true.
				PythonLoopDrained ___signal___].
			current at: k put: ((pools at: k) at: 1)].
		^ self ___tupleOf___: current].
	i := pools size.
	[i >= 1] whileTrue: [
		pool := pools at: i.
		index := (indices at: i) + 1.
		index > pool size
			ifTrue: [
				indices at: i put: 1.
				current at: i put: (pool at: 1).
				i := i - 1]
			ifFalse: [
				indices at: i put: index.
				current at: i put: (pool at: index).
				^ self ___tupleOf___: current]].
	stopped := true.
	PythonLoopDrained ___signal___

]

{ #category : 'Grail-Initialization' }
itertools_product >> ___pools___: anArray [
	"indices are positions in the pools, from 1."

	pools := anArray.
	stopped := false.
	indices := Array new: pools size.
	1 to: pools size do: [:i | indices at: i put: 1]

]
