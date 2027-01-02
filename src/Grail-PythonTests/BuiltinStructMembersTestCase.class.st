"
Struct members of built-in types, read off the class: SyntaxError's fields, ImportError.msg, and the struct sequences' fields with their docstrings (#3082).
"
Class {
	#name : 'BuiltinStructMembersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinStructMembersTestCase >> fixtureCheckCount [

	^ 95

]

{ #category : 'Grail-Fixture' }
BuiltinStructMembersTestCase >> fixtureModuleName [

	^ 'builtin_struct_members'

]

{ #category : 'Grail-Fixture' }
BuiltinStructMembersTestCase >> fixturePath [

	^ 'tests/python/builtin_struct_members.py'

]

{ #category : 'Grail-Fixture' }
BuiltinStructMembersTestCase >> fixtureResultsName [

	^ #'r'

]
