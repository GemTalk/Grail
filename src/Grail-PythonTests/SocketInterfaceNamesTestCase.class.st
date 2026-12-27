"socket.if_nameindex() lists the machine's network interfaces as (index,
name) tuples, from the C library, and if_nametoindex and if_indextoname
map one to the other, converting and refusing their arguments as CPython's
do.

The test loads tests/python/socket_interface_names.py and compares every
check with CPython's answer."
Class {
	#name : 'SocketInterfaceNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketInterfaceNamesTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
SocketInterfaceNamesTestCase >> fixtureModuleName [

	^ 'socket_interface_names'

]

{ #category : 'Grail-Fixture' }
SocketInterfaceNamesTestCase >> fixturePath [

	^ 'tests/python/socket_interface_names.py'

]

{ #category : 'Grail-Fixture' }
SocketInterfaceNamesTestCase >> fixtureResultsName [

	^ #'r'

]
