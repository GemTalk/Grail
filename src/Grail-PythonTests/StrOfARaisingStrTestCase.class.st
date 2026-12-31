"
str() of a str subclass instance raises what the class's __str__ raises (#3836).
It answered the instance's own characters instead.

The test loads tests/python/str_of_a_raising_str.py and compares every check
with CPython's answer.
"
Class {
	#name : 'StrOfARaisingStrTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StrOfARaisingStrTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
StrOfARaisingStrTestCase >> fixtureModuleName [

	^ 'str_of_a_raising_str'

]

{ #category : 'Grail-Fixture' }
StrOfARaisingStrTestCase >> fixturePath [

	^ 'tests/python/str_of_a_raising_str.py'

]
