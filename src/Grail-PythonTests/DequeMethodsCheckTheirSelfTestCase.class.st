"A deque method handed a self that is no deque raises CPython's TypeError,
``descriptor 'append' for 'collections.deque' objects doesn't apply to a
'Thing' object'', where Grail's Python deque read a slot of the object and
raised AttributeError (test_descr's
test_specialized_method_calls_check_types).

The test loads tests/python/deque_methods_check_their_self.py and compares
every check with CPython's answer."
Class {
	#name : 'DequeMethodsCheckTheirSelfTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DequeMethodsCheckTheirSelfTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
DequeMethodsCheckTheirSelfTestCase >> fixtureModuleName [

	^ 'deque_methods_check_their_self'

]

{ #category : 'Grail-Fixture' }
DequeMethodsCheckTheirSelfTestCase >> fixturePath [

	^ 'tests/python/deque_methods_check_their_self.py'

]
