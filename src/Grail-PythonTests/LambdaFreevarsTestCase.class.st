"A lambda's code reports its free variables in ``co_freevars'', sorted by
code point, and the lambda has one closure cell per name, holding the
binding's current value -- as a def's do.  A lambda had neither: every one
answered () and None (#2822).

The test loads tests/python/lambda_freevars.py and compares every check
with CPython's answer."
Class {
	#name : 'LambdaFreevarsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LambdaFreevarsTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
LambdaFreevarsTestCase >> fixtureModuleName [

	^ 'lambda_freevars'

]

{ #category : 'Grail-Fixture' }
LambdaFreevarsTestCase >> fixturePath [

	^ 'tests/python/lambda_freevars.py'

]
