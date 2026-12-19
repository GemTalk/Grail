"A property, or another descriptor, over a method that the base calls as
``self.k()''.

Inside the base's methods ``self.k()'' is a send to the instance, and the
property's getter answers to the same selector, so the call answered the
property's value instead of calling it.  With a default or ``*args'' in the
base's def the send reached the getter's wrapper and raised TypeError, and
``k = property(...)'', two arguments, or a property stored on the class after
its class statement ran the base's method.

The test loads tests/python/property_over_a_base_method.py, which is imported
here, so its classes take the canonical overlay's store, and compares every
check with CPython's answer."
Class {
	#name : 'PropertyOverABaseMethodTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PropertyOverABaseMethodTestCase >> fixtureCheckCount [

	^ 1604

]

{ #category : 'Grail-Fixture' }
PropertyOverABaseMethodTestCase >> fixtureModuleName [

	^ 'propertyoverabasemethod'

]

{ #category : 'Grail-Fixture' }
PropertyOverABaseMethodTestCase >> fixturePath [

	^ 'tests/python/property_over_a_base_method.py'

]
