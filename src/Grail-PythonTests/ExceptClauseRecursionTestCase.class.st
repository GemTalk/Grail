"A try's later except clauses catch in every activation of the try (#2928):
a function that runs the same try again from inside one of its own handlers
-- retrying by recursion, pathlib's Path.mkdir(parents=True) -- catches in
the inner call what only a later clause matches, while an exception a
clause's own handler raises still leaves the try.

The test loads tests/python/except_clause_recursion.py and compares every
check with CPython's answer."
Class {
	#name : 'ExceptClauseRecursionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExceptClauseRecursionTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
ExceptClauseRecursionTestCase >> fixtureModuleName [

	^ 'except_clause_recursion'

]

{ #category : 'Grail-Fixture' }
ExceptClauseRecursionTestCase >> fixturePath [

	^ 'tests/python/except_clause_recursion.py'

]
