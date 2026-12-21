"``co_flags'' carries CO_METHOD (16r8000000) for a def or lambda whose scope is
a class body, wherever statements nest it there and for the expressions the
class body itself evaluates (a def's defaults and decorators, a class's
keywords, a comprehension's first iterable), and not where a function, a
comprehension or an annotation scope lies between, as in CPython 3.14.  Grail
never set it (#2876).

The test loads tests/python/code_flags_method.py and compares every check with
CPython's answer."
Class {
	#name : 'CodeFlagsMethodTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CodeFlagsMethodTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
CodeFlagsMethodTestCase >> fixtureModuleName [

	^ 'code_flags_method'

]

{ #category : 'Grail-Fixture' }
CodeFlagsMethodTestCase >> fixturePath [

	^ 'tests/python/code_flags_method.py'

]
