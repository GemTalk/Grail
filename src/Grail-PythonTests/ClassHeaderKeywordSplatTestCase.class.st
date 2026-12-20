"
A class header's ``**kwds'' gives up ``metaclass'' and ``boundary'' as
__build_class__ does, refusing a keyword given twice in CPython's words, and
leaves the splatted dict as it was.  A namespace from __prepare__ is offered
__firstlineno__ and __static_attributes__ beside __module__ and __qualname__,
and a class body reads the names it already holds (test_metaclass).

The test loads tests/python/class_header_keyword_splat.py and compares every
check with CPython's answer.
"
Class {
	#name : 'ClassHeaderKeywordSplatTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassHeaderKeywordSplatTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
ClassHeaderKeywordSplatTestCase >> fixtureModuleName [

	^ 'classheaderkeywordsplat'

]

{ #category : 'Grail-Fixture' }
ClassHeaderKeywordSplatTestCase >> fixturePath [

	^ 'tests/python/class_header_keyword_splat.py'

]
