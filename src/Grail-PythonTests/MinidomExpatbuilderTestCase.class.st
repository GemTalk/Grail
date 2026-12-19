"xml.dom.minidom parses, through xml.dom.expatbuilder and Grail's pyexpat.

minidom.parseString raised ImportError: expatbuilder was the one xml.dom module
not vendored.  It is CPython 3.14.8's, and needed pyexpat's parser to carry the
intern dict CPython's ParserCreate gives it.

The test loads tests/python/minidom_expatbuilder.py and compares every check with
CPython's answer."
Class {
	#name : 'MinidomExpatbuilderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MinidomExpatbuilderTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
MinidomExpatbuilderTestCase >> fixtureModuleName [

	^ 'minidomexpatbuilder'

]

{ #category : 'Grail-Fixture' }
MinidomExpatbuilderTestCase >> fixturePath [

	^ 'tests/python/minidom_expatbuilder.py'

]
