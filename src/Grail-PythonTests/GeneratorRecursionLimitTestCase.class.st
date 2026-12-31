"
Endless recursion through generators, coroutines or async generators raises
RecursionError (#3452; PyGeneratorBase >> ___nestingDepth___).

The test loads tests/python/generator_recursion_limit.py and compares every
check with CPython's answer.
"
Class {
	#name : 'GeneratorRecursionLimitTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorRecursionLimitTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
GeneratorRecursionLimitTestCase >> fixtureModuleName [

	^ 'generator_recursion_limit'

]

{ #category : 'Grail-Fixture' }
GeneratorRecursionLimitTestCase >> fixturePath [

	^ 'tests/python/generator_recursion_limit.py'

]
