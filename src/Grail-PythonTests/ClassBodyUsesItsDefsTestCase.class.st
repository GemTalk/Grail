"
A class body that calls, binds again or replaces its own defs: what the name holds at each point is what CPython's namespace holds (#2643, #2642, #2452).
"
Class {
	#name : 'ClassBodyUsesItsDefsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyUsesItsDefsTestCase >> fixtureCheckCount [

	^ 90

]

{ #category : 'Grail-Fixture' }
ClassBodyUsesItsDefsTestCase >> fixtureModuleName [

	^ 'class_body_uses_its_defs'

]

{ #category : 'Grail-Fixture' }
ClassBodyUsesItsDefsTestCase >> fixturePath [

	^ 'tests/python/class_body_uses_its_defs.py'

]

{ #category : 'Grail-Fixture' }
ClassBodyUsesItsDefsTestCase >> fixtureResultsName [

	^ #'r'

]
