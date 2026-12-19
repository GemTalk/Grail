"compile(src, f, 'single') parses ONE statement by CPython's interactive
rule (PythonParser >> ___parseSingleInput___): no statement, a second one
after a simple statement, and anything after a compound statement are
refused, with CPython's messages and locations.  Grail parsed single input
as a module and accepted all three.

The test loads tests/python/syntax_single_input.py and compares every check
with CPython's answer."
Class {
	#name : 'SyntaxSingleInputTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SyntaxSingleInputTestCase >> fixtureCheckCount [

	^ 129

]

{ #category : 'Grail-Fixture' }
SyntaxSingleInputTestCase >> fixtureModuleName [

	^ 'syntax_single_input'

]

{ #category : 'Grail-Fixture' }
SyntaxSingleInputTestCase >> fixturePath [

	^ 'tests/python/syntax_single_input.py'

]
