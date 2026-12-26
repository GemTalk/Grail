"A built-in type's __dict__['__new__'] is the __new__ a read off the type
answers, and only a type with its own has one, as in CPython (#3118):
``vars(T)['__new__'] is T.__new__'', and KeyError, AttributeError and the
OSError subclasses have none.  An exception's __new__ is one object per class,
bound to the nearest built-in exception with its own (``KeyError.__new__ is
LookupError.__new__''); an enum class holds Enum's; DynamicClassAttribute
reads object's.  pydoc.allmethods then agrees with vars(object), as test_pydoc
test_allmethods asserts.

The test loads tests/python/class_dict_new.py and compares every check with
CPython's answer."
Class {
	#name : 'ClassDictNewTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassDictNewTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ClassDictNewTestCase >> fixtureModuleName [

	^ 'class_dict_new'

]

{ #category : 'Grail-Fixture' }
ClassDictNewTestCase >> fixturePath [

	^ 'tests/python/class_dict_new.py'

]

{ #category : 'Grail-Fixture' }
ClassDictNewTestCase >> fixtureResultsName [

	^ #'r'

]
