"A decorator that raises while it is applied is blamed at its own line,
whatever the decorators around it are.  On the text arm a bare ``@name''
under a call such as ``@ok()'' was blamed at the outer decorator's line,
because the bare name's node had no parent and so no entry in the position
map (#2970).

The test loads tests/python/decorator_line_bare_inner.py and compares every
check with CPython's answer."
Class {
	#name : 'DecoratorLineBareInnerTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecoratorLineBareInnerTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
DecoratorLineBareInnerTestCase >> fixtureModuleName [

	^ 'decorator_line_bare_inner'

]

{ #category : 'Grail-Fixture' }
DecoratorLineBareInnerTestCase >> fixturePath [

	^ 'tests/python/decorator_line_bare_inner.py'

]
