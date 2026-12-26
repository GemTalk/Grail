"A class's __text_signature__ is the signature its docstring opens with, as
CPython's type getset reads it, for a class written in Python too; the class's
own namespace does not change it, it cannot be set or deleted, and
type.__dict__ holds it.  inspect.signature of a class with neither __new__ nor
__init__ of its own reads the first base that has one, with that base's
module's names (test_inspect test_base_class_have_text_signature).

The test loads tests/python/class_text_signature.py and compares every check
with CPython's answer."
Class {
	#name : 'ClassTextSignatureTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassTextSignatureTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ClassTextSignatureTestCase >> fixtureModuleName [

	^ 'class_text_signature'

]

{ #category : 'Grail-Fixture' }
ClassTextSignatureTestCase >> fixturePath [

	^ 'tests/python/class_text_signature.py'

]

{ #category : 'Grail-Fixture' }
ClassTextSignatureTestCase >> fixtureResultsName [

	^ #'r'

]
