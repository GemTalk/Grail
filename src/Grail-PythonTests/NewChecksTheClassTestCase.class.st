"X.__new__(cls, *args) of zip, partial, classmethod, the datetime types and others refuses a cls that is no subtype of X (#3893)."
Class {
	#name : 'NewChecksTheClassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NewChecksTheClassTestCase >> fixtureCheckCount [

	^ 101

]

{ #category : 'Grail-Fixture' }
NewChecksTheClassTestCase >> fixtureModuleName [

	^ 'new_checks_the_class'

]

{ #category : 'Grail-Fixture' }
NewChecksTheClassTestCase >> fixturePath [

	^ 'tests/python/new_checks_the_class.py'

]
