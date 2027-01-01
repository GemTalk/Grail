"del Cls.m where the class body defines m as a @staticmethod or @classmethod
(#2655): the class then inherits, and a function taken before still runs.

The test loads tests/python/delete_static_methods.py and compares every check
with CPython's answer."
Class {
	#name : 'DeleteStaticMethodsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DeleteStaticMethodsTestCase >> fixtureCheckCount [

	^ 40

]

{ #category : 'Grail-Fixture' }
DeleteStaticMethodsTestCase >> fixtureModuleName [

	^ 'delete_static_methods'

]

{ #category : 'Grail-Fixture' }
DeleteStaticMethodsTestCase >> fixturePath [

	^ 'tests/python/delete_static_methods.py'

]

{ #category : 'Grail-Fixture' }
DeleteStaticMethodsTestCase >> fixtureResultsName [

	^ #'r'

]
