"Python itertools.count (count_next)."
Class {
	#name : 'itertools_count',
	#superclass : 'itertools_iterator',
	#instVars : [
		'current',
		'step'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_count class >> ___construct___: positional kw: keywords [
	"CPython counts in a C integer when both arguments are ints, step is 1 and
	start fits: the values are then plain ints, whatever int subclass start is."

	| arguments start step instance |
	arguments := TypeError ___argumentsOf___: positional keywords: keywords
		named: #('start' 'step') positionalOnly: 0 required: 0 for: 'count'.
	start := arguments at: 1.
	step := arguments at: 2.
	((start == nil or: [self ___isNumber___: start])
		and: [step == nil or: [self ___isNumber___: step]]) ifFalse: [
			^ TypeError @env1:___signal___: 'a number is required'].
	start == nil ifTrue: [start := 0].
	step == nil ifTrue: [step := 1].
	((self ___isInt___: start) and: [(self ___isInt___: step) and: [step @env1:___asIndex___ = 1]]) ifTrue: [
		| index |
		index := start @env1:___asIndex___.
		(index between: -9223372036854775808 and: 9223372036854775807) ifTrue: [
			start := index.
			step := 1]].
	instance := self @env1:___new___.
	instance ___current___: start step: step.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_count class >> ___docText___ [
	^ 'Return a count object whose .__next__() method returns consecutive values.

Equivalent to:
    def count(firstval=0, step=1):
        x = firstval
        while 1:
            yield x
            x += step'

]

{ #category : 'Grail-Arguments' }
itertools_count class >> ___isInt___: anObject [
	"PyLong_Check: an int, a bool or an int subclass."

	^ (anObject isKindOf: Integer)
		or: [builtins ___instance___ @env1:isinstance: anObject _: Integer]

]

{ #category : 'Grail-Arguments' }
itertools_count class >> ___isNumber___: anObject [
	"PyNumber_Check: an int, float or complex, or anything with an __index__, an
	__int__ or a __float__."

	^ (anObject isKindOf: Number)
		or: [(anObject isKindOf: Boolean)
		or: [(anObject isKindOf: complex)
		or: [(anObject @env1:___hasProtocol___: '__index__')
		or: [(anObject @env1:___hasProtocol___: '__float__')
		or: [anObject @env1:___hasProtocol___: '__int__']]]]]

]

{ #category : 'Grail-Iterator Protocol' }
itertools_count >> ___advance___ [
	| result |
	result := current.
	current := (result class == SmallInteger and: [step class == SmallInteger])
		ifTrue: [result + step]
		ifFalse: [result @env1:___binOpAdd___: step].
	^ result

]

{ #category : 'Grail-Initialization' }
itertools_count >> ___current___: aNumber step: anotherNumber [
	current := aNumber.
	step := anotherNumber

]

{ #category : 'Grail-Accessing' }
itertools_count >> ___currentValue___ [
	^ current

]

{ #category : 'Grail-Accessing' }
itertools_count >> ___stepOrNil___ [
	"The step for repr(), which leaves out an int 1."

	^ ((itertools_count ___isInt___: step) and: [step @env1:___asIndex___ = 1])
		ifTrue: [nil]
		ifFalse: [step]

]
