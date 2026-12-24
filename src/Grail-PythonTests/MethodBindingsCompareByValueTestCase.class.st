"A method bound by a descriptor's __get__ compares by value, as CPython's
methods do: ``C.m.__get__(c) == c.m'', a second binding equals the first,
and their hashes agree.  The binding defined no __eq__ or __hash__, so it
was equal only to itself, and so was every read of a function set on a
class after it was made (#3122).

The test loads tests/python/method_bindings_compare_by_value.py and compares
every check with CPython's answer."
Class {
	#name : 'MethodBindingsCompareByValueTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodBindingsCompareByValueTestCase >> fixtureCheckCount [

	^ 106

]

{ #category : 'Grail-Fixture' }
MethodBindingsCompareByValueTestCase >> fixtureModuleName [

	^ 'method_bindings_compare_by_value'

]

{ #category : 'Grail-Fixture' }
MethodBindingsCompareByValueTestCase >> fixturePath [

	^ 'tests/python/method_bindings_compare_by_value.py'

]
