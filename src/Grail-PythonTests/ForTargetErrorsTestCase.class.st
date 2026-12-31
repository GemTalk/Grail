"What follows a ``for'' that is not a target and an ``in'' is read again as
expressions by CPython's error pass, and an error with a message of its own is
the one reported: ``for f's' + (b c): pass'' is the missing comma (#3692).
Grail said plain invalid syntax where the target stopped.

The test loads tests/python/for_target_errors.py and compares every check with
CPython's answer."
Class {
	#name : 'ForTargetErrorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ForTargetErrorsTestCase >> fixtureCheckCount [

	^ 63

]

{ #category : 'Grail-Fixture' }
ForTargetErrorsTestCase >> fixtureModuleName [

	^ 'for_target_errors'

]

{ #category : 'Grail-Fixture' }
ForTargetErrorsTestCase >> fixturePath [

	^ 'tests/python/for_target_errors.py'

]
