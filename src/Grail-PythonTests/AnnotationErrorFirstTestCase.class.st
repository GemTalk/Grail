"
Tests for an error in the annotation of a target that cannot be annotated
(issue #3475), in tests/python/annotation_error_first.py
(PythonParser >> ___refuseAnnotationOf___:from:after:).
"
Class {
	#name : 'AnnotationErrorFirstTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotationErrorFirstTestCase >> fixtureCheckCount [

	^ 396

]

{ #category : 'Grail-Fixture' }
AnnotationErrorFirstTestCase >> fixtureModuleName [

	^ 'annotation_error_first'

]

{ #category : 'Grail-Fixture' }
AnnotationErrorFirstTestCase >> fixturePath [

	^ 'tests/python/annotation_error_first.py'

]

{ #category : 'Grail-Fixture' }
AnnotationErrorFirstTestCase >> fixtureResultsName [

	^ #'r'

]
