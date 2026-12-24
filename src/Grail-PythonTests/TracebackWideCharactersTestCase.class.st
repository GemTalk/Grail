"A traceback's caret row counts an East Asian wide or fullwidth character
(日, ｗ, most emoji) as two columns, as CPython's renderer does
(traceback._display_width).  Grail counted characters, so on a line holding
wide characters the carets started early and stopped short (#3069).

The test loads tests/python/traceback_wide_characters.py and compares every
check with CPython's answer."
Class {
	#name : 'TracebackWideCharactersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TracebackWideCharactersTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
TracebackWideCharactersTestCase >> fixtureModuleName [

	^ 'traceback_wide_characters'

]

{ #category : 'Grail-Fixture' }
TracebackWideCharactersTestCase >> fixturePath [

	^ 'tests/python/traceback_wide_characters.py'

]
