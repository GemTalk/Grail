"A generator's, coroutine's or async generator's frame runs on its
function's code, so ``f_code is f.__code__'' inside the body, its
co_qualname is the def's, and a traceback or stack entry is named for the
def.  A def Grail compiles to a block -- a nested one, a PEP 695 generic one,
an exec'd one -- got a stand-in code: the qualname lost its ``<locals>''
part, a traceback named the enclosing function or the type-parameter scope,
and under IR a generic generator method was named for the class-body helper
(#2914).

The test loads tests/python/generator_frame_code.py and compares every check
with CPython's answer."
Class {
	#name : 'GeneratorFrameCodeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorFrameCodeTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
GeneratorFrameCodeTestCase >> fixtureModuleName [

	^ 'generator_frame_code'

]

{ #category : 'Grail-Fixture' }
GeneratorFrameCodeTestCase >> fixturePath [

	^ 'tests/python/generator_frame_code.py'

]
