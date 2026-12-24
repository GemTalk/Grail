"The module a meta-path loader's create_module makes gets the spec's
attributes, as CPython's module_from_spec gives them: __spec__ always, and
__name__, __loader__, __package__, __path__, __file__ and __cached__ where the
module has none.

The test loads tests/python/meta_path_created_module.py and compares every
check with CPython's answer."
Class {
	#name : 'MetaPathCreatedModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MetaPathCreatedModuleTestCase >> fixtureCheckCount [

	^ 5

]

{ #category : 'Grail-Fixture' }
MetaPathCreatedModuleTestCase >> fixtureModuleName [

	^ 'meta_path_created_module'

]

{ #category : 'Grail-Fixture' }
MetaPathCreatedModuleTestCase >> fixturePath [

	^ 'tests/python/meta_path_created_module.py'

]
