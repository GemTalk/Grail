"A base written left of a dict storage base wins, as C3 has it (#2657):
importlib >> ___primaryChainProvides___:forClass:mergingFrom: lets PyDict and
the kernel dictionaries above it stand where dict does in the MRO.  And
dict's own merges -- __init__, dict.update(d, x), |= -- go through
KeyValueDictionary >> ___pyUpdate___:, which no Python subclass overrides.
test_ordered_dict's PySimpleLRUCacheTests.

The test loads tests/python/mixin_before_dict_storage.py and compares every
check with CPython's answer."
Class {
	#name : 'MixinBeforeDictStorageTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MixinBeforeDictStorageTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
MixinBeforeDictStorageTestCase >> fixtureModuleName [

	^ 'mixin_before_dict_storage'

]

{ #category : 'Grail-Fixture' }
MixinBeforeDictStorageTestCase >> fixturePath [

	^ 'tests/python/mixin_before_dict_storage.py'

]

{ #category : 'Grail-Fixture' }
MixinBeforeDictStorageTestCase >> fixtureResultsName [

	^ #'r'

]
