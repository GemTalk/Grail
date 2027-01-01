"
Making an instance of a Python class goes on asking what the class is now, after
Grail has remembered how the last one was made (#4069; PyKnownCall).

The test loads tests/python/plain_instances.py and compares every check with
CPython's answer.
"
Class {
	#name : 'PlainInstancesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PlainInstancesTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
PlainInstancesTestCase >> fixtureModuleName [

	^ 'plain_instances'

]

{ #category : 'Grail-Fixture' }
PlainInstancesTestCase >> fixturePath [

	^ 'tests/python/plain_instances.py'

]
