"A file's seek(), read(), readline(), readlines(), truncate(), read1() and
peek() take their sizes and offsets as CPython does (#3245): an int or an
object with __index__, and a TypeError for a float, a str or a list.  They
used to reach the GsFile as they came, so f.seek(0.0) ended the program with
an OutOfRange no except can catch.  A seek also refuses what lseek and the
buffered and text files refuse: a negative position or whence, and a nonzero
relative seek on a text file.

The test loads tests/python/file_integer_arguments.py and compares every
check with CPython's answer."
Class {
	#name : 'FileIntegerArgumentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FileIntegerArgumentsTestCase >> fixtureCheckCount [

	^ 66

]

{ #category : 'Grail-Fixture' }
FileIntegerArgumentsTestCase >> fixtureModuleName [

	^ 'file_integer_arguments'

]

{ #category : 'Grail-Fixture' }
FileIntegerArgumentsTestCase >> fixturePath [

	^ 'tests/python/file_integer_arguments.py'

]

{ #category : 'Grail-Fixture' }
FileIntegerArgumentsTestCase >> fixtureResultsName [

	^ #'r'

]
