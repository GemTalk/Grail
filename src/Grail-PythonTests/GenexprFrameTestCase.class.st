"A generator expression has a frame of its own, as in CPython (#2394): named
``<genexpr>'', with the generator's gi_code for its code, in a traceback through
it and from sys._getframe() inside it, in a def, a method, a lambda and at module
scope, nested or not, so inspect.getsourcelines of the frame reads the
expression (test_inspect's TestBuggyCases.test_generator_expression).  A
generator function's frame and an inlined list comprehension are controls.

The test loads tests/python/genexpr_frame.py and compares every check with
CPython's answer."
Class {
	#name : 'GenexprFrameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GenexprFrameTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
GenexprFrameTestCase >> fixtureModuleName [

	^ 'genexpr_frame'

]

{ #category : 'Grail-Fixture' }
GenexprFrameTestCase >> fixturePath [

	^ 'tests/python/genexpr_frame.py'

]

{ #category : 'Grail-Fixture' }
GenexprFrameTestCase >> fixtureResultsName [

	^ #'r'

]
