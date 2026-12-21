"A text file reads and writes line endings as open()'s newline argument
says (#2902): universal newlines under None and '', translation of each \n
written under '\r' and '\r\n', the newlines attribute, CPython's refusals
of an illegal newline, and read(n) answering n characters.

The test loads tests/python/text_file_newlines.py and compares every check
with CPython's answer."
Class {
	#name : 'TextFileNewlinesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TextFileNewlinesTestCase >> fixtureCheckCount [

	^ 33

]

{ #category : 'Grail-Fixture' }
TextFileNewlinesTestCase >> fixtureModuleName [

	^ 'text_file_newlines'

]

{ #category : 'Grail-Fixture' }
TextFileNewlinesTestCase >> fixturePath [

	^ 'tests/python/text_file_newlines.py'

]
