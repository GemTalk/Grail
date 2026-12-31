"exec() adds names to its namespace in the order the source binds them (#3789)."
Class {
	#name : 'ExecBindingOrderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecBindingOrderTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
ExecBindingOrderTestCase >> fixtureModuleName [

	^ 'exec_binding_order'

]

{ #category : 'Grail-Fixture' }
ExecBindingOrderTestCase >> fixturePath [

	^ 'tests/python/exec_binding_order.py'

]

{ #category : 'Grail-Fixture' }
ExecBindingOrderTestCase >> fixtureResultsName [

	^ #'r'

]
