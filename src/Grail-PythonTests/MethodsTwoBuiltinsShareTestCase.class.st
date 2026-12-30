"Methods of two built-in types that one Smalltalk class implements are not
equal (#3555).  ``list.__lt__ == tuple.__lt__'' was True: UnboundMethod's
__eq__ compared the implementing class, and Python has no name for the one
list and tuple inherit it from.  A subclass's inherited method still equals
its base's, and object's methods are still shared.

The test loads tests/python/methods_two_builtins_share.py and compares every
check with CPython's answer."
Class {
	#name : 'MethodsTwoBuiltinsShareTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodsTwoBuiltinsShareTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
MethodsTwoBuiltinsShareTestCase >> fixtureModuleName [

	^ 'methods_two_builtins_share'

]

{ #category : 'Grail-Fixture' }
MethodsTwoBuiltinsShareTestCase >> fixturePath [

	^ 'tests/python/methods_two_builtins_share.py'

]

{ #category : 'Grail-Fixture' }
MethodsTwoBuiltinsShareTestCase >> fixtureResultsName [

	^ #'r'

]
