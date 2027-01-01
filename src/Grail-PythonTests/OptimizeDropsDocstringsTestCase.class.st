"
compile(..., optimize=2) drops the docstrings of classes and methods, as it does
a module's and a function's (issue #3877).
"
Class {
	#name : 'OptimizeDropsDocstringsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OptimizeDropsDocstringsTestCase >> fixtureCheckCount [

	^ 83

]

{ #category : 'Grail-Fixture' }
OptimizeDropsDocstringsTestCase >> fixtureModuleName [

	^ 'optimize_drops_docstrings'

]

{ #category : 'Grail-Fixture' }
OptimizeDropsDocstringsTestCase >> fixturePath [

	^ 'tests/python/optimize_drops_docstrings.py'

]

{ #category : 'Grail-Fixture' }
OptimizeDropsDocstringsTestCase >> fixtureResultsName [

	^ #'r'

]
