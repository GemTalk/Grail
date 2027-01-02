Extension { #name : 'PyProcessSpawner' }

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___attributes___: options into: buffer [
	"Set the posix_spawnattr_t in buffer from options: setpgroup, resetids,
	setsid, setsigmask, setsigdef and scheduler, in that order.  A nil one was
	not given.

	The mask and the defaults are set in any case.  A child starts with its
	parent's mask and with the signals its parent ignores, and the gem blocks
	SIGTERM, SIGHUP, SIGQUIT and SIGUSR1 and ignores SIGINT and SIGIO for itself:
	a child could not be terminated or interrupted.  In CPython, whose own
	mask is empty, it can.  The program's mask is signal.pthread_sigmask()'s
	(PyProcessSignals class >> blocked)."

	| flags defaults |
	flags := 0.
	((options @env0:at: 1) == None) ifFalse: [
		self ___call___: #'posix_spawnattr_setpgroup'
			with: { buffer. (os instance) ___asCInt: (options @env0:at: 1) }.
		flags := flags @env0:bitOr: 2].
	(options @env0:at: 2) ___isTruthy___ ifTrue: [flags := flags @env0:bitOr: 1].
	(options @env0:at: 3) ___isTruthy___ ifTrue: [
		flags := flags @env0:bitOr: (os ___isDarwin ifTrue: [16r400] ifFalse: [16r80])].
	self ___call___: #'posix_spawnattr_setsigmask'
		with: { buffer. self ___signals___: ((options @env0:at: 4) @env0:ifNil: [PyProcessSignals @env0:blocked]) }.
	defaults := self ___signals___: ((options @env0:at: 5) @env0:ifNil: [#()]).
	self ___gemsOwnSignals___ @env0:do: [:n |
		(self ___callouts___ @env0:at: #sigaddset) @env0:callWith: { defaults. n }].
	self ___call___: #'posix_spawnattr_setsigdefault' with: { buffer. defaults }.
	flags := flags @env0:bitOr: 12.
	flags := flags @env0:bitOr: (self ___scheduler___: (options @env0:at: 6) into: buffer).
	self ___call___: #'posix_spawnattr_setflags' with: { buffer. flags }

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___call___: aName with: anArray [
	"Call one of ___callouts___.  They answer an errno, and it is raised here."

	| error |
	error := (self ___callouts___ @env0:at: aName) @env0:callWith: anArray.
	error == 0 ifFalse: [(os instance) ___signalErrno: error].
	^ error

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___callouts___ [
	"The functions of <spawn.h>.  A CCallout wraps per-process C state, so the
	table lives in SessionTemps, as os's do."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_spawn_callouts'
		ifAbsentPut: [ | lib d |
			lib := CLibrary @env0:named: os ___libcName.
			d := SymbolKeyValueDictionary @env0:new.
			#(
				#('posix_spawn' #(#ptr #ptr #ptr #ptr #ptr #ptr))
				#('posix_spawnp' #(#ptr #ptr #ptr #ptr #ptr #ptr))
				#('posix_spawn_file_actions_init' #(#ptr))
				#('posix_spawn_file_actions_destroy' #(#ptr))
				#('posix_spawn_file_actions_addopen' #(#ptr #int32 #ptr #int32 #uint32))
				#('posix_spawn_file_actions_addclose' #(#ptr #int32))
				#('posix_spawn_file_actions_adddup2' #(#ptr #int32 #int32))
				#('posix_spawnattr_init' #(#ptr))
				#('posix_spawnattr_destroy' #(#ptr))
				#('posix_spawnattr_setflags' #(#ptr #int16))
				#('posix_spawnattr_setpgroup' #(#ptr #int32))
				#('posix_spawnattr_setsigmask' #(#ptr #ptr))
				#('posix_spawnattr_setsigdefault' #(#ptr #ptr))
				#('sigemptyset' #(#ptr))
				#('sigaddset' #(#ptr #int32))
				#('sigaction' #(#int32 #ptr #ptr))) @env0:do: [:each |
					d @env0:at: (each @env0:at: 1) @env0:asSymbol
						put: (CCallout @env0:library: lib name: (each @env0:at: 1)
							result: #'int32' args: (each @env0:at: 2))].
			"glibc's, and not Darwin's: the last since 2.34."
			os ___isDarwin ifFalse: [
				#(
					#('posix_spawnattr_setschedpolicy' #(#ptr #int32))
					#('posix_spawnattr_setschedparam' #(#ptr #ptr))) @env0:do: [:each |
						d @env0:at: (each @env0:at: 1) @env0:asSymbol
							put: (CCallout @env0:library: lib name: (each @env0:at: 1)
								result: #'int32' args: (each @env0:at: 2))].
				[d @env0:at: #'posix_spawn_file_actions_addclosefrom_np' put: (CCallout
					@env0:library: lib name: 'posix_spawn_file_actions_addclosefrom_np'
					result: #'int32' args: #(#ptr #int32))]
						@env0:on: Error do: [:ex | ex @env0:return: nil]].
			d]

]

{ #category : 'Grail-Children' }
PyProcessSpawner class >> ___children___ [
	"The children this session has started and nobody has waited for yet.  os.wait()
	and os.waitpid(-1) look here, since they must not take a child that is not
	Python's (os >> waitpid:_:)."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_child_processes'
		ifAbsentPut: [OrderedCollection @env0:new]

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___closeOnExec___: keep closing: closing [
	"Settle what a child about to start gets besides its standard streams: the
	descriptors in keep, and no other one above 2 when closing is true; otherwise
	the inheritable ones, and never the gem's own.  Answers {descriptor. flags}
	for each one changed, to put back once the child has started."

	| changed set |
	changed := OrderedCollection @env0:new.
	set := [:n :wanted | | flags |
		"One that is not open has no flags: the listing's own, by now."
		flags := (os instance) ___libc: #fcntl with: { n. 1. #'int32'. 0 } ifFail: [:errno | wanted].
		flags @env0:= wanted ifFalse: [
			changed @env0:add: { n. flags }.
			(os instance) ___libc: #fcntl with: { n. 2. #'int32'. wanted }]].
	closing
		ifFalse: [self ___keepFromChildren___]
		ifTrue: [
			((os instance) listdir: '/dev/fd') @env0:do: [:name | | n |
				n := Integer @env0:fromString: name.
				(n @env0:> 2 and: [(keep @env0:includes: n) @env0:not])
					ifTrue: [set @env0:value: n value: 1]]].
	keep @env0:do: [:n | set @env0:value: n value: 0].
	^ changed

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___cString___: anObject [
	"anObject as CPython's filesystem converter gives it to C: a str encoded as
	os.fsencode encodes it, bytes or a path, and no NUL in it."

	^ PyProcessEnvironment @env0:___envCString___: ((os instance) fsencode: anObject)

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___defaultAction___: aSignal [
	"Give aSignal its default action in this process, in place of the gem's own
	handler.  A struct sigaction of zeros says SIG_DFL, no mask and no flags."

	(self ___callouts___ @env0:at: #sigaction)
		@env0:callWith: { aSignal. CByteArray @env0:gcMalloc: 256. nil }

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___environment___: env for: aName [
	"The ``name=value'' strings of the mapping env, as C strings."

	| names values result |
	names := list __new__: ((env ___pyAttrLoad___: #keys) @env1:value: #() value: nil).
	values := list __new__: ((env ___pyAttrLoad___: #values) @env1:value: #() value: nil).
	result := OrderedCollection @env0:new.
	1 @env0:to: names @env0:size do: [:i | | name value |
		name := (os instance) fsencode: (names @env0:at: i).
		value := (os instance) fsencode: (values @env0:at: i).
		(name @env0:isEmpty or: [(name @env0:copyFrom: 2 to: name @env0:size) @env0:includes: 61]) ifTrue: [
			^ ValueError ___signal___: 'illegal environment variable name'].
		result @env0:add: (PyProcessEnvironment @env0:___envCString___:
			((name @env0:, #[61]) @env0:, value))].
	^ result

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___fileActions___: actions into: buffer keeping: strings [
	"Add each of actions, a sequence of tuples that begin with one of
	os.POSIX_SPAWN_OPEN, CLOSE, DUP2 and CLOSEFROM, to the
	posix_spawn_file_actions_t in buffer.  strings keeps the paths until the
	call: old versions of glibc do not copy them."

	([list __new__: actions] @env0:on: TypeError do: [:ex |
		TypeError ___signal___: 'file_actions must be a sequence or None'])
			@env0:do: [:action | | tag |
		((action isKindOf: tuple) and: [action @env0:notEmpty]) ifFalse: [
			TypeError ___signal___: 'Each file_actions element must be a non-empty tuple'].
		tag := action @env0:at: 1.
		(tag @env0:isKindOf: Integer) ifFalse: [tag := tag ___asIndex___].
		tag @env0:= 0 ifTrue: [ | path |
			self ___size___: action is: 5 for: 'A open'.
			path := self ___cString___: (action @env0:at: 3).
			strings @env0:add: path.
			self ___call___: #'posix_spawn_file_actions_addopen' with: {
				buffer. self ___int___: (action @env0:at: 2). path.
				self ___int___: (action @env0:at: 4).
				(action @env0:at: 5) ___asIndex___ @env0:bitAnd: 16rFFFFFFFF }]
		ifFalse: [tag @env0:= 1 ifTrue: [
			self ___size___: action is: 2 for: 'A close'.
			self ___call___: #'posix_spawn_file_actions_addclose' with: {
				buffer. self ___int___: (action @env0:at: 2) }]
		ifFalse: [tag @env0:= 2 ifTrue: [
			self ___size___: action is: 3 for: 'A dup2'.
			self ___call___: #'posix_spawn_file_actions_adddup2' with: {
				buffer. self ___int___: (action @env0:at: 2). self ___int___: (action @env0:at: 3) }]
		ifFalse: [(tag @env0:= 3 and: [self ___callouts___
				@env0:includesKey: #'posix_spawn_file_actions_addclosefrom_np']) ifTrue: [
			self ___size___: action is: 2 for: 'A closefrom'.
			self ___call___: #'posix_spawn_file_actions_addclosefrom_np' with: {
				buffer. self ___int___: (action @env0:at: 2) }]
		ifFalse: [TypeError ___signal___: 'Unknown file_actions identifier']]]]]

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___gemsOwnSignals___ [
	"The signals a child is given their default action for: all but the ones the
	program ignores (___ignoredSignals___)."

	| last ignored |
	last := os ___isDarwin ifTrue: [31] ifFalse: [64].
	ignored := self ___ignoredSignals___.
	ignored @env0:add: 9; @env0:add: (os ___isDarwin ifTrue: [17] ifFalse: [19]).
	^ (1 @env0:to: last) @env0:reject: [:n | ignored @env0:includes: n]

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___ignore___: aSignal [
	"Make this process ignore aSignal, in place of the gem's own handler.  A struct
	sigaction begins with the handler, and SIG_IGN is 1."

	| ignore |
	ignore := CByteArray @env0:gcMalloc: 256.
	ignore @env0:int64At: 0 put: 1.
	(self ___callouts___ @env0:at: #sigaction) @env0:callWith: { aSignal. ignore. nil }

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___ignoredSignals___ [
	"The signals this program ignores, and so its children when they start: those
	signal.signal was told to, and SIGPIPE and SIGXFSZ, which CPython ignores
	itself."

	| ignored |
	ignored := IdentitySet @env0:withAll: #(13 25).
	((gemstone instance) sessionDict: '_signal._handlers') @env0:keysAndValuesDo: [:n :handler |
		((handler @env0:isKindOf: Integer) and: [handler @env0:= 1])
			ifTrue: [ignored @env0:add: n ___asIndex___]].
	^ ignored

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___int___: anObject [
	"anObject as a C int, with the words of CPython's PyArg_ParseTuple for one
	that does not fit."

	| integer |
	integer := anObject ___asIndex___.
	integer @env0:> 2147483647 ifTrue: [
		^ OverflowError ___signal___: 'signed integer is greater than maximum'].
	integer @env0:< -2147483648 ifTrue: [
		^ OverflowError ___signal___: 'signed integer is less than minimum'].
	^ integer

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___keepFromChildren___ [
	"Mark the gem's own descriptors to be closed when a program starts, so that a
	child does not hold the session's connection to the database open.  CPython
	makes every descriptor so (PEP 446), and the gem does not.  The ones os
	opened are marked already, or are inheritable because Python said so, as is
	any that os.set_inheritable has made so."

	| ours |
	ours := os ___inheritableFds___ @env0:select: [:each |
		((os instance) ___fd: each ifNone: [nil]) @env0:notNil].
	((os instance) listdir: '/dev/fd') @env0:do: [:name | | n |
		n := Integer @env0:fromString: name.
		(n @env0:> 2 and: [((os ___openFds @env0:includes: n) or: [ours @env0:includes: n]) not])
			ifTrue: [
				"The listing's own descriptor is among them, and closed by now."
				(os instance) ___libc: #fcntl with: { n. 2. #'int32'. 1 } ifFail: [:errno | nil]]]

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___pointers___: strings [
	"A C array of pointers to some C strings, with a null one at the end.  The
	caller keeps the strings: the array does not."

	| array |
	array := CByteArray @env0:gcMalloc: (strings @env0:size @env0:+ 1) @env0:* 8.
	1 @env0:to: strings @env0:size do: [:i |
		array @env0:uint64At: (i @env0:- 1) @env0:* 8
			put: (strings @env0:at: i) @env0:memoryAddress].
	array @env0:uint64At: strings @env0:size @env0:* 8 put: 0.
	^ array

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___scheduler___: scheduler into: buffer [
	"Put scheduler, a tuple of a policy or None and an os.sched_param, into the
	posix_spawnattr_t in buffer, and answer the flags that use it.  Darwin has
	none, and CPython refuses the option there."

	| policy param |
	scheduler == None ifTrue: [^ 0].
	os ___isDarwin ifTrue: [
		^ NotImplementedError ___signal___: 'The scheduler option is not supported in this system.'].
	scheduler @env0:size @env0:= 2 ifFalse: [
		^ TypeError ___signal___: 'A scheduler tuple must have two elements'].
	policy := scheduler @env0:at: 1.
	param := (os instance) ___schedParam___: (scheduler @env0:at: 2).
	policy == None ifFalse: [
		self ___call___: #'posix_spawnattr_setschedpolicy'
			with: { buffer. (os instance) ___asCInt: policy }].
	self ___call___: #'posix_spawnattr_setschedparam' with: { buffer. param }.
	^ policy == None ifTrue: [16] ifFalse: [48]

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___signals___: anIterable [
	"The sigset_t of some signal numbers.  128 bytes is glibc's, and Darwin's is
	4.  A number the C library keeps for itself is left out with a warning."

	| set last |
	last := os ___isDarwin ifTrue: [31] ifFalse: [64].
	set := CByteArray @env0:gcMalloc: 128.
	(self ___callouts___ @env0:at: #sigemptyset) @env0:callWith: { set }.
	(list __new__: anIterable) @env0:do: [:each | | n |
		n := each ___asIndex___.
		"CPython reads each into a C long, and a longer one is -1."
		(n @env0:abs @env0:>= (1 @env0:bitShift: 63)) ifTrue: [n := -1].
		(n @env0:between: 1 and: last) ifFalse: [
			ValueError ___signal___: ((('signal number ' @env0:, n @env0:printString)
				@env0:, ' out of range [1; ') @env0:, last @env0:printString) @env0:, ']'].
		((self ___callouts___ @env0:at: #sigaddset) @env0:callWith: { set. n }) @env0:= 0
			ifFalse: [
				warnings instance
					___warn___: ('invalid signal number ' @env0:, n @env0:printString)
						@env0:, ', please use valid_signals()'
					category: RuntimeWarning
					stacklevel: 1]].
	^ set

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___size___: action is: count for: what [
	action @env0:size @env0:= count ifFalse: [
		TypeError ___signal___: ((what @env0:, ' file_action tuple must have ')
			@env0:, count @env0:printString) @env0:, ' elements']

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___spawn___: aName path: aPath argv: argv env: env actions: actions options: options scheduler: scheduler [
	"os.posix_spawn or os.posix_spawnp, whichever aName is: start the program
	and answer its process id.  The checks come in the order of CPython's
	py_posix_spawn (Modules/posixmodule.c)."

	| path strings arguments environment fileActions attributes pid error made |
	path := (os instance) ___pathBytes___: ((os instance)
		___fsPathChecked___: aPath for: aName arg: 'path').
	(path @env0:includes: 0) ifTrue: [
		^ ValueError ___signal___: aName @env0:, ': embedded null character in path'].
	path := CByteArray @env0:withAll: path nullTerminate: true.
	((argv isKindOf: list) or: [argv isKindOf: tuple]) ifFalse: [
		^ TypeError ___signal___: aName @env0:, ': argv must be a tuple or list'].
	argv @env0:isEmpty ifTrue: [
		^ ValueError ___signal___: aName @env0:, ': argv must not be empty'].
	(env == None or: [env ___grailIsPyMapping___ or: [env isKindOf: list]]) ifFalse: [
		^ TypeError ___signal___: aName @env0:, ': environment must be a mapping object or None'].
	(scheduler == None or: [scheduler isKindOf: tuple]) ifFalse: [
		^ TypeError ___signal___: aName @env0:, ': scheduler must be a tuple or None'].
	strings := OrderedCollection @env0:new.
	argv @env0:do: [:each | strings @env0:add: (self ___cString___: each)].
	"A C string of nothing but its NUL."
	(strings @env0:at: 1) @env0:size @env0:= 1 ifTrue: [
		^ ValueError ___signal___: aName @env0:, ': argv first element cannot be empty'].
	arguments := self ___pointers___: strings.
	environment := env == None
		ifTrue: [CPointer @env0:forAddress: PyProcessEnvironment @env0:___blockAddress___]
		ifFalse: [ | block |
			block := self ___environment___: env for: aName.
			strings @env0:addAll: block.
			self ___pointers___: block].
	made := OrderedCollection @env0:new.
	[
		"512 bytes hold either type of either system: glibc's are 80 and 336, and
		Darwin's are pointers."
		(actions == nil or: [actions == None]) ifFalse: [
			fileActions := CByteArray @env0:gcMalloc: 512.
			self ___call___: #'posix_spawn_file_actions_init' with: { fileActions }.
			made @env0:add: { #'posix_spawn_file_actions_destroy'. fileActions }.
			self ___fileActions___: actions into: fileActions keeping: strings].
		attributes := CByteArray @env0:gcMalloc: 512.
		self ___call___: #'posix_spawnattr_init' with: { attributes }.
		made @env0:add: { #'posix_spawnattr_destroy'. attributes }.
		self ___attributes___: options @env0:, { scheduler } into: attributes.
		self ___keepFromChildren___.
		pid := CByteArray @env0:gcMalloc: 4.
		error := self ___whileIgnoring___: [
			(self ___callouts___ @env0:at: aName @env0:asSymbol)
				@env0:callWith: { pid. path. fileActions. attributes. arguments. environment }]
	] @env0:ensure: [
		made @env0:do: [:each |
			(self ___callouts___ @env0:at: (each @env0:at: 1)) @env0:callWith: { each @env0:at: 2 }]].
	"strings is still wanted here, by the arrays that point into it."
	strings @env0:size.
	error @env0:= 0 ifFalse: [
		^ (os instance) ___signalErrno: error filename: aPath].
	pid := pid @env0:int32At: 0.
	self ___children___ @env0:add: (self @env0:forPid: pid).
	^ pid

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___start___: paths argv: argv env: env cwd: cwd umask: umask streams: streams keep: keep closing: closing options: options [
	"Start the first of paths that can be started, for _posixsubprocess.fork_exec
	and os.system, and answer {pid. nil. nil}, or {nil. errno. where}, where being
	noexec:chdir when it is cwd that cannot be used, and empty otherwise.

	paths, argv	C strings
	env		C strings, or nil for this process's own environment
	cwd		a C string, or nil
	umask	the child's, or -1
	streams	the descriptors for 0, 1 and 2 of the child, -1 for this process's
	keep		other descriptors it gets (___closeOnExec___:closing:)
	options	___attributes___:into:'s

	posix_spawn can set neither umask nor, in every C library, the directory.  A
	child starts with its parent's, so both are changed here for the call and put
	back.  No other Python thread runs in between."

	| theOs made copies marked here oldMask arguments environment attributes actions saved last started |
	theOs := os instance.
	arguments := self ___pointers___: argv.
	environment := env == nil
		ifTrue: [CPointer @env0:forAddress: PyProcessEnvironment @env0:___blockAddress___]
		ifFalse: [self ___pointers___: env].
	made := OrderedCollection @env0:new.
	copies := OrderedCollection @env0:new.
	marked := #().
	^ [
		actions := CByteArray @env0:gcMalloc: 512.
		self ___call___: #'posix_spawn_file_actions_init' with: { actions }.
		made @env0:add: { #'posix_spawn_file_actions_destroy'. actions }.
		self ___streams___: streams into: actions copies: copies.
		attributes := CByteArray @env0:gcMalloc: 512.
		self ___call___: #'posix_spawnattr_init' with: { attributes }.
		made @env0:add: { #'posix_spawnattr_destroy'. attributes }.
		self ___attributes___: options into: attributes.
		cwd == nil ifFalse: [here := theOs open: '.' _: 0].
		marked := self ___closeOnExec___: keep closing: closing.
		saved := nil.
		(cwd == nil or: [
			theOs ___libc: #chdir with: { cwd } ifFail: [:errno | saved := errno].
			saved == nil])
				ifFalse: [{ nil. saved. 'noexec:chdir' }]
				ifTrue: [ | pid |
					umask @env0:< 0 ifFalse: [oldMask := theOs umask: umask].
					pid := CByteArray @env0:gcMalloc: 4.
					started := paths @env0:anySatisfy: [:path |
						last := self ___whileIgnoring___: [
							(self ___callouts___ @env0:at: #'posix_spawn')
								@env0:callWith: { pid. path. actions. attributes. arguments. environment }].
						"As CPython's child does: a path that is not there is passed
						over, and the first other error is the one to report."
						(last @env0:= 0 or: [last @env0:= 2 or: [last @env0:= 20 or: [saved ~~ nil]]])
							ifFalse: [saved := last].
						last @env0:= 0].
					started
						ifFalse: [{ nil. (saved == nil ifTrue: [last] ifFalse: [saved]). '' }]
						ifTrue: [
							pid := pid @env0:int32At: 0.
							self ___children___ @env0:add: (self @env0:forPid: pid).
							{ pid. nil. nil }]]
	] @env0:ensure: [
		oldMask == nil ifFalse: [theOs umask: oldMask].
		here == nil ifFalse: [
			theOs ___libc: #fchdir with: { here }.
			theOs close: here].
		marked @env0:do: [:each |
			theOs ___libc: #fcntl
				with: { each @env0:at: 1. 2. #'int32'. each @env0:at: 2 } ifFail: [:errno | nil]].
		copies @env0:do: [:each | theOs close: each].
		made @env0:do: [:each |
			(self ___callouts___ @env0:at: (each @env0:at: 1)) @env0:callWith: { each @env0:at: 2 }].
		"These are still wanted here, by the arrays that point into them."
		argv @env0:size. env @env0:size]

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___streams___: streams into: actions copies: copies [
	"Add to actions what makes each of streams, a descriptor or -1, the child's
	descriptor of its position, 0, 1 or 2.  One that is itself 0, 1 or 2 could be
	overwritten before its turn, and is not inherited when it stays where it is, so
	a copy stands in for it; copies collects them, to be closed.

	-1 leaves the child this process's own.  But descriptor 0 may not be the
	program's: in a session ./grail did not start it is the gem's, which may read its
	commands there, and a child must not take them.  It gets /dev/null."

	0 @env0:to: 2 do: [:target | | source |
		source := streams @env0:at: target @env0:+ 1.
		source @env0:= -1
			ifTrue: [
				(target @env0:= 0 and: [((os ___isStandardDescriptor___: 0)
						or: [os ___closedStandardFds___ @env0:includes: 0]) @env0:not]) ifTrue: [ | path |
					path := CByteArray @env0:withAll: '/dev/null' nullTerminate: true.
					self ___call___: #'posix_spawn_file_actions_addopen' with: { actions. 0. path. 0. 0 }]]
			ifFalse: [
				source := (os instance) ___fd: source.
				source @env0:> 2 ifFalse: [
					source := (os instance) ___dupNonInheritable___: source.
					[source @env0:> 2] @env0:whileFalse: [
						copies @env0:add: source.
						source := (os instance) ___dupNonInheritable___: source].
					copies @env0:add: source].
				self ___call___: #'posix_spawn_file_actions_adddup2' with: { actions. source. target }]]

]

{ #category : 'Grail-Spawning' }
PyProcessSpawner class >> ___whileIgnoring___: aBlock [
	"Value of aBlock, which starts a child.  A signal that signal.signal ignores is
	ignored only as far as Python goes: the gem has its own handler, and a child
	would have the default action.  posix_spawn can set that one and no other, so
	while aBlock runs the gem ignores it too."

	| sigaction ignore before |
	sigaction := self ___callouts___ @env0:at: #sigaction.
	"Larger than any system's struct sigaction, which begins with the handler, and
	SIG_IGN is 1."
	ignore := CByteArray @env0:gcMalloc: 256.
	ignore @env0:int64At: 0 put: 1.
	before := OrderedCollection @env0:new.
	^ [
		self ___ignoredSignals___ @env0:do: [:n | | old |
			old := CByteArray @env0:gcMalloc: 256.
			(sigaction @env0:callWith: { n. nil. old }) @env0:= 0 ifTrue: [
				(old @env0:int64At: 0) @env0:= 1 ifFalse: [
					(sigaction @env0:callWith: { n. ignore. nil }) @env0:= 0
						ifTrue: [before @env0:add: { n. old }]]]].
		aBlock @env0:value
	] @env0:ensure: [
		before @env0:do: [:each |
			sigaction @env0:callWith: { each @env0:at: 1. each @env0:at: 2. nil }]]

]

{ #category : 'Grail-Children' }
PyProcessSpawner >> ___pid___ [
	^ pid

]

{ #category : 'Grail-Children' }
PyProcessSpawner >> ___waitStatus___: options [
	"What os.waitpid(pid, options) reports of this child now, or nil.  One that
	has ended is then forgotten."

	| answer status |
	[answer := (os instance) ___waitOtherChild___: pid options: options]
		@env0:on: OSError
		do: [:ex |
			PyProcessSpawner ___children___ @env0:remove: self ifAbsent: [].
			ex @env0:pass].
	answer == nil ifTrue: [^ nil].
	status := answer @env0:at: 2.
	((os instance) WIFSTOPPED: status) ifTrue: [^ status].
	((os instance) WIFCONTINUED: status) ifTrue: [^ status].
	PyProcessSpawner ___children___ @env0:remove: self ifAbsent: [].
	^ status

]
