"Text built from a name ``_'' says ``_'': PythonParser takes NameAst's
writtenId before renaming the wildcard to ___unused___, so PEP 563 stores
``x: _'' as ``_'' and the compile-time messages that quote a name say
``'_'''.  Grail said ``___unused___'' in both.

The test loads tests/python/written_underscore.py and compares every check
with CPython's answer."
Class {
	#name : 'WrittenUnderscoreTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WrittenUnderscoreTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
WrittenUnderscoreTestCase >> fixtureModuleName [

	^ 'written_underscore'

]

{ #category : 'Grail-Fixture' }
WrittenUnderscoreTestCase >> fixturePath [

	^ 'tests/python/written_underscore.py'

]
