"socket.gethostbyaddr and socket.gethostbyname_ex answer a tuple of (str,
list, list), as CPython's do, so socket.getfqdn -- which CPython's
http.server calls when it binds -- can insert into the alias list.

The test loads tests/python/socket_host_lookup_types.py and compares every
check with CPython's answer."
Class {
	#name : 'SocketHostLookupTypesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketHostLookupTypesTestCase >> fixtureCheckCount [

	^ 5

]

{ #category : 'Grail-Fixture' }
SocketHostLookupTypesTestCase >> fixtureModuleName [

	^ 'socket_host_lookup_types'

]

{ #category : 'Grail-Fixture' }
SocketHostLookupTypesTestCase >> fixturePath [

	^ 'tests/python/socket_host_lookup_types.py'

]

{ #category : 'Grail-Fixture' }
SocketHostLookupTypesTestCase >> fixtureResultsName [

	^ #'r'

]
