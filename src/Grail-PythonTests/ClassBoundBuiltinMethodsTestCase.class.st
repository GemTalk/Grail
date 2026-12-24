"object.__subclasshook__ is a class method, and a built-in type's method
bound to a class prints and names itself as CPython's does.  Grail's
__subclasshook__ was an instance method, so ``C.__subclasshook__(int)''
raised TypeError, and vars(object) held an uncallable classmethod for it and
for __init_subclass__ (#3094).  ``C.__init_subclass__'', ``C.mro'' and
``dict.fromkeys'' printed as bound methods of their Smalltalk classes
(``Object class.__init_subclass__'', ``Behavior.mro''), and a def on a Python
metaclass was typed builtin_function_or_method.

The test loads tests/python/class_bound_builtin_methods.py and compares every
check with CPython's answer."
Class {
	#name : 'ClassBoundBuiltinMethodsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBoundBuiltinMethodsTestCase >> fixtureCheckCount [

	^ 212

]

{ #category : 'Grail-Fixture' }
ClassBoundBuiltinMethodsTestCase >> fixtureModuleName [

	^ 'class_bound_builtin_methods'

]

{ #category : 'Grail-Fixture' }
ClassBoundBuiltinMethodsTestCase >> fixturePath [

	^ 'tests/python/class_bound_builtin_methods.py'

]
