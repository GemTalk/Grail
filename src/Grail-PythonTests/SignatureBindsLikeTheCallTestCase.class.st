"inspect.signature binds what the call takes, and nothing else.

signature(o.m) kept ``self'' when m was under functools.wraps, lru_cache or
contextmanager, so mock.patch.object(o, 'm', autospec=True) refused a correct
call.  A function with no parameters had a signature that bound any arguments,
so an autospec of one refused nothing (src/python/stdlib/inspect.py,
_signature_bound_method and _declares_no_parameters).

The tests load tests/python/signature_binds_like_the_call.py and compare every
check with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'SignatureBindsLikeTheCallTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
SignatureBindsLikeTheCallTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/signature_binds_like_the_call.py'
		name: 'signaturebindslikethecall'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 267.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
SignatureBindsLikeTheCallTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'signaturebindslikethecall' ifAbsent: [].
	self ___forgetCanonicalModule___: 'signaturebindslikethecall'

]

{ #category : 'Grail-Setup' }
SignatureBindsLikeTheCallTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
SignatureBindsLikeTheCallTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
SignatureBindsLikeTheCallTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
