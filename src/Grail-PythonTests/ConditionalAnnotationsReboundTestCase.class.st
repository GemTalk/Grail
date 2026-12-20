"A module that rebinds ``__conditional_annotations__'' gets CPython 3.14.8's
TypeError at its next annotation (``'int' object is not a set''), and its
__annotate__ reads the record with Python's ``in''.  Grail sent the record
includes: and add: unchecked, so a rebound one stopped the program with a
MessageNotUnderstood no except could catch (PyAnnotate class >>
___recordAnnotation___:in: and ___annotationRan___:in:).

The test loads tests/python/conditional_annotations_rebound.py and compares
every check with CPython's answer."
Class {
	#name : 'ConditionalAnnotationsReboundTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ConditionalAnnotationsReboundTestCase >> fixtureCheckCount [

	^ 36

]

{ #category : 'Grail-Fixture' }
ConditionalAnnotationsReboundTestCase >> fixtureModuleName [

	^ 'conditional_annotations_rebound'

]

{ #category : 'Grail-Fixture' }
ConditionalAnnotationsReboundTestCase >> fixturePath [

	^ 'tests/python/conditional_annotations_rebound.py'

]
