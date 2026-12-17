"What replaces a property is what its name reads, stores to and deletes.

Grail compiles a property to methods, and ran them whatever a nearer class, or
the class itself, had since been given under the name: after
mock.patch.object(C, 'p', 5), C().p still ran the getter (object >>
___grailPairEntry___:setter:).

The tests load tests/python/property_replaced.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'PropertyReplacedTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
PropertyReplacedTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/property_replaced.py'
		name: 'propertyreplaced'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 70.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
PropertyReplacedTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'propertyreplaced' ifAbsent: [].
	self ___forgetCanonicalModule___: 'propertyreplaced'

]

{ #category : 'Grail-Setup' }
PropertyReplacedTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
PropertyReplacedTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
PropertyReplacedTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
