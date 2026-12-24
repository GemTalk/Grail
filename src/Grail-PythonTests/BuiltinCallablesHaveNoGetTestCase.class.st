"A built-in function and a method-wrapper have no __get__, as in CPython:
``hasattr(len, '__get__')'', ``hasattr('x'.join, '__get__')'' and
``hasattr('x'.__add__, '__get__')'' are False, and enum takes such a value
for a member (#3105).

The test loads tests/python/builtin_callables_have_no_get.py and compares
every check with CPython's answer."
Class {
	#name : 'BuiltinCallablesHaveNoGetTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinCallablesHaveNoGetTestCase >> fixtureCheckCount [

	^ 168

]

{ #category : 'Grail-Fixture' }
BuiltinCallablesHaveNoGetTestCase >> fixtureModuleName [

	^ 'builtin_callables_have_no_get'

]

{ #category : 'Grail-Fixture' }
BuiltinCallablesHaveNoGetTestCase >> fixturePath [

	^ 'tests/python/builtin_callables_have_no_get.py'

]
