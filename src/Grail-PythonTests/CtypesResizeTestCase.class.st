"ctypes.resize grows a value's own buffer, and memoryview() of a value is
that buffer, writable, as CPython's is.  CPython's test_io makes every
bytes-like object without sequence methods this way (resize an empty
Structure, then fill memoryview(obj).cast('B')); Grail's resize raised
NotImplementedError and memoryview(obj) was a read-only copy.

The test loads tests/python/ctypes_resize.py and compares every check with
CPython's answer."
Class {
	#name : 'CtypesResizeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CtypesResizeTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
CtypesResizeTestCase >> fixtureModuleName [

	^ 'ctypes_resize'

]

{ #category : 'Grail-Fixture' }
CtypesResizeTestCase >> fixturePath [

	^ 'tests/python/ctypes_resize.py'

]

{ #category : 'Grail-Fixture' }
CtypesResizeTestCase >> fixtureResultsName [

	^ #'r'

]
