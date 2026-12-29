"socket.gethostbyname(), gethostbyname_ex(), gethostbyaddr() and getaddrinfo()
encode a host name that is not ASCII with the idna codec, as CPython does.
They handed the resolver the name itself, so no internationalised name
resolved (#3561).

The test loads tests/python/socket_lookups_encode_idna.py and compares every
check with CPython's answer.  It needs no network: IDNA maps the full-width
spelling of 'localhost' to 'localhost'."
Class {
	#name : 'SocketLookupsEncodeIdnaTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketLookupsEncodeIdnaTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
SocketLookupsEncodeIdnaTestCase >> fixtureModuleName [

	^ 'socket_lookups_encode_idna'

]

{ #category : 'Grail-Fixture' }
SocketLookupsEncodeIdnaTestCase >> fixturePath [

	^ 'tests/python/socket_lookups_encode_idna.py'

]
