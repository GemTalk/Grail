"A star import of a native module binds its names over the builtins (#3741)."
Class {
	#name : 'StarImportOverBuiltinsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarImportOverBuiltinsTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
StarImportOverBuiltinsTestCase >> fixtureModuleName [

	^ 'star_import_over_builtins'

]

{ #category : 'Grail-Fixture' }
StarImportOverBuiltinsTestCase >> fixturePath [

	^ 'tests/python/star_import_over_builtins.py'

]

{ #category : 'Grail-Fixture' }
StarImportOverBuiltinsTestCase >> fixtureResultsName [

	^ #'r'

]
