"A method whose arguments are all optional is a method, not a property.

``def m(self, a=5)'' is reached through two selectors, ``m'' and ``m:'', which
is also how a property's getter and setter are spelled.  Where Grail generates
both for a function -- type()'s namespace, a dataclass(slots=True), an override
of methods of both argument counts -- every test for a property took it for
one: reading ``obj.m'' ran m, and ``obj.m = v'' ran ``m(v)'' and dropped v.
Object >> ___grailIsCallForwarder___:or:in: tells them apart now, by the pragma
Grail's call forwarders carry.

The tests load tests/python/optional_argument_methods.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'OptionalArgumentMethodsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
OptionalArgumentMethodsTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/optional_argument_methods.py'
		name: 'optargs'.
	self assert: ((mod @env1:___pyAttrLoad___: #'r') @env1:__len__) equals: 35.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
OptionalArgumentMethodsTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'optargs' ifAbsent: [].
	self ___forgetCanonicalModule___: 'optargs'

]

{ #category : 'Grail-Setup' }
OptionalArgumentMethodsTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
OptionalArgumentMethodsTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
OptionalArgumentMethodsTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
