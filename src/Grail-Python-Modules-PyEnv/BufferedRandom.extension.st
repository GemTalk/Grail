Extension { #name : 'BufferedRandom' }

{ #category : 'Grail-Reading' }
BufferedRandom >> peek [
	"peek(size=0); see GrailBufferedIOBase >> ___peek___:."

	^ self ___peek___: 0

]

{ #category : 'Grail-Reading' }
BufferedRandom >> peek: aSize [

	^ self ___peek___: aSize

]
