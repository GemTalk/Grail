"A @classmethod or @staticmethod in a subclass of bytes, str, list, dict or
int hides the built-in's method of the same name, from the class and from
its instances, as in CPython (Behavior >> ___grailIsBuiltinMethodOwner___:).
zipfile's _Extra.strip ran bytes.strip.

The test loads tests/python/classmethod_over_builtin_method.py and compares
every check with CPython's answer."
Class {
	#name : 'ClassmethodOverBuiltinMethodTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassmethodOverBuiltinMethodTestCase >> fixtureCheckCount [

	^ 19

]

{ #category : 'Grail-Fixture' }
ClassmethodOverBuiltinMethodTestCase >> fixtureModuleName [

	^ 'classmethod_over_builtin_method'

]

{ #category : 'Grail-Fixture' }
ClassmethodOverBuiltinMethodTestCase >> fixturePath [

	^ 'tests/python/classmethod_over_builtin_method.py'

]

{ #category : 'Grail-Fixture' }
ClassmethodOverBuiltinMethodTestCase >> fixtureResultsName [

	^ #'r'

]
