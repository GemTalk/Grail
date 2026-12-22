"os.path is the posixpath module (#2749), as CPython's os.py makes it: one
module under both names, so a patch of either reaches the other and pathlib's
``parser is posixpath'' holds.  Grail's Smalltalk ports of posixpath's
functions take the places of its own, answer bytes and lone surrogates
through the originals, and refuse a non-path as CPython does.

The test loads tests/python/os_path_is_posixpath.py and compares every
check with CPython's answer."
Class {
	#name : 'OsPathIsPosixpathTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsPathIsPosixpathTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
OsPathIsPosixpathTestCase >> fixtureModuleName [

	^ 'os_path_is_posixpath'

]

{ #category : 'Grail-Fixture' }
OsPathIsPosixpathTestCase >> fixturePath [

	^ 'tests/python/os_path_is_posixpath.py'

]
