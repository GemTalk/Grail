"
co_cellvars lists a comprehension's target that a closure inside it captures, as
CPython's inlined comprehensions have it (PEP 709, issue #2881).
"
Class {
	#name : 'ComprehensionTargetCellsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ComprehensionTargetCellsTestCase >> fixtureCheckCount [

	^ 54

]

{ #category : 'Grail-Fixture' }
ComprehensionTargetCellsTestCase >> fixtureModuleName [

	^ 'comprehension_target_cells'

]

{ #category : 'Grail-Fixture' }
ComprehensionTargetCellsTestCase >> fixturePath [

	^ 'tests/python/comprehension_target_cells.py'

]

{ #category : 'Grail-Fixture' }
ComprehensionTargetCellsTestCase >> fixtureResultsName [

	^ #'r'

]
