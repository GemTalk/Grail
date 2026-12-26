"A comprehension's unpacking target checks how many values it got, as an
assignment and a for statement do: too many or too few values raise
CPython's ValueError, where Grail used to drop the extra values or run off
the end of a short item with IndexError (#3170).

The test loads tests/python/comprehension_unpack_count.py and compares every
check with CPython's answer."
Class {
	#name : 'ComprehensionUnpackCountTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ComprehensionUnpackCountTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
ComprehensionUnpackCountTestCase >> fixtureModuleName [

	^ 'comprehension_unpack_count'

]

{ #category : 'Grail-Fixture' }
ComprehensionUnpackCountTestCase >> fixturePath [

	^ 'tests/python/comprehension_unpack_count.py'

]
