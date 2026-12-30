"A class that inherits its metaclass runs its body in the namespace the
metaclass's __prepare__ answers (#2745).

The test loads tests/python/inherited_prepare.py and compares every check with
CPython's answer."
Class {
	#name : 'InheritedPrepareTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
InheritedPrepareTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
InheritedPrepareTestCase >> fixtureModuleName [

	^ 'inherited_prepare'

]

{ #category : 'Grail-Fixture' }
InheritedPrepareTestCase >> fixturePath [

	^ 'tests/python/inherited_prepare.py'

]
