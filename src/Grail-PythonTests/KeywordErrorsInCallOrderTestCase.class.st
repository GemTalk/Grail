"A call's keyword errors come first, in call order, as CPython's
initialize_locals reports them: a keyword naming a parameter already bound
positionally, or one no parameter takes, decides the message ahead of any
positional-count error (TypeError class >>
___grailCheckKeywords___:pos:names:skip:accepted:posonly:name:, which both
codegen arms send).  test_inspect's TestGetcallargs*.test_errors.

The test loads tests/python/keyword_errors_in_call_order.py and compares
every check with CPython's answer."
Class {
	#name : 'KeywordErrorsInCallOrderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
KeywordErrorsInCallOrderTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
KeywordErrorsInCallOrderTestCase >> fixtureModuleName [

	^ 'keyword_errors_in_call_order'

]

{ #category : 'Grail-Fixture' }
KeywordErrorsInCallOrderTestCase >> fixturePath [

	^ 'tests/python/keyword_errors_in_call_order.py'

]

{ #category : 'Grail-Fixture' }
KeywordErrorsInCallOrderTestCase >> fixtureResultsName [

	^ #'r'

]
