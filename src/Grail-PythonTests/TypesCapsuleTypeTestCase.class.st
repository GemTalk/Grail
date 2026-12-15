Class {
	#name : 'TypesCapsuleTypeTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
TypesCapsuleTypeTestCase >> testTypesHasAllAndCapsuleType [
	"tests/python/types_capsule_type.py: ``types'' has CPython's ``__all__'' and
	``CapsuleType'', taken from a ``_types'' module as CPython takes it, and
	``_datetime.datetime_CAPI'' is a capsule.  A capsule cannot be made, subclassed,
	given attributes, copied or pickled, as in CPython.  Each EXPECTED check agrees
	with CPython 3.14.

	The two KNOWN_DIVERGENCES are object.__new__ building a capsule, which CPython
	refuses, and the copy of types that import_fresh_module answers without
	``_types'', which still has CapsuleType.  That second one is why test_types'
	test_names stays skipped.  Grail must still answer both, so a fix updates the
	fixture rather than passing unnoticed."

	| fixture |
	importlib @env1:modules removeKey: #'types_capsule_type' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/types_capsule_type.py')
		name: 'types_capsule_type'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '23 checks, 0 disagreeing [], keys match: True'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #DIVERGING) asString
		equals: '2 of 2 diverging as Grail diverges'

]
