"
super(C, C).m is the plain function and binds nothing (#4025), and reading
m.__repr__ off a module answers the method instead of running it (#4029).

The test loads tests/python/lookups_that_bind.py and compares every check with
CPython's answer.
"
Class {
	#name : 'LookupsThatBindTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LookupsThatBindTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
LookupsThatBindTestCase >> fixtureModuleName [

	^ 'lookups_that_bind'

]

{ #category : 'Grail-Fixture' }
LookupsThatBindTestCase >> fixturePath [

	^ 'tests/python/lookups_that_bind.py'

]
