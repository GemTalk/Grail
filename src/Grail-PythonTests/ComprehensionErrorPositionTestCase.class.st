"An exception inside a list, set or dict comprehension is blamed on what
raised it, as CPython blames it with the comprehension inlined (PEP 709):
the body, a condition or an inner iterable at its own position, a function
the body calls in a frame of its own, and only the iterator protocol on the
clause's iterable.  Grail pushed a frame at the first iterable for every
exception that left a comprehension (#3161).

The test loads tests/python/comprehension_error_position.py and compares
every check with CPython's answer."
Class {
	#name : 'ComprehensionErrorPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ComprehensionErrorPositionTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
ComprehensionErrorPositionTestCase >> fixtureModuleName [

	^ 'comprehension_error_position'

]

{ #category : 'Grail-Fixture' }
ComprehensionErrorPositionTestCase >> fixturePath [

	^ 'tests/python/comprehension_error_position.py'

]
