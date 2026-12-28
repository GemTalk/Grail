"An annotated assignment whose target cannot be annotated gets CPython's
error (#3424): invalid syntax at the colon when no annotation parses after
it (``x * a:'', ``f(): pass'', ``*x: int''), and the target named when a
prefix of the annotation does (``x * a: 1 +'', ``f(): int = pass'').
CPython's first pass reads no annotation after such a target, and its
second reads only ``<target> ':' expression''.  Grail parsed the annotation
and the value first, and reported where they failed.

The test loads tests/python/annotation_refused_target.py and compares every
check with CPython's answer."
Class {
	#name : 'AnnotationRefusedTargetTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotationRefusedTargetTestCase >> fixtureCheckCount [

	^ 68

]

{ #category : 'Grail-Fixture' }
AnnotationRefusedTargetTestCase >> fixtureModuleName [

	^ 'annotation_refused_target'

]

{ #category : 'Grail-Fixture' }
AnnotationRefusedTargetTestCase >> fixturePath [

	^ 'tests/python/annotation_refused_target.py'

]
