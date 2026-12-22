"The annotations of a def a class body builds as a value read the class
namespace first.  On the IR arm a def in a class-body ``if'', ``try'', loop or
``with'' compiled its annotation reads as reads in its own body, which skips
the class, so ``def f(self, x: Inner)'' raised NameError for Inner when its
annotations were asked for (#2997).

The test loads tests/python/class_body_value_def_annotations.py and compares
every check with CPython's answer."
Class {
	#name : 'ClassBodyValueDefAnnotationsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyValueDefAnnotationsTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
ClassBodyValueDefAnnotationsTestCase >> fixtureModuleName [

	^ 'class_body_value_def_annotations'

]

{ #category : 'Grail-Fixture' }
ClassBodyValueDefAnnotationsTestCase >> fixturePath [

	^ 'tests/python/class_body_value_def_annotations.py'

]
