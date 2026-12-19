"What can be called has a __call__ to read.

A function read off a class, super().m, an lru_cache wrapper, a singledispatch
function, a functools.partial and a built-in type's classmethod were callable
and had none.  mock asks for __call__ to decide whether an autospec may be
called, so every mock.patch.object(C, 'm', autospec=True) refused its calls
(UnboundMethod >> ___call__:kw:).

The test loads tests/python/every_callable_has_a_call.py and compares every check
with CPython's answer."
Class {
	#name : 'EveryCallableHasACallTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EveryCallableHasACallTestCase >> fixtureCheckCount [

	^ 55

]

{ #category : 'Grail-Fixture' }
EveryCallableHasACallTestCase >> fixtureModuleName [

	^ 'everycallablehasacall'

]

{ #category : 'Grail-Fixture' }
EveryCallableHasACallTestCase >> fixturePath [

	^ 'tests/python/every_callable_has_a_call.py'

]
