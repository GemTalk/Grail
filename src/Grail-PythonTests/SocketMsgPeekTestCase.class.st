"recv, recvfrom, recv_into, recvfrom_into, recvmsg and recvmsg_into with
MSG_PEEK answer what the next read would and leave it queued, on a stream
and a datagram socket, as CPython's do: the C library peeks at the
GsSocket's descriptor, which GsSocket itself cannot (#3202).

The test loads tests/python/socket_msg_peek.py and compares every check
with CPython's answer."
Class {
	#name : 'SocketMsgPeekTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketMsgPeekTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
SocketMsgPeekTestCase >> fixtureModuleName [

	^ 'socket_msg_peek'

]

{ #category : 'Grail-Fixture' }
SocketMsgPeekTestCase >> fixturePath [

	^ 'tests/python/socket_msg_peek.py'

]

{ #category : 'Grail-Fixture' }
SocketMsgPeekTestCase >> fixtureResultsName [

	^ #'r'

]
