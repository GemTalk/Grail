"A source-decoding SyntaxError carries the line it is about.

``Non-UTF-8 code starting with ...'' and ``encoding problem: X with BOM'' give
the line they are about as their text, decoded as UTF-8 with errors='replace'
and without its line end, and count lines with universal newlines
(builtins >> ___signalNonUtf8Source___:, ___signalEncoding___:withBomIn:).
Grail gave the first no text, and the second the first line even when the
declaration was on the second.

The test loads tests/python/source_decoding_error_location.py and compares
every check with CPython's answer."
Class {
	#name : 'SourceDecodingErrorLocationTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SourceDecodingErrorLocationTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
SourceDecodingErrorLocationTestCase >> fixtureModuleName [

	^ 'source_decoding_error_location'

]

{ #category : 'Grail-Fixture' }
SourceDecodingErrorLocationTestCase >> fixturePath [

	^ 'tests/python/source_decoding_error_location.py'

]
