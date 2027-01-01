Extension { #name : 'odict_items' }

{ #category : 'Grail-Iterator Protocol' }
odict_items >> __iter__ [
	^ mapping ___odictIterator___: 6

]

{ #category : 'Grail-String Representation' }
odict_items >> __repr__ [
	^ self ___reprElementsPrefixed: 'odict_items('

]

{ #category : 'Grail-Iterator Protocol' }
odict_items >> __reversed__ [
	^ mapping ___odictIterator___: 7

]
