"
A built-in function or operator on a class looks the special method up on the
class's metaclass, whatever kind of callable it is there and however it got there,
and super() or type's own gets past it to the default (#4174).

The test loads tests/python/metaclass_special_methods.py and compares every check
with CPython's answer.
"
Class {
	#name : 'MetaclassSpecialMethodsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MetaclassSpecialMethodsTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
MetaclassSpecialMethodsTestCase >> fixtureModuleName [

	^ 'metaclass_special_methods'

]

{ #category : 'Grail-Fixture' }
MetaclassSpecialMethodsTestCase >> fixturePath [

	^ 'tests/python/metaclass_special_methods.py'

]
