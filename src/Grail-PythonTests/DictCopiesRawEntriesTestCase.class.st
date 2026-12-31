"Copying a dict, or unpacking a list or tuple, reads its storage: a subclass's
own __getitem__ is not called, and its keys() only beside an __iter__.

The test loads tests/python/dict_copies_raw_entries.py and compares every
check with CPython's answer."
Class {
	#name : 'DictCopiesRawEntriesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DictCopiesRawEntriesTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
DictCopiesRawEntriesTestCase >> fixtureModuleName [

	^ 'dict_copies_raw_entries'

]

{ #category : 'Grail-Fixture' }
DictCopiesRawEntriesTestCase >> fixturePath [

	^ 'tests/python/dict_copies_raw_entries.py'

]
