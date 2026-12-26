"socket's arguments are converted and refused as CPython converts and refuses
them: addresses and ports (bind, connect, connect_ex, sendto), backlogs,
timeouts, htonl and its kin, inet_aton and inet_pton, getnameinfo, and the
data send, sendall and sendto take.  GemStone's GsSocket signals a Smalltalk
error no Python handler catches for a value it cannot use, or uses part of
it, so _grail_socket_args converts each first.  Also the errno of a bind or a
sendto the OS refused, and of a closed socket.

The test loads tests/python/socket_argument_checks.py and compares every
check with CPython's answer."
Class {
	#name : 'SocketArgumentChecksTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketArgumentChecksTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
SocketArgumentChecksTestCase >> fixtureModuleName [

	^ 'socket_argument_checks'

]

{ #category : 'Grail-Fixture' }
SocketArgumentChecksTestCase >> fixturePath [

	^ 'tests/python/socket_argument_checks.py'

]

{ #category : 'Grail-Fixture' }
SocketArgumentChecksTestCase >> fixtureResultsName [

	^ #'r'

]
