"A method made with types.MethodType(f, obj) equals obj.f and hashes as it
does, ``x in obj'' is a TypeError when obj's __iter__ answers no iterator, and
``cannot use 'X' as a dict key'' names the key's own type.

The test loads tests/python/equal_methods_and_refusals.py and compares every
check with CPython's answer."
Class {
	#name : 'EqualMethodsAndRefusalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EqualMethodsAndRefusalsTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
EqualMethodsAndRefusalsTestCase >> fixtureModuleName [

	^ 'equal_methods_and_refusals'

]

{ #category : 'Grail-Fixture' }
EqualMethodsAndRefusalsTestCase >> fixturePath [

	^ 'tests/python/equal_methods_and_refusals.py'

]

{ #category : 'Grail-Fixture' }
EqualMethodsAndRefusalsTestCase >> fixtureResultsName [

	^ #'r'

]
