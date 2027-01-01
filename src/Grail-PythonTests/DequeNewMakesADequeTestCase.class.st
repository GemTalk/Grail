"deque.__new__ gives the deque its state and leaves the arguments to __init__ (#3854)."
Class {
	#name : 'DequeNewMakesADequeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DequeNewMakesADequeTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
DequeNewMakesADequeTestCase >> fixtureModuleName [

	^ 'deque_new_makes_a_deque'

]

{ #category : 'Grail-Fixture' }
DequeNewMakesADequeTestCase >> fixturePath [

	^ 'tests/python/deque_new_makes_a_deque.py'

]

{ #category : 'Grail-Fixture' }
DequeNewMakesADequeTestCase >> fixtureResultsName [

	^ #'r'

]
