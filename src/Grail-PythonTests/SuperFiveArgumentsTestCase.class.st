"super().m(a, b, c, d, e) runs the parent's method, however many arguments.

GemStone runs a given method on a given receiver with up to four arguments.
With five or more, super() sent the name to the object, which found the
override making the call and recursed.

The tests load tests/python/super_five_arguments.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'SuperFiveArgumentsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
SuperFiveArgumentsTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/super_five_arguments.py'
		name: 'superfivearguments'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 96.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
SuperFiveArgumentsTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'superfivearguments' ifAbsent: [].
	self ___forgetCanonicalModule___: 'superfivearguments'

]

{ #category : 'Grail-Setup' }
SuperFiveArgumentsTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
SuperFiveArgumentsTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
SuperFiveArgumentsTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
