"What is stored on a class over a method, and is not a function, is called
without the instance.

Once something is stored over a compiled method a dispatcher stands in for it,
and object >> ___grailCallOverride___:name:args:kw: passed self to whatever it
found there: a Mock recorded call(self, x) for a method's own self.m(x).
Super >> ___bindHolderValue___: did the same for super().m, and so did the
constructors for a stored __init__.  All now ask object >>
___typeAttrBound___:.

The tests load tests/python/unbound_class_callables.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'UnboundClassCallablesTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
UnboundClassCallablesTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/unbound_class_callables.py'
		name: 'unboundclasscallables'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 96.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
UnboundClassCallablesTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'unboundclasscallables' ifAbsent: [].
	self ___forgetCanonicalModule___: 'unboundclasscallables'

]

{ #category : 'Grail-Setup' }
UnboundClassCallablesTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
UnboundClassCallablesTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
UnboundClassCallablesTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
