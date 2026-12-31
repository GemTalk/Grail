"tarfile is CPython's tarfile.py (#3746)."
Class {
	#name : 'TarfileIsCPythonsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TarfileIsCPythonsTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
TarfileIsCPythonsTestCase >> fixtureModuleName [

	^ 'tarfile_is_cpythons'

]

{ #category : 'Grail-Fixture' }
TarfileIsCPythonsTestCase >> fixturePath [

	^ 'tests/python/tarfile_is_cpythons.py'

]

{ #category : 'Grail-Fixture' }
TarfileIsCPythonsTestCase >> fixtureResultsName [

	^ #'r'

]
