"Errors after a def's ``->'', reported where CPython reports them.  The
return annotation is optional in CPython's grammar, so where no expression
follows the arrow the forced colon is checked at the arrow: ``def f() ->:''
is expected ':''' over the ``->'', where Grail reported invalid syntax after
it (#3232).  Where an expression follows but no colon, the error is at the
token after the longest prefix that parses as an expression.

The test loads tests/python/def_arrow_error_position.py and compares every
check with CPython's answer."
Class {
	#name : 'DefArrowErrorPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DefArrowErrorPositionTestCase >> fixtureCheckCount [

	^ 98

]

{ #category : 'Grail-Fixture' }
DefArrowErrorPositionTestCase >> fixtureModuleName [

	^ 'def_arrow_error_position'

]

{ #category : 'Grail-Fixture' }
DefArrowErrorPositionTestCase >> fixturePath [

	^ 'tests/python/def_arrow_error_position.py'

]
