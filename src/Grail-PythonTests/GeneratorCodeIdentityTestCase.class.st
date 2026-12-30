"A generator's, coroutine's or async generator's code object IS its
function's __code__, and the body's frame runs on it.  A def Grail compiles
to a method -- at module level, in a class body, a classmethod or
staticmethod -- answered a second code object that agreed with __code__
field by field (#3560), and a generator lambda had no gi_code at all, no
parameters in its unstarted frame and, under IR, a frame named for the
enclosing function (#3154).

The test loads tests/python/generator_code_identity.py and compares every
check with CPython's answer."
Class {
	#name : 'GeneratorCodeIdentityTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorCodeIdentityTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
GeneratorCodeIdentityTestCase >> fixtureModuleName [

	^ 'generator_code_identity'

]

{ #category : 'Grail-Fixture' }
GeneratorCodeIdentityTestCase >> fixturePath [

	^ 'tests/python/generator_code_identity.py'

]
