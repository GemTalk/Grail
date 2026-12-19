"@staticmethod over a decorated def is static through an instance too.

The class held what the decorators under @staticmethod returned, an ordinary
function, so an instance bound itself to it: self.f(1) under ``@staticmethod
@functools.lru_cache'' raised ``takes 1 positional argument but 2 were given''.
The class statement re-applies the staticmethod over the decorators now, as it
did for classmethod (FunctionDefAst >> ___staticMethodIsOutermost___).

The test loads tests/python/decorated_staticmethod.py and compares every check
with CPython's answer."
Class {
	#name : 'DecoratedStaticMethodTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecoratedStaticMethodTestCase >> fixtureCheckCount [

	^ 85

]

{ #category : 'Grail-Fixture' }
DecoratedStaticMethodTestCase >> fixtureModuleName [

	^ 'decoratedstaticmethod'

]

{ #category : 'Grail-Fixture' }
DecoratedStaticMethodTestCase >> fixturePath [

	^ 'tests/python/decorated_staticmethod.py'

]
