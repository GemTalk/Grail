"os.getcwd() and os.getcwdb() raise FileNotFoundError when the current
directory has been deleted, as CPython's do; they sent the primitive's errno
#asByteArray, an uncatchable MessageNotUnderstood.  importlib.machinery's
PathFinder skips a '' path entry then, as CPython's does.

The test loads tests/python/getcwd_deleted_cwd.py and compares every check
with CPython's answer."
Class {
	#name : 'GetcwdDeletedCwdTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GetcwdDeletedCwdTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
GetcwdDeletedCwdTestCase >> fixtureModuleName [

	^ 'getcwd_deleted_cwd'

]

{ #category : 'Grail-Fixture' }
GetcwdDeletedCwdTestCase >> fixturePath [

	^ 'tests/python/getcwd_deleted_cwd.py'

]
