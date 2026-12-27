"sys.intern answers the canonical str for any str.  asSymbol of a str with a
character above U+00FF answers a DoubleByteSymbol (a QuadByteSymbol above
U+FFFF), which is not a Symbol, and only Symbol understood the message
sys.intern sends next, so the program ended (#3389).

The test loads tests/python/sys_intern_multibyte.py and compares every check
with CPython's answer."
Class {
	#name : 'SysInternMultibyteTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SysInternMultibyteTestCase >> fixtureCheckCount [

	^ 4

]

{ #category : 'Grail-Fixture' }
SysInternMultibyteTestCase >> fixtureModuleName [

	^ 'sys_intern_multibyte'

]

{ #category : 'Grail-Fixture' }
SysInternMultibyteTestCase >> fixturePath [

	^ 'tests/python/sys_intern_multibyte.py'

]
