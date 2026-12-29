"importlib.util.LazyLoader loads a deployed stdlib module whole (#3464).
Its first attribute read runs exec_module while the module is a _LazyModule
and then sets the class back to the module type, and that hid every global
the load had bound.

The test loads tests/python/lazy_loader_deployed_module.py and compares every
check with CPython's answer: lazy loads of textwrap and colorsys, stores
before and after the load, and the module type's own round trip through a
subclass."
Class {
	#name : 'LazyLoaderDeployedModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LazyLoaderDeployedModuleTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
LazyLoaderDeployedModuleTestCase >> fixtureModuleName [

	^ 'lazy_loader_deployed_module'

]

{ #category : 'Grail-Fixture' }
LazyLoaderDeployedModuleTestCase >> fixturePath [

	^ 'tests/python/lazy_loader_deployed_module.py'

]
