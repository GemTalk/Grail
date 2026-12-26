"A local variable named __class__ in a method is an ordinary local.  An
assignment to it wrote the class's implicit __class__ cell, as only nonlocal
__class__ does, while a read used the method's own local (#3282):
AssignAst now writes the cell only when the nearest function declares the
name nonlocal, on both arms.  And a lambda reading such a local no longer
stops the module compiling: the walk that looks for that nonlocal asked the
lambda's one-expression body for declarations it cannot have.

The test loads tests/python/dunder_class_local.py and compares every check
with CPython's answer."
Class {
	#name : 'DunderClassLocalTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DunderClassLocalTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
DunderClassLocalTestCase >> fixtureModuleName [

	^ 'dunder_class_local'

]

{ #category : 'Grail-Fixture' }
DunderClassLocalTestCase >> fixturePath [

	^ 'tests/python/dunder_class_local.py'

]
