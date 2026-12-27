"open() and io.FileIO act on the path they are given when it holds a ``$'' or
a double quote (#2781).  GemStone's server-file primitives expand ``$NAME''
and drop double quotes, so open('a$b', 'w') wrote the file a, and a read
opened whichever file the expansion named.  Every check plants decoys at the
expanded names, and covers each mode, a missing name, a directory, the file's
name and mode, bytes paths, an opener, pathlib and shutil's copies.

The test loads tests/python/open_shell_expanded_paths.py and compares every
check with CPython's answer."
Class {
	#name : 'OpenShellExpandedPathsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OpenShellExpandedPathsTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
OpenShellExpandedPathsTestCase >> fixtureModuleName [

	^ 'open_shell_expanded_paths'

]

{ #category : 'Grail-Fixture' }
OpenShellExpandedPathsTestCase >> fixturePath [

	^ 'tests/python/open_shell_expanded_paths.py'

]

{ #category : 'Grail-Fixture' }
OpenShellExpandedPathsTestCase >> fixtureResultsName [

	^ #'r'

]
