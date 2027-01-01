Extension { #name : '_thread' }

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

{ #category : 'Grail-Threading' }
_thread >> _start_new_thread: positional kw: kwargs [
	"Varargs ``start_new_thread(function, args[, kwargs])``."

	^ _thread @env0:_spawnProcess: (positional @env0:at: 1) args: (positional @env0:at: 2)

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
	self @env0:at: #TIMEOUT_MAX put: 9223372036.0

]

{ #category : 'Grail-Threading' }
_thread >> start_new_thread: function _: args [
	"``start_new_thread(function, args)`` — see ``_spawnProcess:args:``."

	^ _thread @env0:_spawnProcess: function args: args

]
