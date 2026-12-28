"str() of an int or float subclass's instance is its repr(), and of a bytes
or bytearray subclass's the bytes' own rendering, as in CPython (#3396).
CPython's int and float have no __str__ of their own, so object's calls
repr() and a subclass's __repr__ shows; bytes and bytearray have one that
renders the bytes.  Grail answered the number's string, ignoring the
subclass's __repr__, and called it for bytes.  IntEnum and IntFlag members
still str as their int.

The test loads tests/python/str_of_a_number_or_bytes_subclass.py and compares
every check with CPython's answer."
Class {
	#name : 'StrOfNumberOrBytesSubclassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StrOfNumberOrBytesSubclassTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
StrOfNumberOrBytesSubclassTestCase >> fixtureModuleName [

	^ 'str_of_a_number_or_bytes_subclass'

]

{ #category : 'Grail-Fixture' }
StrOfNumberOrBytesSubclassTestCase >> fixturePath [

	^ 'tests/python/str_of_a_number_or_bytes_subclass.py'

]

{ #category : 'Grail-Fixture' }
StrOfNumberOrBytesSubclassTestCase >> fixtureResultsName [

	^ #'r'

]
