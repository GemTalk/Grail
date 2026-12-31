Extension { #name : 'itertools__tee' }

{ #category : 'Grail-Instantiation' }
itertools__tee class >> ___subclass___: aSymbol instVarNames: ivarNames classInstVarNames: classIvarNames [
	"CPython's type has no Py_TPFLAGS_BASETYPE."

	^ TypeError ___signal___: 'type ''itertools._tee'' is not an acceptable base type'

]

{ #category : 'Grail-Copying' }
itertools__tee >> __copy__ [
	"Returns an independent iterator."

	^ self @env0:___copy___

]
