"Python itertools._grouper: one group of a groupby (_grouper_next)."
Class {
	#name : 'itertools__grouper',
	#superclass : 'itertools_iterator',
	#instVars : [
		'parent',
		'targetKey'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools__grouper class >> ___construct___: positional kw: keywords [
	| parent |
	self ___arguments___: positional kw: keywords atLeast: 2 atMost: 2.
	parent := positional at: 1.
	(parent isKindOf: itertools_groupby) ifFalse: [
		^ TypeError @env1:___signal___: '_grouper() argument 1 must be itertools.groupby, not '
			, (TypeError ___badArgumentNameOf___: parent)].
	^ self ___groupby___: parent key: (positional at: 2)

]

{ #category : 'Grail-Introspection' }
itertools__grouper class >> ___docText___ [
	^ None

]

{ #category : 'Grail-Instance Creation' }
itertools__grouper class >> ___groupby___: aGroupby key: anObject [
	| instance |
	instance := self new.
	instance ___parent___: aGroupby key: anObject.
	aGroupby ___currentGrouper___: instance.
	^ instance

]

{ #category : 'Grail-Iterator Protocol' }
itertools__grouper >> ___advance___ [
	^ parent ___nextIn___: self key: targetKey

]

{ #category : 'Grail-Initialization' }
itertools__grouper >> ___parent___: aGroupby key: anObject [
	parent := aGroupby.
	targetKey := anObject

]
