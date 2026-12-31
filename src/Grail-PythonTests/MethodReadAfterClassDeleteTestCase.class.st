"A method read off a class is the base's function again once a store on the
class is deleted, and a store on a class leaves the base's own function alone
(#3765).

The test loads tests/python/method_read_after_class_delete.py and compares
every check with CPython's answer."
Class {
	#name : 'MethodReadAfterClassDeleteTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodReadAfterClassDeleteTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
MethodReadAfterClassDeleteTestCase >> fixtureModuleName [

	^ 'method_read_after_class_delete'

]

{ #category : 'Grail-Fixture' }
MethodReadAfterClassDeleteTestCase >> fixturePath [

	^ 'tests/python/method_read_after_class_delete.py'

]
