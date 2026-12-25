"A class body's __name__ and __qualname__ do not rename the class, as in
CPython (#2838): the class reads both from type, a body's __name__ is an
ordinary class attribute that instances see, and a body's __qualname__ must
be a str and becomes the class's qualified name.  type(name, bases, ns)
treats its namespace the same way.

The test loads tests/python/class_body_type_name.py and compares every
check with CPython's answer."
Class {
	#name : 'ClassBodyTypeNameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyTypeNameTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
ClassBodyTypeNameTestCase >> fixtureModuleName [

	^ 'class_body_type_name'

]

{ #category : 'Grail-Fixture' }
ClassBodyTypeNameTestCase >> fixturePath [

	^ 'tests/python/class_body_type_name.py'

]
