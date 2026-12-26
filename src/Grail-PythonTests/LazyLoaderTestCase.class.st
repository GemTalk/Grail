"importlib.util.LazyLoader defers a module's execution to its first attribute
read: CPython 3.14.8's, but a module keeps the _LazyModule class once loaded
(importlib.util._LazyModule says why).

testTheFixtureAgreesWithCPython loads tests/python/lazy_loader.py and compares
every check with CPython's answer; the other test pins the class."
Class {
	#name : 'LazyLoaderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LazyLoaderTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
LazyLoaderTestCase >> fixtureModuleName [

	^ 'lazy_loader'

]

{ #category : 'Grail-Fixture' }
LazyLoaderTestCase >> fixturePath [

	^ 'tests/python/lazy_loader.py'

]

{ #category : 'Grail-Tests' }
LazyLoaderTestCase >> testALoadedModuleKeepsTheLazyClassIsAKnownGap [
	"CPython sets a loaded module's class back to the one it had, so
	type(module) is module again.  Grail cannot change the class of an object
	that is self in a running method (#2878, rtErrCantBecomeSelfOnStack), and
	the module is self in _LazyModule.__getattribute__, where the load happens.
	So the module keeps _LazyModule and every read goes through it.  When #2878
	is fixed this answers 'module' and the test should say so."

	| mod |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	self assert: (mod @env1:___pyAttrLoad___: #'TYPE_AFTER_LOAD') asString equals: '_LazyModule'

]
