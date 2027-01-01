"A Python ``_thread.lock`` / ``threading.Lock`` — wraps a GemStone
``Semaphore forMutualExclusion``.  acquire() waits, release() signals,
locked() reports state.  Re-entrancy is NOT provided here (PyThreadRLock is
_thread.RLock).  It is _thread.LockType, and threading.Lock, as in CPython
3.13 and later (#3390), so it names itself _thread.lock."
Class {
	#name : 'PyThreadLock',
	#superclass : 'Object',
	#instVars : [
		'sem'
	],
	#gs_options : [
		'dbTransient'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Private' }
PyThreadLock class >> ___hold___: aLock [
	"aLock, a PyThreadLock or a PyThreadRLock, has just been taken.  Keep a
	stored one in memory until it is let go: a dbTransient object that nothing
	in memory refers to is dropped when space runs short, and read back with
	its slots nil.  A module's lock, taken with acquire(), so stopped being
	locked while its owner held it, and let a second thread in.

	One that is not stored needs no help, and keeping it here would leak it: a
	Condition.wait() that times out drops a lock that is still held.  (Left
	open: a lock that is taken, then committed, then dropped from memory, all
	before it is let go.)"

	aLock isCommitted ifTrue: [
		(SessionTemps current at: #GrailHeldLocks ifAbsentPut: [IdentitySet new]) add: aLock]

]

{ #category : 'Grail-Private' }
PyThreadLock class >> ___letGo___: aLock [
	"See ___hold___:.  Sent before the lock is signalled, for the thread that is
	then let in holds it again."

	aLock isCommitted ifTrue: [
		(SessionTemps current at: #GrailHeldLocks ifAbsentPut: [IdentitySet new])
			remove: aLock ifAbsent: []]

]

{ #category : 'Grail-Private' }
PyThreadLock class >> ___sliceStartIn___: aSessionTemps at: now [
	"When the running thread's slice began, in nanoseconds.  It begins now if
	another thread was the last to release a lock: this one got the processor
	since.

	The time used to count from the last yield whichever thread had spent it.
	A thread that woke because another blocked, late in that one's slice, then
	gave the processor back at its first release, before it had done anything.
	A pool's worker reported its result and lost the processor before it said
	it was idle, so the next submit() started a second worker (CPython's
	test_idle_thread_reuse).

	The thread is the Python one: a generator's body runs on a process of its
	own, and a loop over it that releases a lock on both sides is one thread."

	| me |
	me := (importlib ___pythonThreadOf___: GsProcess current) asOop.
	(aSessionTemps at: #GrailSliceThread otherwise: nil) = me ifFalse: [
		aSessionTemps at: #GrailSliceThread put: me.
		aSessionTemps at: #GrailSliceStartNs put: now].
	^ aSessionTemps at: #GrailSliceStartNs

]

{ #category : 'Grail-Private' }
PyThreadLock class >> ___yieldIfSliceSpent___ [
	"After a lock release, give the processor to another ready thread once the
	running one has had it for sys.getswitchinterval() (5 ms by default).

	Grail's threads are green GsProcesses that never preempt one another, so a
	thread that never blocks keeps the processor for good.  CPython switches
	threads every switch interval, and code relies on that: test_queue's
	readers loop on ``q.get(False)'', which never blocks, while writers and
	the shutdown thread wait to run (#2676).  Releasing a lock is a clean
	place to switch, as a bytecode boundary is under the GIL: the thread holds
	nothing it just released, and only Python code releases these locks
	(Grail's own Smalltalk never does), so no runtime state is mid-update.
	Such a loop takes and releases a lock on every pass, the queue's mutex
	here.

	Every yield starts a slice, so whichever thread runs next gets a whole
	one, and so does a thread that runs because another blocked
	(___sliceStartIn___:at:).  A yield with no other thread ready returns at
	once."

	| st now start interval |
	st := SessionTemps current.
	now := System timeNs.
	start := self ___sliceStartIn___: st at: now.
	interval := ((st at: #GrailSwitchInterval otherwise: 0.005) * 1.0e9) asInteger.
	now - start < interval ifFalse: [
		st at: #GrailSliceStartNs put: now.
		Processor yield].
	_thread ___runPendingSignals___

]

{ #category : 'Grail-Private' }
PyThreadLock class >> create [
	"A fresh, unlocked mutex."

	^ self new _initLock

]

{ #category : 'Grail-Private' }
PyThreadLock >> _initLock [
	sem := Semaphore forMutualExclusion.
	^ self

]

{ #category : 'Grail-Private' }
PyThreadLock >> _sem [
	"Lazy, SESSION-SAFE Semaphore access.  The class is #dbTransient:
	Semaphores are a non-persistent kernel class (committing one raises
	TransactionError 2407), and module-level ``threading.Lock()`` objects
	sit in real app closures (flask / werkzeug), so a deployed canonical
	module (docs/Persistent_Modules_and_Classes.md par.10) must be able
	to commit a lock.  dbTransient commits the lock's IDENTITY with its
	slots unwritten; in a later session the slot faults in nil and this
	accessor re-creates the mutex on first use.  A freshly-faulted lock
	is therefore UNLOCKED -- correct, since mutex state is meaningless
	across sessions."

	sem isNil ifTrue: [sem := Semaphore forMutualExclusion].
	^ sem

]
