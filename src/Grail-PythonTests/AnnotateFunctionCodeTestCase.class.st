"
The code object and the frame of a generated __annotate__ function (#2567), compared with CPython 3.14.8.
"
Class {
	#name : 'AnnotateFunctionCodeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotateFunctionCodeTestCase >> fixtureCheckCount [

	^ 61

]

{ #category : 'Grail-Fixture' }
AnnotateFunctionCodeTestCase >> fixtureModuleName [

	^ 'annotate_function_code'

]

{ #category : 'Grail-Fixture' }
AnnotateFunctionCodeTestCase >> fixturePath [

	^ 'tests/python/annotate_function_code.py'

]

{ #category : 'Grail-Fixture' }
AnnotateFunctionCodeTestCase >> fixtureResultsName [

	^ #'r'

]
