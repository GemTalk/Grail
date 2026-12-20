"Lambdas and comprehensions in annotation text as CPython's C unparser
writes them (PEP 563 stores ``x: lambda *a: a'' as ``lambda*a: a'', and
``x: f(y for y in z)'' with the generator's own parentheses only).  Grail
wrote the placeholder ``<annotation>'' for both.

The test loads tests/python/annotation_lambda_comprehension.py and compares
every check with CPython's answer."
Class {
	#name : 'AnnotationLambdaComprehensionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotationLambdaComprehensionTestCase >> fixtureCheckCount [

	^ 83

]

{ #category : 'Grail-Fixture' }
AnnotationLambdaComprehensionTestCase >> fixtureModuleName [

	^ 'annotation_lambda_comprehension'

]

{ #category : 'Grail-Fixture' }
AnnotationLambdaComprehensionTestCase >> fixturePath [

	^ 'tests/python/annotation_lambda_comprehension.py'

]
