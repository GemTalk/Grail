"A second base's property, read through the class, is that base's property.

``R.p'' for ``class R(P, Q)'' answered the getter that the merge copied, a
function (UnboundMethod >> ___grailPropertyOrSelf___).

The test loads tests/python/second_base_property_read.py and compares every check with
CPython's answer."
Class {
	#name : 'SecondBasePropertyReadTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SecondBasePropertyReadTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
SecondBasePropertyReadTestCase >> fixtureModuleName [

	^ 'secondbasepropertyread'

]

{ #category : 'Grail-Fixture' }
SecondBasePropertyReadTestCase >> fixturePath [

	^ 'tests/python/second_base_property_read.py'

]
