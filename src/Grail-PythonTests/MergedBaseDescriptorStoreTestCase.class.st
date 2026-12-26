"A store reaches a data descriptor that a class gets through a base merged into
one of its bases.  ``class Y(Mixin, M)'' with ``class M(A, P)'' is rooted at
Mixin, and P's ``x = property(...)'' is off its superclass chain: a read found
it through the MRO, and a store wrote an instance attribute beside it.  mock's
AsyncMock lost its side_effect that way.  The store now asks the MRO too, when
the class's record says it holds a data descriptor of the name (Object >>
___instanceDataDescriptorFor___:, Object >> ___grailDataDescriptorStored___:).

The test loads tests/python/merged_base_descriptor_store.py and compares every
check with CPython's answer."
Class {
	#name : 'MergedBaseDescriptorStoreTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MergedBaseDescriptorStoreTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
MergedBaseDescriptorStoreTestCase >> fixtureModuleName [

	^ 'merged_base_descriptor_store'

]

{ #category : 'Grail-Fixture' }
MergedBaseDescriptorStoreTestCase >> fixturePath [

	^ 'tests/python/merged_base_descriptor_store.py'

]
