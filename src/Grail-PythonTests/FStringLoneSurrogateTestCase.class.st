"An f-string whose literal text holds a lone-surrogate escape tokenizes and
evaluates as CPython's does (#2674): in a module's own source, in a function
and a class body, and through compile().

The test loads tests/python/fstring_lone_surrogate.py and compares every
check with CPython's answer."
Class {
	#name : 'FStringLoneSurrogateTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FStringLoneSurrogateTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
FStringLoneSurrogateTestCase >> fixtureModuleName [

	^ 'fstring_lone_surrogate'

]

{ #category : 'Grail-Fixture' }
FStringLoneSurrogateTestCase >> fixturePath [

	^ 'tests/python/fstring_lone_surrogate.py'

]
