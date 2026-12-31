"A method read off a built-in type, dict.__setitem__ or object.__new__, is
remembered for the session (#2809), which no program can see.

The test loads tests/python/builtin_type_reads.py and compares every
check with CPython's answer."
Class {
	#name : 'BuiltinTypeReadsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinTypeReadsTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
BuiltinTypeReadsTestCase >> fixtureModuleName [

	^ 'builtin_type_reads'

]

{ #category : 'Grail-Fixture' }
BuiltinTypeReadsTestCase >> fixturePath [

	^ 'tests/python/builtin_type_reads.py'

]
