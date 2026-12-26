"type.__new__ builds a class without calling its metaclass's __setattr__ or a
metaclass property setter, as CPython's copies the namespace into the type's
dict.  Grail replayed the names a metaclass __new__ added, and __qualname__,
through the ordinary attribute store, so a __setattr__ that transforms values
corrupted them and one that refuses blocked the class (#3180).  An assignment
made after the class exists still goes through the hook.

The test loads tests/python/metaclass_setattr_type_new.py and compares every
check with CPython's answer."
Class {
	#name : 'MetaclassSetattrTypeNewTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MetaclassSetattrTypeNewTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
MetaclassSetattrTypeNewTestCase >> fixtureModuleName [

	^ 'metaclass_setattr_type_new'

]

{ #category : 'Grail-Fixture' }
MetaclassSetattrTypeNewTestCase >> fixturePath [

	^ 'tests/python/metaclass_setattr_type_new.py'

]
