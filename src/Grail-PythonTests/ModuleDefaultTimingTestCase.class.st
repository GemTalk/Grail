"A module-level def's defaults are evaluated at the def statement, as in CPython:
rebinding or deleting a name afterwards leaves them alone, their side effects
run at the def, a default that raises does so there, and a lambda in a default
is not qualified as the function's own.  Grail evaluated them on the first call
that needed them (#1451).

The test loads tests/python/module_default_timing.py and compares every check
with CPython's answer."
Class {
	#name : 'ModuleDefaultTimingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleDefaultTimingTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
ModuleDefaultTimingTestCase >> fixtureModuleName [

	^ 'module_default_timing'

]

{ #category : 'Grail-Fixture' }
ModuleDefaultTimingTestCase >> fixturePath [

	^ 'tests/python/module_default_timing.py'

]
