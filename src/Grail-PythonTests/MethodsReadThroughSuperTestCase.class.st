"
super().m without a call is a method, with a method's attributes, type and
equality (issue #2617).
"
Class {
	#name : 'MethodsReadThroughSuperTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodsReadThroughSuperTestCase >> fixtureCheckCount [

	^ 195

]

{ #category : 'Grail-Fixture' }
MethodsReadThroughSuperTestCase >> fixtureModuleName [

	^ 'methods_read_through_super'

]

{ #category : 'Grail-Fixture' }
MethodsReadThroughSuperTestCase >> fixturePath [

	^ 'tests/python/methods_read_through_super.py'

]

{ #category : 'Grail-Fixture' }
MethodsReadThroughSuperTestCase >> fixtureResultsName [

	^ #'r'

]
