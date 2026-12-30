"
``X.__new__(cls)'' with nothing but the class allocates an empty cls for every
built-in value type X, and ``X(cls)'' stays the conversion (#2831).

The test loads tests/python/new_with_only_the_class.py and compares every
check with CPython's answer.
"
Class {
	#name : 'NewWithOnlyTheClassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NewWithOnlyTheClassTestCase >> fixtureCheckCount [

	^ 293

]

{ #category : 'Grail-Fixture' }
NewWithOnlyTheClassTestCase >> fixtureModuleName [

	^ 'new_with_only_the_class'

]

{ #category : 'Grail-Fixture' }
NewWithOnlyTheClassTestCase >> fixturePath [

	^ 'tests/python/new_with_only_the_class.py'

]
