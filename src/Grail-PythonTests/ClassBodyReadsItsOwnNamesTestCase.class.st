"A class body reads the names it has bound itself, however it bound them (#3639)."
Class {
	#name : 'ClassBodyReadsItsOwnNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyReadsItsOwnNamesTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
ClassBodyReadsItsOwnNamesTestCase >> fixtureModuleName [

	^ 'class_body_reads_its_own_names'

]

{ #category : 'Grail-Fixture' }
ClassBodyReadsItsOwnNamesTestCase >> fixturePath [

	^ 'tests/python/class_body_reads_its_own_names.py'

]

{ #category : 'Grail-Fixture' }
ClassBodyReadsItsOwnNamesTestCase >> fixtureResultsName [

	^ #'r'

]
