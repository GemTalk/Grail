"A bound method's __func__ is the function its class holds, as in CPython:
``obj.meth.__func__ is type(obj).meth'' whichever class in the chain defines
meth.  For an inherited method Grail answered a second function, equal but not
the same object, so ``self.path_stats.__func__ is SourceLoader.path_stats''
said the method was overridden and importlib.abc's SourceLoader defaults
called each other until RecursionError.

The test loads tests/python/bound_method_func_identity.py and compares every
check with CPython's answer."
Class {
	#name : 'BoundMethodFuncIdentityTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BoundMethodFuncIdentityTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
BoundMethodFuncIdentityTestCase >> fixtureModuleName [

	^ 'bound_method_func_identity'

]

{ #category : 'Grail-Fixture' }
BoundMethodFuncIdentityTestCase >> fixturePath [

	^ 'tests/python/bound_method_func_identity.py'

]
