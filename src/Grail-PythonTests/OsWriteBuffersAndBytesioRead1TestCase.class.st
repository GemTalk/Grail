"os.write takes any buffer, as CPython's ``y*'' converter does, and
BytesIO.read1 is BytesIO's own read rather than a send of self.read.
CPython's test_io found both: _pyio's FileIO hands an array.array straight to
os.write (PyIOTest test_array_writes), and a BytesIO subclass that wraps read
and read1 around super() got its own read's answer back from super().read1
(C/PyTextIOWrapperTest test_read_byteslike).

The test loads tests/python/os_write_buffers_and_bytesio_read1.py and
compares every check with CPython's answer."
Class {
	#name : 'OsWriteBuffersAndBytesioRead1TestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsWriteBuffersAndBytesioRead1TestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
OsWriteBuffersAndBytesioRead1TestCase >> fixtureModuleName [

	^ 'os_write_buffers_and_bytesio_read1'

]

{ #category : 'Grail-Fixture' }
OsWriteBuffersAndBytesioRead1TestCase >> fixturePath [

	^ 'tests/python/os_write_buffers_and_bytesio_read1.py'

]

{ #category : 'Grail-Fixture' }
OsWriteBuffersAndBytesioRead1TestCase >> fixtureResultsName [

	^ #'r'

]
