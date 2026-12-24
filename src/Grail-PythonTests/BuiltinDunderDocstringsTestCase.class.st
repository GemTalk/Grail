"A builtin type's dunders have CPython's docstrings: a slot wrapper its
slot's text (int.__add__: 'Return self+value.'), a dunder method its own
(int.__format__), inherited by a class statement and by a subclass of a
builtin.  An override in a class body keeps its own docstring or None, and a
builtin type's own undocumented method reads None rather than its base's
(BaseException.__reduce__), #3095.  So does one a class Grail implements in
Smalltalk outside the builtins module implements itself (enum.Enum.__repr__).
doctest's DocTestFinder then finds as many docstrings in builtins as CPython
does.

The test loads tests/python/builtin_dunder_docstrings.py and compares every
check with CPython's answer."
Class {
	#name : 'BuiltinDunderDocstringsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinDunderDocstringsTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
BuiltinDunderDocstringsTestCase >> fixtureModuleName [

	^ 'builtin_dunder_docstrings'

]

{ #category : 'Grail-Fixture' }
BuiltinDunderDocstringsTestCase >> fixturePath [

	^ 'tests/python/builtin_dunder_docstrings.py'

]
