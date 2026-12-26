"A starred expression as a keyword argument's value or a parameter's default
is invalid syntax at the ``*'', as in CPython: ``f(x=*b)'', ``class C(x=*b)'',
``def f(a=*b)'', ``lambda a=*b: 0''.  Grail compiled them and failed only
when the call ran (#3269).

The test loads tests/python/starred_keyword_value.py and compares every check
with CPython's answer."
Class {
	#name : 'StarredKeywordValueTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarredKeywordValueTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
StarredKeywordValueTestCase >> fixtureModuleName [

	^ 'starred_keyword_value'

]

{ #category : 'Grail-Fixture' }
StarredKeywordValueTestCase >> fixturePath [

	^ 'tests/python/starred_keyword_value.py'

]
