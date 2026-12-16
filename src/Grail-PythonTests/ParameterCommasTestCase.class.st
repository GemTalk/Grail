Class {
	#name : 'ParameterCommasTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
ParameterCommasTestCase >> testParametersAreSeparatedByCommas [
	"tests/python/parameter_commas.py: ``lambda x y: 1'' and
	``def f(*a b): pass'' are refused where the comma is missing, with
	CPython's hint after a default or an annotation, and every legal list
	still compiles.  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'parameter_commas' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/parameter_commas.py')
		name: 'parameter_commas'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '8 checks, 0 disagreeing [], keys match: True'

]
