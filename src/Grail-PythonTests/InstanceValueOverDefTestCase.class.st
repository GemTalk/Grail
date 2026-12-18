"A value stored on an instance over a def is what that instance's calls reach.

After ``o.m = None'' over ``def m(self, p)'', CPython's ``o.m(1)'' and the
instance's own ``self.m(1)'' find the instance's attribute first and raise
TypeError.  Grail compiles both to a direct send of the def's method, and a
store on an instance gave the send's self-send dispatchers only a callable, so
the def ran.  A value that is not callable now gets them too when a def of its
name is there to stand over (Object class >> ___grailInstanceValueTakesADefsCalls___:).

The tests load tests/python/instance_value_over_def.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'InstanceValueOverDefTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
InstanceValueOverDefTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/instance_value_over_def.py'
		name: 'instancevalueoverdef'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 6409.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
InstanceValueOverDefTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'instancevalueoverdef' ifAbsent: [].
	self ___forgetCanonicalModule___: 'instancevalueoverdef'

]

{ #category : 'Grail-Setup' }
InstanceValueOverDefTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
InstanceValueOverDefTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
InstanceValueOverDefTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
