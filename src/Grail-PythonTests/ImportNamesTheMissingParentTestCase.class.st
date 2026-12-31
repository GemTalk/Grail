"A failed import of a dotted name names the first package that is missing (#3809)."
Class {
	#name : 'ImportNamesTheMissingParentTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportNamesTheMissingParentTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
ImportNamesTheMissingParentTestCase >> fixtureModuleName [

	^ 'import_names_the_missing_parent'

]

{ #category : 'Grail-Fixture' }
ImportNamesTheMissingParentTestCase >> fixturePath [

	^ 'tests/python/import_names_the_missing_parent.py'

]

{ #category : 'Grail-Fixture' }
ImportNamesTheMissingParentTestCase >> fixtureResultsName [

	^ #'r'

]
