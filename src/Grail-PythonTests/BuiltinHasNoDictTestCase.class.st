"
A built-in function has no __dict__, and so takes no attribute (#3623).

The test loads tests/python/builtin_has_no_dict.py and compares every check
with CPython's answer.
"
Class {
	#name : 'BuiltinHasNoDictTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinHasNoDictTestCase >> fixtureCheckCount [

	^ 46

]

{ #category : 'Grail-Fixture' }
BuiltinHasNoDictTestCase >> fixtureModuleName [

	^ 'builtin_has_no_dict'

]

{ #category : 'Grail-Fixture' }
BuiltinHasNoDictTestCase >> fixturePath [

	^ 'tests/python/builtin_has_no_dict.py'

]
