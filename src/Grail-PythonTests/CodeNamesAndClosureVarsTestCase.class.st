"A code object's co_names, in CPython's order, and which of them its code
loads as a global or an attribute: the compiler records both
(CompileOrderNames, stamped with PyCode >> ___setNames___: on both arms), and
inspect.getclosurevars reads them as CPython reads LOAD_GLOBAL and LOAD_ATTR
from the bytecode.  test_inspect's TestGetClosureVars.

The test loads tests/python/code_names_and_closure_vars.py and compares
every check with CPython's answer."
Class {
	#name : 'CodeNamesAndClosureVarsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CodeNamesAndClosureVarsTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
CodeNamesAndClosureVarsTestCase >> fixtureModuleName [

	^ 'code_names_and_closure_vars'

]

{ #category : 'Grail-Fixture' }
CodeNamesAndClosureVarsTestCase >> fixturePath [

	^ 'tests/python/code_names_and_closure_vars.py'

]

{ #category : 'Grail-Fixture' }
CodeNamesAndClosureVarsTestCase >> fixtureResultsName [

	^ #'r'

]
