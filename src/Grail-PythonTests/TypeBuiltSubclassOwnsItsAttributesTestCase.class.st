"A class type() builds over a Python base reads its own attributes before
its base's.  A runtime store on a canonical class lives in the session
overlay, and the overlay walk stops at a nearer class holding the name
itself.  It asked whether the class's metaclass defined the holder's
accessor, which a class type() builds over a Python base inherits, so the
base's store won (#3436).  Behavior >> __bases__ made the same test and lost
the tuple subclass type() was given.

The test loads tests/python/type_built_subclass_owns_its_attributes.py and
compares every check with CPython's answer."
Class {
	#name : 'TypeBuiltSubclassOwnsItsAttributesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TypeBuiltSubclassOwnsItsAttributesTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
TypeBuiltSubclassOwnsItsAttributesTestCase >> fixtureModuleName [

	^ 'type_built_subclass_owns_its_attributes'

]

{ #category : 'Grail-Fixture' }
TypeBuiltSubclassOwnsItsAttributesTestCase >> fixturePath [

	^ 'tests/python/type_built_subclass_owns_its_attributes.py'

]
