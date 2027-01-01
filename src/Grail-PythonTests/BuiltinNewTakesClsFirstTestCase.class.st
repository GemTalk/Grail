"X.__new__(cls, *args) of a built-in type, read off it or reached through super() (#3845, #3672, #3323, #2793)."
Class {
	#name : 'BuiltinNewTakesClsFirstTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinNewTakesClsFirstTestCase >> fixtureCheckCount [

	^ 401

]

{ #category : 'Grail-Fixture' }
BuiltinNewTakesClsFirstTestCase >> fixtureModuleName [

	^ 'builtin_new_takes_cls_first'

]

{ #category : 'Grail-Fixture' }
BuiltinNewTakesClsFirstTestCase >> fixturePath [

	^ 'tests/python/builtin_new_takes_cls_first.py'

]

{ #category : 'Grail-Fixture' }
BuiltinNewTakesClsFirstTestCase >> fixtureResultsName [

	^ #'r'

]
