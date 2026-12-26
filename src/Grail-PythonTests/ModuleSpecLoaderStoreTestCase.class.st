"Assigning __loader__ or __spec__ on an imported module takes effect.  An
imported module holds both in dynamic instVars, which a read finds first, and
the assignment wrote the module's dictionary (module >> __loader__:,
module >> __spec__:), so the read went on answering what the import set.

The test loads tests/python/module_spec_loader_store.py and compares every
check with CPython's answer."
Class {
	#name : 'ModuleSpecLoaderStoreTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleSpecLoaderStoreTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
ModuleSpecLoaderStoreTestCase >> fixtureModuleName [

	^ 'module_spec_loader_store'

]

{ #category : 'Grail-Fixture' }
ModuleSpecLoaderStoreTestCase >> fixturePath [

	^ 'tests/python/module_spec_loader_store.py'

]
