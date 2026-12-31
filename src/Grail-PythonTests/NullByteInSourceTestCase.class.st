"A module whose file holds a null byte is refused, in a comment or a string as
in code, and before anything in the file is decoded or parsed.  Grail imported
one whose null was in a comment or a string.

The test loads tests/python/null_byte_in_source.py and compares every check
with CPython's answer.  A script, which is refused with the line of the null, is
checked in tests/scripts/test_grail_launcher.sh."
Class {
	#name : 'NullByteInSourceTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NullByteInSourceTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
NullByteInSourceTestCase >> fixtureModuleName [

	^ 'null_byte_in_source'

]

{ #category : 'Grail-Fixture' }
NullByteInSourceTestCase >> fixturePath [

	^ 'tests/python/null_byte_in_source.py'

]
