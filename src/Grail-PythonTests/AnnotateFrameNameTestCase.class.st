"The frame of a PEP 649 annotate function is ``__annotate__'', as CPython
names it.  Grail's annotate function is a two-argument block built at the def
site, and the traceback's frame walk named it as it names a nested def's
block: after the def whose lines it falls in, after the function around it,
or ``<nested>'' (#3069).

The test loads tests/python/annotate_frame_name.py and compares every check
with CPython's answer."
Class {
	#name : 'AnnotateFrameNameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotateFrameNameTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
AnnotateFrameNameTestCase >> fixtureModuleName [

	^ 'annotate_frame_name'

]

{ #category : 'Grail-Fixture' }
AnnotateFrameNameTestCase >> fixturePath [

	^ 'tests/python/annotate_frame_name.py'

]
