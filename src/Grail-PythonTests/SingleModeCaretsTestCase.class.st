"Code compiled in 'single' mode draws the caret lines exec mode draws.  The
traceback span of an expression statement came from the displayhook call
'single' mode wraps its value in, whose positions are a template's, so the
frame had no columns and a doctest report drew no caret line under ``1/0''
(test_doctest test_testfile_errors, test_testmod_errors).

The test loads tests/python/single_mode_carets.py and compares every check
with CPython's answer."
Class {
	#name : 'SingleModeCaretsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SingleModeCaretsTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
SingleModeCaretsTestCase >> fixtureModuleName [

	^ 'single_mode_carets'

]

{ #category : 'Grail-Fixture' }
SingleModeCaretsTestCase >> fixturePath [

	^ 'tests/python/single_mode_carets.py'

]
