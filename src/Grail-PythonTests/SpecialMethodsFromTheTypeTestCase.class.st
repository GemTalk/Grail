"len(o), o == p and the other uses of a special method look it up on the type:
an instance's own attribute of that name and __getattribute__ are not asked,
also once the class was ASSIGNED the method over a def.  And a __getattribute__
that was assigned and then deleted gives way to the base's (#3932).

The test loads tests/python/special_methods_from_the_type.py and compares every check with
CPython's answer."
Class {
	#name : 'SpecialMethodsFromTheTypeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SpecialMethodsFromTheTypeTestCase >> fixtureCheckCount [

	^ 52

]

{ #category : 'Grail-Fixture' }
SpecialMethodsFromTheTypeTestCase >> fixtureModuleName [

	^ 'special_methods_from_the_type'

]

{ #category : 'Grail-Fixture' }
SpecialMethodsFromTheTypeTestCase >> fixturePath [

	^ 'tests/python/special_methods_from_the_type.py'

]

{ #category : 'Grail-Fixture' }
SpecialMethodsFromTheTypeTestCase >> fixtureResultsName [

	^ #'r'

]
