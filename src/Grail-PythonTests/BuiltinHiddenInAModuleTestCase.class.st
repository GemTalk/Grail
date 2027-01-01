"A global of an imported module hides a builtin, whenever it is stored (#3802)."
Class {
	#name : 'BuiltinHiddenInAModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinHiddenInAModuleTestCase >> fixtureCheckCount [

	^ 44

]

{ #category : 'Grail-Fixture' }
BuiltinHiddenInAModuleTestCase >> fixtureModuleName [

	^ 'builtin_hidden_in_a_module'

]

{ #category : 'Grail-Fixture' }
BuiltinHiddenInAModuleTestCase >> fixturePath [

	^ 'tests/python/builtin_hidden_in_a_module.py'

]

{ #category : 'Grail-Fixture' }
BuiltinHiddenInAModuleTestCase >> fixtureResultsName [

	^ #'r'

]
