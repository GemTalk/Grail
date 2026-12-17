"Of two methods of one name, the nearest class's is the one that runs, whatever
decorator either has.

Grail compiles @staticmethod and @classmethod onto the metaclass and a plain
def onto the class.  Reading obj.m asked the metaclass first, so a plain def in
a subclass lost to a base's @staticmethod m (Behavior >>
___grailNearestDefSide___:family:).

The tests load tests/python/nearest_def_wins.py and compare every check with
CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'NearestDefWinsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
NearestDefWinsTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/nearest_def_wins.py'
		name: 'nearestdefwins'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 68.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
NearestDefWinsTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'nearestdefwins' ifAbsent: [].
	self ___forgetCanonicalModule___: 'nearestdefwins'

]

{ #category : 'Grail-Setup' }
NearestDefWinsTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
NearestDefWinsTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
NearestDefWinsTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
