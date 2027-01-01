"weakref's references, proxies, weak containers and finalizers answer as
CPython's do (#3866).

The test loads tests/python/weakref_is_cpythons.py and compares every check
with CPython's answer."
Class {
	#name : 'WeakrefIsCPythonsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WeakrefIsCPythonsTestCase >> fixtureCheckCount [

	^ 90

]

{ #category : 'Grail-Fixture' }
WeakrefIsCPythonsTestCase >> fixtureModuleName [

	^ 'weakref_is_cpythons'

]

{ #category : 'Grail-Fixture' }
WeakrefIsCPythonsTestCase >> fixturePath [

	^ 'tests/python/weakref_is_cpythons.py'

]
