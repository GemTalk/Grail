"bytearray.hex(sep) refuses a resize while the separator's own __len__ runs
(#3822), and takes bytes_per_sep as CPython does: through __index__, before the
separator, and no larger than a C int.

The test loads tests/python/hex_separator_resizes.py and compares every check with CPython's
answer."
Class {
	#name : 'HexSeparatorResizesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
HexSeparatorResizesTestCase >> fixtureCheckCount [

	^ 62

]

{ #category : 'Grail-Fixture' }
HexSeparatorResizesTestCase >> fixtureModuleName [

	^ 'hex_separator_resizes'

]

{ #category : 'Grail-Fixture' }
HexSeparatorResizesTestCase >> fixturePath [

	^ 'tests/python/hex_separator_resizes.py'

]

{ #category : 'Grail-Fixture' }
HexSeparatorResizesTestCase >> fixtureResultsName [

	^ #'r'

]
