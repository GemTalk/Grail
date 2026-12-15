Class {
	#name : 'MetaclassCalculationTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
MetaclassCalculationTestCase >> testTheMostDerivedMetaclassBuildsTheClass [
	"tests/python/metaclass_calculation.py: a metaclass conflict is refused
	(test_descr test_errors), the most derived of the keyword and the bases'
	metaclasses builds the class, __prepare__ and all (test_descr
	test_metaclass), and a Python subclass of enum's EnumType is no conflict
	beside an enum base.  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'metaclass_calculation' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/metaclass_calculation.py')
		name: 'metaclass_calculation'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '4 checks, 0 disagreeing [], keys match: True'

]
