"importlib.machinery.SourceFileLoader decodes source as PEP 263 says, and
keeps the deprecated load_module.

CPython's SourceLoader.get_source decodes a file's bytes with
importlib.util.decode_source: a UTF-8 BOM or a coding cookie on the first or
second line picks the encoding, a BOM with a cookie that is not UTF-8 is a
SyntaxError, and newlines are universal.  Grail's loader decoded every file
as UTF-8.  Its load_module, deprecated but still in 3.14, checks the name
and hands over to importlib._bootstrap._load_module_shim; Grail had none.
PySourceFileLoader, the loader the import gives a module, decoded its
get_source as UTF-8 only; it now decodes as the import does, with universal
newlines.  Its repr named the module's path; it is now object's, as
in CPython.

The test loads tests/python/source_loader_decoding.py and compares every
check with CPython's answer."
Class {
	#name : 'SourceLoaderDecodingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SourceLoaderDecodingTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
SourceLoaderDecodingTestCase >> fixtureModuleName [

	^ 'source_loader_decoding'

]

{ #category : 'Grail-Fixture' }
SourceLoaderDecodingTestCase >> fixturePath [

	^ 'tests/python/source_loader_decoding.py'

]
