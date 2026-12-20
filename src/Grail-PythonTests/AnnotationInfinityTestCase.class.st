"Under ``from __future__ import annotations'' an infinite number in an
annotation is stored as ``1e309'' (``1e309j'' for a complex), as CPython's
unparser writes it (ConstantAst >> ___unparsedRepr___), so the text reads
back as the same number.  Grail stored ``inf''.  The STRING format and
inspect.signature's defaults keep the value's repr, ``inf''.

The test loads tests/python/annotation_infinity.py and compares every
check with CPython's answer."
Class {
	#name : 'AnnotationInfinityTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotationInfinityTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
AnnotationInfinityTestCase >> fixtureModuleName [

	^ 'annotation_infinity'

]

{ #category : 'Grail-Fixture' }
AnnotationInfinityTestCase >> fixturePath [

	^ 'tests/python/annotation_infinity.py'

]
