"A class attribute stored on a stdlib class Grail writes in Smalltalk --
numbers.Number, the enum bases, os.stat_result, struct.error and the rest of
the seventeen whose CPython counterparts take one -- is accepted, read through
the class, its instances and its subclasses, listed and deleted, where it was
refused as a built-in type's (#3441).

The test loads tests/python/stdlib_class_attribute_store.py and compares every
check with CPython's answer.  That the store is session-local is checked
across sessions by tests/scripts/runClassAttrSessionLocalTest.gs."
Class {
	#name : 'StdlibClassAttributeStoreTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StdlibClassAttributeStoreTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
StdlibClassAttributeStoreTestCase >> fixtureModuleName [

	^ 'stdlib_class_attribute_store'

]

{ #category : 'Grail-Fixture' }
StdlibClassAttributeStoreTestCase >> fixturePath [

	^ 'tests/python/stdlib_class_attribute_store.py'

]
