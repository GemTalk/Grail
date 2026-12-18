"A method whose arguments are all optional is a method, not a property.

``def m(self, a=5)'' is reached through two selectors, ``m'' and ``m:'', which
is also how a property's getter and setter are spelled.  Where Grail generates
both for a function -- type()'s namespace, a dataclass(slots=True), an override
of methods of both argument counts -- every test for a property took it for
one: reading ``obj.m'' ran m, and ``obj.m = v'' ran ``m(v)'' and dropped v.
Object >> ___grailIsCallForwarder___:or:in: tells them apart now, by the pragma
Grail's call forwarders carry.

The test loads tests/python/optional_argument_methods.py and compares every check
with CPython's answer."
Class {
	#name : 'OptionalArgumentMethodsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OptionalArgumentMethodsTestCase >> fixtureCheckCount [

	^ 35

]

{ #category : 'Grail-Fixture' }
OptionalArgumentMethodsTestCase >> fixtureModuleName [

	^ 'optargs'

]

{ #category : 'Grail-Fixture' }
OptionalArgumentMethodsTestCase >> fixturePath [

	^ 'tests/python/optional_argument_methods.py'

]

{ #category : 'Grail-Fixture' }
OptionalArgumentMethodsTestCase >> fixtureResultsName [

	^ #'r'

]
