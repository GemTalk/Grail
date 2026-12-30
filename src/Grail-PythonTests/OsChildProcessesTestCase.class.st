"os.kill, killpg, wait, waitpid, getppid, getpgid, getpgrp, getsid and the
functions that read a wait status, which Grail's os lacked (#3615), and a
child that stops or whose Popen is dropped.

The test loads tests/python/os_child_processes.py and compares every check
with CPython's answer."
Class {
	#name : 'OsChildProcessesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsChildProcessesTestCase >> fixtureCheckCount [

	^ 59

]

{ #category : 'Grail-Fixture' }
OsChildProcessesTestCase >> fixtureModuleName [

	^ 'os_child_processes'

]

{ #category : 'Grail-Fixture' }
OsChildProcessesTestCase >> fixturePath [

	^ 'tests/python/os_child_processes.py'

]

{ #category : 'Grail-Fixture' }
OsChildProcessesTestCase >> fixtureResultsName [

	^ #'r'

]

{ #category : 'Grail-Tests' }
OsChildProcessesTestCase >> testASignalToTheGemsGroupIsRefused [
	"kill and killpg ask this before they call libc.  It is tested on its own
	and no such signal is sent: were it wrong, a test that sent one would end
	every process of this user."

	| m group |
	m := os @env1:instance.
	group := m @env1:getpgrp.
	#(1 9 15) do: [:signum |
		{ 0. -1. group negated } do: [:each |
			self assert: (m @env1:___signal___: signum reachesThisProcessIn: each)].
		{ group. 99999999. -99999999 } do: [:each |
			self deny: (m @env1:___signal___: signum reachesThisProcessIn: each)]].
	#(0 999 -1) do: [:signum |
		self deny: (m @env1:___signal___: signum reachesThisProcessIn: 0)].
	self should: [m @env1:___refuseGroupSignal___: 15] raise: NotImplementedError

]

{ #category : 'Grail-Tests' }
OsChildProcessesTestCase >> testWaitNumbersOfEachPlatform [

	| names darwin linux |
	names := #(#WNOHANG #WUNTRACED #WCONTINUED #WNOWAIT #WEXITED #WSTOPPED).
	darwin := os @env1:___waitNumbersDarwin___: true.
	linux := os @env1:___waitNumbersDarwin___: false.
	self assert: (names collect: [:each | darwin at: each]) equals: #(1 2 16 32 4 8).
	self assert: (names collect: [:each | linux at: each]) equals: #(1 2 8 16777216 4 2)

]
