Extension { #name : 'GrailHolderReadSignaller' }

{ #category : 'Grail-Test-Support' }
GrailHolderReadSignaller class >> ___dynInstVars___ [
	^ signal == nil ifTrue: [nil] ifFalse: [signal @env0:value]

]

{ #category : 'Grail-Test-Support' }
GrailHolderReadSignaller >> __repr__ [
	^ 'reached __repr__'

]
