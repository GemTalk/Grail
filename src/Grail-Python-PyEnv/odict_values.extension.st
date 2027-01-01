Extension { #name : 'odict_values' }

{ #category : 'Grail-Iterator Protocol' }
odict_values >> __iter__ [
	^ mapping ___odictIterator___: 4

]

{ #category : 'Grail-String Representation' }
odict_values >> __repr__ [
	^ self ___reprElementsPrefixed: 'odict_values('

]

{ #category : 'Grail-Iterator Protocol' }
odict_values >> __reversed__ [
	^ mapping ___odictIterator___: 5

]
