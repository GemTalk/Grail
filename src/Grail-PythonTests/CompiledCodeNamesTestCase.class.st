"
The co_names of a compile() result: every name the source's code takes by name, in CPython's order, with the ones its compiler adds (CompileOrderModuleNames, #4148).  numexpr reads an expression's variables from it.
"
Class {
	#name : 'CompiledCodeNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CompiledCodeNamesTestCase >> fixtureCheckCount [

	^ 152

]

{ #category : 'Grail-Fixture' }
CompiledCodeNamesTestCase >> fixtureModuleName [

	^ 'compiled_code_names'

]

{ #category : 'Grail-Fixture' }
CompiledCodeNamesTestCase >> fixturePath [

	^ 'tests/python/compiled_code_names.py'

]

{ #category : 'Grail-Fixture' }
CompiledCodeNamesTestCase >> fixtureResultsName [

	^ #'r'

]
