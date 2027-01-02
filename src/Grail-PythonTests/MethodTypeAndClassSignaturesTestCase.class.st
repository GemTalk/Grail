"
types.MethodType(f, obj) (#4125), and inspect.signature of classes that are native in Grail (#4123), compared with CPython 3.14.8.
"
Class {
	#name : 'MethodTypeAndClassSignaturesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodTypeAndClassSignaturesTestCase >> fixtureCheckCount [

	^ 86

]

{ #category : 'Grail-Fixture' }
MethodTypeAndClassSignaturesTestCase >> fixtureModuleName [

	^ 'method_type_and_class_signatures'

]

{ #category : 'Grail-Fixture' }
MethodTypeAndClassSignaturesTestCase >> fixturePath [

	^ 'tests/python/method_type_and_class_signatures.py'

]

{ #category : 'Grail-Fixture' }
MethodTypeAndClassSignaturesTestCase >> fixtureResultsName [

	^ #'r'

]
