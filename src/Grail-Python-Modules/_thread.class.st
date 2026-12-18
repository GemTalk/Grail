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
_thread class >> _spawnProcess: function args: args [
	"Fork a GsProcess that runs ``function(*args)`` and return its identifier.
	Forking is done here, in env 0: a fork initiated from inside an env-1
	method leaves the new process unschedulable (the scheduler deadlocks when
	the parent later waits on it).  An unhandled error in the new thread
	terminates only that GsProcess; the Python bootstrap in ``threading`` does
	the finer-grained handling."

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
		[[function @env1:value: args value: nil] on: Error do: [:e |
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
				ensure: [_thread ___liveThreads___ remove: GsProcess current ifAbsent: []]
	] fork.
	^ proc asOop

]
