"
The order of a module's names, and what reading __annotate__ stores (#2379, #3188).
"
Class {
	#name : 'ModuleNamespaceOrderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleNamespaceOrderTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
ModuleNamespaceOrderTestCase >> fixtureModuleName [

	^ 'module_namespace_order'

]

{ #category : 'Grail-Fixture' }
ModuleNamespaceOrderTestCase >> fixturePath [

	^ 'tests/python/module_namespace_order.py'

]

{ #category : 'Grail-Fixture' }
ModuleNamespaceOrderTestCase >> fixtureResultsName [

	^ #'r'

]
