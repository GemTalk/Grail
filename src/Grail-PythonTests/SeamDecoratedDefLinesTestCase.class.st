"A decorated module-level def that is the module's first statement, or that
comes straight after a class statement, runs each decorator at the
decorator's own line.  On the IR arm such a def starts a module-body helper
of its own, whose Python began at the ``def'', below its decorators, so their
calls read the helper's first line (#3020).

The test loads tests/python/seam_decorated_def_lines.py and compares every
check with CPython's answer."
Class {
	#name : 'SeamDecoratedDefLinesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SeamDecoratedDefLinesTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
SeamDecoratedDefLinesTestCase >> fixtureModuleName [

	^ 'seam_decorated_def_lines'

]

{ #category : 'Grail-Fixture' }
SeamDecoratedDefLinesTestCase >> fixturePath [

	^ 'tests/python/seam_decorated_def_lines.py'

]
