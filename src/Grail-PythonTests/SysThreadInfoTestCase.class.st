"sys.thread_info.name is 'pthread', as CPython's is on every POSIX
platform, which every platform GemStone runs on is (PySysThreadInfo).
Grail answered None, which test_sys allows on macOS and refuses on Linux.

The test loads tests/python/sys_thread_info.py and compares every check
with CPython's answer."
Class {
	#name : 'SysThreadInfoTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SysThreadInfoTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
SysThreadInfoTestCase >> fixtureModuleName [

	^ 'sys_thread_info'

]

{ #category : 'Grail-Fixture' }
SysThreadInfoTestCase >> fixturePath [

	^ 'tests/python/sys_thread_info.py'

]
