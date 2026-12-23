"_imp, and importlib.machinery's BuiltinImporter, FrozenImporter,
WindowsRegistryFinder and ExtensionFileLoader.

CPython's importlib._bootstrap defines BuiltinImporter and FrozenImporter
over the C module _imp, _bootstrap_external defines WindowsRegistryFinder and
ExtensionFileLoader, and importlib.abc registers all four.  Grail had none of
them and no _imp.  A built-in module's loader is BuiltinImporter, as
sys.__loader__ is in CPython; Grail's was None.  Grail freezes nothing, so
FrozenImporter finds nothing.

The test loads tests/python/imp_and_builtin_importer.py and compares every
check with CPython's answer."
Class {
	#name : 'ImpAndBuiltinImporterTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImpAndBuiltinImporterTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
ImpAndBuiltinImporterTestCase >> fixtureModuleName [

	^ 'imp_and_builtin_importer'

]

{ #category : 'Grail-Fixture' }
ImpAndBuiltinImporterTestCase >> fixturePath [

	^ 'tests/python/imp_and_builtin_importer.py'

]
