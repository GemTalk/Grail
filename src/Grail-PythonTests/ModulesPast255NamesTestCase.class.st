"A module made by hand holds more than 255 names (#3711)."
Class {
	#name : 'ModulesPast255NamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModulesPast255NamesTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
ModulesPast255NamesTestCase >> fixtureModuleName [

	^ 'modules_past_255_names'

]

{ #category : 'Grail-Fixture' }
ModulesPast255NamesTestCase >> fixturePath [

	^ 'tests/python/modules_past_255_names.py'

]

{ #category : 'Grail-Fixture' }
ModulesPast255NamesTestCase >> fixtureResultsName [

	^ #'r'

]
