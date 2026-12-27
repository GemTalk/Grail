"A Python class over a built-in reads the methods it inherits as its base
does (#3230): ``class N(str)'' gives ``N.__setattr__ is object.__setattr__''
and ``N.count is str.count'', as CPython's does.  Grail answered the base's
own handle for every name, so a name the base inherits from object was a
different object from object's.

The test loads tests/python/object_methods_through_builtin_subclass.py and
compares every check with CPython's answer."
Class {
	#name : 'ObjectMethodsThroughBuiltinSubclassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ObjectMethodsThroughBuiltinSubclassTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
ObjectMethodsThroughBuiltinSubclassTestCase >> fixtureModuleName [

	^ 'object_methods_through_builtin_subclass'

]

{ #category : 'Grail-Fixture' }
ObjectMethodsThroughBuiltinSubclassTestCase >> fixturePath [

	^ 'tests/python/object_methods_through_builtin_subclass.py'

]

{ #category : 'Grail-Fixture' }
ObjectMethodsThroughBuiltinSubclassTestCase >> fixtureResultsName [

	^ #'r'

]
