"``co_flags'' carries CO_NESTED (16r10) for a def or lambda whose scope sits
inside a function-like one -- a def, a lambda, a comprehension or an annotation
scope, or a class defined in one of those -- as in CPython 3.14, whatever form
the def compiles to.  Methods of a class defined in a function lacked it, and
module-level defs in an ``if'', a ``try'' or an ``exec'' had it (#2909).

The test loads tests/python/code_flags_nested.py and compares every check with
CPython's answer."
Class {
	#name : 'CodeFlagsNestedTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CodeFlagsNestedTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
CodeFlagsNestedTestCase >> fixtureModuleName [

	^ 'code_flags_nested'

]

{ #category : 'Grail-Fixture' }
CodeFlagsNestedTestCase >> fixturePath [

	^ 'tests/python/code_flags_nested.py'

]
