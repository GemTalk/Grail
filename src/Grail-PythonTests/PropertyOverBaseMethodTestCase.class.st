"A property over a base class's method is what the base's own calls of it read.

``class Sub(Base): @property def m(self): return helper'' over ``def m(self)''
in Base: Base compiled ``self.m()'' to a send of its own def, and the plain
property's getter answers to that same send, so the call answered helper
without calling it; a def with a default or ``*args'' reached the getter's
argument check instead.  Such a property now gives the name up and is held as
a property object (Object class >> ___grailPropertiesOverInheritedDefs___), and
any property over a def -- decorated, assigned in the body, stored later --
gives the def dispatchers that read the property and call its value (Object
class >> ___grailPropertyShadowsADef___:name:).

The tests load tests/python/property_over_base_method.py and compare every
check with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'PropertyOverBaseMethodTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
PropertyOverBaseMethodTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/property_over_base_method.py'
		name: 'propertyoverbasemethod'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 362.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
PropertyOverBaseMethodTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'propertyoverbasemethod' ifAbsent: [].
	self ___forgetCanonicalModule___: 'propertyoverbasemethod'

]

{ #category : 'Grail-Setup' }
PropertyOverBaseMethodTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
PropertyOverBaseMethodTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
PropertyOverBaseMethodTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
