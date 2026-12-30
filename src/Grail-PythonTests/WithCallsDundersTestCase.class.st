"
A with statement calls __enter__ and __exit__ directly, on the type (#3377;
Object >> ___withEnter___ and >> ___withExit___:_:_:).

The test loads tests/python/with_calls_dunders.py and compares every check with
CPython's answer.
"
Class {
	#name : 'WithCallsDundersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WithCallsDundersTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
WithCallsDundersTestCase >> fixtureModuleName [

	^ 'with_calls_dunders'

]

{ #category : 'Grail-Fixture' }
WithCallsDundersTestCase >> fixturePath [

	^ 'tests/python/with_calls_dunders.py'

]
