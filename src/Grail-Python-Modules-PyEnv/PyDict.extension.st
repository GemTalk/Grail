Extension { #name : 'PyDict' }

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictIterator___: kind [
	"An odict_iterator over this OrderedDict.  kind: see its class comment."

	self @env0:___odictAdopt___.
	^ odict_iterator @env0:___on: self kind: kind

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictMove___: key _: last [
	"OrderedDict.move_to_end: KeyError for a key that is not there.  CPython
	hashes the key itself here, so an unhashable one is refused in hash()'s
	words, not in a dict lookup's."

	key __hash__.
	(self @env0:___odictMove___: key last: last ___isTruthy___)
		ifFalse: [^ KeyError ___signal___: key].
	^ None

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictPopFirst___ [
	"Remove and return the first (key, value) pair of an OrderedDict."

	| key |
	self @env0:___odictAdopt___.
	self @env0:size @env0:== 0 ifTrue: [^ KeyError ___signal___: 'dictionary is empty'].
	key := self @env0:___order___ @env0:detect: [:each | each @env0:~~ nil].
	^ tuple @env0:with: key with: (self @env0:___removeStored___: key)

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictPopLast___ [
	"Remove and return the last (key, value) pair of an OrderedDict."

	| assoc |
	self @env0:___odictAdopt___.
	assoc := self @env0:___popLast___.
	assoc @env0:== nil ifTrue: [^ KeyError ___signal___: 'dictionary is empty'].
	^ tuple @env0:with: assoc @env0:key with: assoc @env0:value

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictSameOrder___: other [
	"Whether two OrderedDicts that are equal as dicts have their keys in the
	same order.  A port of _odict_keys_equal: a key's __eq__ that changes
	either one is an error."

	| mine theirs myVersion otherVersion i j key otherKey same |
	self @env0:___odictAdopt___.
	other @env0:___odictAdopt___.
	myVersion := self @env0:___version___.
	otherVersion := other @env0:___version___.
	mine := self @env0:___order___.
	theirs := other @env0:___order___.
	i := j := 1.
	[[i @env0:<= (mine @env0:size) and: [(key := mine @env0:at: i) @env0:== nil]]
		@env0:whileTrue: [i := i @env0:+ 1].
	[j @env0:<= (theirs @env0:size) and: [(otherKey := theirs @env0:at: j) @env0:== nil]]
		@env0:whileTrue: [j := j @env0:+ 1].
	i @env0:> (mine @env0:size) ifTrue: [^ j @env0:> (theirs @env0:size)].
	j @env0:> (theirs @env0:size) ifTrue: [^ false].
	same := key ___pyRichEqBool___: otherKey.
	(self @env0:___version___ @env0:= myVersion
		and: [other @env0:___version___ @env0:= otherVersion]) ifFalse: [
			^ RuntimeError ___signal___: 'OrderedDict mutated during iteration'].
	same ifFalse: [^ false].
	i := i @env0:+ 1.
	j := j @env0:+ 1.
	true] @env0:whileTrue

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictState___ [
	"A number that changes with every key added, removed or moved: od_state."

	^ self @env0:___version___

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictView___: kind [
	"OrderedDict's keys() (2), values() (4) or items() (6)."

	^ (kind @env0:== 2 ifTrue: [odict_keys] ifFalse: [
		kind @env0:== 4 ifTrue: [odict_values] ifFalse: [odict_items]]) ___on: self

]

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
