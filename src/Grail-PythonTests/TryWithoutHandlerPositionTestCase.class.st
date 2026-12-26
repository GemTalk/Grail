"A try with no handler, reported where CPython reports it: at the token after
the try's body, the one CPython's lookahead for ``except'' or ``finally''
read.  At a DEDENT, where the try ends the block around it too, that is after
the indentation of the line it returns to, with end_offset -1; at the end of
the input it is after the last character of the last line read.  Grail
walked back to the newline ending the body whatever followed it (#3231).

The test loads tests/python/try_without_handler_position.py and compares
every check with CPython's answer."
Class {
	#name : 'TryWithoutHandlerPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TryWithoutHandlerPositionTestCase >> fixtureCheckCount [

	^ 49

]

{ #category : 'Grail-Fixture' }
TryWithoutHandlerPositionTestCase >> fixtureModuleName [

	^ 'try_without_handler_position'

]

{ #category : 'Grail-Fixture' }
TryWithoutHandlerPositionTestCase >> fixturePath [

	^ 'tests/python/try_without_handler_position.py'

]
