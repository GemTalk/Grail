"
A finally or an __exit__ that raises while a return, a break or a continue leaves
the try (#3995).  In IR-built code the cleanup runs on top of the stack that is to
be cut, and the handlers inside the try took its exception.

The test loads tests/python/cleanup_raises_on_return.py and compares every check
with CPython's answer.
"
Class {
	#name : 'CleanupRaisesOnReturnTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CleanupRaisesOnReturnTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
CleanupRaisesOnReturnTestCase >> fixtureModuleName [

	^ 'cleanup_raises_on_return'

]

{ #category : 'Grail-Fixture' }
CleanupRaisesOnReturnTestCase >> fixturePath [

	^ 'tests/python/cleanup_raises_on_return.py'

]
