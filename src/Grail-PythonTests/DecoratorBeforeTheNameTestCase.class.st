"A decorator runs before the name it decorates is bound (#3788)."
Class {
	#name : 'DecoratorBeforeTheNameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecoratorBeforeTheNameTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
DecoratorBeforeTheNameTestCase >> fixtureModuleName [

	^ 'decorator_before_the_name'

]

{ #category : 'Grail-Fixture' }
DecoratorBeforeTheNameTestCase >> fixturePath [

	^ 'tests/python/decorator_before_the_name.py'

]

{ #category : 'Grail-Fixture' }
DecoratorBeforeTheNameTestCase >> fixtureResultsName [

	^ #'r'

]
