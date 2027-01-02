"A class held by a tuple, a frozenset, a slice, a union or a generic alias is
hashed as hash() hashes it, by its metaclass.  Some of these sent the class
``__hash__'', which reads the one it defines for its INSTANCES: with
``__hash__ = None'' the container raised ``unhashable type'', and with a
__hash__ method the function itself was taken for the hash.

The test loads tests/python/class_member_hashes.py and compares every check
with CPython's answer."
Class {
	#name : 'ClassMemberHashesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassMemberHashesTestCase >> fixtureCheckCount [

	^ 90

]

{ #category : 'Grail-Fixture' }
ClassMemberHashesTestCase >> fixtureModuleName [

	^ 'class_member_hashes'

]

{ #category : 'Grail-Fixture' }
ClassMemberHashesTestCase >> fixturePath [

	^ 'tests/python/class_member_hashes.py'

]

{ #category : 'Grail-Fixture' }
ClassMemberHashesTestCase >> fixtureResultsName [

	^ #'r'

]
