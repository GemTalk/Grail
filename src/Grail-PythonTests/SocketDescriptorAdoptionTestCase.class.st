"socket(fileno=fd) adopts a descriptor, and socket.close(fd) closes one, as
CPython's do: the descriptor converted as CPython converts it (TypeError,
OverflowError, ValueError for a negative one), EBADF for one that is not open
and ENOTSOCK for one that is not a socket, the type an adopted socket really
has, and EBADF -- not an uncatchable Smalltalk error -- from a socket whose
descriptor another object, socket.close or os.close closed under it.

The test loads tests/python/socket_descriptor_adoption.py and compares every
check with CPython's answer."
Class {
	#name : 'SocketDescriptorAdoptionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketDescriptorAdoptionTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
SocketDescriptorAdoptionTestCase >> fixtureModuleName [

	^ 'socket_descriptor_adoption'

]

{ #category : 'Grail-Fixture' }
SocketDescriptorAdoptionTestCase >> fixturePath [

	^ 'tests/python/socket_descriptor_adoption.py'

]

{ #category : 'Grail-Fixture' }
SocketDescriptorAdoptionTestCase >> fixtureResultsName [

	^ #'r'

]
