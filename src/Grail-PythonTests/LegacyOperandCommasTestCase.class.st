"After a name that is not called, CPython's error pass tries
invalid_legacy_expression, ``a=NAME !'(' b=star_expressions'', for any name, and
star_expressions reads on across commas: a bracket a later operand opens and the
source never closes, or a call it leaves open, is reported as never closed.
``foo a, (b'' is ``'(' was never closed''; Grail read only the first operand and
said invalid syntax at it (#3520).

The test loads tests/python/legacy_operand_commas.py and compares every check
with CPython's answer."
Class {
	#name : 'LegacyOperandCommasTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LegacyOperandCommasTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
LegacyOperandCommasTestCase >> fixtureModuleName [

	^ 'legacy_operand_commas'

]

{ #category : 'Grail-Fixture' }
LegacyOperandCommasTestCase >> fixturePath [

	^ 'tests/python/legacy_operand_commas.py'

]
