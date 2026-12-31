"type.__flags__, and ABCMeta's refusal of a class that is both a sequence and a
mapping (#3755).

The test loads tests/python/class_flags.py and compares every check with
CPython's answer."
Class {
	#name : 'ClassFlagsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassFlagsTestCase >> fixtureCheckCount [

	^ 45

]

{ #category : 'Grail-Fixture' }
ClassFlagsTestCase >> fixtureModuleName [

	^ 'class_flags'

]

{ #category : 'Grail-Fixture' }
ClassFlagsTestCase >> fixturePath [

	^ 'tests/python/class_flags.py'

]
