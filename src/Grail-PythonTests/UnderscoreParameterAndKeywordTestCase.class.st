"A parameter or keyword named ``_'' is ``_'' to Python, not the parser's
``___unused___'' (#3077, #2806): a call's keyword ``_'' arrives as ``_''
(PythonParser), and a parameter ``_'' is quoted by its written name
wherever the name becomes a literal -- the keyword its binding looks up,
co_varnames, the signature, __kwdefaults__, __annotations__ and the names a
TypeError quotes (ArgAst >> pythonName).  test_hashlib's
test_clinic_signature_errors.

The test loads tests/python/underscore_parameter_and_keyword.py and compares
every check with CPython's answer, on the arm the session compiles with."
Class {
	#name : 'UnderscoreParameterAndKeywordTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnderscoreParameterAndKeywordTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
UnderscoreParameterAndKeywordTestCase >> fixtureModuleName [

	^ 'underscore_parameter_and_keyword'

]

{ #category : 'Grail-Fixture' }
UnderscoreParameterAndKeywordTestCase >> fixturePath [

	^ 'tests/python/underscore_parameter_and_keyword.py'

]

{ #category : 'Grail-Fixture' }
UnderscoreParameterAndKeywordTestCase >> fixtureResultsName [

	^ #'r'

]
