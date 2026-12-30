"
A bare eval() or exec() in source that eval() or exec() is running uses that
source's own namespaces (#3616).

The test loads tests/python/nested_bare_eval.py and compares every check with
CPython's answer.
"
Class {
	#name : 'NestedBareEvalTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NestedBareEvalTestCase >> fixtureCheckCount [

	^ 38

]

{ #category : 'Grail-Fixture' }
NestedBareEvalTestCase >> fixtureModuleName [

	^ 'nested_bare_eval'

]

{ #category : 'Grail-Fixture' }
NestedBareEvalTestCase >> fixturePath [

	^ 'tests/python/nested_bare_eval.py'

]
