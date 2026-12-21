"
collections.OrderedDict is CPython's pure-Python class: live views, keys() read
from a mapping, order kept by a subclass that skips __init__.  A dict subclass
that defines __new__ runs it, and dict.update refuses a second positional.

The test loads tests/python/ordered_dict_linked_list.py and compares every
check with CPython's answer.
"
Class {
	#name : 'OrderedDictLinkedListTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OrderedDictLinkedListTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
OrderedDictLinkedListTestCase >> fixtureModuleName [

	^ 'ordereddictlinkedlist'

]

{ #category : 'Grail-Fixture' }
OrderedDictLinkedListTestCase >> fixturePath [

	^ 'tests/python/ordered_dict_linked_list.py'

]
