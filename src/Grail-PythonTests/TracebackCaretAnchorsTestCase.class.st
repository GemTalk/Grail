"A traceback's caret anchors (the ^ under a binary operator or a call's or
subscript's brackets, ~ under the rest) are CPython's: found by parsing the
segment with ast, as traceback._extract_caret_anchors_from_line_segment does.
Grail scanned the text instead, and drew anchors under comparisons, boolean
and unary operators and statements, none after a backslash continuation,
and the wrong operator in a chain with comments (#3069).  Carets are also
left out when a call is the whole of x = f(...) or return f(...).

The test loads tests/python/traceback_caret_anchors.py and compares every
check with CPython's answer."
Class {
	#name : 'TracebackCaretAnchorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TracebackCaretAnchorsTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
TracebackCaretAnchorsTestCase >> fixtureModuleName [

	^ 'traceback_caret_anchors'

]

{ #category : 'Grail-Fixture' }
TracebackCaretAnchorsTestCase >> fixturePath [

	^ 'tests/python/traceback_caret_anchors.py'

]
