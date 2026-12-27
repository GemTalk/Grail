"importlib._bootstrap_external._os.environ is posix.environ, as in CPython: a
mapping with bytes keys and bytes values that shows what os.environ holds.
Grail has no posix module and bound _os to os, so _os.environ was os.environ,
which refuses a bytes key (#3375); test_importlib's CASEOKTestBase asks it for
b'PYTHONCASEOK' and raised TypeError.  _os is now a stand-in whose environ
reads through to os.environ and whose other names are os's.

The test loads tests/python/posix_environ_view.py and compares every check
with CPython's answer."
Class {
	#name : 'PosixEnvironViewTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PosixEnvironViewTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
PosixEnvironViewTestCase >> fixtureModuleName [

	^ 'posix_environ_view'

]

{ #category : 'Grail-Fixture' }
PosixEnvironViewTestCase >> fixturePath [

	^ 'tests/python/posix_environ_view.py'

]
