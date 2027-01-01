"A valid ``print -1'' before a syntax error is ``Missing parentheses in call
to 'print''', because CPython parses the source again with its error rules on
(#3785).  Grail reported the later error.

The test loads tests/python/print_hint_earlier.py and compares every check
with CPython's answer."
Class {
	#name : 'PrintHintEarlierTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PrintHintEarlierTestCase >> fixtureCheckCount [

	^ 78

]

{ #category : 'Grail-Fixture' }
PrintHintEarlierTestCase >> fixtureModuleName [

	^ 'print_hint_earlier'

]

{ #category : 'Grail-Fixture' }
PrintHintEarlierTestCase >> fixturePath [

	^ 'tests/python/print_hint_earlier.py'

]
