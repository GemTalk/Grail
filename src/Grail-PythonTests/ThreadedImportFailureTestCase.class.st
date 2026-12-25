"A thread importing a module whose import is failing in another thread gets
the failure, not the half-built module.  The second thread waits for the first
one's body (importlib class >> ___awaitModuleInit___:), and then answered the
module it had found before the wait, which a body that raised had taken out of
sys.modules again (#3211).  importlib class >> lookupModule: now looks in
sys.modules again after such a wait, as CPython's _find_and_load does.

The test loads tests/python/threaded_import_failure.py and compares every
check with CPython's answer."
Class {
	#name : 'ThreadedImportFailureTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThreadedImportFailureTestCase >> fixtureCheckCount [

	^ 4

]

{ #category : 'Grail-Fixture' }
ThreadedImportFailureTestCase >> fixtureModuleName [

	^ 'threaded_import_failure'

]

{ #category : 'Grail-Fixture' }
ThreadedImportFailureTestCase >> fixturePath [

	^ 'tests/python/threaded_import_failure.py'

]
