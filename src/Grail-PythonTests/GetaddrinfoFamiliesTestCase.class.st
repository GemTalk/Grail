"socket.getaddrinfo answers each address in its own family, with CPython's
sockaddr tuples and protos, filters on a requested family, and answers the
wildcard address for a passive None host (#3052).

The test loads tests/python/getaddrinfo_families.py and compares every check
with CPython's answer.  testANameAnswersNoMappedIpv6Duplicate pins where Grail
differs on purpose."
Class {
	#name : 'GetaddrinfoFamiliesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GetaddrinfoFamiliesTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
GetaddrinfoFamiliesTestCase >> fixtureModuleName [

	^ 'getaddrinfo_families'

]

{ #category : 'Grail-Fixture' }
GetaddrinfoFamiliesTestCase >> fixturePath [

	^ 'tests/python/getaddrinfo_families.py'

]

{ #category : 'Grail-Fixture' }
GetaddrinfoFamiliesTestCase >> fixtureResultsName [

	^ #'r'

]

{ #category : 'Grail-Tests' }
GetaddrinfoFamiliesTestCase >> testANameAnswersNoMappedIpv6Duplicate [
	"A deliberate difference from CPython.  GemStone carries ::1 and :: as
	127.0.0.1 and 0.0.0.0, so 'localhost' and a None host, with no family
	asked for, answer only the IPv4 result: CPython also answers ::1 (or ::),
	and a server that binds every result, as asyncio's create_server does,
	would bind one port twice.  Asked for AF_INET6, they still answer it."

	self assert: (self eval: 'import socket
def addrs(*args):
    return [sa[0] for _, _, _, _, sa in socket.getaddrinfo(*args)]
(addrs(''localhost'', 80, 0, socket.SOCK_STREAM) == [''127.0.0.1'']
 and addrs(None, 80, 0, socket.SOCK_STREAM, 0, socket.AI_PASSIVE) == [''0.0.0.0'']
 and addrs(None, 80, 0, socket.SOCK_STREAM) == [''127.0.0.1'']
 and addrs(''localhost'', 80, socket.AF_INET6, socket.SOCK_STREAM) == [''::1''])')

]
