"importlib._bootstrap has CPython's per-module import locks: _ModuleLock, a
re-entrant lock that raises _DeadlockError rather than wait on a cycle, and
_get_module_lock, which keeps one per module name until it is collected.
_thread has TIMEOUT_MAX.  Without them test_importlib's test_locks failed to
import.

The test loads tests/python/importlib_module_locks.py and compares every
check with CPython's answer."
Class {
	#name : 'ImportlibModuleLocksTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportlibModuleLocksTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
ImportlibModuleLocksTestCase >> fixtureModuleName [

	^ 'importlib_module_locks'

]

{ #category : 'Grail-Fixture' }
ImportlibModuleLocksTestCase >> fixturePath [

	^ 'tests/python/importlib_module_locks.py'

]
