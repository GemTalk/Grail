Extension { #name : 'PyDict' }

{ #category : 'Grail-Mutation Methods' }
PyDict >> ___removeStoredKey___: key [
	"As KeyValueDictionary's, comparing the key once.  A str that is not found
	goes the long way, which tries its Symbol form."

	| stored value |
	(self @env0:___readsItsOwnTable___) ifFalse: [^ super ___removeStoredKey___: key].
	stored := self @env0:___storedKey___: key.
	stored == nil ifTrue: [
		^ (key isKindOf: CharacterCollection)
			ifTrue: [super ___removeStoredKey___: key]
			ifFalse: [self ___absentMarker___]].
	value := self @env0:at: stored.
	self @env0:___removeStored___: stored.
	^ value

]

{ #category : 'Grail-Iteration' }
PyDict >> __reversed__ [
	^ dict_reversekeyiterator @env0:___on: self

]

{ #category : 'Grail-Mutation Methods' }
PyDict >> clear [
	self @env0:___clear___.
	^ None

]

{ #category : 'Grail-Mutation Methods' }
PyDict >> popitem [
	"Remove and return the last (key, value) pair; KeyError when empty."

	| assoc |
	assoc := self @env0:___popLast___.
	assoc @env0:== nil ifTrue: [
		^ KeyError ___signal___: 'popitem(): dictionary is empty'].
	^ tuple @env0:with: assoc @env0:key with: assoc @env0:value

]
