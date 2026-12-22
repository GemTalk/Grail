"A ``def _'' and a ``class _'' are named ``_'': their __name__, __qualname__,
co_name and co_qualname, and the qualnames of what is defined inside them,
showed the parser's ``___unused___'' / ``___unusedN___'' spelling (#2854).

The test loads tests/python/underscore_def_class_names.py and compares every
check with CPython's answer."
Class {
	#name : 'UnderscoreDefClassNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnderscoreDefClassNamesTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
UnderscoreDefClassNamesTestCase >> fixtureModuleName [

	^ 'underscore_def_class_names'

]

{ #category : 'Grail-Fixture' }
UnderscoreDefClassNamesTestCase >> fixturePath [

	^ 'tests/python/underscore_def_class_names.py'

]
