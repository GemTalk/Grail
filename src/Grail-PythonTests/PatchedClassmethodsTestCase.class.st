"A patched @classmethod or @staticmethod is the one a call runs.

cls.make(x) inside another classmethod compiles to a direct send of make: to
the class, so it ran the compiled method whatever C.make had been assigned.  A
store over one now puts a dispatcher on the metaclass, as a store over an
instance method puts one on the class (Object class >>
___grailClassSideSelectorsForPythonName___:).

The tests load tests/python/patched_classmethods.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'PatchedClassmethodsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
PatchedClassmethodsTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/patched_classmethods.py'
		name: 'patchedclassmethods'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 55.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
PatchedClassmethodsTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'patchedclassmethods' ifAbsent: [].
	self ___forgetCanonicalModule___: 'patchedclassmethods'

]

{ #category : 'Grail-Setup' }
PatchedClassmethodsTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
PatchedClassmethodsTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
PatchedClassmethodsTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
