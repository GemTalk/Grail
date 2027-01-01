"sys.unraisablehook's default writes to sys.stderr what CPython's does: what was
going on, the traceback, and the exception's class and message.  It wrote one
line in GemStone's wording to the gem log, which is stdout under ./grail
(#3852; sys >> unraisablehook:).

The test loads tests/python/unraisable_default_hook.py and compares every check
with CPython's answer."
Class {
	#name : 'UnraisableDefaultHookTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnraisableDefaultHookTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
UnraisableDefaultHookTestCase >> fixtureModuleName [

	^ 'unraisable_default_hook'

]

{ #category : 'Grail-Fixture' }
UnraisableDefaultHookTestCase >> fixturePath [

	^ 'tests/python/unraisable_default_hook.py'

]

{ #category : 'Grail-Fixture' }
UnraisableDefaultHookTestCase >> fixtureResultsName [

	^ #'r'

]
