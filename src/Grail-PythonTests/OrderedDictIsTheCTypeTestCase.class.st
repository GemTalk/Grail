"
collections.OrderedDict behaves as CPython's C type: its views and iterator are
odict_keys and the like, a change of the keys or their order is noticed by an
iterator, and it keeps nothing beside the dict (#4103).

The test loads tests/python/ordered_dict_is_the_c_type.py and compares every
check with CPython's answer.
"
Class {
	#name : 'OrderedDictIsTheCTypeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OrderedDictIsTheCTypeTestCase >> fixtureCheckCount [

	^ 180

]

{ #category : 'Grail-Fixture' }
OrderedDictIsTheCTypeTestCase >> fixtureModuleName [

	^ 'ordereddictisthectype'

]

{ #category : 'Grail-Fixture' }
OrderedDictIsTheCTypeTestCase >> fixturePath [

	^ 'tests/python/ordered_dict_is_the_c_type.py'

]

{ #category : 'Grail-Fixture' }
OrderedDictIsTheCTypeTestCase >> fixtureResultsName [

	^ #'r'

]
