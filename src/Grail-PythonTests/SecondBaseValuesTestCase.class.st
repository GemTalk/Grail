"What a second base holds as a value is inherited in MRO order.

Grail's superclass chain goes through one base.  An attribute set on another
base after its class statement, and everything in a class type() built, was
not found from a subclass of the class that names that base, and lost to a
later base's where it was: Object >> ___secondaryBaseAttr___:name:.

The tests load tests/python/second_base_values.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'SecondBaseValuesTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
SecondBaseValuesTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/second_base_values.py'
		name: 'secondbase'.
	self assert: ((mod @env1:___pyAttrLoad___: #'r') @env1:__len__) equals: 44.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
SecondBaseValuesTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'secondbase' ifAbsent: [].
	self ___forgetCanonicalModule___: 'secondbase'

]

{ #category : 'Grail-Setup' }
SecondBaseValuesTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
SecondBaseValuesTestCase >> testAClassBodyAttributeNeedsNoMroWalk [
	"The merge copies a class-body attribute of a second base, so its name is
	not one an attribute read looks up in MRO order: that walk costs several
	times the read."

	| mod values |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/second_base_values.py'
		name: 'secondbase'.
	self assert: mod notNil.
	values := SessionTemps current at: #'GrailOffChainValues' otherwise: nil.
	self assert: (values includes: #'lam').
	self deny: (values includes: #'bodyOnly')

]

{ #category : 'Grail-Tests' }
SecondBaseValuesTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
SecondBaseValuesTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
