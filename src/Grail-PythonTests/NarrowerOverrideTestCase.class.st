"An override hides its base's method whatever number of arguments either takes.

Grail spells a method's argument count in its selector, so ``def m(self)'' over
``def m(self, a)'' left ``m:'' to the base, and Sub().m(1) ran the base's method
where CPython raises TypeError (Behavior >>
___grailCoverInheritedSpellings___).

The tests load tests/python/narrower_override.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'NarrowerOverrideTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
NarrowerOverrideTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/narrower_override.py'
		name: 'narroweroverride'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 49.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
NarrowerOverrideTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'narroweroverride' ifAbsent: [].
	self ___forgetCanonicalModule___: 'narroweroverride'

]

{ #category : 'Grail-Setup' }
NarrowerOverrideTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
NarrowerOverrideTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
NarrowerOverrideTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
