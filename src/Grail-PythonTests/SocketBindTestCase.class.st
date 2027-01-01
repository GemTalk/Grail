"bind() leaves SO_REUSEADDR as the program set it, refuses a port in use, and
binds as CPython's does (#4051).

The test loads tests/python/socket_bind.py and compares every check with
CPython's answer."
Class {
	#name : 'SocketBindTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SocketBindTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
SocketBindTestCase >> fixtureModuleName [

	^ 'socket_bind'

]

{ #category : 'Grail-Fixture' }
SocketBindTestCase >> fixturePath [

	^ 'tests/python/socket_bind.py'

]

{ #category : 'Grail-Fixture' }
SocketBindTestCase >> fixtureResultsName [

	^ #'r'

]
