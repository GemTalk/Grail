"An attribute that spans lines is blamed from its name, as in CPython
(update_start_location_to_match_attr): ``(None\n    .method)'' underlines
``method'' on the second line, and a method call's frame starts at the
method's name.  Grail blamed the whole expression from its first line.

The test loads tests/python/multiline_attribute_span.py and compares every
check with CPython's answer."
Class {
	#name : 'MultilineAttributeSpanTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MultilineAttributeSpanTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
MultilineAttributeSpanTestCase >> fixtureModuleName [

	^ 'multiline_attribute_span'

]

{ #category : 'Grail-Fixture' }
MultilineAttributeSpanTestCase >> fixturePath [

	^ 'tests/python/multiline_attribute_span.py'

]
