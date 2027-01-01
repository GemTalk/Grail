"
Tests for a dictionary's own error after a walrus or a with target
(issue #3706), in tests/python/dict_error_after_walrus.py
(PythonParser >> ___parseStatementHead___, ___refuseWalrusTarget___:at:,
___rejectWithTargetFrom___:).
"
Class {
	#name : 'DictErrorAfterWalrusTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DictErrorAfterWalrusTestCase >> fixtureCheckCount [

	^ 165

]

{ #category : 'Grail-Fixture' }
DictErrorAfterWalrusTestCase >> fixtureModuleName [

	^ 'dict_error_after_walrus'

]

{ #category : 'Grail-Fixture' }
DictErrorAfterWalrusTestCase >> fixturePath [

	^ 'tests/python/dict_error_after_walrus.py'

]

{ #category : 'Grail-Fixture' }
DictErrorAfterWalrusTestCase >> fixtureResultsName [

	^ #'r'

]
