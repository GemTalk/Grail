"A generator's, coroutine's or async generator's frame has every parameter,
before the first next() and after it, each with its own value: the lazy
wrapper reads every parameter (FunctionDefAst >> ___printParameterCaptureOn___:
and its IR twin), so GemStone keeps each in a context the frame can name.
test_inspect's test_getgeneratorlocals and test_getasyncgenlocals.

The test loads tests/python/generator_frame_has_every_parameter.py and
compares every check with CPython's answer."
Class {
	#name : 'GeneratorFrameHasEveryParameterTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorFrameHasEveryParameterTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
GeneratorFrameHasEveryParameterTestCase >> fixtureModuleName [

	^ 'generator_frame_has_every_parameter'

]

{ #category : 'Grail-Fixture' }
GeneratorFrameHasEveryParameterTestCase >> fixturePath [

	^ 'tests/python/generator_frame_has_every_parameter.py'

]

{ #category : 'Grail-Fixture' }
GeneratorFrameHasEveryParameterTestCase >> fixtureResultsName [

	^ #'r'

]
