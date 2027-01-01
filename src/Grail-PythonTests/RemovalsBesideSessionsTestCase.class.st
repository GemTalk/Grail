"An install forgets a class that the new source no longer defines, if nothing is
stored against it.  The set of deployed classes is an RcIdentityBag, and it kept
a removed class while the session id that had added it was logged in, so the
install took the class for one in use (importlib class >>
___grailApplyRemovalsOf___:in:)."
Class {
	#name : 'RemovalsBesideSessionsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
RemovalsBesideSessionsTestCase >> ___bagWith___: objects addedBy: aSessionId [
	"An RcIdentityBag holding objects as session aSessionId would have added them."

	| bag components index |
	bag := RcIdentityBag new: (aSessionId max: System session) * 2 + 2.
	index := bag _idxForSessionId: aSessionId.
	components := bag instVarAt: (RcIdentityBag allInstVarNames indexOf: #'components').
	components size < (index + 1) ifTrue: [components size: index + 1].
	(components at: index) == nil ifTrue: [bag _createComponentBagsFor: index].
	(components at: index) addAll: objects.
	^ bag

]

{ #category : 'Grail-Private' }
RemovalsBesideSessionsTestCase >> ___does___: aBag referTo: anObject [
	"Does any of aBag's component bags hold anObject?"

	| components |
	components := aBag instVarAt: (RcIdentityBag allInstVarNames indexOf: #'components').
	^ components anySatisfy: [:each | each ~~ nil and: [each includes: anObject]]

]

{ #category : 'Grail-Tests' }
RemovalsBesideSessionsTestCase >> testARemovedClassIsLetGoWhileItsAdderIsLoggedIn [
	"The stone's own sessions are always logged in, so one of them stands for the
	one that added the class."

	| other bag gone kept |
	other := System currentSessions detect: [:each | each ~= System session].
	gone := Object new.
	kept := Object new.
	bag := self ___bagWith___: { gone. kept } addedBy: other.
	self assert: bag size equals: 2.
	bag removeAll: { gone }.
	self deny: (bag includes: gone).
	bag cleanupBag.
	self assert: (self ___does___: bag referTo: gone)
		description: 'cleanupBag lets go by itself now: ___grailApplyRemovalsOf___:in: can go'.
	importlib ___grailApplyRemovalsOf___: { gone } in: bag.
	self deny: (self ___does___: bag referTo: gone).
	self assert: (bag includes: kept).
	self assert: bag size equals: 1

]
