"importlib.machinery.ModuleSpec takes CPython's keyword arguments (origin,
loader_state, is_package), refuses a bad call as CPython's __init__ does,
and its repr is CPython's.

The test loads tests/python/modulespec_keywords.py and compares every check
with CPython's answer."
Class {
	#name : 'ModuleSpecKeywordsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleSpecKeywordsTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
ModuleSpecKeywordsTestCase >> fixtureModuleName [

	^ 'modulespec_keywords'

]

{ #category : 'Grail-Fixture' }
ModuleSpecKeywordsTestCase >> fixturePath [

	^ 'tests/python/modulespec_keywords.py'

]
