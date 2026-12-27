"A built-in type that has no method of a name in CPython reads object's:
``int.__init__ is object.__init__'', ``list.__str__ is object.__str__'',
``enumerate.__repr__ is object.__repr__'', and the same off a Python class
over them.  Grail's types carry methods of those names, which instances still
run; the class read passes over them (<grailStandsForObjects>, #3230).

The test loads tests/python/builtin_reads_objects_methods.py and compares
every check with CPython's answer."
Class {
	#name : 'BuiltinReadsObjectsMethodsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinReadsObjectsMethodsTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
BuiltinReadsObjectsMethodsTestCase >> fixtureModuleName [

	^ 'builtin_reads_objects_methods'

]

{ #category : 'Grail-Fixture' }
BuiltinReadsObjectsMethodsTestCase >> fixturePath [

	^ 'tests/python/builtin_reads_objects_methods.py'

]

{ #category : 'Grail-Fixture' }
BuiltinReadsObjectsMethodsTestCase >> fixtureResultsName [

	^ #'r'

]
