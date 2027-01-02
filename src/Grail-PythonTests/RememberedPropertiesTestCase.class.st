"
The getter and the setter of a property are remembered for a class: a change of what
the name means, on the class, a base, the instance or the property, is seen at once.

The test loads tests/python/remembered_properties.py and compares every check
with CPython's answer.
"
Class {
	#name : 'RememberedPropertiesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RememberedPropertiesTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
RememberedPropertiesTestCase >> fixtureModuleName [

	^ 'remembered_properties'

]

{ #category : 'Grail-Fixture' }
RememberedPropertiesTestCase >> fixturePath [

	^ 'tests/python/remembered_properties.py'

]
