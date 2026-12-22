"format() with a lone surrogate as the spec's fill character, or in the str
being formatted, as in CPython (#2883).  The format engine works in GemStone
strings, which cannot hold a surrogate, so it formats copies with a
placeholder character standing in for each one and restores the answer
(builtins >> ___formatThroughPlaceholders___:spec:with:).  The two refusals
that quote the spec are restored too.

The test loads tests/python/format_surrogate_fill.py and compares every
check with CPython's answer."
Class {
	#name : 'FormatSurrogateFillTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FormatSurrogateFillTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
FormatSurrogateFillTestCase >> fixtureModuleName [

	^ 'format_surrogate_fill'

]

{ #category : 'Grail-Fixture' }
FormatSurrogateFillTestCase >> fixturePath [

	^ 'tests/python/format_surrogate_fill.py'

]
