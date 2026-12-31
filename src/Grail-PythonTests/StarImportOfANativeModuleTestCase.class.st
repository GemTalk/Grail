"A star import of a module implemented in Smalltalk binds its values as values,
not as functions (#3670): ``from math import *'' made pi a function."
Class {
	#name : 'StarImportOfANativeModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarImportOfANativeModuleTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
StarImportOfANativeModuleTestCase >> fixtureModuleName [

	^ 'star_import_of_a_native_module'

]

{ #category : 'Grail-Fixture' }
StarImportOfANativeModuleTestCase >> fixturePath [

	^ 'tests/python/star_import_of_a_native_module.py'

]

{ #category : 'Grail-Fixture' }
StarImportOfANativeModuleTestCase >> fixtureResultsName [

	^ #'r'

]
