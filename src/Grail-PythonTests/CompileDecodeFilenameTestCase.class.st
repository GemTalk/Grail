"compile() names the file it was given in a source-decoding SyntaxError --
an unknown or non-text encoding, bytes the declared encoding cannot read, a
BOM beside another declaration, Non-UTF-8 code -- as CPython does and as
its parse errors already did.  They said '<string>' (#2787).

The test loads tests/python/compile_decode_filename.py and compares every
check with CPython's answer."
Class {
	#name : 'CompileDecodeFilenameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CompileDecodeFilenameTestCase >> fixtureCheckCount [

	^ 39

]

{ #category : 'Grail-Fixture' }
CompileDecodeFilenameTestCase >> fixtureModuleName [

	^ 'compile_decode_filename'

]

{ #category : 'Grail-Fixture' }
CompileDecodeFilenameTestCase >> fixturePath [

	^ 'tests/python/compile_decode_filename.py'

]
