"__dict__ and __doc__ that a class body ASSIGNS, a property or any other value,
read through an instance as CPython reads them, over each built-in base (#3953).

The test loads tests/python/assigned_dict_and_doc.py and compares every check
with CPython's answer."
Class {
	#name : 'AssignedDictAndDocTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AssignedDictAndDocTestCase >> fixtureCheckCount [

	^ 208

]

{ #category : 'Grail-Fixture' }
AssignedDictAndDocTestCase >> fixtureModuleName [

	^ 'assigned_dict_and_doc'

]

{ #category : 'Grail-Fixture' }
AssignedDictAndDocTestCase >> fixturePath [

	^ 'tests/python/assigned_dict_and_doc.py'

]

{ #category : 'Grail-Fixture' }
AssignedDictAndDocTestCase >> fixtureResultsName [

	^ #'r'

]
