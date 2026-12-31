"A bytes pattern searches anything with a buffer: an array.array, a memoryview,
an instance with __buffer__.  A compiled pattern's methods refused them all
(expected string or bytes-like object, got 'memoryview').

The test loads tests/python/re_any_buffer.py and compares every check with
CPython's answer."
Class {
	#name : 'ReAnyBufferTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ReAnyBufferTestCase >> fixtureCheckCount [

	^ 119

]

{ #category : 'Grail-Fixture' }
ReAnyBufferTestCase >> fixtureModuleName [

	^ 're_any_buffer'

]

{ #category : 'Grail-Fixture' }
ReAnyBufferTestCase >> fixturePath [

	^ 'tests/python/re_any_buffer.py'

]
