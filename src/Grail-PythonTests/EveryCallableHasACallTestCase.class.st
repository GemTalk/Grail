"What can be called has a __call__ to read.

A function read off a class, super().m, an lru_cache wrapper, a singledispatch
function, a functools.partial and a built-in type's classmethod were callable
and had none.  mock asks for __call__ to decide whether an autospec may be
called, so every mock.patch.object(C, 'm', autospec=True) refused its calls
(UnboundMethod >> ___call__:kw:).

The tests load tests/python/every_callable_has_a_call.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'EveryCallableHasACallTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
EveryCallableHasACallTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/every_callable_has_a_call.py'
		name: 'everycallablehasacall'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 55.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
EveryCallableHasACallTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'everycallablehasacall' ifAbsent: [].
	self ___forgetCanonicalModule___: 'everycallablehasacall'

]

{ #category : 'Grail-Setup' }
EveryCallableHasACallTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
EveryCallableHasACallTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
EveryCallableHasACallTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
