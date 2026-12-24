"An lru_cache wrapper is a method descriptor, as in CPython: its type has
__get__, so inspect.isroutine is true of a cached function and doctest
gives a cached function's doctest a line number (#2615).  Binding a cached
method is unchanged.

The test loads tests/python/lru_cache_descriptor.py and compares every
check with CPython's answer."
Class {
	#name : 'LruCacheDescriptorTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LruCacheDescriptorTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
LruCacheDescriptorTestCase >> fixtureModuleName [

	^ 'lru_cache_descriptor'

]

{ #category : 'Grail-Fixture' }
LruCacheDescriptorTestCase >> fixturePath [

	^ 'tests/python/lru_cache_descriptor.py'

]
