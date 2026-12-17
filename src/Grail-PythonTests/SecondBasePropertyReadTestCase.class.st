"A second base's property, read through the class, is that base's property.

``R.p'' for ``class R(P, Q)'' answered the getter that the merge copied, a
function (UnboundMethod >> ___grailPropertyOrSelf___).

The tests load tests/python/second_base_property_read.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'SecondBasePropertyReadTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
SecondBasePropertyReadTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/second_base_property_read.py'
		name: 'secondbasepropertyread'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 14.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
SecondBasePropertyReadTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'secondbasepropertyread' ifAbsent: [].
	self ___forgetCanonicalModule___: 'secondbasepropertyread'

]

{ #category : 'Grail-Setup' }
SecondBasePropertyReadTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
SecondBasePropertyReadTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
SecondBasePropertyReadTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
