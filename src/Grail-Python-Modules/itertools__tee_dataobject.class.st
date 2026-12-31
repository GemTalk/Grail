"Python itertools._tee_dataobject: some of the items a tee has read, and the link
to the next of these (teedataobject_getitem, teedataobject_jumplink).  It is no
iterator."
Class {
	#name : 'itertools__tee_dataobject',
	#superclass : 'object',
	#instVars : [
		'items',
		'link',
		'reading',
		'source'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Accessing' }
itertools__tee_dataobject class >> ___capacity___ [
	"LINKCELLS."

	^ 57

]

{ #category : 'Grail-Instance Creation' }
itertools__tee_dataobject class >> ___construct___: positional kw: keywords [
	"_tee_dataobject(iterable, values, next), which pickle used to call."

	| values next instance |
	TypeError ___refuseKeywordsIn___: keywords for: 'teedataobject'.
	positional size = 3 ifFalse: [
		^ TypeError @env1:___signal___: 'teedataobject expected 3 arguments, got '
			, positional size printString].
	values := positional at: 2.
	(values isKindOf: OrderedCollection) ifFalse: [
		^ TypeError @env1:___signal___: 'teedataobject() argument 2 must be list, not '
			, (TypeError ___badArgumentNameOf___: values)].
	next := positional at: 3.
	(values size > self ___capacity___
		or: [next ~~ None
			and: [values size < self ___capacity___ or: [next class ~~ self]]]) ifTrue: [
				^ ValueError @env1:___signal___: 'Invalid arguments'].
	instance := self ___on: (positional at: 1).
	instance ___items___: values link: next.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools__tee_dataobject class >> ___docText___ [
	^ 'teedataobject(iterable, values, next, /)
--

Data container common to multiple tee objects.'

]

{ #category : 'Grail-Instance Creation' }
itertools__tee_dataobject class >> ___on: anIterator [
	| instance |
	instance := self new.
	instance ___source___: anIterator.
	^ instance

]

{ #category : 'Grail-Accessing' }
itertools__tee_dataobject >> ___itemAt___: anInteger [
	"The item after the first anInteger, read from the source when no iterator
	has asked for it before."

	| item |
	anInteger < items size ifTrue: [^ items at: anInteger + 1].
	reading ifTrue: [
		^ RuntimeError @env1:___signal___: 'cannot re-enter the tee iterator'].
	reading := true.
	item := [source ___nextOrDrained___] on: BaseException do: [:ex |
		reading := false.
		ex pass].
	reading := false.
	^ items addLast: item

]

{ #category : 'Grail-Initialization' }
itertools__tee_dataobject >> ___items___: aCollection link: aDataObjectOrNone [
	items addAll: aCollection.
	aDataObjectOrNone == None ifFalse: [link := aDataObjectOrNone]

]

{ #category : 'Grail-Accessing' }
itertools__tee_dataobject >> ___link___ [
	link == nil ifTrue: [link := self class ___on: source].
	^ link

]

{ #category : 'Grail-Initialization' }
itertools__tee_dataobject >> ___source___: anIterator [
	source := anIterator.
	reading := false.
	items := OrderedCollection new

]
