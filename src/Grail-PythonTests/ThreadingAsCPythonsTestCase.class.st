"
threading is CPython's module over Grail's _thread (#3867, #3868, #3869, #3203).

The test loads tests/python/threading_as_cpythons.py and compares every check with
CPython's answer.
"
Class {
	#name : 'ThreadingAsCPythonsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThreadingAsCPythonsTestCase >> fixtureCheckCount [

	^ 41

]

{ #category : 'Grail-Fixture' }
ThreadingAsCPythonsTestCase >> fixtureModuleName [

	^ 'threading_as_cpythons'

]

{ #category : 'Grail-Fixture' }
ThreadingAsCPythonsTestCase >> fixturePath [

	^ 'tests/python/threading_as_cpythons.py'

]
