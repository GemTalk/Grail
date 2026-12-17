"A decorated method with five parameters or more can be called.

With five arguments the kernel cannot run a method it is given, so Grail sent the
name.  In a class with a decorated def the name is answered by the dispatcher that
calls the wrapper, so the wrapper called itself (UnboundMethod >>
___performMethod___:on:args:).

The tests load tests/python/decorated_five_arguments.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'DecoratedFiveArgumentsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
DecoratedFiveArgumentsTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/decorated_five_arguments.py'
		name: 'decoratedfivearguments'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 21.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
DecoratedFiveArgumentsTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'decoratedfivearguments' ifAbsent: [].
	self ___forgetCanonicalModule___: 'decoratedfivearguments'

]

{ #category : 'Grail-Setup' }
DecoratedFiveArgumentsTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
DecoratedFiveArgumentsTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
DecoratedFiveArgumentsTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
