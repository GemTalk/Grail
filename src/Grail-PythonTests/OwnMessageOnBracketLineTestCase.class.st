"An error with a message of its own, raised on the line of a bracket the
source never closes, reported as CPython reports it.  CPython reports the
bracket only when its parse reads to the end of the input, or after an
error when the last token it read is on a later line, so most such errors
stand: ``try:\n  pass\nx = ('' is the missing handler and ``f(a=1, b) (''
the positional argument.  Where the rule that raises the error reads on to
the end, the bracket wins: ``x = a if b {'' and ``f(x for x in y, (''.
Grail reported the bracket for every error with a message of its own
(#3341).

The test loads tests/python/own_message_on_bracket_line.py and compares
every check with CPython's answer."
Class {
	#name : 'OwnMessageOnBracketLineTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OwnMessageOnBracketLineTestCase >> fixtureCheckCount [

	^ 116

]

{ #category : 'Grail-Fixture' }
OwnMessageOnBracketLineTestCase >> fixtureModuleName [

	^ 'own_message_on_bracket_line'

]

{ #category : 'Grail-Fixture' }
OwnMessageOnBracketLineTestCase >> fixturePath [

	^ 'tests/python/own_message_on_bracket_line.py'

]
