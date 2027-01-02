"
A method read off a Python class goes on meaning what Python means by it after
Grail has remembered what the name came to (#2809; PyKnownCall).

The test loads tests/python/cached_class_reads.py and compares every check with
CPython's answer.
"
Class {
	#name : 'CachedClassReadsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CachedClassReadsTestCase >> fixtureCheckCount [

	^ 55

]

{ #category : 'Grail-Fixture' }
CachedClassReadsTestCase >> fixtureModuleName [

	^ 'cached_class_reads'

]

{ #category : 'Grail-Fixture' }
CachedClassReadsTestCase >> fixturePath [

	^ 'tests/python/cached_class_reads.py'

]
