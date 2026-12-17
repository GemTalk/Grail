"One base's value against another's method: the first class of the MRO decides.

A class statement with several bases copies what its other bases hold onto the
class, methods in one pass and values in another, and neither asked about the
other.  ``class R(P, Q)'' with its own ``def m'' answered Q's ``m = 'x'''
(importlib ___mergeSecondaryBases___:bases:resolved:).

The tests load tests/python/value_or_def_by_mro.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'ValueOrDefByMroTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ValueOrDefByMroTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/value_or_def_by_mro.py'
		name: 'valueordefbymro'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 25.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
ValueOrDefByMroTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'valueordefbymro' ifAbsent: [].
	self ___forgetCanonicalModule___: 'valueordefbymro'

]

{ #category : 'Grail-Setup' }
ValueOrDefByMroTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
ValueOrDefByMroTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
ValueOrDefByMroTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
