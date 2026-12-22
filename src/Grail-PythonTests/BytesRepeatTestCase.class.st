"bytes * n and bytearray *= n copy the source by doubling (#2968).

Both copied the result a byte at a time, about 32 ns a byte, so a 1 MB
repeat took 33 ms where CPython takes tens of microseconds, and bytearray
*= n first copied the bytearray byte by byte and then extended it n - 1
times.  Now the source goes in with one primitive copy and the result
doubles what it holds, copying from itself.  The fixture checks every
answer against CPython's (each count, empty and longer sources, partial last
copies, the reflected n * b, an __index__ count, subclass result types,
refusals, *= under a live export) and that a 1 MB repeat costs about
what a 1 MB slice, one primitive copy, does.

The test loads tests/python/bytes_repeat.py and compares every check with
CPython's answer."
Class {
	#name : 'BytesRepeatTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BytesRepeatTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
BytesRepeatTestCase >> fixtureModuleName [

	^ 'bytes_repeat'

]

{ #category : 'Grail-Fixture' }
BytesRepeatTestCase >> fixturePath [

	^ 'tests/python/bytes_repeat.py'

]

{ #category : 'Grail-Fixture' }
BytesRepeatTestCase >> fixtureResultsName [

	^ #'r'

]
