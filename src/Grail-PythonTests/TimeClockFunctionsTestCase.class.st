"time's clock functions exist (#2981): clock_gettime, clock_gettime_ns,
clock_getres, clock_settime and clock_settime_ns, through libc, with the
platform's own CLOCK_* ids; and thread_time and thread_time_ns, with
get_clock_info('thread_time').  Their argument conversions and refusals are
CPython's.

The test loads tests/python/time_clock_functions.py and compares every
check with CPython's answer."
Class {
	#name : 'TimeClockFunctionsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TimeClockFunctionsTestCase >> fixtureCheckCount [

	^ 35

]

{ #category : 'Grail-Fixture' }
TimeClockFunctionsTestCase >> fixtureModuleName [

	^ 'time_clock_functions'

]

{ #category : 'Grail-Fixture' }
TimeClockFunctionsTestCase >> fixturePath [

	^ 'tests/python/time_clock_functions.py'

]
