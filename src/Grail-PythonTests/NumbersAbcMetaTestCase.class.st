"The numbers ABCs are instances of abc.ABCMeta, as CPython's are: type() of
every ABC in the tower, and of a class built on one such as
fractions.Fraction, is ABCMeta, where Grail answered type (#3181).  A
metaclass= keyword that derives from ABCMeta wins, as CPython's most derived
metaclass does.

The test loads tests/python/numbers_abcmeta.py and compares every check with
CPython's answer."
Class {
	#name : 'NumbersAbcMetaTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NumbersAbcMetaTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
NumbersAbcMetaTestCase >> fixtureModuleName [

	^ 'numbers_abcmeta'

]

{ #category : 'Grail-Fixture' }
NumbersAbcMetaTestCase >> fixturePath [

	^ 'tests/python/numbers_abcmeta.py'

]
