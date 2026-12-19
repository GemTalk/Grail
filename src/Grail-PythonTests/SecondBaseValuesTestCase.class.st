"What a second base holds as a value is inherited in MRO order.

Grail's superclass chain goes through one base.  An attribute set on another
base after its class statement, and everything in a class type() built, was
not found from a subclass of the class that names that base, and lost to a
later base's where it was: Object >> ___secondaryBaseAttr___:name:.

The tests load tests/python/second_base_values.py and compare every check with
CPython's answer."
Class {
	#name : 'SecondBaseValuesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SecondBaseValuesTestCase >> fixtureCheckCount [

	^ 47

]

{ #category : 'Grail-Fixture' }
SecondBaseValuesTestCase >> fixtureModuleName [

	^ 'secondbase'

]

{ #category : 'Grail-Fixture' }
SecondBaseValuesTestCase >> fixturePath [

	^ 'tests/python/second_base_values.py'

]

{ #category : 'Grail-Fixture' }
SecondBaseValuesTestCase >> fixtureResultsName [

	^ #'r'

]

{ #category : 'Grail-Tests' }
SecondBaseValuesTestCase >> testAClassBodyAttributeNeedsNoMroWalk [
	"The merge copies a class-body attribute of a second base, so its name is
	not one an attribute read looks up in MRO order: that walk costs several
	times the read."

	| mod values |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/second_base_values.py'
		name: 'secondbase'.
	self assert: mod notNil.
	values := SessionTemps current at: #'GrailOffChainValues' otherwise: nil.
	self assert: (values includes: #'lam').
	self deny: (values includes: #'bodyOnly')

]
