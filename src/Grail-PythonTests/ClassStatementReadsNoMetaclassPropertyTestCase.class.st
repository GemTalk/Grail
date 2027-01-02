"A class statement runs no property of its metaclass (#2708).

The test loads tests/python/class_statement_reads_no_metaclass_property.py and compares every check with CPython's
answer."
Class {
	#name : 'ClassStatementReadsNoMetaclassPropertyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassStatementReadsNoMetaclassPropertyTestCase >> fixtureCheckCount [

	^ 52

]

{ #category : 'Grail-Fixture' }
ClassStatementReadsNoMetaclassPropertyTestCase >> fixtureModuleName [

	^ 'class_statement_reads_no_metaclass_property'

]

{ #category : 'Grail-Fixture' }
ClassStatementReadsNoMetaclassPropertyTestCase >> fixturePath [

	^ 'tests/python/class_statement_reads_no_metaclass_property.py'

]

{ #category : 'Grail-Fixture' }
ClassStatementReadsNoMetaclassPropertyTestCase >> fixtureResultsName [

	^ #'r'

]
