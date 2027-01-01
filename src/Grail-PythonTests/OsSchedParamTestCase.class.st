"os.sched_param, the functions that use one, and os.sched_setaffinity (#3615)."
Class {
	#name : 'OsSchedParamTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsSchedParamTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
OsSchedParamTestCase >> fixtureModuleName [

	^ 'os_sched_param'

]

{ #category : 'Grail-Fixture' }
OsSchedParamTestCase >> fixturePath [

	^ 'tests/python/os_sched_param.py'

]
