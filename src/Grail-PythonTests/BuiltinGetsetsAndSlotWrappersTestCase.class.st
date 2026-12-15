Class {
	#name : 'BuiltinGetsetsAndSlotWrappersTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
BuiltinGetsetsAndSlotWrappersTestCase >> testBuiltinGetsetsAndSlotWrappersMatchCPython [

	"tests/python/builtin_getsets_and_slot_wrappers.py: int's, float's and
	complex's real, imag, numerator and denominator, and FileIO's closed,
	closefd, mode and _blksize, are getset or member descriptors with
	CPython's docstrings, while an instance still reads the value;
	type.__dict__ holds __name__, __qualname__, __module__ and __doc__ getsets,
	and deleting a special name from a class raises TypeError; a built-in
	method assigned to a class it does not apply to refuses, while int's,
	float's and str's != never consult a replaced __eq__; and a classmethod or
	staticmethod keeps its __annotations__ and __annotate__ in its __dict__.
	Each check agrees with CPython 3.14."

	| fixture |

	importlib @env1:modules removeKey: #'builtin_getsets_and_slot_wrappers' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/builtin_getsets_and_slot_wrappers.py')
		name: 'builtin_getsets_and_slot_wrappers'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '12 checks, 0 disagreeing [], keys match: True'

]
