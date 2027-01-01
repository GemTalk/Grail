"A class that type() or the functional Enum API makes has a __module__ of its
own, also on a built-in base from another module (#3944).

The test loads tests/python/module_of_made_classes.py and compares every check
with CPython's answer."
Class {
	#name : 'ModuleOfMadeClassesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleOfMadeClassesTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
ModuleOfMadeClassesTestCase >> fixtureModuleName [

	^ 'module_of_made_classes'

]

{ #category : 'Grail-Fixture' }
ModuleOfMadeClassesTestCase >> fixturePath [

	^ 'tests/python/module_of_made_classes.py'

]

{ #category : 'Grail-Fixture' }
ModuleOfMadeClassesTestCase >> fixtureResultsName [

	^ #r

]
