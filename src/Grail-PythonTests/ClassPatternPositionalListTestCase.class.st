"Positional patterns after a class pattern's keyword patterns get CPython's
error (#3354): ``positional patterns follow keyword patterns'' covers all
of them, from the first to the last that parses, as CPython's
invalid_class_argument_pattern reads them (``','.pattern+''), and on a line
with a bracket never closed the error stands wherever that list ends short
of the end of the input (``case e(k=v, v, w) (''). Grail parsed only the
first, so the error covered that one, and the bracket was reported whenever
a comma followed it.

The test loads tests/python/class_pattern_positional_list.py and compares
every check with CPython's answer."
Class {
	#name : 'ClassPatternPositionalListTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassPatternPositionalListTestCase >> fixtureCheckCount [

	^ 51

]

{ #category : 'Grail-Fixture' }
ClassPatternPositionalListTestCase >> fixtureModuleName [

	^ 'class_pattern_positional_list'

]

{ #category : 'Grail-Fixture' }
ClassPatternPositionalListTestCase >> fixturePath [

	^ 'tests/python/class_pattern_positional_list.py'

]
