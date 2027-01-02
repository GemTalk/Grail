"
A __setattr__ or __delattr__ is asked about every store and delete, wherever in
the MRO it is, whatever kind of callable it is, and however it got there: a def, a
value of the class body, or an assignment to a class that is another class's second
base (#4135).

The test loads tests/python/store_hooks.py and compares every check with CPython's
answer.
"
Class {
	#name : 'StoreHooksTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StoreHooksTestCase >> fixtureCheckCount [

	^ 19

]

{ #category : 'Grail-Fixture' }
StoreHooksTestCase >> fixtureModuleName [

	^ 'store_hooks'

]

{ #category : 'Grail-Fixture' }
StoreHooksTestCase >> fixturePath [

	^ 'tests/python/store_hooks.py'

]
