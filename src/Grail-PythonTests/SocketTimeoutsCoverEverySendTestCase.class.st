"A socket's timeout bounds sendall, sendto and connect, as it bounds send:
sendall and sendto on a connected stream socket blocked for good once the
peer stopped reading, and an expired connect raised BlockingIOError where
CPython raises TimeoutError.

The test loads tests/python/socket_timeouts_cover_every_send.py and compares
every check with CPython's answer."
Class {
	#name : 'SocketTimeoutsCoverEverySendTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketTimeoutsCoverEverySendTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
SocketTimeoutsCoverEverySendTestCase >> fixtureModuleName [

	^ 'socket_timeouts_cover_every_send'

]

{ #category : 'Grail-Fixture' }
SocketTimeoutsCoverEverySendTestCase >> fixturePath [

	^ 'tests/python/socket_timeouts_cover_every_send.py'

]
