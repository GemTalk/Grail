"isinstance and issubclass against an ABC keep their answers for the session,
as CPython's do (#1729).

The test loads tests/python/abc_check_memo.py and compares every check with
CPython's answer."
Class {
	#name : 'AbcCheckMemoTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AbcCheckMemoTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
AbcCheckMemoTestCase >> fixtureModuleName [

	^ 'abc_check_memo'

]

{ #category : 'Grail-Fixture' }
AbcCheckMemoTestCase >> fixturePath [

	^ 'tests/python/abc_check_memo.py'

]
