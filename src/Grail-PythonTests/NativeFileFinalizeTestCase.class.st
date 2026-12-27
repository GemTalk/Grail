"A native file collected while open warns ``ResourceWarning: unclosed file
<repr>'', naming the outermost file, and is flushed and closed, as CPython's
io classes are (GrailIOBase >> __del__).  close() flushes first, through the
attribute, and closes even when flush raises.  Grail's native files had no
destructor: a dropped file warned nothing, a subclass's super().__del__ raised
AttributeError, and close() never called flush.

The test loads tests/python/native_file_finalize.py and compares every check
with CPython's answer."
Class {
	#name : 'NativeFileFinalizeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NativeFileFinalizeTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
NativeFileFinalizeTestCase >> fixtureModuleName [

	^ 'native_file_finalize'

]

{ #category : 'Grail-Fixture' }
NativeFileFinalizeTestCase >> fixturePath [

	^ 'tests/python/native_file_finalize.py'

]
