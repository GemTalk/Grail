"``_'' follows Python's scopes (#2925): ``global _'' and ``nonlocal _'' reach
the binding they declare, a ``def _'' inside a function renames ``_'' for that
function only, and on the IR arm a nested def or lambda reads an enclosing
``_''.

The test loads tests/python/declared_underscore.py and compares every check
with CPython's answer."
Class {
	#name : 'DeclaredUnderscoreTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DeclaredUnderscoreTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
DeclaredUnderscoreTestCase >> fixtureModuleName [

	^ 'declared_underscore'

]

{ #category : 'Grail-Fixture' }
DeclaredUnderscoreTestCase >> fixturePath [

	^ 'tests/python/declared_underscore.py'

]
