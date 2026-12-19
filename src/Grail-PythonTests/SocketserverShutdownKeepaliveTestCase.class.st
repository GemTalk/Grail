"A socketserver shutdown() that lands before serve_forever() starts still
stops it, and an http.client keep-alive response releases its socket once its
body is read, so closing the connection lets the server thread end.

The test loads tests/python/socketserver_shutdown_keepalive.py and compares
every check with CPython's answer."
Class {
	#name : 'SocketserverShutdownKeepaliveTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketserverShutdownKeepaliveTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
SocketserverShutdownKeepaliveTestCase >> fixtureModuleName [

	^ 'socketserver_shutdown_keepalive'

]

{ #category : 'Grail-Fixture' }
SocketserverShutdownKeepaliveTestCase >> fixturePath [

	^ 'tests/python/socketserver_shutdown_keepalive.py'

]

{ #category : 'Grail-Fixture' }
SocketserverShutdownKeepaliveTestCase >> fixtureResultsName [

	^ #'r'

]
