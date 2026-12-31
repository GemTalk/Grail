"The globals of code exec() runs are the mapping exec() was handed, as in
CPython (#3449): a frame of a function ``exec(src, g)'' defined has
``f_globals is g'', live and in a traceback, and so does ``globals()''
inside it.  A live frame answered a view of the exec's scope, which was not
g, and a traceback frame answered None.  A frame of a method of a class the
exec made answered None both ways (#3505).  So it is for the exec's own body,
while it runs (#2767).

The test loads tests/python/exec_frame_is_its_globals.py and compares every
check with CPython's answer."
Class {
	#name : 'ExecFrameIsItsGlobalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecFrameIsItsGlobalsTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
ExecFrameIsItsGlobalsTestCase >> fixtureModuleName [

	^ 'exec_frame_is_its_globals'

]

{ #category : 'Grail-Fixture' }
ExecFrameIsItsGlobalsTestCase >> fixturePath [

	^ 'tests/python/exec_frame_is_its_globals.py'

]

{ #category : 'Grail-Fixture' }
ExecFrameIsItsGlobalsTestCase >> fixtureResultsName [

	^ #'r'

]
