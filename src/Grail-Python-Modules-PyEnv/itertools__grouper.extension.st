Extension { #name : 'itertools__grouper' }

{ #category : 'Grail-Instantiation' }
itertools__grouper class >> ___subclass___: aSymbol instVarNames: ivarNames classInstVarNames: classIvarNames [
	"CPython's type has no Py_TPFLAGS_BASETYPE."

	^ TypeError ___signal___: 'type ''itertools._grouper'' is not an acceptable base type'

]
