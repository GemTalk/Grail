"
The StopIteration of a spent built-in iterator has a __context__, a traceback
and no arguments, as any other exception the runtime raises.

The test loads tests/python/iterator_end_exception.py and compares every check
with CPython's answer.
"
Class {
	#name : 'IteratorEndExceptionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IteratorEndExceptionTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
IteratorEndExceptionTestCase >> fixtureModuleName [

	^ 'iterator_end_exception'

]

{ #category : 'Grail-Fixture' }
IteratorEndExceptionTestCase >> fixturePath [

	^ 'tests/python/iterator_end_exception.py'

]
