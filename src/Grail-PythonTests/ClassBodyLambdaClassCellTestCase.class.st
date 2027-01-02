"
The __class__ cell of a lambda written in a class body, and the cells of a class-body lambda in a function (#3682), compared with CPython 3.14.8.
"
Class {
	#name : 'ClassBodyLambdaClassCellTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyLambdaClassCellTestCase >> fixtureCheckCount [

	^ 30

]

{ #category : 'Grail-Fixture' }
ClassBodyLambdaClassCellTestCase >> fixtureModuleName [

	^ 'class_body_lambda_class_cell'

]

{ #category : 'Grail-Fixture' }
ClassBodyLambdaClassCellTestCase >> fixturePath [

	^ 'tests/python/class_body_lambda_class_cell.py'

]

{ #category : 'Grail-Fixture' }
ClassBodyLambdaClassCellTestCase >> fixtureResultsName [

	^ #'r'

]
