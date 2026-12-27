"importlib.util.LazyLoader defers a module's execution to its first attribute
read: CPython 3.14.8's, unchanged.  Once loaded, a module's class is set back
to the one it had, from _LazyModule.__getattribute__, where the module is
self in a running method; ___pyObjectSetClassOf:to: makes that change from a
forked process (#2878).

testTheFixtureAgreesWithCPython loads tests/python/lazy_loader.py and compares
every check with CPython's answer."
Class {
	#name : 'LazyLoaderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LazyLoaderTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
LazyLoaderTestCase >> fixtureModuleName [

	^ 'lazy_loader'

]

{ #category : 'Grail-Fixture' }
LazyLoaderTestCase >> fixturePath [

	^ 'tests/python/lazy_loader.py'

]
