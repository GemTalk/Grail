"datetime's + and - answer NotImplemented for an operand they do not handle
(#3223), so the right operand's __radd__ or __rsub__ runs and the operator's
TypeError names both types.  date and datetime have __rsub__, timedelta its
reflected divisions, and timezone __getinitargs__ and ordering comparisons
that answer NotImplemented, as CPython's types do.

The test loads tests/python/datetime_arith_notimplemented.py and compares
every check with CPython's answer."
Class {
	#name : 'DatetimeArithNotImplementedTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DatetimeArithNotImplementedTestCase >> fixtureCheckCount [

	^ 62

]

{ #category : 'Grail-Fixture' }
DatetimeArithNotImplementedTestCase >> fixtureModuleName [

	^ 'datetime_arith_notimplemented'

]

{ #category : 'Grail-Fixture' }
DatetimeArithNotImplementedTestCase >> fixturePath [

	^ 'tests/python/datetime_arith_notimplemented.py'

]
