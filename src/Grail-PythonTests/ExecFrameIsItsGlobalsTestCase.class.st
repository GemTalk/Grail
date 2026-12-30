"The globals of code exec() runs are the mapping exec() was handed, as in
CPython (#3449): a frame of a function ``exec(src, g)'' defined has
``f_globals is g'', live and in a traceback, and so does ``globals()''
inside it.  A live frame answered a view of the exec's scope, which was not
g, and a traceback frame answered None.  A frame of a method of a class the
exec made answered None both ways (#3505).  While the exec itself runs, its
body still answers the view, so that a store through globals() reaches
the names the source binds (#2622).

The test loads tests/python/exec_frame_is_its_globals.py and compares every
check with CPython's answer, and checks that what is still different is
what the fixture pins."
Class {
	#name : 'ExecFrameIsItsGlobalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecFrameIsItsGlobalsTestCase >> fixtureCheckCount [

	^ 20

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

{ #category : 'Grail-Tests' }
ExecFrameIsItsGlobalsTestCase >> testThePinnedDifferencesStillHold [
	"A store into the dict to a name the exec's source binds (#2622) and a
	mapping taken while the exec runs still answer what KNOWN_DIVERGENCES
	says.  One that changes has been fixed, and belongs in EXPECTED."

	| mod stale |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	stale := (mod @env1:___pyAttrLoad___: #'stale_pins') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: stale size = 0
		description: ((1 to: stale size) collect: [:i | (stale at: i) asString]) printString

]
