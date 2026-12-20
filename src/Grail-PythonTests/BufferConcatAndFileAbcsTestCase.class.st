"bytes + any buffer (a memoryview, an array.array) concatenates, as
CPython's bytes_concat does, and the files open() answers are instances of
io.IOBase, a text file of io.TextIOBase too.  CPython's http.client relies on
both: send() of an array, and a text-file request body.

The test loads tests/python/buffer_concat_and_file_abcs.py and compares every
check with CPython's answer."
Class {
	#name : 'BufferConcatAndFileAbcsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BufferConcatAndFileAbcsTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
BufferConcatAndFileAbcsTestCase >> fixtureModuleName [

	^ 'buffer_concat_and_file_abcs'

]

{ #category : 'Grail-Fixture' }
BufferConcatAndFileAbcsTestCase >> fixturePath [

	^ 'tests/python/buffer_concat_and_file_abcs.py'

]

{ #category : 'Grail-Fixture' }
BufferConcatAndFileAbcsTestCase >> fixtureResultsName [

	^ #'r'

]
