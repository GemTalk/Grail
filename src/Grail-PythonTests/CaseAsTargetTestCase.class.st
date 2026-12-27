"What follows ``as'' in a case pattern is CPython's pattern_capture_target
or invalid_as_pattern's error (#3385).  Grail decided by a lookahead of its
own (``.'', ``('' or ``['', where CPython's is ``.'', ``('' or ``=''),
dropped an expression whose parse failed instead of naming its longest
prefix that parses (``case y as z (:'' names the z), said ``expected a
name to bind'' where no expression starts, as after a star before anything
but a name (``case [*1]:''), and missed invalid_expression's
missing comma inside brackets (``case [y as z.w w]:'').

The test loads tests/python/case_as_target.py and compares every check with
CPython's answer."
Class {
	#name : 'CaseAsTargetTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CaseAsTargetTestCase >> fixtureCheckCount [

	^ 58

]

{ #category : 'Grail-Fixture' }
CaseAsTargetTestCase >> fixtureModuleName [

	^ 'case_as_target'

]

{ #category : 'Grail-Fixture' }
CaseAsTargetTestCase >> fixturePath [

	^ 'tests/python/case_as_target.py'

]
