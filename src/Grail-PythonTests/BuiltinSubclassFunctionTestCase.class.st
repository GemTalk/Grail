"A function assigned in a subclass of a built-in is a method, as in any class.

``class C(dict): f = function'' called function without the instance (object >>
___pyAttrLoad___:).

The tests load tests/python/builtin_subclass_function.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'BuiltinSubclassFunctionTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
BuiltinSubclassFunctionTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/builtin_subclass_function.py'
		name: 'builtinsubclassfunction'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 97.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
BuiltinSubclassFunctionTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'builtinsubclassfunction' ifAbsent: [].
	self ___forgetCanonicalModule___: 'builtinsubclassfunction'

]

{ #category : 'Grail-Setup' }
BuiltinSubclassFunctionTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
BuiltinSubclassFunctionTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
BuiltinSubclassFunctionTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
