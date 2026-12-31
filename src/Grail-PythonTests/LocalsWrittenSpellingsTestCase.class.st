"
locals(), a frame's f_locals and a bare eval() or exec() know a local by the
name the program wrote (#3087, #3143): ``_'', which the parser spells
``___unused___'', and ``self'', ``super'' and the other Smalltalk
pseudo-variable names, which travel as ``___self___'' and so on.

The test loads tests/python/locals_written_spellings.py and compares every
check with CPython's answer: functions, methods, generators, coroutines,
comprehensions, lambdas, free variables, a traceback's frame, writes through a
generator's f_locals, and a bare eval or exec reading and writing such a name.
"
Class {
	#name : 'LocalsWrittenSpellingsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LocalsWrittenSpellingsTestCase >> fixtureCheckCount [

	^ 47

]

{ #category : 'Grail-Fixture' }
LocalsWrittenSpellingsTestCase >> fixtureModuleName [

	^ 'locals_written_spellings'

]

{ #category : 'Grail-Fixture' }
LocalsWrittenSpellingsTestCase >> fixturePath [

	^ 'tests/python/locals_written_spellings.py'

]
