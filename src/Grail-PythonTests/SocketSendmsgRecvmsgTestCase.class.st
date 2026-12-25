"socket.sendmsg, recvmsg and recvmsg_into without ancillary data, and
CMSG_LEN and CMSG_SPACE, answer as CPython's do.  GemStone's GsSocket has no
sendmsg() or recvmsg(), so Grail had all five as stubs raising OSError; none
of them needs one without ancillary data: a gather write, a read that reports
the sender and MSG_TRUNC, a scatter read, and two pieces of arithmetic.  Also
send() under a timeout, which now waits up to it for room and raises
TimeoutError, where it used to wait without bound.

The test loads tests/python/socket_sendmsg_recvmsg.py and compares every
check with CPython's answer."
Class {
	#name : 'SocketSendmsgRecvmsgTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketSendmsgRecvmsgTestCase >> fixtureCheckCount [

	^ 58

]

{ #category : 'Grail-Fixture' }
SocketSendmsgRecvmsgTestCase >> fixtureModuleName [

	^ 'socket_sendmsg_recvmsg'

]

{ #category : 'Grail-Fixture' }
SocketSendmsgRecvmsgTestCase >> fixturePath [

	^ 'tests/python/socket_sendmsg_recvmsg.py'

]

{ #category : 'Grail-Fixture' }
SocketSendmsgRecvmsgTestCase >> fixtureResultsName [

	^ #'r'

]
