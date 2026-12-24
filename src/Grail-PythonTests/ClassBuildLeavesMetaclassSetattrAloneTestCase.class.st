"Building a class never calls its metaclass's ``__setattr__``, as in CPython.
Grail stored a class statement's closure cells -- the ``__class__`` cell and
the reader and setter of each enclosing-function variable its methods use --
through the full attribute store, so a metaclass that defines __setattr__ saw
internal ``___cell_...___`` names, and one that refuses every store made its
classes impossible to subclass (#2807).

The test loads tests/python/class_build_leaves_metaclass_setattr_alone.py and
compares every check with CPython's answer."
Class {
	#name : 'ClassBuildLeavesMetaclassSetattrAloneTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBuildLeavesMetaclassSetattrAloneTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
ClassBuildLeavesMetaclassSetattrAloneTestCase >> fixtureModuleName [

	^ 'class_build_leaves_metaclass_setattr_alone'

]

{ #category : 'Grail-Fixture' }
ClassBuildLeavesMetaclassSetattrAloneTestCase >> fixturePath [

	^ 'tests/python/class_build_leaves_metaclass_setattr_alone.py'

]
