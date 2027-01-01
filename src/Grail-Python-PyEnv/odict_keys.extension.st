Extension { #name : 'odict_keys' }

{ #category : 'Grail-Iterator Protocol' }
odict_keys >> __iter__ [
	^ mapping ___odictIterator___: 2

]

{ #category : 'Grail-String Representation' }
odict_keys >> __repr__ [
	^ self ___reprElementsPrefixed: 'odict_keys('

]

{ #category : 'Grail-Iterator Protocol' }
odict_keys >> __reversed__ [
	^ mapping ___odictIterator___: 3

]
