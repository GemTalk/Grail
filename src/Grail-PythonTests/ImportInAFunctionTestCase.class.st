"
An import statement in a function, of a module already loaded, is answered from
sys.modules (#3378; importlib class >> ___loadedModuleFor___:).

The test loads tests/python/import_in_a_function.py and compares every check
with CPython's answer.
"
Class {
	#name : 'ImportInAFunctionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportInAFunctionTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
ImportInAFunctionTestCase >> fixtureModuleName [

	^ 'import_in_a_function'

]

{ #category : 'Grail-Fixture' }
ImportInAFunctionTestCase >> fixturePath [

	^ 'tests/python/import_in_a_function.py'

]
