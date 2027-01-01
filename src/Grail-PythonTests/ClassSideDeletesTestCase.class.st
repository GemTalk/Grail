"
A @classmethod or @staticmethod deleted from its class.

The test loads tests/python/class_side_deletes.py and compares every check with
CPython's answer.
"
Class {
	#name : 'ClassSideDeletesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassSideDeletesTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
ClassSideDeletesTestCase >> fixtureModuleName [

	^ 'class_side_deletes'

]

{ #category : 'Grail-Fixture' }
ClassSideDeletesTestCase >> fixturePath [

	^ 'tests/python/class_side_deletes.py'

]
