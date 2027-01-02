"The native ``_thread`` module (registered under that name in sys.modules).
Provides start_new_thread() over GsProcess fork, allocate_lock() over
Semaphore, and get_ident() from the active GsProcess."
Class {
	#name : '_thread',
	#superclass : 'NativeModule',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Threading' }
_thread class >> ___contextProcess___ [
	"The process holding the calling thread's contextvars context, or nil
	for the main thread (whose context is the session's; see _get_context)."

	| p |
	p := importlib ___pythonThreadOf___: GsProcess current.
	^ (p environmentAt: #'GrailPyThread' ifAbsent: [false])
		ifTrue: [p]
		ifFalse: [nil]

]

{ #category : 'Grail-Threading' }
_thread class >> ___getNativeId___ [
	"What get_native_id() answers.  Every Python thread of a session runs on the
	gem's one operating-system thread, so the system's own identifier would be
	the same for all of them: the main thread answers it (on Linux it is the
	process's), and any other thread one made from it and the thread's number.

	The number comes from a count and not from the process's oop, which a later
	thread is given again once this one has ended and been collected (#3982).
	It is added above 22 bits, the largest process id of any system Grail runs
	on, so no process or thread of another session has the same id."

	| p n id |
	p := self ___contextProcess___.
	p == nil ifTrue: [^ System gemProcessId].
	id := p environmentAt: #'GrailPyNativeThreadId' ifAbsent: [nil].
	id == nil ifFalse: [^ id].
	n := (SessionTemps current at: #'GrailPyThreadCount' otherwise: 0) + 1.
	SessionTemps current at: #'GrailPyThreadCount' put: n.
	id := System gemProcessId + (n * 16r400000).
	p environmentAt: #'GrailPyNativeThreadId' put: id.
	^ id

]

{ #category : 'Grail-Threading' }
_thread class >> ___liveThreads___ [
	"The GsProcesses of the threads start_new_thread started that are still
	running: each adds itself as it starts and removes itself as it ends
	(_spawnProcess:args:).  What sys._current_exceptions enumerates; the main
	thread is not in it.  Session-local, never committed."

	^ SessionTemps current at: #'GrailPyLiveThreads' ifAbsentPut: [IdentitySet new]

]

{ #category : 'Grail-Threading' }
_thread class >> ___mainThreadIdent___ [
	"The main thread's identifier, get_ident() as the main thread answers it:
	what _get_main_thread_ident() answers, and so threading.main_thread().ident.

	The main thread is not one process -- a later GCI call can run on a fresh
	one (see _thread >> _get_context) -- so asked ON it, the answer is the
	calling process's, and is kept for the session.  Asked on a thread that
	start_new_thread started, it is the one the main thread kept last, which it
	did at the latest when it started the first of them (_spawnProcess:args:).
	Kept in SessionTemps, never committed: it names a process of this session.
	Computed once at import, as CPython does, it was the importing session's,
	and a deployed threading is imported once, by the installer."

	| p |
	p := importlib ___pythonThreadOf___: GsProcess current.
	(p environmentAt: #'GrailPyThread' ifAbsent: [false])
		ifTrue: [^ SessionTemps current at: #'GrailPyMainThreadIdent' otherwise: nil].
	^ SessionTemps current at: #'GrailPyMainThreadIdent' put: p asOop

]

{ #category : 'Grail-Threading' }
_thread class >> ___onMainThread___ [
	"Whether the caller runs on the main thread: any process that
	start_new_thread did not start, or a generator's body that one resumed."

	^ ((importlib ___pythonThreadOf___: GsProcess current)
		environmentAt: #'GrailPyThread' ifAbsent: [false]) not

]

{ #category : 'Grail-Threading' }
_thread class >> ___postSignal___: signum [
	"Python signal signum was raised on a thread that is not the main one.  The
	main thread is to run its handler (#3965): ___runPendingSignals___."

	| st |
	st := SessionTemps current.
	(st at: #GrailPendingSignals otherwise: nil) == nil ifTrue: [
		st at: #GrailPendingSignals put: IdentitySet new].
	(st at: #GrailPendingSignals) add: signum

]

{ #category : 'Grail-Threading' }
_thread class >> ___reprForReport___: anObject [
	"repr(anObject) for the message of a thread's uncaught exception.  Guarded,
	as PyGeneratorBase >> ___safeReprOf___: is: the report must not raise a
	second exception from a __repr__ that fails."

	^ [(((Python at: #builtins) @env1:instance) @env1:repr: anObject) asString]
		on: AbstractException
		do: [:ex | ex return: '<unprintable object>']

]

{ #category : 'Grail-Threading' }
_thread class >> ___runPendingSignals___ [
	"On the main thread, run the handlers of the signals that other threads have
	raised.  _signal has been imported by whoever raised one.

	CPython's main thread does this between two bytecodes, so as soon as it runs
	again: a wait it is in is not cut short.  Grail's threads change only where
	one waits, yields or releases a lock, so this is sent where the main thread
	comes back from one of those: a lock's acquire() and release, a join, a
	sleep, select and poll.  Not by a lock's __enter__: a handler that raised
	there would leave the lock held by a ``with'' that was never entered, which
	CPython 3.14 lets happen.  The release at the end of the ``with'' looks.

	Nor by Condition.wait()'s release of its lock, for the same reason; the wait
	it then begins looks first (_thread >> _release_to_wait:).

	A signal that arrived while C ran is seen here too (PyProcessSignals)."

	PyProcessSignals isActive ifTrue: [PyProcessSignals ___arrived___].
	(SessionTemps current at: #GrailPendingSignals otherwise: nil) == nil ifTrue: [^ self].
	self ___onMainThread___ ifFalse: [^ self].
	((importlib @env0:___instance___) @env1:import_module: '_signal') @env1:_run_pending

]

{ #category : 'Grail-Threading' }
_thread class >> ___takePendingSignal___ [
	"The lowest signal number raised and not handled yet, which is then no
	longer pending; nil if there is none."

	| st pending signum |
	st := SessionTemps current.
	pending := st at: #GrailPendingSignals otherwise: nil.
	pending == nil ifTrue: [^ nil].
	signum := pending inject: nil into: [:low :each |
		low == nil ifTrue: [each] ifFalse: [low min: each]].
	signum == nil ifFalse: [pending remove: signum].
	pending isEmpty ifTrue: [st at: #GrailPendingSignals put: nil].
	^ signum

]

{ #category : 'Grail-Threading' }
_thread class >> _spawnProcess: function args: args [
	"start_new_thread(function, args)."

	^ self _spawnProcess: function args: args kwargs: nil handle: nil

]

{ #category : 'Grail-Threading' }
_thread class >> _spawnProcess: function args: args kwargs: kwargs handle: aHandle [
	"Fork a GsProcess that runs ``function(*args, **kwargs)`` and return its
	identifier.  aHandle, nil for none, is told as the last thing the thread does.
	Forking is done here, in env 0: a fork initiated from inside an env-1
	method leaves the new process unschedulable (the scheduler deadlocks when
	the parent later waits on it).  An unhandled error in the new thread
	terminates only that GsProcess; the Python bootstrap in ``threading`` does
	the finer-grained handling.

	A PYTHON exception that leaves the function is handled as CPython's
	thread_run (Modules/_threadmodule.c) handles it: a SystemExit, which is what
	``_thread.exit()'' raises, ends the thread quietly, and any other goes to
	sys.unraisablehook as ``Exception ignored in thread started by <function>''.
	The handler used to name only Error, which no Python exception is under, so
	one escaped the GsProcess unhandled and took the whole gem with it: in
	test_socket, the first client thread that called ``thread.exit()''."

	| proc |
	"Started from the main thread, keep its identifier, which a thread asking
	for it can then be answered (___mainThreadIdent___)."
	self ___mainThreadIdent___.
	proc := [
		"Marks this process as a Python THREAD, so its contextvars context is
		its own (_thread >> _get_context).  Every other process -- the gem's
		main process, and whichever process a later GCI call runs on -- is the
		main thread and shares the session's."
		GsProcess current environmentAt: #'GrailPyThread' put: true.
		"Its own exception bookkeeping, empty: a thread starts with nothing
		being handled (BaseException class >> ___threadExceptionState___)."
		GsProcess current environmentAt: #'GrailExcState' put: Dictionary new.
		_thread ___liveThreads___ add: GsProcess current.
		[[[function @env1:value: args value: kwargs] on: Error do: [:e |
			"REPORTED, not swallowed.  threading's bootstrap reports every
			Python exception through excepthook; what reaches here is a
			GemStone error below it, and dropping it silently made a thread
			simply vanish -- a blocking portal's event-loop thread, with its
			caller left waiting on a future nothing would ever set."
			[GsFile stderr
				nextPutAll: 'Exception in thread (uncaught GemStone error): ';
				nextPutAll: e description asString; lf;
				nextPutAll: (GsProcess stackReportToLevel: 200); lf]
					on: Error do: [:e2 | nil].
			nil]]
				on: BaseException do: [:e | | exc |
					"With its traceback: no ``except'' caught it to attach one."
					exc := (e isKindOf: BaseException)
						ifTrue: [e ensurePythonTraceback]
						ifFalse: [BaseException ___payloadOf___: e].
					(exc isKindOf: SystemExit) ifFalse: [
						[(sys @env1:instance)
							@env1:___callUnraisableHook___: e
							object: nil
							errMsg: 'Exception ignored in thread started by '
								, (self ___reprForReport___: function)]
								on: AbstractException do: [:e2 | e2 return: nil]].
					e return: nil]]
				ensure: [
					_thread ___liveThreads___ remove: GsProcess current ifAbsent: [].
					PyThreadLocalValues forgetThread: GsProcess current.
					(GsProcess current environmentAt: #'GrailPyThreadEnd' ifAbsent: [nil])
						ifNotNil: [:callback |
							[callback @env1:value: #() value: nil]
								on: AbstractException do: [:e | e return: nil]].
					"Last: it lets join() return, and a thread that has been joined
					is not listed and has no thread-local values left."
					aHandle == nil ifFalse: [aHandle _setDone]]
	] fork.
	aHandle == nil ifFalse: [aHandle _setIdent: proc asOop].
	^ proc asOop

]
