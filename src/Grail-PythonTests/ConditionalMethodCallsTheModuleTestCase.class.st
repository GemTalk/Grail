"A call in a method written under a class-body ``if'' (or loop, ``try'',
``with'') is the module's function, not the class's method of that name
(#3564).

The test loads tests/python/conditional_method_calls_the_module.py and
compares every check with CPython's answer."
Class {
	#name : 'ConditionalMethodCallsTheModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ConditionalMethodCallsTheModuleTestCase >> fixtureCheckCount [

	^ 31

]

{ #category : 'Grail-Fixture' }
ConditionalMethodCallsTheModuleTestCase >> fixtureModuleName [

	^ 'conditional_method_calls_the_module'

]

{ #category : 'Grail-Fixture' }
ConditionalMethodCallsTheModuleTestCase >> fixturePath [

	^ 'tests/python/conditional_method_calls_the_module.py'

]
