"os.posix_spawn, os.posix_spawnp and os.spawn* start programs (#3615): the
arguments, environment, descriptors, process group and signals a child gets, how
it is waited for, and what is refused, and on Linux how it is scheduled.

The test loads tests/python/os_posix_spawn.py and compares every check with
CPython's answer."
Class {
	#name : 'OsPosixSpawnTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsPosixSpawnTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
OsPosixSpawnTestCase >> fixtureModuleName [

	^ 'os_posix_spawn'

]

{ #category : 'Grail-Fixture' }
OsPosixSpawnTestCase >> fixturePath [

	^ 'tests/python/os_posix_spawn.py'

]
