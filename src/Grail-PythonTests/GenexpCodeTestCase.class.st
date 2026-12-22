"A generator expression's generator answers CPython's ``<genexpr>'' code
object for gi_code (ag_code when async): one positional parameter, ``.0'',
and the flags, local names, free variables and cell variables CPython's
scoping rules give it.  Its generator had no gi_code at all (#2822).

The test loads tests/python/genexp_code.py and compares every check with
CPython's answer."
Class {
	#name : 'GenexpCodeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GenexpCodeTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
GenexpCodeTestCase >> fixtureModuleName [

	^ 'genexp_code'

]

{ #category : 'Grail-Fixture' }
GenexpCodeTestCase >> fixturePath [

	^ 'tests/python/genexp_code.py'

]
