"time's functions read their arguments as CPython's do (#2895, #2896,
#2897): gmtime, localtime and ctime take None, a float (floored) or an
integer and raise CPython's exceptions for NaN and for a time no time_t or
C library holds; gmtime answers for every year; sleep takes a float or an
__index__ integer; asctime pads the day; get_clock_info exists.

The test loads tests/python/time_module_arguments.py and compares every
check with CPython's answer."
Class {
	#name : 'TimeModuleArgumentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TimeModuleArgumentsTestCase >> fixtureCheckCount [

	^ 54

]

{ #category : 'Grail-Fixture' }
TimeModuleArgumentsTestCase >> fixtureModuleName [

	^ 'time_module_arguments'

]

{ #category : 'Grail-Fixture' }
TimeModuleArgumentsTestCase >> fixturePath [

	^ 'tests/python/time_module_arguments.py'

]
