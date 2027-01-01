"A dict compares a key with __eq__ once per lookup, as CPython does: d[k],
d.get(k), d.setdefault(k), d[k] = v and each key of d1 == d2 probe the table
once (KeyValueDictionary >> __getitem__:, PyDict >> at:put:).  They probed it
twice, so an __eq__ with a side effect ran twice: test_ordered_dict's
test_issue119004_attribute_error.

A removal compares once as well (PyDict >> ___storedKey___:): del d[k] made six
calls, and a set's remove() and discard() one for each element passed.

The test loads tests/python/dict_key_compared_once.py and compares every
check with CPython's answer."
Class {
	#name : 'DictKeyComparedOnceTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DictKeyComparedOnceTestCase >> fixtureCheckCount [

	^ 31

]

{ #category : 'Grail-Fixture' }
DictKeyComparedOnceTestCase >> fixtureModuleName [

	^ 'dict_key_compared_once'

]

{ #category : 'Grail-Fixture' }
DictKeyComparedOnceTestCase >> fixturePath [

	^ 'tests/python/dict_key_compared_once.py'

]

{ #category : 'Grail-Fixture' }
DictKeyComparedOnceTestCase >> fixtureResultsName [

	^ #'r'

]
