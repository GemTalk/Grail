"compile()'s flags are a C int, checked as CPython checks them before the
mode: a non-integer is a TypeError, an integer outside a C int an
OverflowError, and a bit outside CPython's mask (the __future__ bits, the
obsolete CO_NESTED and the PyCF_ compile bits) a ValueError.  Grail ignored
a non-integer and had a mask of its own, which refused CO_NESTED.

The test loads tests/python/compile_flags.py and compares every check with
CPython's answer."
Class {
	#name : 'CompileFlagsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CompileFlagsTestCase >> fixtureCheckCount [

	^ 68

]

{ #category : 'Grail-Fixture' }
CompileFlagsTestCase >> fixtureModuleName [

	^ 'compile_flags'

]

{ #category : 'Grail-Fixture' }
CompileFlagsTestCase >> fixturePath [

	^ 'tests/python/compile_flags.py'

]
