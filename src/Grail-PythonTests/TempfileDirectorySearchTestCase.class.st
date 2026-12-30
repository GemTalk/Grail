"
tempfile is CPython's module, so gettempdir() looks for its directory: $TMPDIR,
$TEMP and $TMP, then /tmp, /var/tmp, /usr/tmp and the current directory, unless
tempfile.tempdir names one (#3596).

Grail's own small tempfile answered '/tmp' always, and so mkdtemp(), mkstemp()
and TemporaryDirectory() ignored $TMPDIR.

The test loads tests/python/tempfile_directory_search.py and compares every
check with CPython's answer.
"
Class {
	#name : 'TempfileDirectorySearchTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TempfileDirectorySearchTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
TempfileDirectorySearchTestCase >> fixtureModuleName [

	^ 'tempfile_directory_search'

]

{ #category : 'Grail-Fixture' }
TempfileDirectorySearchTestCase >> fixturePath [

	^ 'tests/python/tempfile_directory_search.py'

]
