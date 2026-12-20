"``code.co_cellvars'': the names a function binds that a scope nested in it
reads -- a def, a lambda, a class body or a generator expression -- with the
parameters first and the rest sorted by code point, as CPython lists them
(PythonParser >> popScope, FunctionDefAst >> ___coCellvarsFrom___:).
Grail's code objects had no such attribute (#1698).

The test loads tests/python/code_cellvars.py and compares every check with
CPython's answer."
Class {
	#name : 'CodeCellvarsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CodeCellvarsTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
CodeCellvarsTestCase >> fixtureModuleName [

	^ 'code_cellvars'

]

{ #category : 'Grail-Fixture' }
CodeCellvarsTestCase >> fixturePath [

	^ 'tests/python/code_cellvars.py'

]
