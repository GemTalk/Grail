"functools.singledispatchmethod is a class (#2614).  It was a function that
answered a descriptor, so isinstance() refused it and no class could inherit
from it.

The test loads tests/python/singledispatchmethod_is_a_class.py and compares every check with CPython's
answer."
Class {
	#name : 'SingleDispatchMethodIsAClassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SingleDispatchMethodIsAClassTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
SingleDispatchMethodIsAClassTestCase >> fixtureModuleName [

	^ 'singledispatchmethod_is_a_class'

]

{ #category : 'Grail-Fixture' }
SingleDispatchMethodIsAClassTestCase >> fixturePath [

	^ 'tests/python/singledispatchmethod_is_a_class.py'

]

{ #category : 'Grail-Fixture' }
SingleDispatchMethodIsAClassTestCase >> fixtureResultsName [

	^ #'r'

]
