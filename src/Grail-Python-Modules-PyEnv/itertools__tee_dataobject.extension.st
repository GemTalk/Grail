Extension { #name : 'itertools__tee_dataobject' }

{ #category : 'Grail-Instantiation' }
itertools__tee_dataobject class >> ___subclass___: aSymbol instVarNames: ivarNames classInstVarNames: classIvarNames [
	"CPython's type has no Py_TPFLAGS_BASETYPE."

	^ TypeError ___signal___: 'type ''itertools._tee_dataobject'' is not an acceptable base type'

]

{ #category : 'Grail-Introspection' }
itertools__tee_dataobject class >> __doc__ [
	^ self @env0:___docText___

]

{ #category : 'Grail-Instance Creation' }
itertools__tee_dataobject class >> __new__ [
	^ self @env0:___construct___: #() kw: nil

]

{ #category : 'Grail-Instance Creation' }
itertools__tee_dataobject class >> __new__: anObject [
	^ self @env0:___construct___: { anObject } kw: nil

]

{ #category : 'Grail-Instance Creation' }
itertools__tee_dataobject class >> _new: positional kw: keywords [
	^ self @env0:___construct___: positional kw: keywords

]
