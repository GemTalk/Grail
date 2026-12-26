"socket()'s family, type and proto are converted and refused as CPython's
are (TypeError, OverflowError, and the platform's errno for a socket GsSocket
cannot make), a bare _socket.socket prints and names itself as CPython's
does, pickling a socket is a TypeError at every protocol, and
getservbyname/getservbyport check their arguments and find no service for a
number.

The test loads tests/python/socket_constructor_and_services.py and compares
every check with CPython's answer."
Class {
	#name : 'SocketConstructorAndServicesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketConstructorAndServicesTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
SocketConstructorAndServicesTestCase >> fixtureModuleName [

	^ 'socket_constructor_and_services'

]

{ #category : 'Grail-Fixture' }
SocketConstructorAndServicesTestCase >> fixturePath [

	^ 'tests/python/socket_constructor_and_services.py'

]

{ #category : 'Grail-Fixture' }
SocketConstructorAndServicesTestCase >> fixtureResultsName [

	^ #'r'

]
