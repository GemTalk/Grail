"A walrus whose target is not a name gets CPython's error for where it stands
(#3255): refused by name where a named expression stands and an expression
follows the ``:='' (``(a.b := 1)''), the generic error at the ``:='' where
only a NAME token can be the target (``f(a.b := 1)'') or nothing follows,
and the conditional or lambda as a whole where the walrus comes after one
(``x = (lambda: 1 := 1)''). The refusal reads the value, so a bracket never
closed after it is the error, except in an operand CPython's error pass has
memoized with its rules off (``x = a {1: [y.z := 1''); and a line that
``match'' opens is read as a match subject first (``match(y.z := 1)'').
Grail refused every such target by name and read nothing past the ``:=''.

The test loads tests/python/walrus_target_not_a_name.py and compares every
check with CPython's answer."
Class {
	#name : 'WalrusTargetNotANameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WalrusTargetNotANameTestCase >> fixtureCheckCount [

	^ 104

]

{ #category : 'Grail-Fixture' }
WalrusTargetNotANameTestCase >> fixtureModuleName [

	^ 'walrus_target_not_a_name'

]

{ #category : 'Grail-Fixture' }
WalrusTargetNotANameTestCase >> fixturePath [

	^ 'tests/python/walrus_target_not_a_name.py'

]
