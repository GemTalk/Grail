"os.environ is a copy of the environment that lists all of it, as CPython's is
(#3890): os.putenv alone does not show in it, os.reload_environ() reads the
environment again, and posix.environ is the dict of bytes under it.  Grail's
read the environment each time, and listed only the names it had been asked for
and a few usual ones.

The test loads tests/python/os_environ_is_a_copy.py and compares every check with
CPython's answer."
Class {
	#name : 'OsEnvironIsACopyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsEnvironIsACopyTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
OsEnvironIsACopyTestCase >> fixtureModuleName [

	^ 'os_environ_is_a_copy'

]

{ #category : 'Grail-Fixture' }
OsEnvironIsACopyTestCase >> fixturePath [

	^ 'tests/python/os_environ_is_a_copy.py'

]
