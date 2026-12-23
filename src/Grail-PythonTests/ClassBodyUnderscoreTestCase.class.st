"A class body that binds ``_'' gives its class an attribute ``_''.  The class
kept the parser's spelling, ``___unused___'' or a numbered ``___unusedN___'',
so ``class C: _ = 1'' left no ``C._'', and neither did ``def _'' or any other
binding of it (#2613).

The test loads tests/python/class_body_underscore.py and compares every check
with CPython's answer."
Class {
	#name : 'ClassBodyUnderscoreTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyUnderscoreTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
ClassBodyUnderscoreTestCase >> fixtureModuleName [

	^ 'class_body_underscore'

]

{ #category : 'Grail-Fixture' }
ClassBodyUnderscoreTestCase >> fixturePath [

	^ 'tests/python/class_body_underscore.py'

]
