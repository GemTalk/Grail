"sys.setrecursionlimit accepts 1000 or more, which sys.getrecursionlimit then
answers, and refuses less: Grail's limit is the size of its stack (GemStone
#52046).  It refused every call, so a program that raises the limit when it
starts could not run.

The test loads tests/python/raise_the_recursion_limit.py and compares every
check with CPython's answer."
Class {
	#name : 'RaiseTheRecursionLimitTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RaiseTheRecursionLimitTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
RaiseTheRecursionLimitTestCase >> fixtureModuleName [

	^ 'raise_the_recursion_limit'

]

{ #category : 'Grail-Fixture' }
RaiseTheRecursionLimitTestCase >> fixturePath [

	^ 'tests/python/raise_the_recursion_limit.py'

]
