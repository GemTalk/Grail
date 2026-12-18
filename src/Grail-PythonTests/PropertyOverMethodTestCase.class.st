"A property over a base's METHOD is what the base's own calls call.

``class A: def k(self)'' with ``def run(self): return self.k()'', and ``class
B(A): @property def k(self): return f'': ``B().run()'' calls f.  In A, where k
is a method, ``self.k()'' is the plain send ``self k'', and B's getter answers
to that selector, so the call answered f uncalled; with arguments it ran the
getter's argument check or A's method.  B now tells a call from a read by the
sender (Behavior >> ___grailCallThroughProperty___:, object class >>
___grailGetterSentAsCall___), and a property the class holds as a value gets
the dispatchers a function there gets (Object >>
___grailPropertyOverBaseMethod___:name:).

The tests load tests/python/property_over_method.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'PropertyOverMethodTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
PropertyOverMethodTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/property_over_method.py'
		name: 'propertyovermethod'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 1754.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
PropertyOverMethodTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'propertyovermethod' ifAbsent: [].
	self ___forgetCanonicalModule___: 'propertyovermethod'

]

{ #category : 'Grail-Setup' }
PropertyOverMethodTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
PropertyOverMethodTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
PropertyOverMethodTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
