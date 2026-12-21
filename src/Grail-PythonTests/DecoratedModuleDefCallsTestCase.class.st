"A decorated module-level function runs decorated however it is called --
in particular ``mod.f(x)'' from another module, which with direct calls ran
the undecorated def (#2870).

The test loads tests/python/decorated_module_def_calls.py and compares every
check with CPython's answer."
Class {
	#name : 'DecoratedModuleDefCallsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecoratedModuleDefCallsTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
DecoratedModuleDefCallsTestCase >> fixtureModuleName [

	^ 'decorated_module_def_calls'

]

{ #category : 'Grail-Fixture' }
DecoratedModuleDefCallsTestCase >> fixturePath [

	^ 'tests/python/decorated_module_def_calls.py'

]
