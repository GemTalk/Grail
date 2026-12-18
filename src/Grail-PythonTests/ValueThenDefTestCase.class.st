"A def replaces a value the class body gave the name earlier.

``m = None'' and then ``def m(self)'' leaves the class with the method alone.
Grail compiles the def before the body runs and stored the value after it, where
every read looks first, so the def was lost and nothing said so.  The body drops
the value when it reaches the def (ClassDefAst >> ___defsTakingABoundName___,
Object class >> ___classBodyDefTakesName___:).

The tests load tests/python/value_then_def.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'ValueThenDefTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ValueThenDefTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/value_then_def.py'
		name: 'valuethendef'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 7588.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
ValueThenDefTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'valuethendef' ifAbsent: [].
	self ___forgetCanonicalModule___: 'valuethendef'

]

{ #category : 'Grail-Setup' }
ValueThenDefTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
ValueThenDefTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
ValueThenDefTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
