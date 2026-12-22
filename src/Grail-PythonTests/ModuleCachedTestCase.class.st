"A module's __cached__ is the bytecode path CPython names for it.

importlib class >> ___initModuleAttrsFrom___:on: sets __cached__ from
spec.cached for a module with a location, as CPython's _init_module_attrs
does, and the machinery stores that path on the spec when it builds it
(___specFor___:origin:loader:locations:, ___cachedPathFor___:).  Nothing
writes the file.  A built-in module, a namespace package and a bare
types.ModuleType have no __cached__, as in CPython.  This replaces
ModuleCachedAbsentTestCase, which pinned the old deliberate absence.

The test loads tests/python/module_cached.py and compares every check with
CPython's answer."
Class {
	#name : 'ModuleCachedTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleCachedTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
ModuleCachedTestCase >> fixtureModuleName [

	^ 'modulecached'

]

{ #category : 'Grail-Fixture' }
ModuleCachedTestCase >> fixturePath [

	^ 'tests/python/module_cached.py'

]
