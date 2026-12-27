"The loader the import gives a source module is an
importlib.machinery.SourceFileLoader, as CPython's is (#3041).  The import
used a Smalltalk class of its own while machinery.SourceFileLoader was a
separate Python class, so a module's loader was no instance of it, and a
loader built for the same file was not equal to it: pydoc.importfile's spec
differed from the import's.  The checks cover the class and its names,
equality and hashing, the specs of spec_from_file_location, pydoc.importfile
and a FileFinder, the constructor's arguments, get_data, exec_module,
load_module, vars(), subclasses that override get_data or __init__, the
repr and the importlib.abc registrations.

The test loads tests/python/source_loader_class.py and compares every check
with CPython's answer."
Class {
	#name : 'SourceLoaderClassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SourceLoaderClassTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
SourceLoaderClassTestCase >> fixtureModuleName [

	^ 'source_loader_class'

]

{ #category : 'Grail-Fixture' }
SourceLoaderClassTestCase >> fixturePath [

	^ 'tests/python/source_loader_class.py'

]

{ #category : 'Grail-Fixture' }
SourceLoaderClassTestCase >> fixtureResultsName [

	^ #'r'

]
