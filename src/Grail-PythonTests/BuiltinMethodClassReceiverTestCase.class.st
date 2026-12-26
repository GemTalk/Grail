"A builtin type's method refuses a class as its first argument with CPython's
TypeError, ``list.append(C, 1)'', where it used to run the type's method on
the class and die on a MessageNotUnderstood no Python code could catch
(#3292).  A class still passes where it is an instance of the type in
Python's sense: object's and type's methods, a metaclass's, EnumType's and
ABCMeta's.

The test loads tests/python/builtin_method_class_receiver.py and compares
every check with CPython's answer."
Class {
	#name : 'BuiltinMethodClassReceiverTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinMethodClassReceiverTestCase >> fixtureCheckCount [

	^ 69

]

{ #category : 'Grail-Fixture' }
BuiltinMethodClassReceiverTestCase >> fixtureModuleName [

	^ 'builtin_method_class_receiver'

]

{ #category : 'Grail-Fixture' }
BuiltinMethodClassReceiverTestCase >> fixturePath [

	^ 'tests/python/builtin_method_class_receiver.py'

]
