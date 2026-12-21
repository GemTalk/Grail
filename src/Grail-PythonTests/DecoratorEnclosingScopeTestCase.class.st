"A def's decorators, defaults and annotations read names in the scope around
the def, not the def's own locals (#2890): a method decorator naming a module
global that the method rebinds compiles, and reads the global, whichever way
the method binds the name.

The test loads tests/python/decorator_enclosing_scope.py and compares every
check with CPython's answer."
Class {
	#name : 'DecoratorEnclosingScopeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecoratorEnclosingScopeTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
DecoratorEnclosingScopeTestCase >> fixtureModuleName [

	^ 'decorator_enclosing_scope'

]

{ #category : 'Grail-Fixture' }
DecoratorEnclosingScopeTestCase >> fixturePath [

	^ 'tests/python/decorator_enclosing_scope.py'

]
