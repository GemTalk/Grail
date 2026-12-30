"os.pipe, os.dup, os.dup2, os.get_blocking and os.set_blocking, which Grail's os
lacked (#2818, #3615).

The test loads tests/python/os_pipe_and_dup.py and compares every check with
CPython's answer.  That dup and dup2 leave the gem's own descriptors alone is
OsFileDescriptorsTestCase's."
Class {
	#name : 'OsPipeAndDupTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsPipeAndDupTestCase >> fixtureCheckCount [

	^ 36

]

{ #category : 'Grail-Fixture' }
OsPipeAndDupTestCase >> fixtureModuleName [

	^ 'os_pipe_and_dup'

]

{ #category : 'Grail-Fixture' }
OsPipeAndDupTestCase >> fixturePath [

	^ 'tests/python/os_pipe_and_dup.py'

]

{ #category : 'Grail-Fixture' }
OsPipeAndDupTestCase >> fixtureResultsName [

	^ #'r'

]
