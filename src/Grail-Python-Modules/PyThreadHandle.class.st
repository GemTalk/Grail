"
``_thread._ThreadHandle'': what threading.Thread joins, and asks whether its
thread has ended (CPython's PyThreadHandleObject, Modules/_threadmodule.c).

The states are CPython's: #new until a thread is started with it, #running, and
#done.  dbTransient, for a Thread object can be committed and this names a
process of its session.  Read back, the state is nil: its thread is not running
here, so it reads as done, and can be started again.
"
Class {
	#name : 'PyThreadHandle',
	#superclass : 'Object',
	#instVars : [
		'state',
		'ident',
		'process',
		'daemon',
		'ended'
	],
	#gs_options : [
		'dbTransient'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Introspection' }
PyThreadHandle class >> ___pythonValueAttrs___ [
	"``ident'' is data, not a method."

	^ IdentitySet new add: #ident; yourself

]

{ #category : 'Grail-Private' }
PyThreadHandle class >> _running [
	"The handles of this session's joinable threads that have not ended, which
	also keeps them, being dbTransient, from losing their state."

	^ SessionTemps current at: #'GrailPyThreadHandles' ifAbsent: [
		SessionTemps current at: #'GrailPyThreadHandles' put: IdentitySet new]

]

{ #category : 'Grail-Private' }
PyThreadHandle class >> create [

	^ self new _setState: #new

]

{ #category : 'Grail-Private' }
PyThreadHandle class >> forIdent: anInteger [
	"A handle for a thread that something else started: _make_thread_handle().
	It is done when that thread ends."

	| handle proc |
	handle := self new _setState: #running.
	handle _setIdent: anInteger.
	proc := _thread ___liveThreads___ detect: [:p | p asOop = anInteger] ifNone: [nil].
	proc == nil ifFalse: [handle _setProcess: proc].
	^ handle

]

{ #category : 'Grail-Private' }
PyThreadHandle class >> mainThreadHandle [
	"The session's handle for its main thread, which only
	threading._shutdown() marks as done."

	^ SessionTemps current at: #'GrailPyMainThreadHandle' ifAbsent: [
		SessionTemps current at: #'GrailPyMainThreadHandle'
			put: (self forIdent: _thread ___mainThreadIdent___)]

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _ident [

	^ ident == nil ifTrue: [0] ifFalse: [ident]

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _isDaemon [

	^ daemon == true

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _isDone [
	"A thread that something else started has ended once it is not listed."

	state == #running ifFalse: [^ state ~~ #new].
	^ process ~~ nil and: [(_thread ___liveThreads___ includes: process) not]

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _isNew [

	^ state == #new or: [state == nil]

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _setDone [
	"The thread has ended: let every join() through."

	state := #done.
	self class _running remove: self ifAbsent: [].
	ended == nil ifFalse: [ended signal]

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _setIdent: anInteger [

	ident := anInteger

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _setProcess: aProcess [

	process := aProcess

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _setState: aSymbol [

	state := aSymbol

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _started: aBoolean [
	"A thread is about to be started with this handle; aBoolean says whether it
	is a daemon."

	state := #running.
	daemon := aBoolean.
	self class _running add: self

]

{ #category : 'Grail-Private' }
PyThreadHandle >> _waitSeconds: seconds [
	"Wait until the thread has ended, at most seconds: nil for as long as it
	takes.  Each waiter that is let through lets the next one through.

	A thread that something else started signals nobody, so for one of those
	this looks again every 10 ms."

	| deadline |
	self _isDone ifTrue: [^ self].
	process == nil ifFalse: [
		deadline := seconds == nil
			ifTrue: [nil]
			ifFalse: [System timeNs + (seconds * 1000000000) ceiling].
		[self _isDone or: [deadline ~~ nil and: [System timeNs >= deadline]]]
			whileFalse: [PyProcessSignals ___sleep___: 10].
		^ self].
	ended == nil ifTrue: [ended := Semaphore new].
	(PyProcessSignals ___waitOn___: ended
		ms: (seconds == nil ifTrue: [nil] ifFalse: [(seconds * 1000) ceiling]))
			ifFalse: [^ self].
	ended signal

]
