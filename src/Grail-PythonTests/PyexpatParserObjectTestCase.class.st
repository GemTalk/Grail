"Grail's pyexpat parser object behaves as CPython's: a closed attribute set
with bool flags, a character-data buffer measured in UTF-8 bytes, converted
input delivered in expat's 1024-byte pieces, text delivered at the end of
each Parse call, NotStandaloneHandler and UseForeignDTD, one document per
parser, the billion-laughs protection, and the encodings expat refuses.

The test loads tests/python/pyexpat_parser_object.py and compares every check
with CPython's answer."
Class {
	#name : 'PyexpatParserObjectTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PyexpatParserObjectTestCase >> fixtureCheckCount [

	^ 72

]

{ #category : 'Grail-Fixture' }
PyexpatParserObjectTestCase >> fixtureModuleName [

	^ 'pyexpat_parser_object'

]

{ #category : 'Grail-Fixture' }
PyexpatParserObjectTestCase >> fixturePath [

	^ 'tests/python/pyexpat_parser_object.py'

]

{ #category : 'Grail-Fixture' }
PyexpatParserObjectTestCase >> fixtureResultsName [

	^ #'r'

]
