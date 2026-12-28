"A walrus stands bare in a case guard, which CPython's grammar makes a named
expression (``guard: 'if' named_expression''): ``case y if n := y + 1:''
binds ``n'' and tests it, and a target that is not a name is refused by
name, as in an ``if'' condition (``case y if a.b := 1:'' is the attribute).
Grail parsed the guard as a plain expression, so every walrus there was
invalid syntax at its ``:='' (#3451).

The test loads tests/python/case_guard_walrus.py and compares every check
with CPython's answer."
Class {
	#name : 'CaseGuardWalrusTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CaseGuardWalrusTestCase >> fixtureCheckCount [

	^ 37

]

{ #category : 'Grail-Fixture' }
CaseGuardWalrusTestCase >> fixtureModuleName [

	^ 'case_guard_walrus'

]

{ #category : 'Grail-Fixture' }
CaseGuardWalrusTestCase >> fixturePath [

	^ 'tests/python/case_guard_walrus.py'

]
