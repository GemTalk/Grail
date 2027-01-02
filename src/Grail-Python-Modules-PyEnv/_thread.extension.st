Extension { #name : '_thread' }

{ #category : 'Grail-Built-in Functions' }
_thread >> ___endProgramBy___: signum [
	"_signal's way to signum's default action: see PyProcessSignals class >>
	endProgramBy:.  None where the process is not the program's."

	PyProcessSignals @env0:isActive ifTrue: [
		PyProcessSignals @env0:endProgramBy: signum].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_thread >> ___isIgnoredAtStart___: signum [
	"Whether the program was started with signum ignored (PyProcessSignals)."

	^ PyProcessSignals @env0:isIgnoredAtStart: signum

]

{ #category : 'Grail-Threading' }
_thread >> ___localDictIsReadOnly___: aLocal [
	"CPython's refusal of a store to, or a delete of, a local's __dict__."

	^ AttributeError ___signal___: '''' @env0:, aLocal @env0:___pyDnuTypeName___ @env0:asString
		@env0:, ''' object attribute ''__dict__'' is read-only'

]

{ #category : 'Grail-Threading' }
_thread >> ___localTypeTakes___: aSym of: aLocal [
	"Does the type take aSym ahead of the local's dict: a data descriptor, or a
	name a subclass declares in __slots__?  A slot is the object's, not the
	thread's, so every thread shares it, as CPython documents."

	| cls |
	cls := aLocal @env0:class.
	^ (cls ___grailDataDescriptorNamed___: aSym)
		or: [cls ___grailDeclaredSlotNamed___: aSym]

]

{ #category : 'Grail-Built-in Functions' }
_thread >> ___postSignal___: signum [
	"_signal's way to the main thread: see the class method."

	_thread @env0:___postSignal___: signum.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_thread >> ___processSignals___: aName _: arguments [
	"What _signal asks of the process's signals, by the name of a call that
	PyProcessSignals knows, with a tuple of integers: an integer, or a tuple of
	them.  None where the signals are not the program's."

	| answer |
	PyProcessSignals @env0:isActive ifFalse: [^ None].
	(aName @env0:= 'deliver') ifTrue: [
		self @env0:class @env0:___runPendingSignals___.
		^ None].
	answer := PyProcessSignals @env0:call: aName @env0:asSymbol
		with: (Array @env0:withAll: arguments).
	^ (answer @env0:isKindOf: Integer)
		ifTrue: [answer]
		ifFalse: [tuple @env0:withAll: answer]

]

{ #category : 'Grail-Built-in Functions' }
_thread >> ___setSignal___: signum _: what [
	"_signal's way to the process's signals: 'catch', 'ignore', 'end' or
	'restore' signum, or 'note' that there is a wakeup descriptor
	(PyProcessSignals).  Nothing where they are not the program's."

	PyProcessSignals @env0:isActive ifFalse: [^ None].
	PyProcessSignals @env0:___used___.
	(what @env0:= 'catch') ifTrue: [PyProcessSignals @env0:catch: signum].
	(what @env0:= 'ignore') ifTrue: [PyProcessSignals @env0:ignore: signum].
	(what @env0:= 'end') ifTrue: [PyProcessSignals @env0:endAt: signum].
	(what @env0:= 'restore') ifTrue: [PyProcessSignals @env0:restore: signum].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_thread >> ___structSiginfo___ [
	"The type of what signal.sigwaitinfo() answers."

	^ PyStructSiginfo

]

{ #category : 'Grail-Built-in Functions' }
_thread >> ___takePendingSignal___ [
	"A signal number, or None: see the class method."

	^ (_thread @env0:___takePendingSignal___) ifNil: [None]

]

{ #category : 'Grail-Threading' }
_thread >> _at_thread_end: callback [
	"Grail-only, for threading: call callback as the calling thread ends,
	before a join() of it returns.  Nothing for the main thread."

	(_thread @env0:___contextProcess___)
		@env0:ifNotNil: [:p | p @env0:environmentAt: #'GrailPyThreadEnd' put: callback].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_thread >> _count [
	"How many threads that _thread started are running: not the main one."

	^ _thread @env0:___liveThreads___ @env0:size

]

{ #category : 'Grail-Built-in Functions' }
_thread >> _get_context [
	"Grail-only, for contextvars: the calling thread's current Context, or
	None before it has one.

	PER THREAD, as CPython's.  It was one session-wide slot, which every
	green thread shared: a worker that ran while a task was inside
	Context.run saw that task's context as its own (and wrote into it), and a
	new thread started inside its creator's context where CPython starts it in
	an empty one.  A thread started by start_new_thread keeps its context on
	its own GsProcess (environmentAt:), so it dies with the thread.  The MAIN
	thread keeps it in SessionTemps: it is not one process -- a later GCI call
	can run on a fresh one -- and its context must last the session.  Neither
	is committed.  Resolved through ___pythonThreadOf___: like get_ident, so a
	generator body shares its resumer's context."

	| p |
	p := _thread @env0:___contextProcess___.
	p == nil ifTrue: [
		^ SessionTemps @env0:current @env0:at: #'GrailPyMainContext' otherwise: None].
	^ p @env0:environmentAt: #'GrailPyContext' ifAbsent: [None]

]

{ #category : 'Grail-Built-in Functions' }
_thread >> _get_main_thread_ident [
	"CPython's internal ``_get_main_thread_ident()'': the identifier of the
	main thread, which threading's main thread reports as its ident (_thread
	class >> ___mainThreadIdent___).  None only on a thread that start_new_thread
	started in a session whose main thread has not asked, which cannot
	happen."

	| ident |
	ident := _thread @env0:___mainThreadIdent___.
	^ ident == nil ifTrue: [None] ifFalse: [ident]

]

{ #category : 'Grail-Built-in Functions' }
_thread >> _is_main_interpreter [
	"A Grail session has no other."

	^ true

]

{ #category : 'Grail-Accessors' }
_thread >> _local [
	"``_thread._local'': threading.local.  The class statement is threading's
	(see the note there), so this imports it."

	^ ((importlib @env0:___instance___) @env1:import_module: 'threading')
		@env1:___pyAttrLoad___: #'local'

]

{ #category : 'Grail-Threading' }
_thread >> _local_delattr: aLocal _: name [
	"threading.local's __delattr__: ``del local.name''.  See
	_local_getattribute:_:."

	| dict |
	((Python @env0:at: #builtins) @env1:instance) ___requireAttrName___: name.
	(name @env0:asString @env0:= '__dict__')
		ifTrue: [^ self ___localDictIsReadOnly___: aLocal].
	dict := self _local_dict: aLocal.
	(self ___localTypeTakes___: name @env0:asString @env0:asSymbol of: aLocal)
		ifTrue: [^ aLocal @env0:with: name
			performMethod: (object @env0:compiledMethodAt: #'__delattr__:' environmentId: 1)].
	(dict @env0:includesKey: name) ifFalse: [
		^ AttributeError ___signal___: '''' @env0:, aLocal @env0:___pyDnuTypeName___ @env0:asString
			@env0:, ''' object has no attribute ''' @env0:, name @env0:asString @env0:, ''''].
	dict __delitem__: name.
	^ None

]

{ #category : 'Grail-Threading' }
_thread >> _local_dict: aLocal [
	"The calling thread's own __dict__ of a threading.local.  The first time a
	thread uses the local, its class's __init__ is run again for that thread,
	with the arguments the local was made with, as CPython's
	_ldict (Modules/_threadmodule.c) does; the thread that made it has a dict
	already (_local_new:_:_:)."

	^ PyThreadLocalValues @env0:dictOf: aLocal ifNewDo: [
		| args |
		args := aLocal @env0:dynamicInstVarAt: #'_local__args'.
		args == nil ifFalse: [
			(aLocal @env0:class ___pyAttrLoad___: #'__init__')
				@env1:value: { aLocal } @env0:, (args @env0:at: 1) @env0:asArray
				value: (args @env0:at: 2)]]

]

{ #category : 'Grail-Threading' }
_thread >> _local_getattribute: aLocal _: name [
	"threading.local's __getattribute__: object's, with the calling thread's
	dict in the place of the instance's.  A data descriptor of the type comes
	first, then the dict, then whatever else the type has."

	| dict value sym |
	((Python @env0:at: #builtins) @env1:instance) ___requireAttrName___: name.
	dict := self _local_dict: aLocal.
	sym := name @env0:asString @env0:asSymbol.
	sym == #'__dict__' ifTrue: [^ dict].
	value := dict @env0:at: name otherwise: nil.
	(value == nil or: [self ___localTypeTakes___: sym of: aLocal])
		ifFalse: [^ value].
	^ aLocal @env0:with: name
		performMethod: (object @env0:compiledMethodAt: #'__getattribute__:' environmentId: 1)

]

{ #category : 'Grail-Threading' }
_thread >> _local_new: aLocal _: args _: kwargs [
	"threading.local's __new__ has made aLocal: give the calling thread its
	dict, empty, so that the call that is making the local is the one that runs
	__init__ here, and keep the arguments for the other threads (_local_dict:).
	None for args says that the class has no __init__ to run."

	PyThreadLocalValues @env0:dictOf: aLocal ifNewDo: [].
	args == None ifFalse: [
		aLocal @env0:dynamicInstVarAt: #'_local__args' put: { args. kwargs }].
	^ aLocal

]

{ #category : 'Grail-Threading' }
_thread >> _local_reads_directly: aClass [
	"Grail-only, for threading: give its class ``local'' an attribute read that
	looks in the calling thread's dict before it calls __getattribute__.

	A class that defines __getattribute__ has a ___pyAttrLoad___: that calls it
	(object >> ___grailBeginClassBuild___), and for threading.local that call
	was half the cost of a read.  Only ``local'' and the subclasses that inherit
	its __getattribute__ read this way: one with its own gets a
	___pyAttrLoad___: of its own with it."

	aClass ___compileMethod: '___pyAttrLoad___: aSym
	"Installed by _thread >> _local_reads_directly:."
	| value |
	value := PyThreadLocalValues @env0:valueOf: aSym in: self.
	value == nil ifFalse: [^ value].
	^ self ___pyAttrLoadViaHook___: aSym' category: 'Grail-Attribute Access'.
	^ None

]

{ #category : 'Grail-Threading' }
_thread >> _local_setattr: aLocal _: name _: value [
	"threading.local's __setattr__: ``local.name = value''.  See
	_local_getattribute:_:."

	| dict |
	((Python @env0:at: #builtins) @env1:instance) ___requireAttrName___: name.
	(name @env0:asString @env0:= '__dict__')
		ifTrue: [^ self ___localDictIsReadOnly___: aLocal].
	dict := self _local_dict: aLocal.
	(self ___localTypeTakes___: name @env0:asString @env0:asSymbol of: aLocal)
		ifTrue: [^ aLocal @env0:with: name with: value
			performMethod: (object @env0:compiledMethodAt: #'__setattr__:_:' environmentId: 1)].
	dict __setitem__: name _: value.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_thread >> _main_thread_handle [
	"Grail-only, for threading: the session's handle for its main thread."

	^ PyThreadHandle @env0:mainThreadHandle

]

{ #category : 'Grail-Threading' }
_thread >> _make_thread_handle: ident [
	"A handle for a thread that something else started, the main thread's
	being the session's one."

	(ident @env0:isKindOf: Integer) ifFalse: [
		^ TypeError ___signal___: 'ident must be an integer'].
	^ ident @env0:= (_thread @env0:___mainThreadIdent___)
		ifTrue: [PyThreadHandle @env0:mainThreadHandle]
		ifFalse: [PyThreadHandle @env0:forIdent: ident]

]

{ #category : 'Grail-Threading' }
_thread >> _release_to_wait: aLock [
	"Grail-only, for threading's Condition.wait(): release aLock, a lock, and do
	no more.  lock.release() also switches threads and runs the handler of a
	signal another thread has raised, which wait() is not ready for: what the
	handler raised left ``with condition:'' to release the lock a second time.
	The wait that follows at once does both."

	aLock @env0:_sem @env0:isLocked ifFalse: [
		^ RuntimeError ___signal___: 'release unlocked lock'].
	PyThreadLock @env0:___letGo___: aLock.
	aLock @env0:_sem @env0:signal.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_thread >> _set_context: aContext [
	"Grail-only: make aContext the calling thread's current Context.  See
	_get_context."

	| p |
	p := _thread @env0:___contextProcess___.
	p == nil
		ifTrue: [SessionTemps @env0:current @env0:at: #'GrailPyMainContext' put: aContext]
		ifFalse: [p @env0:environmentAt: #'GrailPyContext' put: aContext].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_thread >> _shutdown [
	"Wait for every thread start_joinable_thread() started that is not a
	daemon, those that such a thread starts meanwhile included."

	| me waiting |
	me := (importlib @env0:___pythonThreadOf___: GsProcess @env0:current) @env0:asOop.
	[waiting := PyThreadHandle @env0:_running
		@env0:detect: [:h | (h @env0:_isDaemon or: [h @env0:_ident @env0:= me]) @env0:not]
		ifNone: [nil].
	waiting == nil] @env0:whileFalse: [waiting @env0:_waitSeconds: nil].
	^ None

]

{ #category : 'Grail-Threading' }
_thread >> _start_joinable_thread: positional kw: kwargs [
	"``start_joinable_thread(function, handle=None, daemon=True)'': start a
	thread that a handle can join, and answer the handle."

	| n values function handle daemon |
	values := { nil. None. true }.
	n := positional @env0:size.
	n @env0:+ (kwargs == nil ifTrue: [0] ifFalse: [kwargs @env0:size]) @env0:> 3 ifTrue: [
		^ TypeError ___signal___: 'start_joinable_thread() takes at most 3 arguments ('
			@env0:, (n @env0:+ (kwargs == nil ifTrue: [0] ifFalse: [kwargs @env0:size])) @env0:printString
			@env0:, ' given)'].
	1 @env0:to: n do: [:i | values @env0:at: i put: (positional @env0:at: i)].
	kwargs == nil ifFalse: [
		kwargs @env0:keysAndValuesDo: [:k :v | | i |
			i := #( 'function' 'handle' 'daemon' ) @env0:indexOf: k @env0:asString.
			i @env0:= 0 ifTrue: [
				^ TypeError ___signal___: 'start_joinable_thread() got an unexpected keyword argument '''
					@env0:, k @env0:asString @env0:, ''''].
			i @env0:<= n ifTrue: [
				^ TypeError ___signal___: 'argument for start_joinable_thread() given by name ('''
					@env0:, k @env0:asString @env0:, ''') and position (' @env0:, i @env0:printString @env0:, ')'].
			values @env0:at: i put: v]].
	function := values @env0:at: 1.
	function == nil ifTrue: [
		^ TypeError ___signal___: 'start_joinable_thread() missing required argument ''function'' (pos 1)'].
	((Python @env0:at: #builtins) @env1:instance @env1:callable: function) ifFalse: [
		^ TypeError ___signal___: 'thread function must be callable'].
	handle := values @env0:at: 2.
	handle == None
		ifTrue: [handle := PyThreadHandle @env0:create]
		ifFalse: [
			(handle @env0:isKindOf: PyThreadHandle) ifFalse: [
				^ TypeError ___signal___: '''handle'' must be a _ThreadHandle']].
	handle @env0:_isNew ifFalse: [
		^ RuntimeError ___signal___: 'thread already started'].
	daemon := (values @env0:at: 3) ___isTruthy___.
	handle @env0:_started: daemon.
	_thread @env0:_spawnProcess: function args: #() kwargs: nil handle: handle.
	^ handle

]

{ #category : 'Grail-Threading' }
_thread >> _start_new_thread: positional kw: kwargs [
	"``start_new_thread(function, args[, kwargs])``, with CPython's checks
	(Modules/_threadmodule.c, thread_PyThread_start_new_thread)."

	| n function args named |
	(kwargs ~~ nil and: [kwargs @env0:notEmpty]) ifTrue: [
		^ TypeError ___signal___: 'start_new_thread() takes no keyword arguments'].
	n := positional @env0:size.
	n @env0:< 2 ifTrue: [
		^ TypeError ___signal___: 'start_new_thread expected at least 2 arguments, got ' @env0:, n @env0:printString].
	n @env0:> 3 ifTrue: [
		^ TypeError ___signal___: 'start_new_thread expected at most 3 arguments, got ' @env0:, n @env0:printString].
	function := positional @env0:at: 1.
	args := positional @env0:at: 2.
	((Python @env0:at: #builtins) @env1:instance @env1:callable: function) ifFalse: [
		^ TypeError ___signal___: 'first arg must be callable'].
	(args @env0:isKindOf: tuple) ifFalse: [
		^ TypeError ___signal___: '2nd arg must be a tuple'].
	n @env0:= 3 ifTrue: [
		named := positional @env0:at: 3.
		(named @env0:isKindOf: dict) ifFalse: [
			^ TypeError ___signal___: 'optional 3rd arg must be a dictionary']].
	^ _thread @env0:_spawnProcess: function args: args kwargs: named handle: nil

]

{ #category : 'Grail-Threading' }
_thread >> _unlist_thread [
	"Take the calling thread out of the live threads (_thread class >>
	___liveThreads___), which sys._current_exceptions and sys._current_frames
	list.  threading's Thread._bootstrap calls it as the thread ends, BEFORE it
	releases _done: CPython deletes a thread's state before join() can return,
	so a joined thread is never listed.  Released first, _done could hand the
	processor to the joining thread once the slice was spent (PyThreadLock >>
	release), and its join() returned with this thread still listed (CI run
	52182003836).  The process's own removal as it ends (_thread class >>
	_spawnProcess:args:) stays, for a thread start_new_thread started without
	threading."

	_thread @env0:___liveThreads___ @env0:remove: GsProcess @env0:current ifAbsent: [nil].
	"What the thread stored in a threading.local goes with it, before join()
	returns, as CPython clears a thread's state."
	PyThreadLocalValues @env0:forgetThread: GsProcess @env0:current.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_thread >> allocate_lock [
	"A fresh unlocked mutex (``_thread.allocate_lock()``)."

	^ PyThreadLock @env0:create

]

{ #category : 'Grail-Built-in Functions' }
_thread >> daemon_threads_allowed [
	^ true

]

{ #category : 'Grail-Built-in Functions' }
_thread >> exit [
	"``_thread.exit()'' is ``raise SystemExit''.  A thread that does not catch it
	ends quietly, because _thread class >> _spawnProcess:args: drops a
	SystemExit, as CPython's thread_run does.  test_socket's client threads end
	with it."

	^ SystemExit ___signalNew___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
_thread >> exit_thread [
	"CPython's obsolete synonym for ``exit''."

	^ SystemExit ___signalNew___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
_thread >> get_ident [
	"Identifier of the calling THREAD.  A generator or coroutine body runs on a
	GsProcess of its own, but in Python it runs on the thread that resumed it,
	so the answer is that thread's process (importlib class >>
	___pythonThreadOf___:), as CPython's get_ident() inside a generator is its
	consumer's.  Answering the body's own process gave every generator a thread
	identity of its own: a lock owned in a coroutine read as owned elsewhere,
	and a per-thread table keyed on it -- contextvars' current context -- split
	one thread's state across its generators."

	^ (importlib @env0:___pythonThreadOf___: GsProcess @env0:current) @env0:asOop

]

{ #category : 'Grail-Built-in Functions' }
_thread >> get_native_id [
	"An integer that identifies the thread system-wide while it lives, as
	CPython documents it: see _thread class >> ___getNativeId___."

	^ _thread @env0:___getNativeId___

]

{ #category : 'Grail-Initialization' }
_thread >> initialize [
	"``RLock'' is a CLASS, so it has to be the SymbolDictionary entry
	rather than a module method -- a method of that name would shadow the
	entry, and a method can neither be subclassed nor construct through
	``RLock()''.  ``from _thread import RLock'' is how CPython's functools
	gets it.

	TIMEOUT_MAX is CPython's: the largest whole number of seconds its time
	type holds, 9223372036.0 on a 64-bit build (Modules/_threadmodule.c,
	thread_module_exec).  test.lock_tests imports it.

	LockType and lock are the lock's class, as in CPython, where threading
	binds ``Lock = _thread.LockType'' (#3390)."

	self @env0:at: #RLock put: PyThreadRLock.
	self @env0:at: #LockType put: PyThreadLock.
	self @env0:at: #lock put: PyThreadLock.
	self @env0:at: #'_ThreadHandle' put: PyThreadHandle.
	self @env0:at: #error put: RuntimeError.
	self @env0:at: #TIMEOUT_MAX put: 9223372036.0

]

{ #category : 'Grail-Built-in Functions' }
_thread >> interrupt_main [
	"SIGINT, as CPython's default."

	^ self interrupt_main: 2

]

{ #category : 'Grail-Threading' }
_thread >> interrupt_main: signum [
	"Simulate the arrival of a signal in the main thread: see _signal's
	_interrupt_main."

	^ ((importlib @env0:___instance___) @env1:import_module: '_signal')
		@env1:_interrupt_main: signum

]

{ #category : 'Grail-Built-in Functions' }
_thread >> stack_size [
	"The size asked for with stack_size(size), 0 for the default."

	^ SessionTemps @env0:current @env0:at: #'GrailPyThreadStackSize' otherwise: 0

]

{ #category : 'Grail-Threading' }
_thread >> stack_size: size [
	"Remember size and answer the one before.  It changes nothing else: a
	GsProcess's stack grows as it is used, to a limit the gem's configuration
	sets for every process."

	| old |
	size @env0:< 0 ifTrue: [
		^ ValueError ___signal___: 'size must be 0 or a positive value'].
	(size @env0:> 0 and: [size @env0:< 32768]) ifTrue: [
		^ ValueError ___signal___: 'size not valid: ' @env0:, size @env0:printString @env0:, ' bytes'].
	old := self stack_size.
	SessionTemps @env0:current @env0:at: #'GrailPyThreadStackSize' put: size.
	^ old

]

{ #category : 'Grail-Threading' }
_thread >> start_new_thread: function _: args [
	"``start_new_thread(function, args)'' -- see _start_new_thread:kw:."

	^ self _start_new_thread: { function. args } kw: nil

]
