"
Every way of assigning ``__class__'' changes the object's class, as CPython
does: setattr, object.__setattr__, a class's __setattr__, a bound
__setattr__, and the statement through a __setattr__ the class defines
(mock's, testmock test_class_assignable) or a __class__ property's setter.
Grail stored an attribute named __class__ for all but the statement, and the
statement skipped the class's __setattr__ (#2878).

So does an assignment made where the object is self on the stack -- in one
of its own methods, a __setattr__, a __del__ -- which GemStone's
changeClassTo: refuses and Grail now makes from a forked process (Object
class >> ___pyObjectSetClassOf:to:).  The method goes on running with the
new class.

The test loads tests/python/class_assignment_paths.py and compares every
check with CPython's answer.
"
Class {
	#name : 'ClassAssignmentPathsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassAssignmentPathsTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
ClassAssignmentPathsTestCase >> fixtureModuleName [

	^ 'class_assignment_paths'

]

{ #category : 'Grail-Fixture' }
ClassAssignmentPathsTestCase >> fixturePath [

	^ 'tests/python/class_assignment_paths.py'

]
