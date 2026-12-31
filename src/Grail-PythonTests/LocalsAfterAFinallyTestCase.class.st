"
The frames of an exception that passed a finally keep their variables on its
traceback (#3685; BaseException >> ___saveUnwound___:in:capture: and
___attachFrameLocalsWork___:capture:).

The test loads tests/python/locals_after_a_finally.py and compares every check
with CPython's answer.
"
Class {
	#name : 'LocalsAfterAFinallyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LocalsAfterAFinallyTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
LocalsAfterAFinallyTestCase >> fixtureModuleName [

	^ 'locals_after_a_finally'

]

{ #category : 'Grail-Fixture' }
LocalsAfterAFinallyTestCase >> fixturePath [

	^ 'tests/python/locals_after_a_finally.py'

]
