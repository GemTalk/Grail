"An unstarted generator's, coroutine's or async generator's frame lists the
closure's free variables after its parameters, in co_freevars order, read
from the function's cells (PyGeneratorBase >> ___freeVariablesDo___:); a
write through f_locals sets the cell.  test_inspect's
test_getcoroutinelocals.

The test loads tests/python/generator_frame_free_variables.py and compares
every check with CPython's answer."
Class {
	#name : 'GeneratorFrameFreeVariablesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorFrameFreeVariablesTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
GeneratorFrameFreeVariablesTestCase >> fixtureModuleName [

	^ 'generator_frame_free_variables'

]

{ #category : 'Grail-Fixture' }
GeneratorFrameFreeVariablesTestCase >> fixturePath [

	^ 'tests/python/generator_frame_free_variables.py'

]

{ #category : 'Grail-Fixture' }
GeneratorFrameFreeVariablesTestCase >> fixtureResultsName [

	^ #'r'

]
