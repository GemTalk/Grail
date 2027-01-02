"
A class with a built-in type and a plain class as its bases gets each name from the one
that comes first, and super() in the plain class reaches the built-in (#3660, #3663).

The test loads tests/python/builtin_beside_mixin.py and compares every check with CPython's answer.
"
Class {
	#name : 'BuiltinBesideMixinTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinBesideMixinTestCase >> fixtureCheckCount [

	^ 3

]

{ #category : 'Grail-Fixture' }
BuiltinBesideMixinTestCase >> fixtureModuleName [

	^ 'builtin_beside_mixin'

]

{ #category : 'Grail-Fixture' }
BuiltinBesideMixinTestCase >> fixturePath [

	^ 'tests/python/builtin_beside_mixin.py'

]
