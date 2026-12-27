"os.environ holds bytes and codes names and values as CPython does, with
os.fsencode and os.fsdecode (#3315): a surrogate escape is stored as the byte
it stands for, and a value that is not UTF-8 reads back as surrogate escapes.
Grail coded them as strict UTF-8 through a kernel primitive, so storing a
surrogate escape raised NotImplementedError, and reading a value that is not
UTF-8 ended the program with an error no ``except'' sees.

The test loads tests/python/os_environ_bytes.py and compares every check with
CPython's answer."
Class {
	#name : 'OsEnvironBytesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsEnvironBytesTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
OsEnvironBytesTestCase >> fixtureModuleName [

	^ 'os_environ_bytes'

]

{ #category : 'Grail-Fixture' }
OsEnvironBytesTestCase >> fixturePath [

	^ 'tests/python/os_environ_bytes.py'

]

{ #category : 'Grail-Fixture' }
OsEnvironBytesTestCase >> fixtureResultsName [

	^ #'r'

]
