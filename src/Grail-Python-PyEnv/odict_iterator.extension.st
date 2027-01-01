Extension { #name : 'odict_iterator' }

{ #category : 'Grail-Iterator Protocol' }
odict_iterator >> ___next___: anEndClass [
	"The next key, value or item.  At the end, and after an error, drop the
	dictionary: the iteration stays ended.

	A value is found by looking its key up, as CPython's odictiter_iternext
	does, so a key whose __hash__ has changed is a KeyError."

	| key position value |
	(dict @env0:== nil @env0:or: [index @env0:== nil]) ifTrue: [
		dict := nil.
		^ anEndClass @env0:___signalEnd___].
	(dict @env0:___version___) @env0:= startVersion ifFalse: [
		dict := nil.
		^ RuntimeError ___signal___: 'OrderedDict mutated during iteration'].
	position := index.
	key := dict @env0:___order___ @env0:at: position.
	self @env0:___advanceFrom___: ((kind @env0:bitAnd: 1) @env0:== 1
		ifTrue: [position @env0:- 1] ifFalse: [position @env0:+ 1]).
	(kind @env0:bitAnd: 4) @env0:== 0 ifTrue: [^ key].
	value := dict @env0:___valueOfStored___: key otherwise: self.
	value @env0:== self ifTrue: [
		dict := nil.
		^ KeyError ___signal___: key].
	^ (kind @env0:bitAnd: 2) @env0:== 0
		ifTrue: [value]
		ifFalse: [tuple @env0:with: key with: value]

]

{ #category : 'Grail-Type' }
odict_iterator >> __class__ [
	^ odict_iterator

]

{ #category : 'Grail-Iterator Protocol' }
odict_iterator >> __iter__ [
	^ self

]

{ #category : 'Grail-Iterator Protocol' }
odict_iterator >> __next__ [
	"The next item.  See ___next___:."

	^ self ___next___: StopIteration

]

{ #category : 'Grail-Pickling' }
odict_iterator >> __reduce__ [
	"odictiter_reduce: iter() over a list of what a copy of this iterator would
	still yield, so this one is not advanced."

	^ self ___reduceOver___: self @env0:___remaining___

]
