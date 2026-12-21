"A PEP 695 generic function's or method's frame is named for the function --
co_name and co_qualname from its own __code__, in sys._getframe() and in
tracebacks -- as in CPython.  On the IR arm the generic def's body is a block
inside its type-parameter scope, and the source scans that name a nested block
read ``<nested>'', or for a generic @staticmethod the previous method's name
(#2850).

The test loads tests/python/generic_frame_names.py and compares every check
with CPython's answer."
Class {
	#name : 'GenericFrameNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GenericFrameNamesTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
GenericFrameNamesTestCase >> fixtureModuleName [

	^ 'generic_frame_names'

]

{ #category : 'Grail-Fixture' }
GenericFrameNamesTestCase >> fixturePath [

	^ 'tests/python/generic_frame_names.py'

]
