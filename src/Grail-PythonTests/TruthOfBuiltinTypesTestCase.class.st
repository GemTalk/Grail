"The truth of a built-in value, and of a subclass that redefines it.
Boolean class >> ___truthOf___: answers an exact int, float, str, list,
tuple, dict or bytes from the value, without the class-chain lookups for
__bool__ and __len__; these checks pin every built-in's empty and non-empty
values, the float edge cases, the operands and / or answer, loops that run
until a container is empty, and a subclass's own __bool__ or __len__, which
must still decide, and a __len__ answer that bool() reads as len() does.

The test loads tests/python/truth_of_builtin_types.py and compares every
check with CPython's answer."
Class {
	#name : 'TruthOfBuiltinTypesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TruthOfBuiltinTypesTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
TruthOfBuiltinTypesTestCase >> fixtureModuleName [

	^ 'truth_of_builtin_types'

]

{ #category : 'Grail-Fixture' }
TruthOfBuiltinTypesTestCase >> fixturePath [

	^ 'tests/python/truth_of_builtin_types.py'

]
