"Reading a module's __dict__ does not keep the module alive.  The memo that
gives a module one __dict__ view held the module strongly for the session, so
a types.ModuleType that exec() ran in never had its objects' __del__ run.
It now holds each module
through an ephemeron (PyModuleDictViewEntry), and the view is still one
object while the module lives.

The test loads tests/python/module_dict_view_lifetime.py and compares every
check with CPython's answer."
Class {
	#name : 'ModuleDictViewLifetimeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleDictViewLifetimeTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
ModuleDictViewLifetimeTestCase >> fixtureModuleName [

	^ 'module_dict_view_lifetime'

]

{ #category : 'Grail-Fixture' }
ModuleDictViewLifetimeTestCase >> fixturePath [

	^ 'tests/python/module_dict_view_lifetime.py'

]
