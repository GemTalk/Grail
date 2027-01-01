"
Tests for ``f(a for a in b, c d)'' (issue #3501), in
tests/python/arguments_after_generator.py (PythonParser >>
___checkArgumentsAfterGenerator___).
"
Class {
	#name : 'ArgumentsAfterGeneratorTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ArgumentsAfterGeneratorTestCase >> fixtureCheckCount [

	^ 350

]

{ #category : 'Grail-Fixture' }
ArgumentsAfterGeneratorTestCase >> fixtureModuleName [

	^ 'arguments_after_generator'

]

{ #category : 'Grail-Fixture' }
ArgumentsAfterGeneratorTestCase >> fixturePath [

	^ 'tests/python/arguments_after_generator.py'

]

{ #category : 'Grail-Fixture' }
ArgumentsAfterGeneratorTestCase >> fixtureResultsName [

	^ #'r'

]
