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

	The one KNOWN_DIVERGENCE is object.__new__ building a capsule, which CPython
	refuses.  Grail must still answer it, so a fix updates the fixture rather than
	passing unnoticed."

	| fixture |
	importlib @env1:modules removeKey: #'types_capsule_type' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/types_capsule_type.py')
		name: 'types_capsule_type'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '24 checks, 0 disagreeing [], keys match: True'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #DIVERGING) asString
		equals: '1 of 1 diverging as Grail diverges'

]
