"An error in a METHOD's annotations keeps its ``__annotate__'' frame, at the
annotation being evaluated, and every frame above it.  On the text arm a
method's annotate block is built by the class-side
``___methodAnnotationsTable___'', which carried neither the Python marker nor
a position map, so the traceback walk pushed no frame for the block and lost
every frame above it up to the handler (#3134).

The test loads tests/python/method_annotate_frame.py and compares every check
with CPython's answer."
Class {
	#name : 'MethodAnnotateFrameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodAnnotateFrameTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
MethodAnnotateFrameTestCase >> fixtureModuleName [

	^ 'method_annotate_frame'

]

{ #category : 'Grail-Fixture' }
MethodAnnotateFrameTestCase >> fixturePath [

	^ 'tests/python/method_annotate_frame.py'

]
