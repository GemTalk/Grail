"A json encode that runs away through default(), a mapping's items() or a
string encoder raises RecursionError with a note for each level, as CPython's
does (#3324).  It was left to the VM's stack overflow, which gave no notes and
in a CI run, under native code, did not stop test_json's
test_endless_recursion: the session died in the Red Zone.
PyJsonEncode >> checkStack refuses first.

The test loads tests/python/json_runaway_recursion.py and compares every
check with CPython's answer."
Class {
	#name : 'JsonRunawayRecursionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
JsonRunawayRecursionTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
JsonRunawayRecursionTestCase >> fixtureModuleName [

	^ 'json_runaway_recursion'

]

{ #category : 'Grail-Fixture' }
JsonRunawayRecursionTestCase >> fixturePath [

	^ 'tests/python/json_runaway_recursion.py'

]

{ #category : 'Grail-Fixture' }
JsonRunawayRecursionTestCase >> fixtureResultsName [

	^ #'r'

]
