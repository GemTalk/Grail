"re.sub with a plain replacement keeps null characters (#3737) and raises
TypeError for a replacement of the wrong type (#3736).

The test loads tests/python/re_sub_nulls_and_types.py and compares every check
with CPython's answer."
Class {
	#name : 'ReSubNullsAndTypesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ReSubNullsAndTypesTestCase >> fixtureCheckCount [

	^ 31

]

{ #category : 'Grail-Fixture' }
ReSubNullsAndTypesTestCase >> fixtureModuleName [

	^ 're_sub_nulls_and_types'

]

{ #category : 'Grail-Fixture' }
ReSubNullsAndTypesTestCase >> fixturePath [

	^ 'tests/python/re_sub_nulls_and_types.py'

]
