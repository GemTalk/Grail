"The pwd and grp modules, and the library code that asks them (#3956)."
Class {
	#name : 'PwdAndGrpTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PwdAndGrpTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
PwdAndGrpTestCase >> fixtureModuleName [

	^ 'pwd_and_grp'

]

{ #category : 'Grail-Fixture' }
PwdAndGrpTestCase >> fixturePath [

	^ 'tests/python/pwd_and_grp.py'

]
