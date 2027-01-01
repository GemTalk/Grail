"asyncio's signal handlers, pipes and subprocesses are CPython's (#4052).

The test loads tests/python/asyncio_signals_pipes_processes.py and compares every
check with CPython's answer."
Class {
	#name : 'AsyncioSignalsPipesProcessesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AsyncioSignalsPipesProcessesTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
AsyncioSignalsPipesProcessesTestCase >> fixtureModuleName [

	^ 'asyncio_signals_pipes_processes'

]

{ #category : 'Grail-Fixture' }
AsyncioSignalsPipesProcessesTestCase >> fixturePath [

	^ 'tests/python/asyncio_signals_pipes_processes.py'

]

{ #category : 'Grail-Fixture' }
AsyncioSignalsPipesProcessesTestCase >> fixtureResultsName [

	^ #'r'

]
