"Python itertools.repeat (repeat_next).  count is how many are left, nil for ever."
Class {
	#name : 'itertools_repeat',
	#superclass : 'itertools_iterator',
	#instVars : [
		'count',
		'element'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_repeat class >> ___construct___: positional kw: keywords [
	| arguments count instance |
	arguments := TypeError ___argumentsOf___: positional keywords: keywords
		named: #('object' 'times') positionalOnly: 0 required: 1 for: 'repeat'.
	count := arguments at: 2.
	count == nil ifFalse: [count := (self ___ssize___: count) max: 0].
	instance := self @env1:___new___.
	instance ___element___: (arguments at: 1) count: count.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_repeat class >> ___docText___ [
	^ 'repeat(object [,times]) -> create an iterator which returns the object
for the specified number of times.  If not specified, returns the object
endlessly.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_repeat >> ___advance___ [
	count == nil ifFalse: [
		count = 0 ifTrue: [PythonLoopDrained ___signal___].
		count := count - 1].
	^ element

]

{ #category : 'Grail-Accessing' }
itertools_repeat >> ___countOrNil___ [
	^ count

]

{ #category : 'Grail-Accessing' }
itertools_repeat >> ___element___ [
	^ element

]

{ #category : 'Grail-Initialization' }
itertools_repeat >> ___element___: anObject count: anIntegerOrNil [
	element := anObject.
	count := anIntegerOrNil

]
