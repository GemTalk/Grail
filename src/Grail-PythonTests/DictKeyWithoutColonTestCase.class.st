"
Tests for a dictionary key without its colon (issue #3272), in
tests/python/dict_key_without_colon.py (PythonParser >> ___parseDictKey___
and ___expectDictColonAfter___:).
"
Class {
	#name : 'DictKeyWithoutColonTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DictKeyWithoutColonTestCase >> fixtureCheckCount [

	^ 400

]

{ #category : 'Grail-Fixture' }
DictKeyWithoutColonTestCase >> fixtureModuleName [

	^ 'dict_key_without_colon'

]

{ #category : 'Grail-Fixture' }
DictKeyWithoutColonTestCase >> fixturePath [

	^ 'tests/python/dict_key_without_colon.py'

]

{ #category : 'Grail-Fixture' }
DictKeyWithoutColonTestCase >> fixtureResultsName [

	^ #'r'

]
