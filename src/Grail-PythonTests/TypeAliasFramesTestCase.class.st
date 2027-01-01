"
A type alias's value is computed in a frame named for the alias (issue #2568).
"
Class {
	#name : 'TypeAliasFramesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TypeAliasFramesTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
TypeAliasFramesTestCase >> fixtureModuleName [

	^ 'type_alias_frames'

]

{ #category : 'Grail-Fixture' }
TypeAliasFramesTestCase >> fixturePath [

	^ 'tests/python/type_alias_frames.py'

]

{ #category : 'Grail-Fixture' }
TypeAliasFramesTestCase >> fixtureResultsName [

	^ #'r'

]
