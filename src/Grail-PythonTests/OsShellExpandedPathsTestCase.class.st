"os.mkdir, os.makedirs, os.remove, os.rmdir and os.rename act on the path they
are given when it holds a ``$'' or a double quote (#2781).  GemStone's
server-file primitives expand ``$NAME'' and drop double quotes, so os.remove
deleted the file the expansion named and answered normally.  Every check plants
decoys at the expanded names; plain names, pathlib and shutil.rmtree are
covered too.

The test loads tests/python/os_shell_expanded_paths.py and compares every check
with CPython's answer."
Class {
	#name : 'OsShellExpandedPathsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsShellExpandedPathsTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
OsShellExpandedPathsTestCase >> fixtureModuleName [

	^ 'os_shell_expanded_paths'

]

{ #category : 'Grail-Fixture' }
OsShellExpandedPathsTestCase >> fixturePath [

	^ 'tests/python/os_shell_expanded_paths.py'

]

{ #category : 'Grail-Fixture' }
OsShellExpandedPathsTestCase >> fixtureResultsName [

	^ #'r'

]
