"A built-in type's class methods are classmethod descriptors in its
__dict__, as CPython keeps them: __class_getitem__ on the generic
containers, __prepare__ on type, _from_flags on memoryview and the
alternate constructors of datetime's date, datetime and time.  Each binds
the class it is called with, refuses a type that is not a subtype, cannot
be pickled, is a ``class method'' to inspect and an unbound class method to
pydoc.

The test loads tests/python/builtin_class_method_descriptors.py and
compares every check with CPython's answer."
Class {
	#name : 'BuiltinClassMethodDescriptorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinClassMethodDescriptorsTestCase >> fixtureCheckCount [

	^ 218

]

{ #category : 'Grail-Fixture' }
BuiltinClassMethodDescriptorsTestCase >> fixtureModuleName [

	^ 'builtin_class_method_descriptors'

]

{ #category : 'Grail-Fixture' }
BuiltinClassMethodDescriptorsTestCase >> fixturePath [

	^ 'tests/python/builtin_class_method_descriptors.py'

]
