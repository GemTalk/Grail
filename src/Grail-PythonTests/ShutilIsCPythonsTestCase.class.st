"shutil is CPython's shutil.py (#3721)."
Class {
	#name : 'ShutilIsCPythonsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ShutilIsCPythonsTestCase >> fixtureCheckCount [

	^ 52

]

{ #category : 'Grail-Fixture' }
ShutilIsCPythonsTestCase >> fixtureModuleName [

	^ 'shutil_is_cpythons'

]

{ #category : 'Grail-Fixture' }
ShutilIsCPythonsTestCase >> fixturePath [

	^ 'tests/python/shutil_is_cpythons.py'

]

{ #category : 'Grail-Fixture' }
ShutilIsCPythonsTestCase >> fixtureResultsName [

	^ #'r'

]
