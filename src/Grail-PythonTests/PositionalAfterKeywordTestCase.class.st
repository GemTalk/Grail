"A positional argument after a keyword argument, or after ``**'' unpacking, is
``positional argument follows keyword argument'' (or ``... unpacking''), raised
where CPython's parser stopped reading: past the argument, over the rest of the
list, so ``f(k=a, b, c)'' is at the ``)''.  It applies to the longest prefix of
the argument that parses, so ``f(k=a, b +)'' is the error, at the ``)'', where
Grail said plain invalid syntax, and errors the rest of the list raises first in
CPython -- a missing comma, the legacy print -- come first (#3461).

The test loads tests/python/positional_after_keyword.py and compares every check
with CPython's answer."
Class {
	#name : 'PositionalAfterKeywordTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PositionalAfterKeywordTestCase >> fixtureCheckCount [

	^ 94

]

{ #category : 'Grail-Fixture' }
PositionalAfterKeywordTestCase >> fixtureModuleName [

	^ 'positional_after_keyword'

]

{ #category : 'Grail-Fixture' }
PositionalAfterKeywordTestCase >> fixturePath [

	^ 'tests/python/positional_after_keyword.py'

]
