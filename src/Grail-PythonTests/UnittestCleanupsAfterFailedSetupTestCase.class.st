"unittest's TestCase.run runs a test's cleanups when its setUp fails, errors
or skips, as CPython's does; doCleanups runs every cleanup even when one
raises; run() reports each failing cleanup (a SkipTest as a skip, an
AssertionError as a failure, anything else as an error); and debug() goes
through the _call* hooks.  Grail returned straight after a failing setUp, so a
fixture that setUp had entered -- a directory on sys.path, an isolated
sys.modules -- stayed in force for every later test in the session.

The test loads tests/python/unittest_cleanups_after_failed_setup.py and
compares every check with CPython's answer."
Class {
	#name : 'UnittestCleanupsAfterFailedSetupTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnittestCleanupsAfterFailedSetupTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
UnittestCleanupsAfterFailedSetupTestCase >> fixtureModuleName [

	^ 'unittest_cleanups_after_failed_setup'

]

{ #category : 'Grail-Fixture' }
UnittestCleanupsAfterFailedSetupTestCase >> fixturePath [

	^ 'tests/python/unittest_cleanups_after_failed_setup.py'

]
