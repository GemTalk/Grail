"A value replaces a def the class body gave the name earlier, for calls too.

``def m(self, p)'' and then ``m = 3'' leaves the class with the value alone, so
CPython's ``self.m(1)'' raises TypeError.  Grail compiles ``self.m(1)'' to a
direct send of the def's method and stores the value where reads look first,
so a read found 3 and the call ran the def.  A value that is neither callable
nor a descriptor now gets the self-send dispatchers when a def of its name is
there to stand over (Object class >> ___grailValueTakesADefsCalls___:name:).

The tests load tests/python/def_then_value.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'DefThenValueTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
DefThenValueTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/def_then_value.py'
		name: 'defthenvalue'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 5053.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
DefThenValueTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'defthenvalue' ifAbsent: [].
	self ___forgetCanonicalModule___: 'defthenvalue'

]

{ #category : 'Grail-Setup' }
DefThenValueTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
DefThenValueTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
DefThenValueTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
