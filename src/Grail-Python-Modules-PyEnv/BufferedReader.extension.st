Extension { #name : 'BufferedReader' }

{ #category : 'Grail-Reading' }
BufferedReader >> peek [
	"peek(size=0); see GrailBufferedIOBase >> ___peek___:."

	^ self ___peek___: 0

]

{ #category : 'Grail-Reading' }
BufferedReader >> peek: aSize [

	^ self ___peek___: aSize

]
