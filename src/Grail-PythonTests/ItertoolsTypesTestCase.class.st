"itertools' types answer as CPython's do: the errors for wrong arguments, the
items, what is left after an error or a StopIteration, and the re-entrant
cases.  They were classes of a Python file of Grail's own.

The test loads tests/python/itertools_types.py and compares every check with
CPython's answer."
Class {
	#name : 'ItertoolsTypesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ItertoolsTypesTestCase >> fixtureCheckCount [

	^ 197

]

{ #category : 'Grail-Fixture' }
ItertoolsTypesTestCase >> fixtureModuleName [

	^ 'itertools_types'

]

{ #category : 'Grail-Fixture' }
ItertoolsTypesTestCase >> fixturePath [

	^ 'tests/python/itertools_types.py'

]
