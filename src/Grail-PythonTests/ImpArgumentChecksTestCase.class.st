"_imp.create_dynamic and _imp.get_frozen_object check their arguments as
CPython's do (#3510).  create_dynamic refuses a spec name or origin that is
not a str, and then one holding a NUL, before it opens anything; a NUL used to
reach dlopen.  get_frozen_object reports data that is empty or no code as
``Frozen object named 'x' is invalid''; it decoded any bytes as UTF-8 source
and raised UnicodeDecodeError.

The test loads tests/python/imp_argument_checks.py and compares every check
with CPython's answer."
Class {
	#name : 'ImpArgumentChecksTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImpArgumentChecksTestCase >> fixtureCheckCount [

	^ 19

]

{ #category : 'Grail-Fixture' }
ImpArgumentChecksTestCase >> fixtureModuleName [

	^ 'imp_argument_checks'

]

{ #category : 'Grail-Fixture' }
ImpArgumentChecksTestCase >> fixturePath [

	^ 'tests/python/imp_argument_checks.py'

]

{ #category : 'Grail-Fixture' }
ImpArgumentChecksTestCase >> fixtureResultsName [

	^ #'r'

]
