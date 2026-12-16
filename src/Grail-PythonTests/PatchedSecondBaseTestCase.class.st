"A method that a class copied from a second base can still be replaced.

Grail's superclass chain goes through one base, and the other bases' compiled
methods are copied onto the class when it is made.  The copy ran whatever was
assigned afterwards -- to the base it came from, to the class, or to one
instance: object class >> ___grailInstallSelfSendDispatchers___: did not count
it as a def, and the attribute reads took it for the class's own.  With one base,
an instance's override made other instances pass over a nearer class's def.

The tests load tests/python/patched_second_base.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'PatchedSecondBaseTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
PatchedSecondBaseTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/patched_second_base.py'
		name: 'patchedsecond'.
	self assert: ((mod @env1:___pyAttrLoad___: #'r') @env1:__len__) equals: 47.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
PatchedSecondBaseTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'patchedsecond' ifAbsent: [].
	self ___forgetCanonicalModule___: 'patchedsecond'

]

{ #category : 'Grail-Setup' }
PatchedSecondBaseTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
PatchedSecondBaseTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
PatchedSecondBaseTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
