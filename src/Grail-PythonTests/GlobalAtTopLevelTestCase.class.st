"A module-level ``global x'' changes nothing about how x is bound (#3793)."
Class {
	#name : 'GlobalAtTopLevelTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GlobalAtTopLevelTestCase >> fixtureCheckCount [

	^ 37

]

{ #category : 'Grail-Fixture' }
GlobalAtTopLevelTestCase >> fixtureModuleName [

	^ 'global_at_top_level'

]

{ #category : 'Grail-Fixture' }
GlobalAtTopLevelTestCase >> fixturePath [

	^ 'tests/python/global_at_top_level.py'

]

{ #category : 'Grail-Fixture' }
GlobalAtTopLevelTestCase >> fixtureResultsName [

	^ #'r'

]
