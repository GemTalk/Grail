"The signals sent to ./grail's process, which are the Python program's.

The VM has a thread of its own take the signals of a gem, and has no way to
tell Smalltalk of one.  src/c/signal/grail_signal.c does: its handler notes the
number and asks the VM for a soft break, and Break >> _signal sends
___arrived___ here.  So a handler runs between two bytecodes of what the
session is doing, a loop or a wait, as CPython's do.

Only where the process is the program's: ./grail sends ___start___.  In any
other session the signals stay the gem's, and a handler that signal.signal()
sets runs for raise_signal() alone."
Class {
	#name : 'PyProcessSignals',
	#superclass : 'Object',
	#classInstVars : [
		'libraryPath'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Delivery' }
PyProcessSignals class >> ___arrived___ [
	"Run Python's handlers for the signals that have arrived, lowest number
	first.  None may have: another break was served meanwhile.

	What a handler raises goes up from here, through what the session was
	doing.  Only the main thread runs one, as in CPython.  Another that finds
	the signal leaves it noted and makes way: the main thread, which waits 20 ms
	at a time, sees it then (___waitOn___:ms:).  One that finds it in such a
	wait leaves it noted too, for when the wait is over: nothing is to be
	unwound that the kernel has on a list (___deliver___:inWaitOf:).  And so
	does either in the middle of the kernel's scheduler (___inScheduler___).
	The library asks again in 20 ms for what is still noted, which is also for
	what finds the runtime where it must not be left (___mayRaise___).

	The VM interrupts nothing while it has a break served.  ___interruptible___
	ends that, as _signalAsync: does when a handler does not resume: Python's may
	raise, or run for long."

	| state flags inScheduler proc waits n |
	state := self ___state___.
	state == nil ifTrue: [^ self].
	flags := state at: 1.
	flags uint8At: 65 put: 1.
	(flags uint8At: 0) == 0 ifTrue: [^ self].
	(state at: 4) do: [:each |
		((flags uint8At: each) == 0 or: [(flags uint8At: 68 + each) ~~ 0]) ifFalse: [
			self ___interruptible___.
			^ self endProgramBy: each]].
	inScheduler := self ___inScheduler___.
	_thread ___onMainThread___ ifFalse: [
		inScheduler ifFalse: [
			self ___interruptible___.
			(Delay forMilliseconds: 25) wait].
		^ self].
	((state at: 7) or: [self ___mayRaise___ not]) ifTrue: [^ self].
	proc := GsProcess current.
	waits := (proc onQueue == nil and: [proc _signalTime == nil]) not.
	(inScheduler and: [waits not]) ifTrue: [^ self].
	[(n := (state at: 2) callWith: #()) == 0 and: [(n := self ___swallowed___) == nil]] whileFalse: [
		self ___interruptible___.
		waits
			ifTrue: [self ___deliver___: n inWaitOf: proc]
			ifFalse: [self ___deliver___: n]]

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___awaitReadable___: aSocket [
	"Ahead of a read or an accept that would wait in the kernel, where the main
	thread does not see a signal that finds another one."

	self ___waitsInSlices___ ifTrue: [self ___socket___: aSocket readableWithin: -1]

]

{ #category : 'Grail-Delivery' }
PyProcessSignals class >> ___awaitTerminal___ [
	"Wait until the terminal has a line, so that a signal is seen and the
	program's other threads run: the read that follows would hold the VM."

	| pause |
	self isActive ifFalse: [^ self].
	pause := 1.
	[(os @env1:instance) @env1:___isReady___: 0 for: 1] whileFalse: [
		self ___sleep___: pause.
		pause := pause * 2 min: 16]

]

{ #category : 'Grail-Private' }
PyProcessSignals class >> ___call___: aName with: arguments [
	"Call a function of the library.  It answers -1, and changes nothing, for a
	signal that sigaction(2) refuses or that the VM needs for itself."

	^ ((self ___state___ at: 3) at: aName) callWith: arguments

]

{ #category : 'Grail-Delivery' }
PyProcessSignals class >> ___deliver___: n [
	"_signal knows the handler, and runs it unless it is default_int_handler,
	which in CPython is C and so no frame of the traceback.  It is not imported
	for a program that has not used it: that one has the handler that Python
	starts with, SIGINT's, and may be anywhere, in an import too.

	What this raises can come up in a method of Grail's that catches every
	exception, as getattr() with a default does, and end there.  CPython has no
	such place.  Python code that catches one gives it a traceback first, unless
	it can be seen to have no use for that (BaseException class >> ___isSeen___:),
	which no exception raised here allows.  So one that ends with none goes up
	again: ___swallowed___.  n is then the exception."

	| state raised |
	state := self ___state___.
	state at: 8 put: nil.
	[(n isKindOf: BaseException) ifTrue: [
		raised := n.
		^ BaseException @env1:___pyRaise___: n].
	((state at: 6)
		ifTrue: [
			[((importlib @env1:___runtimeModule___: '_signal')
				@env1:___arrived___: n) == true]
					on: BaseException do: [:ex |
						raised := BaseException ___payloadOf___: ex.
						BaseException ___nowSeen___: raised.
						ex pass]]
		ifFalse: [n == 2]) ifFalse: [^ self].
	raised := KeyboardInterrupt @env1:___new___.
	raised @env1:___args___: #().
	raised dynamicInstVarAt: #'___unseen___' put: false.
	raised @env1:___applyImplicitContext___.
	raised @env1:___signal___: ''] ensure: [
		(raised == nil or: [raised ___isCaught___]) ifFalse: [
			state at: 8 put: raised.
			self ___call___: #again with: #()]]

]

{ #category : 'Grail-Delivery' }
PyProcessSignals class >> ___deliver___: n inWaitOf: proc [
	"___deliver___: n to the main thread in a wait of the kernel's own.  The
	wait goes on when the handler returns.  When it raises, take proc off the
	lists that end a wait.  The kernel's own clean-up leaves it on those, and a
	later sleep then ended when this one was to."

	[self ___deliver___: n] on: BaseException do: [:ex | | sem |
		sem := proc waitingOn.
		(sem isKindOf: Semaphore) ifTrue: [ | i |
			i := sem indexOfIdentical: proc.
			i == 0 ifFalse: [sem removeFrom: i to: i]].
		proc _waitingOn: nil.
		proc _signalTime == nil ifFalse: [
			(ProcessorScheduler scheduler instVarNamed: #delayQueue)
				removeIdentical: proc otherwise: nil.
			proc _signalTime: nil].
		ex pass]

]

{ #category : 'Grail-Starting' }
PyProcessSignals class >> ___finish___ [
	"The program has ended, its atexit callbacks too: no handler runs any more,
	as in CPython.  A signal that ends the program goes on doing so."

	self isActive ifFalse: [^ self].
	self ___holdBack___: true.
	self ___call___: #finish with: #()

]

{ #category : 'Grail-Starting' }
PyProcessSignals class >> ___holdBack___: aBoolean [
	"Whether to leave what arrives noted, for where no handler may run: ./grail
	between the program and its atexit callbacks.  What has arrived meanwhile is
	delivered when it is over."

	self isActive ifFalse: [^ self].
	self ___state___ at: 7 put: aBoolean.
	aBoolean ifFalse: [self ___arrived___]

]

{ #category : 'Grail-Testing' }
PyProcessSignals class >> ___inScheduler___ [
	"Whether the break that the sender serves found this process inside the
	kernel's scheduler: waiting, which the scheduler does in a loop on the stack
	of whoever waited last, or about to.  To wait or to raise there loses a
	process that the scheduler has taken off one of its lists and not put on
	another yet.  A process that waits for a Delay is on no list, and neither its
	queue nor its wake time tells, so this asks the stack: the dozen frames below
	the breaks, of which one can interrupt another.

	Between a Delay's putting the process on the list and the scheduler's taking
	over, neither shows, but what it waits for does.  Another wait then uses up
	the signal that is to end the first."

	| scheduler frame receiver i last |
	scheduler := ProcessorScheduler scheduler.
	scheduler _enterCritical == 0 ifFalse: [^ true].
	scheduler _exitCritical.
	GsProcess current waitingOn == nil ifFalse: [^ true].
	i := 2.
	last := 14.
	[i <= last] whileTrue: [
		frame := GsProcess _frameContentsAt: i.
		frame == nil ifTrue: [^ false].
		receiver := frame at: 10.
		receiver == scheduler ifTrue: [^ true].
		(receiver isKindOf: Break) ifTrue: [last := i + 12].
		i := i + 1].
	^ false

]

{ #category : 'Grail-Private' }
PyProcessSignals class >> ___interruptible___ [
	"Let the VM interrupt the session again, in the middle of a break."

	ProcessorScheduler scheduler _enableEvents

]

{ #category : 'Grail-Testing' }
PyProcessSignals class >> ___isGenerated___: aMethod [
	"Whether aMethod, or the one that a block is in, was compiled from Python:
	BaseException class's test, without its cache, for the break may have come
	in the middle of a change to one."

	| home |
	"nil is the frame of a primitive or of C."
	(aMethod == nil or: [aMethod environmentId ~~ 1]) ifTrue: [^ false].
	home := aMethod isMethodForBlock ifTrue: [aMethod homeMethod] ifFalse: [aMethod].
	^ (BaseException ___hasPythonPragma___: home) or: [
		home argsAndTemps anySatisfy: [:each |
			each == #'___grailPython___' or: [each == #'___curPos___']]]

]

{ #category : 'Grail-Testing' }
PyProcessSignals class >> ___isOfAFile___: aMethod [
	"Whether aMethod, or the one that a block is in, is of a class of _pyio's,
	which stand in for CPython's C (and say that they are of _io): a file is not
	to lose what it was given to write between one of its buffers and the next."

	| class |
	aMethod == nil ifTrue: [^ false].
	class := (aMethod isMethodForBlock ifTrue: [aMethod homeMethod] ifFalse: [aMethod]) inClass.
	^ class ~~ nil and: [
		(#( #BufferedWriter #BufferedRandom #BufferedReader #BufferedRWPair
			#TextIOWrapper #FileIO #BytesIO #StringIO #_BufferedIOMixin #IOBase
			#RawIOBase #BufferedIOBase #TextIOBase #IncrementalNewlineDecoder )
				includesIdentical: class name)
		and: [#( '_io' '_pyio' ) includes: (class @env1:__module__)]]

]

{ #category : 'Grail-Testing' }
PyProcessSignals class >> ___isOnStack___: raised [
	"Whether a frame of this process has the exception, or what carries it: as
	its receiver, an argument or a temporary, or in the box of
	BaseException class >> ___ensureFinally___:finally:raised:.  My own do not
	count."

	| i frame each |
	i := 2.
	[(frame := GsProcess _frameContentsAt: i) == nil] whileFalse: [
		(frame at: 10) == self ifFalse: [
			10 to: frame size do: [:k |
				each := frame at: k.
				(each == raised
					or: [((each isKindOf: BaseException)
						and: [(each dynamicInstVarAt: #'___grailPayload___') == raised])
					or: [each class == Array and: [each size == 1 and: [(each at: 1) == raised]]]])
						ifTrue: [^ true]]].
		i := i + 1].
	^ false

]

{ #category : 'Grail-Testing' }
PyProcessSignals class >> ___mayRaise___ [
	"Whether a handler may raise here.  CPython runs one between two bytecodes,
	so nothing of its own is ever left half way: what a file is given to write is
	in its buffer or on the disk.  Here the break may have come in a method of
	the runtime.  The library is told to ask again in 2 ms then, by which time
	the program is somewhere else.

	A program can be in the runtime nearly all the time, or in C and be seen only
	where that returns.  So each refusal is for so many milliseconds in all
	(___mayRaiseAfter___:)."

	| state since now may |
	state := self ___state___.
	now := System timeNs.
	since := state at: 9.
	since == nil ifTrue: [since := now].
	may := self ___mayRaiseAfter___: now - since // 1000000.
	state at: 9 put: (may ifTrue: [nil] ifFalse: [since]).
	may ifFalse: [(state at: 1) uint8At: 65 put: 2].
	^ may

]

{ #category : 'Grail-Testing' }
PyProcessSignals class >> ___mayRaiseAfter___: ms [
	"___mayRaise___, which has been denied for ms milliseconds.  The frames from
	where the break came to the Python code that called it say no
		for 100 ms, when there are any;
		for 500 ms, when one of _pyio's is among them or the next dozen, and it is
		not in a wait for a read or a write that blocks;
		for 200 ms, in a method of a collection, which may be changing it;
		for a second, in a clean-up, the second block of an ensure:, or on the way
		to one: it would not be completed.  getattr() with a default turned the
		capture of tracebacks off for good;
		always, in ensure: itself or the kernel's _valueOnUnwind, which have taken
		that block and not run it yet: unwinding them fails.  They are the first to
		see a break when what they guard is a call of C, time after time;
		always, in the process of a generator before its body starts or after it
		has ended: nothing takes an exception there.
	With no break the sender looks for a signal by itself, after a wait or as a
	lock is released.  Then the first is not for it."

	| held innermost i frame method receiver selector limit waited |
	held := waited := false.
	limit := 0.
	innermost := 2.
	i := 2.
	[frame := GsProcess _frameContentsAt: i.
	 frame ~~ nil and: [
		method := frame at: 1.
		(self ___isGenerated___: method) not]] whileTrue: [
			receiver := frame at: 10.
			selector := method == nil ifTrue: [nil] ifFalse: [method selector].
			(receiver isKindOf: Break)
				ifTrue: [
					"What is above it is the break's."
					held := false.
					limit := 100.
					innermost := i + 1]
				ifFalse: [
					selector == #'___slices___:do:' ifTrue: [waited := true].
					"Of a lock, a file's own too."
					selector == #'___waitOn___:ms:' ifTrue: [waited := false].
					(selector == #'_start' and: [receiver isKindOf: GsProcess]) ifTrue: [^ false].
					held := held or: [(i == innermost and: [
							selector == #'ensure:' or: [selector == #'_valueOnUnwind']])
						or: [(ms < 1000 and: [
							selector == #'_terminationBlockValue'
							or: [selector == #'_valueOnUnwind'
							or: [selector == #'_executeEnsuresBelow:'
							or: [i == innermost and: [receiver isKindOf: AbstractException]]]]])
						or: [ms < 200 and: [i < (innermost + 4)
							and: [(receiver isKindOf: Collection)
							and: [method ~~ nil and: [(method inClass isSubclassOf: module) not]]]]]]]].
			i := i + 1].
	(held or: [ms < limit and: [i > innermost]]) ifTrue: [^ false].
	(waited or: [ms >= 500]) ifTrue: [^ true].
	i to: i + 12 do: [:k |
		frame := GsProcess _frameContentsAt: k.
		frame == nil ifTrue: [^ true].
		(self ___isOfAFile___: (frame at: 1)) ifTrue: [^ false]].
	^ true

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___sleep___: ms [
	"Let ms milliseconds pass: ___slices___:do:."

	self ___waitsInSlices___ ifFalse: [^ (Delay forMilliseconds: ms) wait].
	self ___slices___: ms do: [:left |
		left == 0 ifFalse: [(Delay forMilliseconds: left) wait].
		false]

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___slices___: ms do: aBlock [
	"Wait as aBlock does for the milliseconds it is given, which it answers
	false for when they passed: at most ms in all, or for as long as it takes
	when ms is nil.  Answers what aBlock did.

	The main thread of a program waits 20 ms at a time and looks for a signal in
	between, because one may find another thread running or waiting
	(___arrived___).  A handler that raises ends the wait, as in CPython."

	| flags state until left answer |
	state := self ___state___.
	flags := state at: 1.
	until := ms == nil ifTrue: [nil] ifFalse: [System timeNs + (ms * 1000000)].
	[left := until == nil
		ifTrue: [20]
		ifFalse: [(until - System timeNs + 999999 // 1000000 max: 0) min: 20].
	 state at: 7 put: true.
	 flags uint8At: 67 put: 1.
	 answer := [aBlock value: left] ensure: [
		state at: 7 put: false.
		flags uint8At: 67 put: 0.
		flags uint8At: 66 put: ((flags uint8At: 66) + 1 bitAnd: 255)].
	 "What the caller waited for is the caller's now: no handler may raise."
	 answer == false ifFalse: [^ answer].
	 _thread ___runPendingSignals___.
	 left == 20] whileTrue.
	^ false

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___socket___: aSocket readableWithin: ms [
	"readWillNotBlockWithin:, in ___slices___:do:."

	(ms == 0 or: [self ___waitsInSlices___ not]) ifTrue: [
		^ aSocket readWillNotBlockWithin: ms].
	^ self ___slices___: (ms < 0 ifTrue: [nil] ifFalse: [ms])
		do: [:left | aSocket readWillNotBlockWithin: left]

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___socket___: aSocket writableWithin: ms [
	"writeWillNotBlockWithin:, in ___slices___:do:."

	(ms == 0 or: [self ___waitsInSlices___ not]) ifTrue: [
		^ aSocket writeWillNotBlockWithin: ms].
	^ self ___slices___: (ms < 0 ifTrue: [nil] ifFalse: [ms])
		do: [:left | aSocket writeWillNotBlockWithin: left]

]

{ #category : 'Grail-Starting' }
PyProcessSignals class >> ___start___: ignored [

	^ self ___start___: ignored blocked: 0

]

{ #category : 'Grail-Starting' }
PyProcessSignals class >> ___start___: ignored blocked: mask [
	"This process is a Python program's.  SIGINT raises KeyboardInterrupt, and
	SIGHUP and SIGTERM end it, as they do python3.  ignored has the numbers that
	the caller left ignored (nohup's SIGHUP, the SIGINT of a shell's background
	job), which stay so.  mask is what it left blocked, signal 1 the lowest bit.

	Answers whether signals are delivered: without the library, or where the
	session is not linked into the process, they stay the gem's."

	| lib calls pointer |
	libraryPath == nil ifTrue: [^ false].
	(GsFile existsOnServer: libraryPath) == true ifFalse: [^ false].
	lib := CLibrary named: libraryPath.
	((CCallout library: lib name: 'grail_signal_start' result: #int32 args: #())
		callWith: #()) == 1 ifFalse: [^ false].
	calls := SymbolKeyValueDictionary new.
	calls at: #catch put: (CCallout library: lib name: 'grail_signal_catch'
		result: #int32 args: #(#int32 #int32)).
	calls at: #ignore put: (CCallout library: lib name: 'grail_signal_ignore'
		result: #int32 args: #(#int32)).
	calls at: #restore put: (CCallout library: lib name: 'grail_signal_restore'
		result: #int32 args: #(#int32)).
	calls at: #finish put: (CCallout library: lib name: 'grail_signal_finish'
		result: #int32 args: #()).
	calls at: #endBy put: (CCallout library: lib name: 'grail_signal_end_by'
		result: #int32 args: #(#int32)).
	calls at: #again put: (CCallout library: lib name: 'grail_signal_again'
		result: #int32 args: #()).
	calls at: #leaveToChild put: (CCallout library: lib
		name: 'grail_signal_leave_to_child' result: #int32 args: #(#int32)).
	calls at: #mask put: (CCallout library: lib name: 'grail_signal_mask'
		result: #uint64 args: #(#uint64)).
	calls at: #pending put: (CCallout library: lib name: 'grail_signal_pending'
		result: #uint64 args: #()).
	calls at: #takeOneOf put: (CCallout library: lib name: 'grail_signal_take_one_of'
		result: #int32 args: #(#uint64)).
	calls at: #info put: (CCallout library: lib name: 'grail_signal_info'
		result: #int64 args: #(#int32 #int32)).
	calls at: #raise put: (CCallout library: lib name: 'grail_signal_raise'
		result: #int32 args: #(#int32)).
	calls at: #alarm put: (CCallout library: lib name: 'grail_signal_alarm'
		result: #int64 args: #(#uint32)).
	calls at: #itimer put: (CCallout library: lib name: 'grail_signal_itimer'
		result: #int32 args: #(#int32 #int32 #ptr)).
	pointer := (CCallout library: lib name: 'grail_signal_flags' result: #ptr args: #())
		callWith: #().
	SessionTemps current at: #'GrailProcessSignals' put: {
		CByteArray fromCPointer: pointer numBytes: 133 .
		CCallout library: lib name: 'grail_signal_take' result: #int32 args: #() .
		calls .
		IdentitySet new .
		ignored .
		false .
		false .
		nil .
		nil }.
	#(1 2 15) do: [:n |
		(ignored includes: n)
			ifTrue: [self ignore: n]
			ifFalse: [n == 2 ifTrue: [self catch: n] ifFalse: [self endAt: n]]].
	mask == 0 ifFalse: [
		"SIGCHLD, SIGCONT, SIGURG and SIGWINCH do not end a program.  SIGKILL cannot
		be blocked, nor what stops one be held here."
		1 to: 64 do: [:n |
			((mask bitAt: n) == 0 or: [#(1 2 9 15 19 20 21 22) includes: n]) ifFalse: [
				(#(17 18 23 28) includes: n) ifTrue: [self catch: n] ifFalse: [self endAt: n]]].
		self ___call___: #mask with: { mask }].
	^ true

]

{ #category : 'Grail-Private' }
PyProcessSignals class >> ___state___ [
	"nil unless ___start___ was sent in this session; else
		1  the library's flags: the first byte says whether a signal has arrived
		   and is not blocked, and byte 65 tells the library that a break got
		   through (1), or that it came at a bad moment (2).  Byte 66 counts
		   the changes of process that look for a signal, and byte 67 says that
		   the main thread is in a wait that does.  Byte 68 + n says
		   whether the main thread has signal n blocked
		2  the call that takes one
		3  the other calls, by name
		4  the numbers of the signals that end the program
		5  the ones that the caller left ignored
		6  whether the program has used _signal
		7  whether no handler may run now: the main thread is in a wait that looks
		   for signals itself, or the program has ended (___holdBack___:, ___finish___)
		8  what a handler raised and no Python code has seen (___deliver___:), or nil
		9  since when ___mayRaise___ has said no, in nanoseconds, or nil"

	^ SessionTemps current at: #'GrailProcessSignals' otherwise: nil

]

{ #category : 'Grail-Delivery' }
PyProcessSignals class >> ___swallowed___ [
	"What the last handler raised, when it is to go up again, or nil: see
	___deliver___:.  Its traceback is to be of where it is raised next.

	Asked 20 ms after it ended, and again while it is still on its way: a finally
	ends one and raises it again after its statements, and an except clause may
	just be starting."

	| state raised |
	state := self ___state___.
	raised := state at: 8.
	raised == nil ifTrue: [^ nil].
	(raised ___isCaught___ not and: [self ___isOnStack___: raised]) ifTrue: [
		self ___call___: #again with: #().
		^ nil].
	state at: 8 put: nil.
	raised ___isGone___ ifTrue: [^ nil].
	raised _gsStack: nil.
	^ raised

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___switches___ [
	"Sent before a generator's process is given control: look for a signal, and
	have the library know that it need not ask now.  The VM can lose a break that
	is asked for as it goes from one process to another, and all later ones with
	it (until_it_stays() in grail_signal.c)."

	| state flags |
	state := self ___state___.
	state == nil ifTrue: [^ self].
	flags := state at: 1.
	flags uint8At: 66 put: ((flags uint8At: 66) + 1 bitAnd: 255).
	(flags uint8At: 0) == 0 ifFalse: [self ___arrived___]

]

{ #category : 'Grail-Starting' }
PyProcessSignals class >> ___taken___ [
	"./grail has caught what came out of the program."

	self isActive ifTrue: [self ___state___ at: 8 put: nil]

]

{ #category : 'Grail-Handlers' }
PyProcessSignals class >> ___used___ [
	"_signal has a handler or a wakeup descriptor of the program's."

	self isActive ifTrue: [self ___state___ at: 6 put: true]

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___waitAsSystem___: aBlock [
	"aBlock waits for the child that os.system() has started.  Ctrl-C is the
	child's meanwhile, as with system(3)."

	self isActive ifFalse: [^ aBlock value].
	self ___call___: #leaveToChild with: #(1).
	^ aBlock ensure: [self ___call___: #leaveToChild with: #(0)]

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___waitOn___: aSemaphore [
	"Wait for aSemaphore with no handler run, for a caller that has to have it."

	| state |
	self ___waitsInSlices___ ifFalse: [^ aSemaphore wait].
	state := self ___state___.
	state at: 7 put: true.
	aSemaphore wait.
	state at: 7 put: false

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___waitOn___: aSemaphore ms: ms [
	"Wait for aSemaphore, at most ms milliseconds or, for nil, as long as it
	takes: ___slices___:do:.  Answers whether it was signalled for the caller."

	self ___waitsInSlices___ ifFalse: [
		ms == nil ifFalse: [^ aSemaphore waitForMilliseconds: ms].
		aSemaphore wait.
		^ true].
	^ self ___slices___: ms do: [:left | aSemaphore waitForMilliseconds: left]

]

{ #category : 'Grail-Waiting' }
PyProcessSignals class >> ___waitsInSlices___ [

	^ self isActive and: [_thread ___onMainThread___]

]

{ #category : 'Grail-Handlers' }
PyProcessSignals class >> blocked [
	"The numbers of the signals that the main thread has blocked."

	| flags |
	self isActive ifFalse: [^ #()].
	flags := self ___state___ at: 1.
	^ (1 to: 64) select: [:n | (flags uint8At: 68 + n) ~~ 0]

]

{ #category : 'Grail-Handlers' }
PyProcessSignals class >> call: aName with: arguments [
	"What _signal asks of the library by name.  For #blocked, those numbers.
	For #timer, { which. times } or
	{ which }: a CPython itimer's seconds, microseconds, and those of its interval,
	as they were, or an errno."

	| times errno |
	aName == #blocked ifTrue: [^ self blocked].
	aName == #timer ifFalse: [^ self ___call___: aName with: arguments].
	times := CByteArray gcMalloc: 32.
	arguments size > 1 ifTrue: [
		1 to: 4 do: [:i | times int64At: i - 1 * 8 put: (arguments at: i + 1)]].
	errno := self ___call___: #itimer
		with: { arguments at: 1 . arguments size > 1 ifTrue: [1] ifFalse: [0] . times }.
	errno == 0 ifFalse: [^ errno].
	^ (0 to: 24 by: 8) collect: [:at | times int64At: at]

]

{ #category : 'Grail-Handlers' }
PyProcessSignals class >> catch: n [
	"Signal n is for ___arrived___."

	(self ___state___ at: 4) remove: n otherwise: nil.
	self ___call___: #catch with: { n . 0 }

]

{ #category : 'Grail-Handlers' }
PyProcessSignals class >> endAt: n [
	"Signal n ends the program."

	(self ___state___ at: 4) add: n.
	self ___call___: #catch with: { n . 1 }

]

{ #category : 'Grail-Delivery' }
PyProcessSignals class >> endProgramBy: n [
	"End the program as signal n's default action does: at once, with no
	finally, no atexit callback and nothing flushed.  The session ends in good
	order, and then the process by the signal itself, so that whoever waits for
	it reads that.  The status stands for it if the signal does not."

	self ___call___: #endBy with: { n }.
	ExitClientError signal: 'signal ' , n printString status: 128 + n

]

{ #category : 'Grail-Handlers' }
PyProcessSignals class >> ignore: n [

	(self ___state___ at: 4) remove: n otherwise: nil.
	self ___call___: #ignore with: { n }

]

{ #category : 'Grail-Testing' }
PyProcessSignals class >> isActive [
	"Whether the process's signals are the program's."

	^ self ___state___ ~~ nil

]

{ #category : 'Grail-Testing' }
PyProcessSignals class >> isIgnoredAtStart: n [
	"Whether the caller left signal n ignored."

	| state |
	state := self ___state___.
	^ state ~~ nil and: [(state at: 5) includes: n]

]

{ #category : 'Grail-Configuration' }
PyProcessSignals class >> libraryPath: aString [
	"Where install.sh built src/c/signal, or nil."

	libraryPath := aString

]

{ #category : 'Grail-Handlers' }
PyProcessSignals class >> restore: n [
	"Signal n is the gem's again."

	(self ___state___ at: 4) remove: n otherwise: nil.
	self ___call___: #restore with: { n }

]
