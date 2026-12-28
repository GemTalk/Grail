"In a case pattern, ``_'' is always the whole wildcard: CPython's
closed_pattern tries wildcard_pattern before value_pattern and
class_pattern, and an ordered choice never goes back once one has
succeeded (#3415).  Grail read ``_'' followed by ``.'' or ``('' as the head
of a value or class pattern, so ``case _.y:'' and ``case _():'' compiled,
where CPython has plain invalid syntax at the token after the ``_''.  A
mapping key takes attr directly, so ``case {_.z: 1}:'' stays valid.

The test loads tests/python/case_wildcard.py and compares every check with
CPython's answer."
Class {
	#name : 'CaseWildcardTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CaseWildcardTestCase >> fixtureCheckCount [

	^ 30

]

{ #category : 'Grail-Fixture' }
CaseWildcardTestCase >> fixtureModuleName [

	^ 'case_wildcard'

]

{ #category : 'Grail-Fixture' }
CaseWildcardTestCase >> fixturePath [

	^ 'tests/python/case_wildcard.py'

]
