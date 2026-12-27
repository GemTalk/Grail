"A del statement whose targets stop parsing, reported as CPython reports
it.  The longest prefix that parses as star_expressions names a target
that cannot be deleted: ``del a + b +'' is ``cannot delete expression''
over the ``a + b''.  With none, the error is invalid syntax at the token
after the targets, where CPython's first pass stopped: ``del a +'' is at
the ``+''.  Grail put the generic error where its parse of the whole
statement failed, and named no longer prefix (#3226).

The test loads tests/python/del_target_error_position.py and compares every
check with CPython's answer."
Class {
	#name : 'DelTargetErrorPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DelTargetErrorPositionTestCase >> fixtureCheckCount [

	^ 164

]

{ #category : 'Grail-Fixture' }
DelTargetErrorPositionTestCase >> fixtureModuleName [

	^ 'del_target_error_position'

]

{ #category : 'Grail-Fixture' }
DelTargetErrorPositionTestCase >> fixturePath [

	^ 'tests/python/del_target_error_position.py'

]
