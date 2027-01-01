"
A read of an attribute answers what the class and the object hold now, though the
session remembers where the last full read of the name ended (PyKnownCall): at a
method, at a class attribute, or at nothing.

The test loads tests/python/remembered_reads.py and compares every check with
CPython's answer.
"
Class {
	#name : 'RememberedReadsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RememberedReadsTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
RememberedReadsTestCase >> fixtureModuleName [

	^ 'remembered_reads'

]

{ #category : 'Grail-Fixture' }
RememberedReadsTestCase >> fixturePath [

	^ 'tests/python/remembered_reads.py'

]
