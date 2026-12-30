"CPython's missing-comma hint, ``invalid syntax. Perhaps you forgot a
comma?'', runs from one expression to the end of the next.  An expression
takes no walrus, so in ``[a b := 1]'' it ends at ``b''.  Grail ran it on to
the end of the walrus's value wherever the bracket allows one (#3557).

The test loads tests/python/missing_comma_walrus_end.py and compares every
check with CPython's answer."
Class {
	#name : 'MissingCommaWalrusEndTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MissingCommaWalrusEndTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
MissingCommaWalrusEndTestCase >> fixtureModuleName [

	^ 'missing_comma_walrus_end'

]

{ #category : 'Grail-Fixture' }
MissingCommaWalrusEndTestCase >> fixturePath [

	^ 'tests/python/missing_comma_walrus_end.py'

]
