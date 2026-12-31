"Python itertools.accumulate: running totals (accumulate_next)."
Class {
	#name : 'itertools_accumulate',
	#superclass : 'itertools_iterator',
	#instVars : [
		'binop',
		'initial',
		'source',
		'total'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_accumulate class >> ___construct___: positional kw: keywords [
	"initial is keyword-only, which TypeError's reader of a signature does not
	know: a third positional argument is refused before it."

	| arguments instance |
	(positional size = 3 and: [keywords isNil or: [keywords isEmpty]]) ifTrue: [
		^ TypeError @env1:___signal___: 'accumulate() takes at most 2 positional arguments (3 given)'].
	arguments := TypeError ___argumentsOf___: positional keywords: keywords
		named: #('iterable' 'func' 'initial') positionalOnly: 0 required: 1 for: 'accumulate'.
	instance := self @env1:___new___.
	instance ___source___: (self ___iter___: (arguments at: 1))
		binop: (arguments at: 2)
		initial: (arguments at: 3).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_accumulate class >> ___docText___ [
	^ 'Return series of accumulated sums (or other binary function results).'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_accumulate >> ___advance___ [
	| value |
	initial == nil ifFalse: [
		total := initial.
		initial := nil.
		^ total].
	value := source ___nextOrDrained___.
	total == nil ifTrue: [^ total := value].
	binop == nil ifFalse: [
		^ total := binop @env1:value: { total. value } value: nil].
	(total class == SmallInteger and: [value class == SmallInteger]) ifTrue: [
		^ total := total + value].
	^ total := total @env1:___binOpAdd___: value

]

{ #category : 'Grail-Initialization' }
itertools_accumulate >> ___source___: anIterator binop: aFunction initial: anObject [
	"None for either is the argument left out."

	source := anIterator.
	aFunction == None ifFalse: [binop := aFunction].
	anObject == None ifFalse: [initial := anObject]

]
