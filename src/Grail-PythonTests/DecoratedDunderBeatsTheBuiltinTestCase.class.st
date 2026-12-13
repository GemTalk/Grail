Class {
	#name : 'DecoratedDunderBeatsTheBuiltinTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
DecoratedDunderBeatsTheBuiltinTestCase >> testADecoratedDunderBeatsTheOneItShadows [
	"tests/python/decorated_dunder_beats_the_builtin.py: a @classmethod or
	@staticmethod dunder that object or a builtin already defines is what an
	instance and its protocols call (test_descr test_reduce_copying), and a
	decorated __new__ is what instantiation calls, with the class first
	(test_descr test_funny_new).  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'decorated_dunder_beats_the_builtin' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/decorated_dunder_beats_the_builtin.py')
		name: 'decorated_dunder_beats_the_builtin'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '8 checks, 0 disagreeing [], keys match: True'

]
