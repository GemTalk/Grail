"select.select, select.poll and selectors against CPython's (#3873): what each
accepts and refuses, sockets, pipes and files, waits that another thread ends,
and CPython's own selectors classes."
Class {
	#name : 'SelectAsCPythonsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SelectAsCPythonsTestCase >> fixtureCheckCount [

	^ 127

]

{ #category : 'Grail-Fixture' }
SelectAsCPythonsTestCase >> fixtureModuleName [

	^ 'select_as_cpythons'

]

{ #category : 'Grail-Fixture' }
SelectAsCPythonsTestCase >> fixturePath [

	^ 'tests/python/select_as_cpythons.py'

]
