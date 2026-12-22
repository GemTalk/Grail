"A bytes or bytearray subclass's methods answer the base type (#2999).

CPython builds every new result of a bytes method as a bytes and of a
bytearray method as a bytearray, whatever subclass the receiver is.  Grail
allocated most results with the receiver's own class, so +, %, the strips,
removeprefix/removesuffix, replace, partition/rpartition, split, rsplit,
splitlines, the padding methods, expandtabs and the case methods answered
the subclass, and the whitespace split answered bytes even for a bytearray.
The fixture records the type and bytes of every method's answer for a bytes
and a bytearray subclass and for plain bytes and bytearray, and pins the
identities CPython hands back: an unchanged exact bytes is answered itself,
partition answers an immutable receiver itself when the separator is
missing, and the separator it answers is the argument for bytes and a new
bytearray for a bytearray.

The test loads tests/python/bytes_subclass_results.py and compares every
check with CPython's answer."
Class {
	#name : 'BytesSubclassResultsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BytesSubclassResultsTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
BytesSubclassResultsTestCase >> fixtureModuleName [

	^ 'bytes_subclass_results'

]

{ #category : 'Grail-Fixture' }
BytesSubclassResultsTestCase >> fixturePath [

	^ 'tests/python/bytes_subclass_results.py'

]

{ #category : 'Grail-Fixture' }
BytesSubclassResultsTestCase >> fixtureResultsName [

	^ #'r'

]
