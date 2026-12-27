"A class __dict__ holds its staticmethod, classmethod and
classmethod_descriptor entries, so every read answers the same object, as
CPython's type dict does: ``vars(float)['fromhex'] is
vars(float)['fromhex']''.  Grail made each new per read, so a dropped one
could be freed and its id() reused, and doctest.DocTestFinder, which
deduplicates by id() without keeping what it saw, skipped objects: which of
builtins' docstrings it found changed from install to install, and
test_builtin collected 146 tests on one run and 147 on the next (#3138).

The test loads tests/python/type_dict_descriptor_identity.py and compares
every check with CPython's answer."
Class {
	#name : 'TypeDictDescriptorIdentityTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TypeDictDescriptorIdentityTestCase >> fixtureCheckCount [

	^ 44

]

{ #category : 'Grail-Fixture' }
TypeDictDescriptorIdentityTestCase >> fixtureModuleName [

	^ 'type_dict_descriptor_identity'

]

{ #category : 'Grail-Fixture' }
TypeDictDescriptorIdentityTestCase >> fixturePath [

	^ 'tests/python/type_dict_descriptor_identity.py'

]
