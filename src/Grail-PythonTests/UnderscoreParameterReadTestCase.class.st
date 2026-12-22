"A parameter named ``_'' is what ``_'' means in its function's body.  After
a module-level ``def _'' and ``class _'', a body read the module's ``_''
instead of its own argument (#2973).

The test loads tests/python/underscore_parameter_read.py and compares every
check with CPython's answer."
Class {
	#name : 'UnderscoreParameterReadTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnderscoreParameterReadTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
UnderscoreParameterReadTestCase >> fixtureModuleName [

	^ 'underscore_parameter_read'

]

{ #category : 'Grail-Fixture' }
UnderscoreParameterReadTestCase >> fixturePath [

	^ 'tests/python/underscore_parameter_read.py'

]
