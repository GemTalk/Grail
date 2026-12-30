"locals(), vars() and dir() in a method written under a class-body ``if'' (or
loop, ``try'', ``with'') answer the method's names, not the class body's
(#3576).

The test loads tests/python/conditional_method_locals.py and compares every
check with CPython's answer."
Class {
	#name : 'ConditionalMethodLocalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ConditionalMethodLocalsTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
ConditionalMethodLocalsTestCase >> fixtureModuleName [

	^ 'conditional_method_locals'

]

{ #category : 'Grail-Fixture' }
ConditionalMethodLocalsTestCase >> fixturePath [

	^ 'tests/python/conditional_method_locals.py'

]
