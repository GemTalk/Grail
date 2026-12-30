"A module-level from m import * binds only m.__all__'s names when m's __all__
is not a literal list or tuple of strings (#3548): computed, built from another
module's __all__, or assigned inside a try.  Grail's compiler could not read
such an __all__, guessed every public top-level name of m, and bound each one
m had.

The test loads tests/python/star_import_nonliteral_all.py and compares every
check with CPython's answer: a list expression, a tuple call, an __all__ in a
try, a computed __all__ naming a name bound through globals(), an __all__
built from another module's, and four controls that already worked: an
__all__ under a false if, no __all__, a function reading a star-imported name,
and exec's star import."
Class {
	#name : 'StarImportNonliteralAllTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarImportNonliteralAllTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
StarImportNonliteralAllTestCase >> fixtureModuleName [

	^ 'star_import_nonliteral_all'

]

{ #category : 'Grail-Fixture' }
StarImportNonliteralAllTestCase >> fixturePath [

	^ 'tests/python/star_import_nonliteral_all.py'

]
