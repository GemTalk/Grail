"
Tests for a generator expression as a class's base (issue #4041), in
tests/python/generator_class_base.py
(PythonParser >> parseClassDefWithDecorators:).
"
Class {
	#name : 'GeneratorClassBaseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorClassBaseTestCase >> fixtureCheckCount [

	^ 130

]

{ #category : 'Grail-Fixture' }
GeneratorClassBaseTestCase >> fixtureModuleName [

	^ 'generator_class_base'

]

{ #category : 'Grail-Fixture' }
GeneratorClassBaseTestCase >> fixturePath [

	^ 'tests/python/generator_class_base.py'

]

{ #category : 'Grail-Fixture' }
GeneratorClassBaseTestCase >> fixtureResultsName [

	^ #'r'

]
