"A star pattern stands only as an element of a sequence pattern: CPython's
grammar reaches star_pattern only through maybe_star_pattern (#3383).
Grail parsed one wherever a pattern could stand, so ``case e(*y):'',
``case {1: *y}:'', ``case [1 | *y]:'' and ``case *y:'' compiled, and
``case *y | 1:'' was ``alternative patterns bind different names''.  In
CPython each is plain invalid syntax: at the star where no sequence element
stands, and otherwise at the token after the star pattern, which must be a
comma or the closing bracket.

The test loads tests/python/case_star_pattern.py and compares every check
with CPython's answer."
Class {
	#name : 'CaseStarPatternTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CaseStarPatternTestCase >> fixtureCheckCount [

	^ 50

]

{ #category : 'Grail-Fixture' }
CaseStarPatternTestCase >> fixtureModuleName [

	^ 'case_star_pattern'

]

{ #category : 'Grail-Fixture' }
CaseStarPatternTestCase >> fixturePath [

	^ 'tests/python/case_star_pattern.py'

]
