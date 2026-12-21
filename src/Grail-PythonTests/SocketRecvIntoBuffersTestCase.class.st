"socket.recv_into and recvfrom_into read into any writable buffer, as
CPython's do (#2829): a bytearray, a writable memoryview or a slice of one,
an array.array, measured in bytes.  Grail measured the buffer with the
Smalltalk size, 0 for a memoryview and an array.array, so a whole-buffer read
asked for 0 bytes and any nbytes was refused as too large.  An array's export
is released after the read, so it can resize again.

The test loads tests/python/socket_recv_into_buffers.py and compares every
check with CPython's answer."
Class {
	#name : 'SocketRecvIntoBuffersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketRecvIntoBuffersTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
SocketRecvIntoBuffersTestCase >> fixtureModuleName [

	^ 'socket_recv_into_buffers'

]

{ #category : 'Grail-Fixture' }
SocketRecvIntoBuffersTestCase >> fixturePath [

	^ 'tests/python/socket_recv_into_buffers.py'

]

{ #category : 'Grail-Fixture' }
SocketRecvIntoBuffersTestCase >> fixtureResultsName [

	^ #'r'

]
