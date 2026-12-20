"socket.recvfrom and recvfrom_into answer as CPython's do (#2826).  On a
stream socket they are recv plus an address of None: at most bufsize bytes,
within the socket's timeout, b'' at EOF.  On a datagram socket a datagram
longer than bufsize is cut to bufsize and the rest discarded.  Grail used
GemStone's UDP primitive for both, which answered every byte waiting, waited
with no timeout, and looped for good at EOF, so test_socket hung on Linux.

The test loads tests/python/socket_recvfrom.py and compares every check with
CPython's answer."
Class {
	#name : 'SocketRecvfromTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketRecvfromTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
SocketRecvfromTestCase >> fixtureModuleName [

	^ 'socket_recvfrom'

]

{ #category : 'Grail-Fixture' }
SocketRecvfromTestCase >> fixturePath [

	^ 'tests/python/socket_recvfrom.py'

]

{ #category : 'Grail-Fixture' }
SocketRecvfromTestCase >> fixtureResultsName [

	^ #'r'

]
