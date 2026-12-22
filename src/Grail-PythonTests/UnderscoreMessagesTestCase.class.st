"Errors about a name spelled ``_'' quote it as ``_''.  The duplicate-argument
SyntaxError and the unbound-local and unbound-free errors quoted the parser's
spelling of it, ``___unused___'' (#2811).

The test loads tests/python/underscore_messages.py and compares every check
with CPython's answer."
Class {
	#name : 'UnderscoreMessagesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnderscoreMessagesTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
UnderscoreMessagesTestCase >> fixtureModuleName [

	^ 'underscore_messages'

]

{ #category : 'Grail-Fixture' }
UnderscoreMessagesTestCase >> fixturePath [

	^ 'tests/python/underscore_messages.py'

]
