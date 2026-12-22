"unittest's skip, skipIf and skipUnless are CPython's: a skipped function is
replaced by a wrapper that raises SkipTest, so a skip decorator on a helper
skips the test that calls it, and a bare @unittest.skip skips with the reason
''.  Grail's only set the two markers and returned the function, so a skipped
helper still ran (test_runpy's TestExit spawned sys.executable seven times)
and a bare @skip turned the test into skip's inner decorator, which a run
counted as a pass.

The test loads tests/python/unittest_skip_wraps_functions.py and compares
every check with CPython's answer."
Class {
	#name : 'UnittestSkipWrapsFunctionsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnittestSkipWrapsFunctionsTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
UnittestSkipWrapsFunctionsTestCase >> fixtureModuleName [

	^ 'unittest_skip_wraps_functions'

]

{ #category : 'Grail-Fixture' }
UnittestSkipWrapsFunctionsTestCase >> fixturePath [

	^ 'tests/python/unittest_skip_wraps_functions.py'

]
