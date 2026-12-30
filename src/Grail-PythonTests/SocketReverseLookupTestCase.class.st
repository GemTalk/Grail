"socket.gethostbyaddr() and getnameinfo() ask the C library, as CPython's do,
with the platform's own NI_ and EAI_ numbers (#3364).

The test loads tests/python/socket_reverse_lookup.py and compares every check
with CPython's answer."
Class {
	#name : 'SocketReverseLookupTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketReverseLookupTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
SocketReverseLookupTestCase >> fixtureModuleName [

	^ 'socket_reverse_lookup'

]

{ #category : 'Grail-Fixture' }
SocketReverseLookupTestCase >> fixturePath [

	^ 'tests/python/socket_reverse_lookup.py'

]
