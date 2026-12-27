"
Every way of assigning ``__class__'' changes the object's class, as CPython
does: setattr, object.__setattr__, a class's __setattr__, a bound
__setattr__, and the statement through a __setattr__ the class defines
(mock's, testmock test_class_assignable) or a __class__ property's setter.
Grail stored an attribute named __class__ for all but the statement, and the
statement skipped the class's __setattr__ (#2878).

The test loads tests/python/class_assignment_paths.py and compares every
check with CPython's answer.  testTheGrailLimitsHold pins what GemStone's
kernel still refuses: an object that is self on the stack cannot change its
class, so an assignment made from inside one of its own methods stores an
attribute named __class__, as it always did, and type() keeps the old class.
"
Class {
	#name : 'ClassAssignmentPathsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassAssignmentPathsTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
ClassAssignmentPathsTestCase >> fixtureModuleName [

	^ 'class_assignment_paths'

]

{ #category : 'Grail-Fixture' }
ClassAssignmentPathsTestCase >> fixturePath [

	^ 'tests/python/class_assignment_paths.py'

]

{ #category : 'Grail-Tests' }
ClassAssignmentPathsTestCase >> testTheGrailLimitsHold [
	"The fixture's GRAIL_LIMITS: CPython changes the class in each case, and
	GemStone's changeClassTo: refuses an object that is self on the stack, or
	a __setattr__ sees the class it is about to leave.
	When one of these starts to agree with CPython the limit has gone: move the
	check into the fixture's EXPECTED."

	| mod bad |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	self assert: ((mod @env1:___pyAttrLoad___: #'LIMITS') @env1:__len__) equals: 5.
	bad := (mod @env1:___pyAttrLoad___: #'limit_mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]
