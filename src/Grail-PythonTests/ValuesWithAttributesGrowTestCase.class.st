"An instance of a list, dict or bytearray subclass with two or more attributes
grows past a page (#4084).  The attributes are dynamic instVars on the same
object, and the VM does that step wrongly: append() and a dict store ended the
program with error 2484, and insert(), extend(), += and a slice assignment
left a damaged object that crashed the gem at a later scavenge.  See object >>
___withoutAttributesDo___: and PyDict >> rebuildTable:.

The test loads tests/python/values_with_attributes_grow.py and compares every
check with CPython's answer."
Class {
	#name : 'ValuesWithAttributesGrowTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ValuesWithAttributesGrowTestCase >> fixtureCheckCount [

	^ 44

]

{ #category : 'Grail-Fixture' }
ValuesWithAttributesGrowTestCase >> fixtureModuleName [

	^ 'values_with_attributes_grow'

]

{ #category : 'Grail-Fixture' }
ValuesWithAttributesGrowTestCase >> fixturePath [

	^ 'tests/python/values_with_attributes_grow.py'

]

{ #category : 'Grail-Fixture' }
ValuesWithAttributesGrowTestCase >> fixtureResultsName [

	^ #'r'

]
