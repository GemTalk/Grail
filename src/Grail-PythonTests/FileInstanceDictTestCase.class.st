"The files open() and io.FileIO() return answer __dict__, as CPython's do
(#3336): the live view of their attributes -- name on a FileIO, mode on the
text file open() makes -- without Grail's own state for the file.  A subclass
keeps it whatever its __slots__ says.  Grail raised AttributeError on the
read, listed _gsfile, _closed and the rest in vars(), and made a slotted
FileIO subclass strict, so making one raised.

The test loads tests/python/file_instance_dict.py and compares every check
with CPython's answer."
Class {
	#name : 'FileInstanceDictTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FileInstanceDictTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
FileInstanceDictTestCase >> fixtureModuleName [

	^ 'file_instance_dict'

]

{ #category : 'Grail-Fixture' }
FileInstanceDictTestCase >> fixturePath [

	^ 'tests/python/file_instance_dict.py'

]

{ #category : 'Grail-Fixture' }
FileInstanceDictTestCase >> fixtureResultsName [

	^ #'r'

]
