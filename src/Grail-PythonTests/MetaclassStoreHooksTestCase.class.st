"
C.x = v and del C.x ask the metaclass's __setattr__ and __delattr__, for a name of the
class body as for any other (#2808).

The test loads tests/python/metaclass_store_hooks.py and compares every check with CPython's answer.
"
Class {
	#name : 'MetaclassStoreHooksTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MetaclassStoreHooksTestCase >> fixtureCheckCount [

	^ 4

]

{ #category : 'Grail-Fixture' }
MetaclassStoreHooksTestCase >> fixtureModuleName [

	^ 'metaclass_store_hooks'

]

{ #category : 'Grail-Fixture' }
MetaclassStoreHooksTestCase >> fixturePath [

	^ 'tests/python/metaclass_store_hooks.py'

]
