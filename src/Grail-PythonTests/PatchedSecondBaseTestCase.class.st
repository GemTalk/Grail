"A method that a class copied from a second base can still be replaced.

Grail's superclass chain goes through one base, and the other bases' compiled
methods are copied onto the class when it is made.  The copy ran whatever was
assigned afterwards -- to the base it came from, to the class, or to one
instance: object class >> ___grailInstallSelfSendDispatchers___: did not count
it as a def, and the attribute reads took it for the class's own.  With one base,
an instance's override made other instances pass over a nearer class's def.

The test loads tests/python/patched_second_base.py and compares every check with
CPython's answer."
Class {
	#name : 'PatchedSecondBaseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PatchedSecondBaseTestCase >> fixtureCheckCount [

	^ 47

]

{ #category : 'Grail-Fixture' }
PatchedSecondBaseTestCase >> fixtureModuleName [

	^ 'patchedsecond'

]

{ #category : 'Grail-Fixture' }
PatchedSecondBaseTestCase >> fixturePath [

	^ 'tests/python/patched_second_base.py'

]

{ #category : 'Grail-Fixture' }
PatchedSecondBaseTestCase >> fixtureResultsName [

	^ #'r'

]
