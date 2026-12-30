"os's constants, confstr, pathconf, fpathconf and sysconf, and the name tables
the last four read, which Grail's os lacked (#3615).

The test loads tests/python/os_constants.py and compares every check with
CPython's answer."
Class {
	#name : 'OsConstantsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsConstantsTestCase >> fixtureCheckCount [

	^ 45

]

{ #category : 'Grail-Fixture' }
OsConstantsTestCase >> fixtureModuleName [

	^ 'os_constants'

]

{ #category : 'Grail-Fixture' }
OsConstantsTestCase >> fixturePath [

	^ 'tests/python/os_constants.py'

]

{ #category : 'Grail-Fixture' }
OsConstantsTestCase >> fixtureResultsName [

	^ #'r'

]

{ #category : 'Grail-Tests' }
OsConstantsTestCase >> testRowsOfEachPlatform [
	"The fixture sees only the platform it runs on, so ask for both: a slip in
	Linux's would otherwise first show there."

	| darwin linux |
	darwin := os @env1:___constantsDarwin___: true.
	linux := os @env1:___constantsDarwin___: false.
	self assert: (#(#O_SYNC #NGROUPS_MAX #SEEK_DATA #P_PID) collect: [:each | darwin at: each])
		equals: #(128 16 4 1).
	self assert: (#(#O_SYNC #NGROUPS_MAX #SEEK_DATA #P_PID #MFD_HUGE_16GB) collect: [:each | linux at: each])
		equals: #(1052672 65536 3 1 2281701376).
	self deny: (darwin includesKey: #MFD_CLOEXEC).
	self deny: (linux includesKey: #O_SYMLINK).
	darwin := os @env1:___nameTablesDarwin___: true.
	linux := os @env1:___nameTablesDarwin___: false.
	self assert: (#(#confstr_names #pathconf_names #sysconf_names) collect: [:each | (darwin at: each) size // 2])
		equals: #(17 20 89).
	self assert: (#(#confstr_names #pathconf_names #sysconf_names) collect: [:each | (linux at: each) size // 2])
		equals: #(27 20 135)

]
