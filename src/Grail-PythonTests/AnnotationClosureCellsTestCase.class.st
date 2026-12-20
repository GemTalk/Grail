"An annotation that is never evaluated -- a variable's in a function body,
or any under ``from __future__ import annotations'' -- makes no closure
cell, as in CPython (PythonParser >> ___parseAnnotation___:).  Grail counted
its reads, so ``def foo(): outer = 1; def bar(): inner: outer = 1'' made
bar a closure over outer.  A read in a scope nested inside such an
annotation still counts without the future import, and an evaluated
annotation keeps its reads.

The test loads tests/python/annotation_closure_cells.py and compares every
check with CPython's answer."
Class {
	#name : 'AnnotationClosureCellsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotationClosureCellsTestCase >> fixtureCheckCount [

	^ 51

]

{ #category : 'Grail-Fixture' }
AnnotationClosureCellsTestCase >> fixtureModuleName [

	^ 'annotation_closure_cells'

]

{ #category : 'Grail-Fixture' }
AnnotationClosureCellsTestCase >> fixturePath [

	^ 'tests/python/annotation_closure_cells.py'

]
