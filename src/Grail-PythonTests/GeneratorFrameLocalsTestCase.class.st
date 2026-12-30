"
A generator's frame has all of the variables its body has bound (#3632;
PyGeneratorBase >> ___addCapturedLocalsTo___:).

The test loads tests/python/generator_frame_locals.py and compares every check
with CPython's answer.
"
Class {
	#name : 'GeneratorFrameLocalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorFrameLocalsTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
GeneratorFrameLocalsTestCase >> fixtureModuleName [

	^ 'generator_frame_locals'

]

{ #category : 'Grail-Fixture' }
GeneratorFrameLocalsTestCase >> fixturePath [

	^ 'tests/python/generator_frame_locals.py'

]
