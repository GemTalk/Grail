"What a class body puts over an inherited property is read, and called, as it is.

``p = helper'' over a base class's property p: the send self.p() is also the
property's getter, so the class used to get a getter that answered the value,
and self.p() answered helper instead of calling it.  A read asks the class for
the value now (Object >> ___grailPairEntry___:setter:), so the generated methods
only ever mean a call (Object class >> ___grailInstallAttrMethodShadows___:),
and ``del C.p'' removes them.

The tests load tests/python/function_over_property.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'FunctionOverPropertyTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
FunctionOverPropertyTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/function_over_property.py'
		name: 'functionoverproperty'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 3990.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
FunctionOverPropertyTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'functionoverproperty' ifAbsent: [].
	self ___forgetCanonicalModule___: 'functionoverproperty'

]

{ #category : 'Grail-Setup' }
FunctionOverPropertyTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
FunctionOverPropertyTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
FunctionOverPropertyTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
