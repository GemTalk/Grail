"
A suspended generator does not keep the value it last yielded (#3966;
PyGeneratorBase >> ___handOver___:).

The test loads tests/python/generator_lets_go_of_yielded.py and compares every
check with CPython's answer.
"
Class {
	#name : 'GeneratorLetsGoTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorLetsGoTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
GeneratorLetsGoTestCase >> fixtureModuleName [

	^ 'generator_lets_go_of_yielded'

]

{ #category : 'Grail-Fixture' }
GeneratorLetsGoTestCase >> fixturePath [

	^ 'tests/python/generator_lets_go_of_yielded.py'

]
