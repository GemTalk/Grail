"A property, or another descriptor, over a method that the base calls as
``self.k()''.

Inside the base's methods ``self.k()'' is a send to the instance, and the
property's getter answers to the same selector, so the call answered the
property's value instead of calling it.  With a default or ``*args'' in the
base's def the send reached the getter's wrapper and raised TypeError, and
``k = property(...)'', two arguments, or a property stored on the class after
its class statement ran the base's method.

The tests load tests/python/property_over_a_base_method.py, which is imported
here, so its classes take the canonical overlay's store, and compare every
check with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'PropertyOverABaseMethodTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
PropertyOverABaseMethodTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/property_over_a_base_method.py'
		name: 'propertyoverabasemethod'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 1604.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
PropertyOverABaseMethodTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'propertyoverabasemethod' ifAbsent: [].
	self ___forgetCanonicalModule___: 'propertyoverabasemethod'

]

{ #category : 'Grail-Setup' }
PropertyOverABaseMethodTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
PropertyOverABaseMethodTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
PropertyOverABaseMethodTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
