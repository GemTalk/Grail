"A class is an instance of its metaclass's second base, and super() in a
metaclass method walks the metaclass's MRO to reach it: with
``class Meta3(Meta1, Meta2)'' and ``class C(metaclass=Meta3)'',
isinstance(C, Meta2) holds and Meta1's super() goes on to Meta2 (#3139).
test_inspect's test_classify_VirtualAttribute_multi_classes.

The test loads tests/python/super_metaclass_second_base.py and compares every
check with CPython's answer."
Class {
	#name : 'SuperMetaclassSecondBaseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SuperMetaclassSecondBaseTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
SuperMetaclassSecondBaseTestCase >> fixtureModuleName [

	^ 'super_metaclass_second_base'

]

{ #category : 'Grail-Fixture' }
SuperMetaclassSecondBaseTestCase >> fixturePath [

	^ 'tests/python/super_metaclass_second_base.py'

]

{ #category : 'Grail-Fixture' }
SuperMetaclassSecondBaseTestCase >> fixtureResultsName [

	^ #'r'

]
