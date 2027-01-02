"A Python ``_thread.RLock`` — a mutex the OWNING thread may re-acquire.
Adds an owner (the acquiring GsProcess) and a recursion count on top of
PyThreadLock's Semaphore: a second acquire by the owner just bumps the
count, and the Semaphore is only released when the count falls back to
zero.  Releasing a lock this thread does not hold is a RuntimeError, as
in CPython.

CPython's functools does ``from _thread import RLock' and uses one to
guard the lru_cache bookkeeping, so this is also what
``functools.RLock' names, and threading.RLock() answers one, as CPython's
does (#3390).  So it has the private methods Condition uses: _is_owned,
_release_save, _acquire_restore and _recursion_count.

The owner is the calling Python thread (_caller), not the raw GsProcess.

#dbTransient for the same reason as PyThreadLock: a Semaphore cannot be
committed, and a freshly-faulted lock is correctly UNLOCKED because lock
state is meaningless across sessions."
Class {
	#name : 'PyThreadRLock',
	#superclass : 'Object',
	#instVars : [
		'sem',
		'owner',
		'count'
	],
	#gs_options : [
		'dbTransient'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Private' }
PyThreadRLock class >> create [
	"A fresh, unlocked re-entrant mutex."

	^ self new _initLock

]

{ #category : 'Grail-Instantiation' }
PyThreadRLock class >> value: positional value: keywords [
	"``RLock()'' — the Python class-call entry."

	^ self create

]

{ #category : 'Grail-Private' }
PyThreadRLock >> _caller [
	"The calling Python THREAD, which is what owns the lock: the process of
	the thread a generator or coroutine body runs on, not the body's own
	(importlib class >> ___pythonThreadOf___:), as _thread.get_ident answers
	it.  So a lock taken in one and released in the other is one owner's, as
	in CPython, where both are one thread."

	^ importlib ___pythonThreadOf___: GsProcess current

]

{ #category : 'Grail-Private' }
PyThreadRLock >> _drop [
	"Leave the lock, signalling the Semaphore only on the outermost exit, and
	switching threads then if this one has had its slice (PyThreadLock class
	>> ___yieldIfSliceSpent___).  The refusal is an env-1 send: RuntimeError
	class has no env-0 ___signal___:, so a release by another thread was a
	MessageNotUnderstood that killed it, unseen while threading.RLock() was
	the Python class."

	self _sem.
	owner == self _caller ifFalse: [
		^ (Python at: #RuntimeError)
			@env1:___signal___: 'cannot release un-acquired lock'].
	count := count - 1.
	count <= 0 ifTrue: [
		owner := nil.
		count := 0.
		PyThreadLock ___letGo___: self.
		sem signal.
		PyThreadLock ___yieldIfSliceSpent___].
	^ nil

]

{ #category : 'Grail-Private' }
PyThreadRLock >> _initLock [
	sem := Semaphore forMutualExclusion.
	count := 0.
	^ self

]

{ #category : 'Grail-Private' }
PyThreadRLock >> _sem [
	"Lazy, session-safe Semaphore access — see PyThreadLock >> _sem."

	sem isNil ifTrue: [sem := Semaphore forMutualExclusion. count := 0].
	count isNil ifTrue: [count := 0].
	^ sem

]

{ #category : 'Grail-Private' }
PyThreadRLock >> _take [
	"Enter the lock, counting re-entry by the thread that already owns it."

	| me |
	me := self _caller.
	self _sem.
	owner == me ifTrue: [count := count + 1. ^ true].
	PyProcessSignals ___waitOn___: sem ms: nil.
	owner := me.
	count := 1.
	PyThreadLock ___hold___: self.
	^ true

]

{ #category : 'Grail-Private' }
PyThreadRLock >> _take: seconds [
	"Enter the lock as _take does, waiting at most seconds: -1 for as long as
	it takes, 0 for one try.  The thread that already owns it never waits.
	Answers whether it entered."

	| me |
	me := self _caller.
	self _sem.
	owner == me ifTrue: [count := count + 1. ^ true].
	seconds < 0
		ifTrue: [PyProcessSignals ___waitOn___: sem ms: nil]
		ifFalse: [
			(seconds = 0
				ifTrue: [sem tryLock]
				ifFalse: [PyProcessSignals ___waitOn___: sem ms: (seconds * 1000) ceiling])
					ifFalse: [^ false]].
	owner := me.
	count := 1.
	PyThreadLock ___hold___: self.
	^ true

]

{ #category : 'Grail-Private' }
PyThreadRLock >> owner [
	^ owner

]
