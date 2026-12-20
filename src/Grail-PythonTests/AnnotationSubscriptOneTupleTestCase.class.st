"A one-element tuple subscript keeps its comma in annotation text, as both
of CPython's unparsers write it: PEP 563 stores ``x: set[str,]'' as
``set[str,]'', and ``x[*Ts]'' as ``x[*Ts,]''.  Grail dropped the comma, which
turns a tuple subscript into a different, scalar one.

The test loads tests/python/annotation_subscript_one_tuple.py and compares
every check with CPython's answer."
Class {
	#name : 'AnnotationSubscriptOneTupleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotationSubscriptOneTupleTestCase >> fixtureCheckCount [

	^ 38

]

{ #category : 'Grail-Fixture' }
AnnotationSubscriptOneTupleTestCase >> fixtureModuleName [

	^ 'annotation_subscript_one_tuple'

]

{ #category : 'Grail-Fixture' }
AnnotationSubscriptOneTupleTestCase >> fixturePath [

	^ 'tests/python/annotation_subscript_one_tuple.py'

]
