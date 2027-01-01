Class {
	#name : 'ThreadRegistryTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests - locks' }
ThreadRegistryTestCase >> testAStoredLockStaysLockedWhileItIsHeld [
	"A module's lock is a stored object whose state is not stored
	(#dbTransient).  Nothing in memory refers to it between acquire() and
	release(), so a mark sweep dropped it, and it was read back unlocked: a
	second thread could take it.  See PyThreadLock class >> ___hold___:.

	Each eval: ends before the sweep, so no frame refers to the lock either.
	A lock whose module has not been deployed is not stored, and passes."

	#(#('tempfile' '_once_lock' 'locked()')
	  #('logging' '_lock' '_is_owned()')) do: [:each | | lock |
		lock := (each at: 1) , '.' , (each at: 2).
		self eval: 'import ' , (each at: 1) , '
' , lock , '.acquire()
None'.
		System _generationScavenge_vmMarkSweep.
		System _vmMarkSweep.
		self
			assert: (self eval: 'import ' , (each at: 1) , '
held = ' , lock , '.' , (each at: 3) , '
if held: ' , lock , '.release()
held and not ' , lock , '.' , (each at: 3)) = true
			description: lock]

]

{ #category : 'Grail-Tests - thread registry' }
ThreadRegistryTestCase >> testAThreadIsCountedFromStartRatherThanFromFirstRun [
	"A thread is alive, and counted, from start() until it ends.  It waits here,
	because start() returns once the thread is running, as CPython's does, and a
	thread with nothing to do may have ended by then."

	self assert: (self eval:
'import threading
go = threading.Event()
worker = threading.Thread(target=go.wait)
worker.start()
counted = [threading.active_count(), worker.is_alive()]
go.set()
worker.join()
counted + [threading.active_count(), worker.is_alive()] == [2, True, 1, False]
') equals: true

]

{ #category : 'Grail-Tests - thread registry' }
ThreadRegistryTestCase >> testEveryThreadRegistryCheckAgreesWithCPython [
	"Every check in tests/python/thread_registry.py, which the fixture gate also
	runs under CPython 3.14.

	The names are listed rather than iterated so that a check DISAPPEARING
	fails too -- a fixture that stopped defining checks would otherwise pass
	this test with an empty loop."

	| fixture results names |
	importlib @env1:modules removeKey: #'thread_registry' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/thread_registry.py')
		name: 'thread_registry'.
	results := fixture @env1:___pyAttrLoad___: #RESULTS.
	names := #('a_finished_thread_is_no_longer_counted'
	  'a_finished_thread_is_no_longer_enumerated'
	  'a_finished_thread_is_not_alive'
	  'a_quiet_program_has_one_live_thread'
	  'a_running_thread_is_counted'
	  'a_running_thread_is_enumerated'
	  'active_count_is_the_length_of_enumerate'
	  'current_thread_inside_a_thread_is_not_the_main_thread'
	  'current_thread_inside_a_thread_is_that_thread'
	  'current_thread_is_the_main_thread_here'
	  'the_main_thread_has_an_ident'
	  'the_main_thread_is_in_the_registry').
	names do: [:name |
		self
			assert: ((results @env1:__getitem__: name) = true)
			description: name , ' -> ' , (results @env1:__getitem__: name) printString].
	self assert: names size equals: 12

]

{ #category : 'Grail-Tests - thread registry' }
ThreadRegistryTestCase >> testTheCorpusFixtureHelperCanRunAgain [
	"The measurement that started this: threading_setup() is the first thing
	test.test_urllib2_localnet's setUpModule does, and it raised AttributeError
	on active_count -- so the module's fixture never ran.

	Pinned HERE rather than in the CPython-measured fixture on purpose: Grail's
	threading_helper is a cut-down copy that answers a 1-tuple, where CPython
	3.14's answers (_thread._count(), _dangling.copy()).  A check written
	against Grail's shape could not run green under CPython, and a fixture that
	cannot is worse than no fixture."

	self assert: (self eval:
'from test.support import threading_helper
threading_helper.threading_setup()[0]
') equals: 1

]
