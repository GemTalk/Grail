"A code object's ``co_varnames'' lists the parameters, then the function's
other locals in the order CPython's code generation first uses each, and
``co_nlocals'' is its length.  Grail listed only the parameters and had no
``co_nlocals'' (#1698).

The test loads tests/python/code_varnames_locals.py and compares every check
with CPython's answer."
Class {
	#name : 'CodeVarnamesLocalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CodeVarnamesLocalsTestCase >> fixtureCheckCount [

	^ 128

]

{ #category : 'Grail-Fixture' }
CodeVarnamesLocalsTestCase >> fixtureModuleName [

	^ 'code_varnames_locals'

]

{ #category : 'Grail-Fixture' }
CodeVarnamesLocalsTestCase >> fixturePath [

	^ 'tests/python/code_varnames_locals.py'

]
