"A decorated method with five parameters or more can be called.

With five arguments the kernel cannot run a method it is given, so Grail sent the
name.  In a class with a decorated def the name is answered by the dispatcher that
calls the wrapper, so the wrapper called itself (UnboundMethod >>
___performMethod___:on:args:).

The test loads tests/python/decorated_five_arguments.py and compares every check
with CPython's answer."
Class {
	#name : 'DecoratedFiveArgumentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecoratedFiveArgumentsTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
DecoratedFiveArgumentsTestCase >> fixtureModuleName [

	^ 'decoratedfivearguments'

]

{ #category : 'Grail-Fixture' }
DecoratedFiveArgumentsTestCase >> fixturePath [

	^ 'tests/python/decorated_five_arguments.py'

]
