"On a line that opens with ``match'' and is not a match statement, the
generic SyntaxError is CPython's: at the furthest token its first pass read
trying match_stmt -- the token where the subject stops, or the one after a
colon -- when that is past where the rest of the line stopped.  ``match a:
pass'' is invalid syntax at the ``pass'' and ``match a b'' at the ``b''
(#3439).  Grail reported the ``a''.

The test loads tests/python/match_line_error_location.py and compares every
check with CPython's answer."
Class {
	#name : 'MatchLineErrorLocationTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MatchLineErrorLocationTestCase >> fixtureCheckCount [

	^ 44

]

{ #category : 'Grail-Fixture' }
MatchLineErrorLocationTestCase >> fixtureModuleName [

	^ 'match_line_error_location'

]

{ #category : 'Grail-Fixture' }
MatchLineErrorLocationTestCase >> fixturePath [

	^ 'tests/python/match_line_error_location.py'

]
