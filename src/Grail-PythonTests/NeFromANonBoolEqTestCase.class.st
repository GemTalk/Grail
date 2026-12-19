"``a != b'' when an __eq__ answers something other than a bool.

CPython's default __ne__ negates the TRUTH of what __eq__ answers.  Grail sent
Smalltalk #not to the answer itself, so ``E() != 1'' with an __eq__ answering
'yes' ended the session in an uncatchable MessageNotUnderstood.  A built-in's
own != (list, dict, set, bytes, complex, date, ...) ran a subclass's __eq__ the
same way, and ``1 != E()'' negated E's __eq__ rather than asking its __ne__.

The tests load tests/python/ne_from_a_non_bool_eq.py, which is imported here,
and compare every check with CPython's answer, on the IR arm and on the text
arm."
Class {
	#name : 'NeFromANonBoolEqTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
NeFromANonBoolEqTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/ne_from_a_non_bool_eq.py'
		name: 'nefromanonbooleq'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 1014.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
NeFromANonBoolEqTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'nefromanonbooleq' ifAbsent: [].
	self ___forgetCanonicalModule___: 'nefromanonbooleq'

]

{ #category : 'Grail-Setup' }
NeFromANonBoolEqTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
NeFromANonBoolEqTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
NeFromANonBoolEqTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
