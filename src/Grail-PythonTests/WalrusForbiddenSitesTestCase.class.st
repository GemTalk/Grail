"A walrus stands only where CPython's grammar says named_expression.  A
call's ``*'' and ``**'' operands, a subscript's starred element, a slice's
bounds, a dict display's keys and values, a parameter's default and a
yield's operand are plain ``expression'', so ``x = (f(*x := 1))'' is invalid
syntax at the ``:='' however many brackets are around it.  Grail parsed each
with the walrus permission of the brackets around it and compiled them; a
``*'' operand outside brackets was ``Invalid star expression'', and a walrus
in a comprehension's iterable was located a character short (#3454).

The test loads tests/python/walrus_forbidden_sites.py and compares every
check with CPython's answer."
Class {
	#name : 'WalrusForbiddenSitesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WalrusForbiddenSitesTestCase >> fixtureCheckCount [

	^ 58

]

{ #category : 'Grail-Fixture' }
WalrusForbiddenSitesTestCase >> fixtureModuleName [

	^ 'walrus_forbidden_sites'

]

{ #category : 'Grail-Fixture' }
WalrusForbiddenSitesTestCase >> fixturePath [

	^ 'tests/python/walrus_forbidden_sites.py'

]
