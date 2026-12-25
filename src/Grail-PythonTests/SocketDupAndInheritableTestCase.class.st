"socket.dup() and socket.fromfd() answer a new, close-on-exec descriptor
for the same socket, which outlives the original and is outlived by it;
os.get_inheritable and os.set_inheritable read and set FD_CLOEXEC, so a
socket's get_inheritable() and set_inheritable() work; and every
descriptor Grail makes -- sockets, os.open's, files' -- is not inheritable,
as CPython's are not (PEP 446).

The test loads tests/python/socket_dup_and_inheritable.py and compares
every check with CPython's answer."
Class {
	#name : 'SocketDupAndInheritableTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketDupAndInheritableTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
SocketDupAndInheritableTestCase >> fixtureModuleName [

	^ 'socket_dup_and_inheritable'

]

{ #category : 'Grail-Fixture' }
SocketDupAndInheritableTestCase >> fixturePath [

	^ 'tests/python/socket_dup_and_inheritable.py'

]

{ #category : 'Grail-Fixture' }
SocketDupAndInheritableTestCase >> fixtureResultsName [

	^ #'r'

]
