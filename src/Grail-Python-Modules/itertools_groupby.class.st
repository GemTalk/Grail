"Python itertools.groupby (groupby_next).

currentKey and currentValue are the item read but not yet given out, both nil
when there is none; targetKey is the key of the group last answered, and
currentGrouper that group.  A group whose groupby has moved on answers nothing
more."
Class {
	#name : 'itertools_groupby',
	#superclass : 'itertools_iterator',
	#instVars : [
		'currentGrouper',
		'currentKey',
		'currentValue',
		'function',
		'source',
		'targetKey'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_groupby class >> ___construct___: positional kw: keywords [
	| arguments instance |
	arguments := TypeError ___argumentsOf___: positional keywords: keywords
		named: #('iterable' 'key') positionalOnly: 0 required: 1 for: 'groupby'.
	instance := self @env1:___new___.
	instance ___source___: (self ___iter___: (arguments at: 1)) function: (arguments at: 2).
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_groupby class >> ___docText___ [
	^ 'make an iterator that returns consecutive keys and groups from the iterable

  iterable
    Elements to divide into groups according to the key function.
  key
    A function for computing the group category for each element.
    If the key function is not specified or is None, the element itself
    is used for grouping.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_groupby >> ___advance___ [
	"Skips what is left of the last group.  An __eq__ may come back here and move
	the iterator on: both keys are read before it runs."

	| grouper |
	currentGrouper := nil.
	[currentKey == nil
		or: [targetKey ~~ nil and: [targetKey @env1:___pyRichEqBool___: currentKey]]]
			whileTrue: [self ___step___].
	targetKey := currentKey.
	grouper := itertools__grouper ___groupby___: self key: targetKey.
	currentGrouper := grouper.
	^ tuple with: currentKey with: grouper

]

{ #category : 'Grail-Accessing' }
itertools_groupby >> ___currentGrouper___: aGrouper [
	currentGrouper := aGrouper

]

{ #category : 'Grail-Iterator Protocol' }
itertools_groupby >> ___nextIn___: aGrouper key: aKey [
	"The next item of aGrouper, whose key is aKey (_grouper_next)."

	| item |
	currentGrouper == aGrouper ifFalse: [PythonLoopDrained ___signal___].
	currentValue == nil ifTrue: [self ___step___].
	(currentKey ~~ nil and: [aKey @env1:___pyRichEqBool___: currentKey]) ifFalse: [
		PythonLoopDrained ___signal___].
	item := currentValue.
	item == nil ifTrue: [PythonLoopDrained ___signal___].
	currentValue := nil.
	currentKey := nil.
	^ item

]

{ #category : 'Grail-Initialization' }
itertools_groupby >> ___source___: anIterator function: aFunctionOrNil [
	source := anIterator.
	aFunctionOrNil == None ifFalse: [function := aFunctionOrNil]

]

{ #category : 'Grail-Iterator Protocol' }
itertools_groupby >> ___step___ [
	"Reads one item and its key (groupby_step)."

	| item key |
	item := source ___nextOrDrained___.
	key := function == nil
		ifTrue: [item]
		ifFalse: [function @env1:value: { item } value: nil].
	currentValue := item.
	currentKey := key

]
