"A mapping pattern's key is a literal or a dotted name: CPython's
key_value_pattern takes ``literal_expr | attr'', and attr needs a dot
(#3384).  Grail took a bare name as a key too, so ``case {y: 1}:'' parsed
and its compiler refused it with ``mapping pattern keys may only match
literals and attribute lookups'' over the whole pattern, ``case {y:'' was
``'{' was never closed'', and a missing colon was ``expected ':'''.  In
CPython each is plain invalid syntax at the token after the name.

The test loads tests/python/case_mapping_key.py and compares every check
with CPython's answer."
Class {
	#name : 'CaseMappingKeyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CaseMappingKeyTestCase >> fixtureCheckCount [

	^ 43

]

{ #category : 'Grail-Fixture' }
CaseMappingKeyTestCase >> fixtureModuleName [

	^ 'case_mapping_key'

]

{ #category : 'Grail-Fixture' }
CaseMappingKeyTestCase >> fixturePath [

	^ 'tests/python/case_mapping_key.py'

]
