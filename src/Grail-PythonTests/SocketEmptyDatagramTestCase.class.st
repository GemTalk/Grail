"sendto, send, sendall and sendmsg on a datagram socket send an empty
datagram for no bytes, which the receiver reads as b'', as CPython's do: the
C library sends it on the GsSocket's descriptor, which GsSocket itself
cannot (#3233).

The test loads tests/python/socket_empty_datagram.py and compares every check
with CPython's answer."
Class {
	#name : 'SocketEmptyDatagramTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketEmptyDatagramTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
SocketEmptyDatagramTestCase >> fixtureModuleName [

	^ 'socket_empty_datagram'

]

{ #category : 'Grail-Fixture' }
SocketEmptyDatagramTestCase >> fixturePath [

	^ 'tests/python/socket_empty_datagram.py'

]

{ #category : 'Grail-Fixture' }
SocketEmptyDatagramTestCase >> fixtureResultsName [

	^ #'r'

]
