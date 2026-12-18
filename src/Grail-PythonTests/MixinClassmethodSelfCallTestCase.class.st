"``self.k(...)'' where k is a class or static method of a mixin joined with a
built-in.

``class Failure(Mixin, Exception)'', and a method of Mixin that calls its own
@classmethod as ``self.k()'': the send ``_k:kw:'' missed on the instance and
ended the session, since the recovery that loads the attribute and calls it
declined the packed spelling (Object >> ___directCallRecover___:args:).

The tests load tests/python/mixin_classmethod_self_call.py and compare every
check with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'MixinClassmethodSelfCallTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
MixinClassmethodSelfCallTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/mixin_classmethod_self_call.py'
		name: 'mixinclassmethodselfcall'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 73.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
MixinClassmethodSelfCallTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'mixinclassmethodselfcall' ifAbsent: [].
	self ___forgetCanonicalModule___: 'mixinclassmethodselfcall'

]

{ #category : 'Grail-Setup' }
MixinClassmethodSelfCallTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
MixinClassmethodSelfCallTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
MixinClassmethodSelfCallTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
