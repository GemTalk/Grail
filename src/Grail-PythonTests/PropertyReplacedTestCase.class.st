"What replaces a property is what its name reads, stores to and deletes.

Grail compiles a property to methods, and ran them whatever a nearer class, or
the class itself, had since been given under the name: after
mock.patch.object(C, 'p', 5), C().p still ran the getter (object >>
___grailPairEntry___:setter:).

The test loads tests/python/property_replaced.py and compares every check with
CPython's answer."
Class {
	#name : 'PropertyReplacedTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PropertyReplacedTestCase >> fixtureCheckCount [

	^ 70

]

{ #category : 'Grail-Fixture' }
PropertyReplacedTestCase >> fixtureModuleName [

	^ 'propertyreplaced'

]

{ #category : 'Grail-Fixture' }
PropertyReplacedTestCase >> fixturePath [

	^ 'tests/python/property_replaced.py'

]
