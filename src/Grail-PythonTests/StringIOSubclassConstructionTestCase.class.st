"A subclass of io.StringIO or io.BytesIO is constructed as CPython builds it:
the built-in's __new__ ignores the arguments and __init__ reads them, so a
subclass with an __init__ of its own may take any arguments it likes
(test_urllib2's MockResponse), and one without binds the built-in's whole
signature, keywords and StringIO's newline included.

The test loads tests/python/stringio_subclass_construction.py and compares
every check with CPython's answer."
Class {
	#name : 'StringIOSubclassConstructionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StringIOSubclassConstructionTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
StringIOSubclassConstructionTestCase >> fixtureModuleName [

	^ 'stringio_subclass_construction'

]

{ #category : 'Grail-Fixture' }
StringIOSubclassConstructionTestCase >> fixturePath [

	^ 'tests/python/stringio_subclass_construction.py'

]

{ #category : 'Grail-Fixture' }
StringIOSubclassConstructionTestCase >> fixtureResultsName [

	^ #'r'

]
