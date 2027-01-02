Extension { #name : 'sys' }

{ #category : 'Grail-Initialization' }
sys class >> ___argvFromCommandLine___: cmdArgs [
	"Answer the CPython-shaped ``sys.argv'' for a ./grail launch -- an Array of
	Strings -- or nil when cmdArgs is not a ./grail launch.

	./grail runs

	    topaz -lq -S scripts/grail.tpz -T ... -C ... -- <script> <args...>

	and scripts/grail.tpz splits on ``--'': everything before it is topaz's own
	configuration, everything after it is Python's.  This method applies THE SAME
	split -- the FIRST ``--'', exactly as the launcher's own scan does, so the two
	cannot disagree about which argument is the script -- and then reproduces what
	CPython's launcher does with what is left.

	The first and not the last: ./grail emits exactly one ``--'' of its own, so a
	SECOND one belongs to the script, and CPython passes it through.  Scanning to
	the last ``--'' handed the script's own separator to the launcher, which then
	took the argument AFTER it as the file to run: ``grail app.py -- x'' died with
	``can't open file 'x''' and never ran app.py at all.  All shapes below were
	measured against CPython 3.14.6 rather than recalled:

	    grail app.py -- x     -> #('app.py' '--' 'x')
	        the script's own ``--'' is an ordinary argument and survives.

	    grail app.py a b      -> #('app.py' 'a' 'b')
	        argv[0] is the path AS GIVEN.  CPython does not absolutize it:
	        ``python3 pkg/mod.py'' answers 'pkg/mod.py', not '/abs/pkg/mod.py'.
	    grail -D app.py a b   -> #('app.py' 'a' 'b')
	        -D is an INTERPRETER option (Grail's pass-errors-to-topaz flag), and
	        CPython keeps its own options out of sys.argv.
	    grail -m pkg.mod a b  -> #('pkg.mod' 'a' 'b')
	        see the caveat below.
	    grail                 -> #('')
	        CPython's argv for the interactive interpreter, and for a script fed
	        on stdin with no name, is a list holding one empty string.

	CAVEAT for -m: CPython puts the module's RESOLVED FILE PATH in argv[0]
	(``python3 -m pkg.mod'' answers '/.../pkg/mod.py'), not the dotted name.
	Resolving needs importlib, which is not safely reachable from sys's OWN
	initialization -- that runs on first touch of ``sys instance'', which the
	import machinery itself provokes -- so this method leaves the dotted name and
	the LAUNCHER refines it: scripts/grail.tpz calls ___setArgv0___: with what
	___moduleNameToPath___: answered.  A name that does not resolve keeps the
	dotted spelling, and runModule: then raises ModuleNotFoundError anyway.

	Answering nil for ``no -- on the command line'' is what keeps this confined to
	./grail: it is the only topaz invocation in the tree that passes ``--'', so a
	plain topaz session (the SUnit shards, install.gs, the MCP gem) keeps the
	value sys.argv has always had there.

	PURE -- no globals, no importlib, no session state -- so SysTestCase can
	exercise every shape above without launching anything."

	| ofs n tail |
	cmdArgs == nil ifTrue: [^ nil].
	ofs := 0.
	n := cmdArgs @env0:size.
	1 @env0:to: n do: [:j |
		(ofs @env0:= 0) ifTrue: [
			((cmdArgs @env0:at: j) @env0:= '--') ifTrue: [ofs := j]]].
	(ofs @env0:= 0) ifTrue: [^ nil].
	tail := OrderedCollection @env0:new.
	(ofs @env0:+ 1) @env0:to: n do: [:j |
		tail @env0:add: ((cmdArgs @env0:at: j) @env0:asString)].
	(tail @env0:isEmpty) ifFalse: [
		((tail @env0:first) @env0:= '-D') ifTrue: [tail @env0:removeFirst]].
	(self ___interpreterOptions___: cmdArgs) @env0:size @env0:timesRepeat: [tail @env0:removeFirst].
	(tail @env0:isEmpty) ifTrue: [^ Array @env0:with: ''].
	((tail @env0:first) @env0:= '-m') ifTrue: [
		tail @env0:removeFirst.
		"``-m'' with no module name after it.  grail.tpz raises for this; answer
		a deterministic argv rather than an empty one so nothing downstream has
		to cope with a zero-length sys.argv."
		(tail @env0:isEmpty) ifTrue: [^ Array @env0:with: '-m']].
	"``-c code'': CPython's argv[0] is '-c', and the code is nowhere."
	((tail @env0:size @env0:> 1) and: [(tail @env0:first) @env0:= '-c'])
		ifTrue: [tail @env0:removeAtIndex: 2].
	^ tail @env0:asArray

]

{ #category : 'Grail-Initialization' }
sys class >> ___decodedArgument___: anArgument [
	"An argument of the command line, which the VM answers as its bytes, as
	CPython decodes it: UTF-8, and a lone surrogate for each byte that is not
	(#3991)."

	^ (anArgument @env0:allSatisfy: [:each | each @env0:codePoint @env0:< 128])
		ifTrue: [anArgument]
		ifFalse: [(os instance) fsdecode: (ByteArray @env0:withAll: anArgument @env0:asByteArray)]

]

{ #category : 'Grail-Error Messages' }
sys class >> ___displayhookArityMessageFor: anArgumentCount [
	^ 'sys.displayhook() takes exactly one argument (' @env0:, anArgumentCount @env0:printString
		@env0:, ' given)'

]

{ #category : 'Grail-Error Messages' }
sys class >> ___excepthookArityMessageFor: anArgumentCount [
	^ 'excepthook expected 3 arguments, got ' @env0:, anArgumentCount @env0:printString

]

{ #category : 'Grail-Initialization' }
sys class >> ___hasInterpreterOption___: letters [
	"Was ./grail started with one of these options?  No other session has any."

	^ (self ___interpreterOptions___: System @env0:commandLineArguments)
		@env0:anySatisfy: [:option | letters @env0:includes: (option @env0:at: 2)]

]

{ #category : 'Grail-Initialization' }
sys class >> ___interpreterOptions___: cmdArgs [
	"CPython's own options in a ./grail command line, '-I' and the like, one
	letter each: ./grail has split a group of them and refused the ones Grail
	does not have.  They follow the ``--'' ./grail emits, and its -D; a session
	started any other way has none.  PURE, as ___argvFromCommandLine___: is."

	| i options |
	options := OrderedCollection @env0:new.
	i := (cmdArgs @env0:indexOf: '--') @env0:+ 1.
	i @env0:= 1 ifTrue: [^ options].
	(i @env0:<= cmdArgs @env0:size and: [(cmdArgs @env0:at: i) @env0:= '-D'])
		ifTrue: [i := i @env0:+ 1].
	[i @env0:<= cmdArgs @env0:size
		and: [(cmdArgs @env0:at: i) @env0:size @env0:= 2
		and: [((cmdArgs @env0:at: i) @env0:at: 1) @env0:= $-
		and: ['IEPsSBqu' @env0:includes: ((cmdArgs @env0:at: i) @env0:at: 2)]]]]
			@env0:whileTrue: [
				options @env0:add: (cmdArgs @env0:at: i).
				i := i @env0:+ 1].
	^ options

]

{ #category : 'Grail-Error Messages' }
sys class >> ___invalidExceptionValueLineFor: aValue [
	"What CPython prints in place of a traceback for a value that is not an
	exception (Python/pythonrun.c:802-818, print_exception_invalid_type)."

	^ 'TypeError: print_exception(): Exception expected for value, '
		@env0:, aValue ___pyTypeNameForError___ @env0:asString @env0:, ' found'

]

{ #category : 'Grail-Error Messages' }
sys class >> ___lostAttributeMessageFor: aName [
	^ 'lost sys.' @env0:, aName @env0:asString

]

{ #category : 'Grail-Streams' }
sys class >> ___sessionStreams___ [
	"SESSION-LOCAL home for sys's standard streams (issue #924), the same shape
	``modules'' already uses for the module registry.

	WHY THIS IS NOT PER-INSTANCE.  A canonical module warm-bound in this session
	keeps the COMMITTING session's sys instance as its module-global ``sys'' --
	``traceback.sys is sys'' measures FALSE -- so a stream held on the instance
	is some other session's stream.  The failure is total rather than misrouted:
	the default PyConsoleStream in a netldi-forked detached gem writes to a sink
	nothing reads and its ``write:'' answers the character count regardless, so
	a redirected sys.stderr silently captures nothing and no error surfaces.

	Seeded with this session's OWN console streams rather than left empty, so
	the DEFAULT is session-correct too and not just an explicit redirect: a
	stale instance's ``__stderr__'' slot is the committing session's console."

	| reg |
	reg := SessionTemps @env0:current @env0:at: #GrailSysStreams otherwise: nil.
	reg @env0:== nil ifTrue: [
		reg := IdentityKeyValueDictionary @env0:new.
		reg @env0:at: #'__stdout__' put: (PyConsoleStream @env0:___named___: '<stdout>').
		reg @env0:at: #'__stderr__' put: (PyConsoleStream @env0:___named___: '<stderr>').
		reg @env0:at: #'__stdin__' put: (PyConsoleStream @env0:___named___: '<stdin>').
		SessionTemps @env0:current @env0:at: #GrailSysStreams put: reg].
	^ reg

]

{ #category : 'Grail-Initialization' }
sys class >> ___setArgv___: aCollection [
	"Replace ``sys.argv'' wholesale with aCollection's elements, as Strings,
	answering the new list (issue #850).

	The companion of ___setArgv0___:, for the case where the CALLER knows the
	whole vector rather than just argv[0]: importlib's runPath:arguments: and
	runModule:arguments: pass what the embedder means the program to see, instead
	of the program discovering the host's topaz command line.

	A FRESH list rather than emptying the existing one in place.  Nothing can be
	holding a reference yet -- this runs before the program does -- and building a
	new one avoids depending on which mutation protocol Grail's ``list'' exposes
	to Smalltalk callers.  Answering it lets a caller assert what was installed."

	| inst av |
	inst := self instance.
	av := list ___new___.
	aCollection == nil ifFalse: [
		aCollection @env0:do: [:each | av @env0:add: (each @env0:asString)]].
	"Through ___dataGlobalAt___:put:, not the entry alone: a program that ran
	before may have ASSIGNED sys.argv, and that assignment shadows the entry
	from Python's read (issue #1933)."
	inst ___dataGlobalAt___: #argv put: av.
	^ av

]

{ #category : 'Grail-Runtime Info' }
sys class >> ___setArgv0___: aString [
	"Replace ``sys.argv[0]'' on the live sys instance, answering the string
	stored (or nil when there was no argv to patch).

	The one caller is scripts/grail.tpz, for ``-m'': CPython's launcher puts the
	module's RESOLVED FILE PATH in argv[0], and only the launcher has importlib
	in hand to resolve it -- see ___argvFromCommandLine___:."

	| inst av |
	aString == nil ifTrue: [^ nil].
	inst := self instance.
	"The list PYTHON reads, which a program's own ``sys.argv = ...'' may have
	made a different one from the entry (issue #1933)."
	av := inst ___dataGlobalAt___: #argv otherwise: [nil].
	av == nil ifTrue: [^ nil].
	(av @env0:size @env0:> 0)
		ifTrue: [av @env0:at: 1 put: (aString @env0:asString)]
		ifFalse: [av @env0:add: (aString @env0:asString)].
	^ aString @env0:asString

]

{ #category : 'Grail-Module Registry' }
sys class >> initializeBuiltinModules [
	"Initialize the registry with built-in modules"
	self modules
		@env0:at: #builtins 	put: builtins 	instance;
		@env0:at: #copyreg 		put: copyreg 	instance;
		@env0:at: #math 		put: math 		instance;
		@env0:at: #time 		put: time 		instance;
		@env0:at: #secrets 		put: secrets 	instance;
		@env0:at: #warnings 	put: warnings 	instance;
		@env0:at: #struct 		put: struct 	instance;
		"hashlib is not seeded: ``import hashlib'' resolves to the vendored
		CPython hashlib.py, over _hashlib.py (OpenSSL, as CPython's is) and
		_blake2.py.  The Smalltalk module it replaced had no shake_128,
		shake_256 or blake2, and no _hashlib for hmac.py to use."
		"mimetypes is not seeded: ``import mimetypes'' resolves to the
		vendored CPython mimetypes.py (MimeTypes, knownfiles, init's file
		reading, guess_file_type), which the hand-written Smalltalk module
		it replaced never had."
		"ipaddress deliberately NOT seeded, as fractions is not: ``import
		ipaddress'' resolves to the vendored CPython ipaddress.py, whose
		IPv4Interface, ip_network() strictness and address arithmetic the
		hand-written Smalltalk module never had."
		@env0:at: #datetime 	put: datetime 	instance;
		"json deliberately NOT seeded: ``import json'' resolves to CPython's
		json package (src/python/stdlib/json), over the native _json."
		@env0:at: #io 			put: io 		instance;
		@env0:at: #enum 		put: enum 		instance;
		"fractions deliberately NOT seeded: ``import fractions`` resolves
		to the vendored CPython fractions.py (real Fraction semantics --
		user __new__, slots, Rational ABC).  The Smalltalk ``fractions``
		module (kernel-Fraction binding) remains for direct Smalltalk
		references (FractionTestCase) and the kernel Fraction dunders."
		@env0:at: #functools	put: functools 	instance;
		"_thread is native (GsProcess/Semaphore-backed); in cold sessions it
		enters sys.modules as a side effect of threading's lazy ``import
		_thread`` resolving through lookupModule's symbolList fallback, but
		code reached through a warm-bound committed closure (doc par.10)
		can hit import paths without that side effect -- seed it like the
		other natives."
		@env0:at: #'_thread' 	put: _thread 	instance;
		@env0:at: #gemstone 	put: gemstone 	instance;
		@env0:at: #html 		put: html 		instance;
		@env0:at: #cmath 		put: cmath 		instance;
		"random deliberately NOT seeded, as fractions and ipaddress are not:
		``import random'' resolves to the vendored CPython random.py, over the
		native _random (MT19937) -- see _random_module.gs."
		"os is CPython's os.py (src/python/stdlib/os.py), over this module, which
		it knows as posix.  The Smalltalk class keeps the name os."
		@env0:at: #posix 		put: os 		instance;
		"Grail's Smalltalk ports of posixpath's functions, which posixpath.py
		puts in place of its own (its GRAIL ADAPTATION).  os.path is that
		posixpath module, as in CPython (#2749), not this one."
		@env0:at: #'_grail_posixpath' put: os_path instance;
		"string deliberately NOT seeded, as random is not: ``import string''
		resolves to the vendored CPython string package, whose Template and
		Formatter the hand-written Smalltalk module never had (Template was
		None; Formatter() could not be called as string.Formatter() and took
		no *args) -- over a pure-Python _string."
		@env0:at: #sys 			put: sys 		instance;
		@env0:at: #zlib 		put: zlib 		instance;
		@env0:yourself.

]

{ #category : 'Grail-Module Registry' }
sys class >> modules [
	"Return the module registry (sys.modules) -- a PySysModules (a PyDict)
	mapping module names to module instances.  SESSION-LOCAL
	(SessionTemps): the old ``modules'' classInstVar sat on the
	committed sys class, so every import dirtied committed state
	(multi-user commit conflicts) and the whole loaded-module graph
	persisted on any commit.  The classInstVar declaration remains but
	is unused (removing it would restructure the committed class).

	It was a SymbolDictionary until the keys became genuine ``str'': a
	Symbol key satisfies ``isinstance(k, str)'' and then dies on
	``k.replace(...)'' (invariant object), which is what stopped
	requests/packages.py -- see PySysModules.gs for the whole story.
	PySysModules normalizes Symbol probes, so the Smalltalk callers that
	pass ``#re'' keep working."

	| reg |
	reg := SessionTemps @env0:current @env0:at: #GrailSysModules otherwise: nil.
	reg == nil ifTrue: [
		reg := PySysModules ___new___.
		SessionTemps @env0:current @env0:at: #GrailSysModules put: reg.
		"Register built-in modules (AFTER the SessionTemps store --
		initializeBuiltinModules re-enters ``self modules'')."
		self initializeBuiltinModules.
		"And ``__main__'', which CPython's interpreter makes at startup, so
		every session has one: an empty module until a script replaces it.
		Without it a session not started from a script -- topaz, RPC, SUnit,
		the CPython suite harness -- had none, and runpy.run_path on a
		directory or zip, which reads sys.modules['__main__'], raised
		KeyError (#2958)."
		importlib ___loadEmptyMainModule___.
	].
	^ reg

]

{ #category : 'Grail-Private' }
sys >> ___callUnraisableHook___: anException object: obj errMsg: errMsg [
	"Hand an UNRAISABLE exception to whatever ``sys.unraisablehook'' currently
	is -- CPython's PyErr_WriteUnraisable / PyErr_FormatUnraisable.  Which of the
	pair a caller means is expressed by which argument it fills: ``object'' for
	the plain form, ``errMsg'' (with the object's repr inside it) for the
	formatted one.

	Read through the PYTHON attribute protocol rather than off a Smalltalk
	accessor, because the point of the hook is that it can be REPLACED:
	``sys.unraisablehook = my_hook'' stores a module attribute, and
	test.support.catch_unraisable_exception is built on exactly that.  A missing
	or unreadable attribute falls back to the default hook.

	An exception raised by the HOOK ITSELF is swallowed.  There is by
	construction no one to report it to -- the caller is already unwinding for
	another reason -- and letting it out would replace the exception the caller
	IS propagating with one from the reporting machinery.

	anException is what a Smalltalk handler caught, a carrier too
	(BaseException class >> ___payloadOf___:), or any exception Python handed
	over.  A Smalltalk handler attaches no traceback, so the one it has in
	CPython is made here (___unraisableTracebackOf___:)."

	| exc args hook tb |
	tb := [self ___unraisableTracebackOf___: anException]
		@env0:on: AbstractException do: [:ex | ex @env0:return: None].
	exc := BaseException @env0:___payloadOf___: anException.
	args := PyUnraisableHookArgs @env0:excType: (exc @env0:class)
		excValue: exc
		excTraceback: tb
		errMsg: (errMsg @env0:isNil ifTrue: [None] ifFalse: [errMsg])
		object: (obj @env0:isNil ifTrue: [None] ifFalse: [obj]).
	hook := [self @env1:___pyAttrLoad___: #'unraisablehook']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ [hook @env0:isNil
		ifTrue: [self @env1:unraisablehook: args]
		ifFalse: [hook @env1:value: { args } value: nil]]
			@env0:on: AbstractException do: [:ex | ex @env0:return: None]

]

{ #category : 'Grail-Private' }
sys >> ___currentFrameTraceback___ [
	"A one-node traceback for the innermost Python frame running now, or None
	when there is none to name -- what ___callUnraisableHook___:object:errMsg:
	reports for an exception that has no traceback of its own."

	| frame |
	frame := [self @env1:_getframe: 0]
		@env0:on: AbstractException
		do: [:ex |
			((ex @env0:isKindOf: AlmostOutOfStack) or: [ex @env0:isKindOf: AlmostOutOfStackError])
				ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	(frame @env0:isNil or: [frame == None]) ifTrue: [^ None].
	^ [PyTraceback @env1:__new__: None _: frame _: 0
			_: (frame @env1:___pyAttrLoad___: #'f_lineno')]
		@env0:on: AbstractException
		do: [:ex |
			((ex @env0:isKindOf: AlmostOutOfStack) or: [ex @env0:isKindOf: AlmostOutOfStackError])
				ifTrue: [ex @env0:pass].
			ex @env0:return: None]

]

{ #category : 'Grail-Exceptions' }
sys >> ___formattedTraceback___: aTraceback [
	"What CPython's PyTraceBack_Print writes for aTraceback (Python/traceback.c):
	the header, then each frame's place and source line.  Not the text of the
	traceback module: this one marks no columns, and writes at most 1000 frames,
	the innermost.  An int sys.tracebacklimit is that number instead, and one
	below 1 leaves out the header too."

	| limit nodes out getline blanks last count repeated |
	limit := [self ___pyAttrLoad___: #tracebacklimit]
		@env0:on: AttributeError do: [:ex | ex @env0:return: 1000].
	limit := limit == true ifTrue: [1] ifFalse: [limit == false ifTrue: [0] ifFalse: [
		(limit @env0:isKindOf: Integer) ifTrue: [limit] ifFalse: [1000]]].
	limit @env0:<= 0 ifTrue: [^ ''].
	nodes := OrderedCollection @env0:new.
	[ | node |
		node := aTraceback.
		[node == None] @env0:whileFalse: [
			nodes @env0:addLast: node.
			node := node ___pyAttrLoad___: #'tb_next']] @env0:value.
	getline := (((Python @env0:at: #builtins) @env1:instance)
		___import__: { 'linecache' } kw: nil) ___pyAttrLoad___: #getline.
	out := 'Traceback (most recent call last):' @env0:, (String @env0:with: Character @env0:lf).
	blanks := String @env0:with: Character @env0:space with: Character @env0:tab with: Character @env0:newPage.
	last := nil.
	count := 0.
	repeated := [
		count @env0:> 3 ifTrue: [
			out := out @env0:, '  [Previous line repeated ' @env0:, (count @env0:- 3) @env0:printString
				@env0:, (count @env0:= 4 ifTrue: [' more time]'] ifFalse: [' more times]'])
				@env0:, (String @env0:with: Character @env0:lf)]].
	((nodes @env0:size @env0:- limit @env0:+ 1) @env0:max: 1) @env0:to: nodes @env0:size do: [:k | | node code place line |
		node := nodes @env0:at: k.
		code := (node ___pyAttrLoad___: #'tb_frame') ___pyAttrLoad___: #'f_code'.
		place := { code ___pyAttrLoad___: #'co_filename'. node ___pyAttrLoad___: #'tb_lineno'.
			code ___pyAttrLoad___: #'co_name' }.
		place @env0:= last ifFalse: [
			repeated @env0:value.
			last := place.
			count := 0].
		count := count @env0:+ 1.
		count @env0:<= 3 ifTrue: [
			out := out @env0:, '  File "' @env0:, (place @env0:at: 1) @env0:, '", line '
				@env0:, (place @env0:at: 2) __str__ @env0:, ', in ' @env0:, (place @env0:at: 3)
				@env0:, (String @env0:with: Character @env0:lf).
			line := getline value: { place @env0:at: 1. place @env0:at: 2 } value: nil.
			line @env0:isEmpty ifFalse: [
				out := out @env0:, '    ' @env0:, (line lstrip: blanks)]]].
	repeated @env0:value.
	^ out

]

{ #category : 'Grail-Built-in Functions' }
sys >> ___frameName___: aFrame [
	"The co_name of a frame, or nil.  PyFrame/PyCode keep their fields in dynamic
	instVars with no accessors, so this reads the slots."

	| code |
	code := [aFrame @env0:dynamicInstVarAt: #'f_code']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	code isNil ifTrue: [^ nil].
	^ [code @env0:dynamicInstVarAt: #'co_name']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Attribute Access' }
sys >> ___functionHandleFor___: aSym [
	"What a read of a hook, ``excepthook'' or ``__excepthook__'', answers: the
	object seeded for it, which every call reaches through its varargs form,
	_excepthook:kw:.  The varargs forms are what make the names read as module
	functions, and the generic handle would send a call without arguments to
	the unary ``excepthook'', which reads the name through this method -- and
	is a different object from sys.__excepthook__, which CPython makes the same.

	audit, call_tracing, getrefcount and getsizeof likewise (#3111): the read
	answers the namespace entry, so ``sys.getsizeof is vars(sys)['getsizeof']''
	holds whichever is read first, and every call of it goes to the varargs
	form.  Their unary methods are the zero-argument CALL, which reads the name
	through this method, so a handle minted for one must not send that unary
	selector again: without its entry, the handle is a varargs one too."

	| sym |
	sym := aSym @env0:asSymbol.
	(#(#excepthook #displayhook #breakpointhook #unraisablehook
		#__excepthook__ #__displayhook__ #__breakpointhook__ #__unraisablehook__
		#audit #call_tracing #getrefcount #getsizeof)
		@env0:includes: sym)
			ifFalse: [^ super ___functionHandleFor___: aSym].
	^ self @env0:at: sym ifAbsent: [
		| name |
		name := sym @env0:asString.
		(name @env0:at: 1) @env0:= $_ ifTrue: [
			name := name @env0:copyFrom: 3 to: name @env0:size @env0:- 2].
		BoundMethod receiver: self selector: name @env0:asSymbol
			everyCallTo: ('_' @env0:, name @env0:, ':kw:') @env0:asSymbol]

]

{ #category : 'Grail-Initialization' }
sys >> ___grailEnvVar___: aName [
	"One environment variable of THIS gem as a Smalltalk String, or nil when the
	variable is unset OR set to the empty string.

	An exported-but-EMPTY variable must read as unset: ``VIRTUAL_ENV='' is what a
	shell leaves behind when a venv is deactivated, and it must not put a bogus
	site directory on sys.path.  Measured on GemStone 4.0/Darwin, ``System class
	>> gemEnvironmentVariable:'' already answers nil for an empty variable --
	both for one inherited from the shell and for one just stored as '''' -- so
	the isEmpty guard below is belt-and-braces rather than the thing doing the
	work.  It is kept because the caller's contract is about MEANING, not about
	which of the two layers happens to enforce it."

	| v |
	v := System @env0:gemEnvironmentVariable: aName.
	v == nil ifTrue: [^ nil].
	v := v @env0:asString.
	v @env0:isEmpty ifTrue: [^ nil].
	^ v

]

{ #category : 'Grail-Initialization' }
sys >> ___grailExecutable___ [
	"What sys.executable names: the program that starts Python, which is the
	checkout's ./grail, so a program can run another Python with it, as
	``[sys.executable, '-c', code]'' (#3985).  The empty string, as CPython's
	when it cannot tell, for a session with no checkout."

	| path |
	path := [importlib @env0:grailDir @env0:, '/grail']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	^ (path ~~ nil and: [(GsFile @env0:existsOnServer: path) == true])
		ifTrue: [path]
		ifFalse: ['']

]

{ #category : 'Grail-Initialization' }
sys >> ___grailLastPathComponent___: aPath [
	"The final component of a '/'-separated path.  ``GsFile class >>
	contentsOfDirectory:onClient:'' answers full paths, not bare names, so a
	caller matching on the leaf has to strip the directory first."

	| idx |
	idx := (aPath @env0:reverse) @env0:findString: '/' startingAt: 1.
	(idx @env0:= 0) ifTrue: [^ aPath].
	^ aPath @env0:copyFrom: (aPath @env0:size @env0:- idx @env0:+ 2) to: aPath @env0:size

]

{ #category : 'Grail-Initialization' }
sys >> ___grailPythonPathDirs___ [
	"$PYTHONPATH split on colons -- CPython's second sys.path source, after the
	script directory and before the site directories.

	Entries are kept existing or not, exactly as CPython does: a PYTHONPATH
	naming a directory that has yet to be created is not an error.  Each is made
	absolute and normalised, and an empty one is the current directory, as
	CPython's getpath does before the program can change directory (#1254)."

	| out raw |
	out := OrderedCollection @env0:new.
	(sys ___hasInterpreterOption___: 'IE') ifTrue: [^ out].
	raw := self ___grailEnvVar___: 'PYTHONPATH'.
	raw == nil ifTrue: [^ out].
	(raw @env0:subStrings: ':') @env0:do: [:each | | s |
		s := each @env0:asString.
		s := [(os_path @env1:instance) @env1:abspath: s]
			@env0:on: AbstractException do: [:e | e @env0:return: s].
		((s @env0:isEmpty) @env0:or: [out @env0:includes: s])
			ifFalse: [out @env0:add: s]].
	^ out

]

{ #category : 'Grail-Initialization' }
sys >> ___grailUserSiteDir___ [
	"Grail's OWN per-user site directory -- the tree to ``pip install --target''
	into for Grail -- or nil when $HOME is unset.

	$GRAIL_SITE_PACKAGES overrides it; otherwise ~/.grail/site-packages.  It is
	Grail-owned for the reason spelled out in ___grailVenvSiteDirs___: the point
	is a curated tree that does not drag in the host CPython's compiled wheels."

	| override home |
	override := self ___grailEnvVar___: 'GRAIL_SITE_PACKAGES'.
	override == nil ifFalse: [^ override].
	home := self ___grailEnvVar___: 'HOME'.
	home == nil ifTrue: [^ nil].
	^ home @env0:, '/.grail/site-packages'

]

{ #category : 'Grail-Initialization' }
sys >> ___grailVenvSiteDirs___ [
	"The site-packages directories of an active $VIRTUAL_ENV, or an empty
	collection when no virtualenv is active.

	What is deliberately NOT here is the HOST CPython's site-packages -- neither
	site.getsitepackages() nor site.getusersitepackages() of the python3 on
	$PATH.  Those trees are full of wheels carrying compiled extensions Grail
	cannot load, so adopting them would turn a clean ModuleNotFoundError into a
	confusing dlopen/ABI failure.  A venv the caller built on purpose is the
	curated tree, so that one Grail does adopt.

	The interpreter version in <venv>/lib/pythonX.Y is DISCOVERED by listing
	rather than guessed: the venv was made by whatever python3 the caller has,
	and Grail has no CPython version of its own to guess with.  ``lib64'' is
	probed as well, for the Linux layout that splits it out; it is ordinarily
	absent, and probing a missing directory costs one stat.  The Windows
	``Lib'' spelling is NOT probed: it would answer the same tree twice on a
	case-insensitive filesystem (macOS), under two spellings."

	| venv out |
	out := OrderedCollection @env0:new.
	venv := self ___grailEnvVar___: 'VIRTUAL_ENV'.
	venv == nil ifTrue: [^ out].
	#('lib' 'lib64') @env0:do: [:libName | | libDir direct names leaves |
		libDir := (venv @env0:, '/') @env0:, libName.
		((GsFile @env0:isServerDirectory: libDir) == true) ifTrue: [
			"Some tools put site-packages straight under lib/."
			direct := libDir @env0:, '/site-packages'.
			(((GsFile @env0:isServerDirectory: direct) == true)
				@env0:and: [(out @env0:includes: direct) @env0:not])
					ifTrue: [out @env0:add: direct].
			names := GsFile @env0:contentsOfDirectory: libDir onClient: false.
			(names @env0:isKindOf: Array) ifTrue: [
				leaves := OrderedCollection @env0:new.
				names @env0:do: [:each |
					leaves @env0:add: (self ___grailLastPathComponent___: each @env0:asString)].
				"Sorted so a venv holding more than one pythonX.Y answers a stable
				order rather than whatever order the directory happens to list in."
				leaves @env0:asSortedCollection @env0:do: [:leaf | | sp |
					(leaf @env0:beginsWith: 'python') ifTrue: [
						sp := ((libDir @env0:, '/') @env0:, leaf) @env0:, '/site-packages'.
						(((GsFile @env0:isServerDirectory: sp) == true)
							@env0:and: [(out @env0:includes: sp) @env0:not])
								ifTrue: [out @env0:add: sp]]]]]].
	^ out

]

{ #category : 'Grail-Private' }
sys >> ___noteExitCallback___: anEntry _: isRegistered [
	"For src/python/stdlib/atexit.py: it stored anEntry (isRegistered true) or
	dropped it (importlib class >> ___noteExitCallback___:)."

	isRegistered == true
		ifTrue: [importlib @env0:___noteExitCallback___: anEntry]
		ifFalse: [importlib @env0:___noteExitCallbackGone___: anEntry].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> ___printExpression___: value [
	"What an expression statement compiled in 'single' mode does with its
	value: hand it to sys.displayhook as the program has it now, or raise
	``lost sys.displayhook'' for a program that deleted it -- CPython's
	print_expr (Python/intrinsics.c:28-37).  ModuleAst >>
	___displayValueOf___: emits the call."

	^ (self ___requiredAttribute___: #displayhook) ___pyCallValue___: { value } kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> ___printInvalidExceptionValue___: aValue on: aFile [
	"sys.excepthook's report of a value that is not an exception: the line
	CPython's fallback printer writes in place of a traceback."

	(builtins @env1:instance)
		@env1:_print: { self @env0:class ___invalidExceptionValueLineFor: aValue }
		kw: ((PyDict @env0:new) @env0:at: 'file' put: aFile; yourself).
	^ None

]

{ #category : 'Grail-Streams' }
sys >> ___pyAttrStore___: aName put: aValue [
	"Route a store of one of the standard streams into SESSION state (issue
	#924), so ``sys.stderr = buf'' is visible through EVERY sys instance --
	including the committed one a warm-bound module holds -- and so the write
	does not land on committed state shared with other sessions.

	The read side is the accessors, which shadow the instance's dynamic slot
	(measured: poisoning the ``modules'' slot does not change what
	``___pyAttrLoad___: #modules'' answers), so both halves have to agree on
	where the value lives or a redirect would write one place and read another.

	Everything else falls through to the inherited store unchanged."

	| n reg |
	n := aName @env0:asSymbol.
	reg := sys ___sessionStreams___.
	((n @env0:== #'stdout') @env0:or: [
	 (n @env0:== #'stderr') @env0:or: [
	 (n @env0:== #'stdin') @env0:or: [
	 (n @env0:== #'__stdout__') @env0:or: [
	 (n @env0:== #'__stderr__') @env0:or: [n @env0:== #'__stdin__']]]]])
		ifTrue: [
			reg @env0:at: n put: aValue.
			^ aValue].
	^ super ___pyAttrStore___: aName put: aValue

]

{ #category : 'Grail-Private' }
sys >> ___raiseSystemExitFor___: arg [
	"exit(arg): CPython's sys_exit_impl is PyErr_SetObject(PyExc_SystemExit,
	arg), and _PyErr_CreateException builds the exception from arg by its
	rules: None is no argument at all (code None), a tuple is the argument
	LIST (``exit((17, 23))'' has args (17, 23), and ``exit((42,))'' code 42),
	an instance of SystemExit is raised itself, and anything else is the one
	argument.  Grail passed a tuple through whole, so ``exit((42,))'' had code
	(42,) (test_sys test_exit)."

	arg == None ifTrue: [^ SystemExit ___signalNew___: #() kw: nil].
	(arg @env0:isKindOf: SystemExit) ifTrue: [^ BaseException @env1:___pyRaise___: arg].
	(arg @env0:isKindOf: tuple) ifTrue: [
		^ SystemExit ___signalNew___: (Array @env0:withAll: arg) kw: nil].
	^ SystemExit ___signal___: arg

]

{ #category : 'Grail-Private' }
sys >> ___reportUncaught___: anException [
	"Report an exception nothing caught through sys.excepthook, as CPython's
	_PyErr_PrintEx does (Python/pythonrun.c) -- the launcher's half of issue
	#1954.  scripts/grail.tpz printed the traceback itself and never asked the
	hook, so a program's own ``sys.excepthook = hook'' was ignored.

	Answers what the CALLER still has to do:
	  true        the hook reported it; nothing more to print.
	  SystemExit  the hook called sys.exit(); exit with its code.
	  a String    print it, then the exception's own traceback.  Empty when the
	              hook is still the original, whose report that traceback IS --
	              left to the caller, so the launcher prints exactly what it
	              did; CPython's preamble when the hook is missing
	              (``sys.excepthook is missing'') or raised (``Error in
	              sys.excepthook:'', the hook's traceback, ``Original exception
	              was:'').
	The text is handed back rather than written because the caller owns the
	stream the traceback goes to, and the two must come out together.

	The hook is read the way Python reads it, so ``del sys.excepthook'' reads as
	missing, and it is called with (type, value, traceback) -- the traceback the
	exception carries, which ensurePythonTraceback attaches for an exception a
	Smalltalk handler caught.  The caller should call this once the handler has
	unwound, or the frames that raised are still beneath the hook."

	| exc hook tb result lf |
	lf := String @env0:with: Character @env0:lf.
	exc := anException @env0:ensurePythonTraceback.
	hook := [self ___pyAttrLoad___: #excepthook]
		@env0:on: Error @env0:, BaseException do: [:ex | ex @env0:return: nil].
	hook == nil ifTrue: [^ 'sys.excepthook is missing' @env0:, lf].
	((hook @env0:isKindOf: BoundMethod)
		and: [hook @env0:selector == #excepthook
		and: [hook @env0:receiver @env0:isKindOf: sys]])
			ifTrue: [^ String @env0:new].
	tb := [exc __traceback__] @env0:on: Error @env0:, BaseException do: [:ex | ex @env0:return: None].
	tb == nil ifTrue: [tb := None].
	result := true.
	[hook value: { exc @env0:class. exc. tb } value: nil]
		@env0:on: Error @env0:, BaseException
		do: [:ex |
			result := (ex @env0:isKindOf: SystemExit)
				ifTrue: [ex]
				ifFalse: [
					'Error in sys.excepthook:' @env0:, lf
						@env0:, ((ex @env0:isKindOf: BaseException)
							ifTrue: [ex @env0:pythonTracebackString]
							ifFalse: [(ex @env0:messageText @env0:ifNil: [ex @env0:description]) @env0:, lf])
						@env0:, lf @env0:, 'Original exception was:' @env0:, lf].
			ex @env0:return: nil].
	^ result

]

{ #category : 'Grail-Attributes' }
sys >> ___requiredAttribute___: aName [
	"The attribute sys has now, or CPython's RuntimeError for one a program
	deleted -- _PySys_GetRequiredAttr (Python/sysmodule.c:79-98), which the
	interpreter reads its hooks and streams through.  The error is raised
	outside the handler, so it is not mistaken for the AttributeError."

	| lost value |
	lost := false.
	value := [self ___pyAttrLoad___: aName]
		@env0:on: AttributeError
		do: [:missing | lost := true. missing @env0:return: nil].
	lost ifTrue: [^ RuntimeError ___signal___: (self @env0:class ___lostAttributeMessageFor: aName)].
	^ value

]

{ #category : 'Grail-Exceptions' }
sys >> ___traceback___: aTraceback isAt: codeAndLine [
	"Is aTraceback's frame at this place, a running frame's { code. line }?  The
	code by name and file: a traceback's frame may have a PyCode of its own."

	| code live |
	(aTraceback ___pyAttrLoad___: #'tb_lineno') @env0:= (codeAndLine @env0:at: 2) ifFalse: [^ false].
	code := (aTraceback ___pyAttrLoad___: #'tb_frame') ___pyAttrLoad___: #'f_code'.
	live := codeAndLine @env0:at: 1.
	^ ((code ___pyAttrLoad___: #'co_name') @env0:= (live ___pyAttrLoad___: #'co_name'))
		and: [(code ___pyAttrLoad___: #'co_filename') @env0:= (live ___pyAttrLoad___: #'co_filename')]

]

{ #category : 'Grail-Exceptions' }
sys >> ___unraisableTracebackOf___: anException [
	"The traceback of an unraisable exception: from the callback, __del__ or
	generator that was run, to the raise, as CPython's has it.

	The walk of the raise's stack goes on out to the module
	(BaseException >> ensurePythonTraceback), through the frames that were
	running when the callback was called.  They are running still, so they are
	the ones to leave out: the outermost of the chain that are also the
	outermost of the live stack, at the same line.

	One with no frame of its own is reported with the frame running now, as
	CPython's format_unraisable does: close() refusing a generator that ignored
	GeneratorExit is one."

	| exc before tb live node frame |
	exc := BaseException @env0:___payloadOf___: anException.
	(exc @env0:isKindOf: BaseException) ifFalse: [^ self ___currentFrameTraceback___].
	"A traceback that this raise is not to be put in front of is complete."
	before := exc __traceback__.
	(before ~~ None and: [exc == anException and: [exc @env0:___tbUserAttached___ @env0:not]])
		ifTrue: [^ before].
	anException @env0:ensurePythonTraceback.
	tb := exc __traceback__.
	tb == None ifTrue: [^ self ___currentFrameTraceback___].
	live := OrderedCollection @env0:new.
	frame := [self _getframe: 0]
		@env0:on: BaseException do: [:ex | ex @env0:return: None].
	[frame == None] @env0:whileFalse: [
		live @env0:addLast: { frame ___pyAttrLoad___: #'f_code'. frame ___pyAttrLoad___: #'f_lineno' }.
		frame := frame ___pyAttrLoad___: #'f_back'].
	node := tb.
	[node ~~ None and: [live @env0:notEmpty
		and: [self ___traceback___: node isAt: live @env0:last]]] @env0:whileTrue: [
			live @env0:removeLast.
			node := node ___pyAttrLoad___: #'tb_next'].
	node == tb ifTrue: [^ tb].
	node == None ifTrue: [^ self ___currentFrameTraceback___].
	exc @env0:___replaceTraceback___: node.
	^ node

]

{ #category : 'Grail-Exceptions' }
sys >> ___unraisableTypeName___: aClass [
	"The class of an unraisable exception as sys.unraisablehook writes it: its
	qualified name, after its module's unless that is builtins or __main__."

	| module name |
	module := [aClass ___pyAttrLoad___: #'__module__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	name := [aClass ___pyAttrLoad___: #'__qualname__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(name @env0:isKindOf: CharacterCollection) ifFalse: [name := '<unknown>'].
	(module @env0:isKindOf: CharacterCollection) ifFalse: [^ '<unknown>' @env0:, name].
	((module @env0:= 'builtins') or: [module @env0:= '__main__']) ifTrue: [^ name].
	^ module @env0:, '.' @env0:, name

]

{ #category : 'Grail-Private' }
sys >> ___writeUnraisable___: anException _: errMsg [
	"PyErr_FormatUnraisable for the stdlib modules Grail writes in Python
	(_signal, _ssl, _testlimitedcapi), which call it as
	sys.___writeUnraisable___(exc, message).  sys.unraisablehook takes nothing
	but an UnraisableHookArgs, and Python code cannot build one."

	^ self ___callUnraisableHook___: anException object: nil errMsg: errMsg

]

{ #category : 'Grail-Built-in Functions' }
sys >> __breakpointhook__ [
	"``sys.__breakpointhook__()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the default hook, which runs as
	breakpoint() runs it, or what Python assigned.  This was an accessor answering the namespace
	entry, so the call answered the hook itself (#3537).  A read of the name is
	no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #__breakpointhook__) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> __displayhook__ [
	"``sys.__displayhook__()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the hook, which refuses it as CPython
	does, or what Python assigned.  This was an accessor answering the namespace
	entry, so the call answered the hook itself (#3537).  A read of the name is
	no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #__displayhook__) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> __excepthook__ [
	"``sys.__excepthook__()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the hook, which refuses it as CPython
	does, or what Python assigned.  This was an accessor answering the namespace
	entry, so the call answered the hook itself (#3537).  A read of the name is
	no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #__excepthook__) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Accessors' }
sys >> __stderr__ [
	"SESSION-RESOLVED alongside ``stderr'', so ``sys.stderr is sys.__stderr__''
	still holds for an unredirected session whichever sys instance is asked."

	^ sys ___sessionStreams___ @env0:at: #'__stderr__'
		ifAbsent: [self @env0:at: #__stderr__]

]

{ #category : 'Grail-Accessors' }
sys >> __stdin__ [
	"SESSION-RESOLVED alongside ``stdin'' -- see ``__stderr__''.  It used to
	read the instance slot bare, and there was no such slot, so a read was an
	uncatchable Smalltalk LookupError rather than any Python answer at all."

	^ sys ___sessionStreams___ @env0:at: #'__stdin__'
		ifAbsent: [self @env0:at: #__stdin__ ifAbsent: [None]]

]

{ #category : 'Grail-Accessors' }
sys >> __stdout__ [
	"SESSION-RESOLVED alongside ``stdout'' -- see ``__stderr__''."

	^ sys ___sessionStreams___ @env0:at: #'__stdout__'
		ifAbsent: [self @env0:at: #__stdout__]

]

{ #category : 'Grail-Built-in Functions' }
sys >> __unraisablehook__ [
	"``sys.__unraisablehook__()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the hook, which refuses it as CPython
	does, or what Python assigned.  This was an accessor answering the namespace
	entry, so the call answered the hook itself (#3537).  A read of the name is
	no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #__unraisablehook__) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> _addaudithook: positional kw: kwargs [
	"addaudithook(hook) - REFUSED, and deliberately so.

	Grail has no audit-event dispatch: nothing in the runtime raises an event,
	so a hook installed here could never fire.  Accepting it silently would
	tell a caller that auditing is on when it is off -- the one answer worse
	than an error -- so say no out loud instead.  Before this the call failed
	anyway, on arity (``addaudithook() takes a different number of arguments
	(1 given)''), so nothing that worked stops working; what changes is that
	the failure now names the reason.

	This is the half that makes the ``audit'' no-op below CORRECT rather than
	merely convenient: CPython's own sys.audit() does nothing when the hook
	list is empty, and here the hook list can never be anything else."

	^ RuntimeError ___signal___:
		'sys.addaudithook() is not supported: Grail raises no audit events, '
			@env0:, 'so a hook installed here would never be called'

]

{ #category : 'Grail-Built-in Functions' }
sys >> _audit: positional kw: kwargs [
	"audit(event, *args) - accept the event and DISCARD it.

	This is CPython's exact behaviour with no audit hook installed, and
	sys.addaudithook above guarantees there is none, so the observable answer
	here matches CPython rather than approximating it.  What it does NOT mean
	is that auditing works: events are not recorded, not dispatched, and not
	retrievable.  Nothing can observe that they were raised.

	Was a ZERO-ARGUMENT stub, which made every real call a TypeError --
	``audit() takes a different number of arguments (4 given)'' -- because
	CPython's signature is variadic and callers use it that way.  urllib3's
	HTTPConnection._new_conn is a 4-argument call
	(``sys.audit('http.client.connect', self, self.host, self.port)'').

	The argument checks are CPython's, kept because a caller that gets them
	wrong should hear the same complaint on both runtimes: no keywords (refused
	first, by the call itself, since audit takes none), then at least one
	argument and a str event."

	| ev |
	kwargs @env0:ifNotNil: [:kw |
		(kw __len__ @env0:> 0) ifTrue: [
			^ TypeError ___signal___: 'sys.audit() takes no keyword arguments']].
	(positional __len__ @env0:> 0) ifFalse: [
		^ TypeError ___signal___: 'audit expected at least 1 argument, got 0'].
	ev := positional @env0:at: 1.
	(ev isKindOf: CharacterCollection) ifFalse: [
		^ TypeError ___signal___: ('audit() argument 1 must be str, not '
			@env0:, ((Python @env0:at: #bytes) ___pyTypeNameOf___: ev))].
	^ None

]

{ #category : 'Grail-Accessors' }
sys >> _base_executable [
	"The program that a virtual environment is made from.  Grail's environments
	all run the checkout's ./grail, so it is sys.executable."

	^ self ___dataGlobalAt___: #_base_executable

]

{ #category : 'Grail-Built-in Functions' }
sys >> _breakpointhook: positional kw: kwargs [
	"sys.__breakpointhook__(*args, **kws) -- PEP 553's default, which is what
	the breakpoint() builtin calls unless sys.breakpointhook was replaced.

	The whole behaviour is driven by $PYTHONBREAKPOINT:
	  unset or empty  -- call pdb.set_trace()
	  ``0''           -- do nothing at all, and return None
	  anything else   -- a dotted name to import and call, so
	                     PYTHONBREAKPOINT=myapp.debug.hook redirects every
	                     breakpoint() in the program without editing it.
	A bare name means builtins, and an unimportable one is a RuntimeWarning
	rather than an error -- a mistyped environment variable must not take the
	program down at the first breakpoint.

	Read from the process environment, as CPython's hook does, so it does not
	follow ``os.environ = other'' (issue #1973)."

	| hookname dotIdx modname funcname mod hook |
	hookname := (sys ___hasInterpreterOption___: 'IE')
		ifTrue: [nil]
		ifFalse: [PyProcessEnvironment @env0:___envRawGet___: 'PYTHONBREAKPOINT'].
	hookname == nil ifTrue: [hookname := ''].
	hookname := hookname @env0:asString.
	hookname @env0:= '0' ifTrue: [^ None].
	hookname @env0:isEmpty ifTrue: [hookname := 'pdb.set_trace'].

	"rpartition('.'): everything after the LAST dot is the function; a name
	with no dot at all is looked up in builtins."
	dotIdx := 0.
	1 @env0:to: hookname @env0:size do: [:i |
		((hookname @env0:at: i) @env0:== $.) ifTrue: [dotIdx := i]].
	dotIdx @env0:= 0
		ifTrue: [modname := 'builtins'. funcname := hookname]
		ifFalse: [
			modname := hookname @env0:copyFrom: 1 to: dotIdx @env0:- 1.
			funcname := hookname @env0:copyFrom: dotIdx @env0:+ 1 to: hookname @env0:size].

	hook := [
		"import_module: is an INSTANCE method on the importlib module, so it is
		reached through ___instance___ rather than off the bare class name."
		mod := ((Python @env0:at: #importlib) @env0:___instance___)
			@env1:import_module: modname.
		mod @env1:___pyAttrLoad___: funcname @env0:asSymbol
	] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	hook == nil ifTrue: [
		((Python @env0:at: #warnings) @env0:___instance___)
			@env1:warn: ('Ignoring unimportable $PYTHONBREAKPOINT: "'
				@env0:, hookname @env0:, '"')
			_: RuntimeWarning.
		^ None].
	^ hook @env1:value: positional value: kwargs

]

{ #category : 'Grail-Built-in Functions' }
sys >> _call_tracing: positional kw: kwargs [
	"Every call of sys.call_tracing through its namespace value, whatever its
	arguments: CPython's checks, in its order -- keywords first, refused by the
	call itself since call_tracing takes none, then exactly two arguments
	(Python/clinic/sysmodule.c.h)."

	TypeError @env0:___refuseKeywordsIn___: kwargs for: 'sys.call_tracing'.
	positional @env0:size @env0:= 2 ifFalse: [
		^ TypeError ___signal___: 'call_tracing expected 2 arguments, got '
			@env0:, positional @env0:size @env0:printString].
	^ self call_tracing: (positional @env0:at: 1) _: (positional @env0:at: 2)

]

{ #category : 'Grail-Built-in Functions' }
sys >> _clear_type_descriptors: aType [
	"_clear_type_descriptors(type) -> None.  CPython 3.14's dataclasses calls
	it from _add_slots, on the class it is about to REPLACE with a slotted
	copy, to drop that class's __dict__ / __weakref__ getset descriptors --
	before it copies the class's namespace into the new one.

	Grail's class __dict__ LISTS those descriptors (object >>
	___grailGetSetDescriptor___:), so they rode into the slotted copy's
	namespace and type() stored ``__dict__'' as an ordinary class attribute:
	every ``@dataclass(slots=True)'' instance answered hasattr(o, '__dict__')
	true (FastAPI's test_derived_values_are_not_stored_on_dependant).  So the
	class is recorded, for the session, as having had them cleared, and its
	__dict__ stops listing them -- what deleting them does in CPython."

	| st set |
	st := SessionTemps @env0:current.
	set := st @env0:at: #GrailClearedTypeDescriptors otherwise: nil.
	set == nil ifTrue: [
		set := IdentitySet @env0:new.
		st @env0:at: #GrailClearedTypeDescriptors put: set].
	set @env0:add: aType.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> _current_exceptions [
	"_current_exceptions() -> each thread's identifier mapped to the exception
	it is handling, or None -- CPython's sys._current_exceptions.

	The identifiers are get_ident()'s.  The caller's own entry is
	BaseException >> ___handledException___.  Every thread start_new_thread
	started and that is still running (_thread class >> ___liveThreads___) is
	read from its own state; the main thread, when the caller is not it, from
	the session's, under the identifier threading.main_thread() reports --
	the main thread is not one process, so only threading has a name for it,
	and with no threading imported no other thread can be asking."

	| out here threading mainIdent orNone |
	orNone := [:exc | exc == nil ifTrue: [None] ifFalse: [exc]].
	out := PyDict @env0:new.
	here := (importlib @env0:___pythonThreadOf___: GsProcess @env0:current) @env0:asOop.
	out @env0:at: here put: (orNone value: BaseException @env0:___handledException___).
	(_thread @env0:___contextProcess___) == nil ifFalse: [
		threading := (importlib @env1:modules) @env0:at: #threading otherwise: nil.
		threading == nil ifFalse: [
			mainIdent := (threading @env1:___pyAttrLoad___: #'_MainThread')
				@env1:___pyAttrLoad___: #ident.
			(mainIdent == None or: [mainIdent == here]) ifFalse: [
				out @env0:at: mainIdent put: (orNone value:
					(BaseException @env0:___handledExceptionIn___: SessionTemps @env0:current))]]].
	_thread @env0:___liveThreads___ @env0:do: [:p | | ident |
		ident := p @env0:asOop.
		ident == here ifFalse: [
			out @env0:at: ident put: (orNone value:
				(BaseException @env0:___handledExceptionIn___:
					(p @env0:environmentAt: #'GrailExcState')))]].
	^ out

]

{ #category : 'Grail-Built-in Functions' }
sys >> _current_frames [
	"_current_frames() -> each thread's identifier mapped to the frame it is
	running, innermost -- CPython's sys._current_frames, beside
	_current_exceptions and keyed the same way.

	The caller's own entry is its live stack, as _getframe() reads it.  Every
	other thread is blocked, which is the only state a single gem leaves one
	in, so its stack is read as a suspended process's
	(BaseException class >> ___frameChainOfSuspendedProcess___:).  The main
	thread, asked from another thread, is the process threading reports as
	its identifier, when that is a process this can read.

	The frames are reconstructed, as every Grail frame is, so the caller's
	entry equals sys._getframe() but is not the same object."

	| out here threading mainIdent mainProc frame addThread |
	out := PyDict @env0:new.
	here := (importlib @env0:___pythonThreadOf___: GsProcess @env0:current) @env0:asOop.
	frame := BaseException @env0:___liveFrameChain___.
	[(frame @env0:~~ nil) and: [(frame @env0:~~ None) and: [
		(self @env1:___frameName___: frame) @env0:= '_current_frames']]]
		whileTrue: [frame := frame @env0:dynamicInstVarAt: #'f_back'].
	(frame @env0:~~ nil and: [frame @env0:~~ None]) ifTrue: [
		out @env0:at: here put: frame].
	addThread := [:ident :proc | | chain |
		(ident == here or: [proc == nil]) ifFalse: [
			chain := BaseException @env0:___frameChainOfSuspendedProcess___: proc.
			chain == nil ifFalse: [out @env0:at: ident put: chain]]].
	(_thread @env0:___contextProcess___) == nil ifFalse: [
		threading := (importlib @env1:modules) @env0:at: #threading otherwise: nil.
		threading == nil ifFalse: [
			mainIdent := (threading @env1:___pyAttrLoad___: #'_MainThread')
				@env1:___pyAttrLoad___: #ident.
			(mainIdent == None or: [mainIdent == here]) ifFalse: [
				mainProc := [Object @env0:_objectForOop: mainIdent]
					@env0:on: Error do: [:e | e @env0:return: nil].
				(mainProc @env0:isKindOf: GsProcess) ifTrue: [
					addThread value: mainIdent value: mainProc]]]].
	_thread @env0:___liveThreads___ @env0:do: [:p |
		addThread value: p @env0:asOop value: p].
	^ out

]

{ #category : 'Grail-Built-in Functions' }
sys >> _displayhook: positional kw: keywords [
	"Every call of sys.displayhook and sys.__displayhook__: one positional
	argument, or CPython's refusal (Python/clinic/sysmodule.c.h)."

	TypeError @env0:___refuseKeywordsIn___: keywords for: 'sys.displayhook'.
	positional @env0:size @env0:= 1 ifFalse: [
		^ TypeError ___signal___: (self @env0:class ___displayhookArityMessageFor: positional @env0:size)].
	^ self displayhook: (positional @env0:at: 1)

]

{ #category : 'Grail-Built-in Functions' }
sys >> _excepthook: positional kw: keywords [
	"Every call of sys.excepthook and sys.__excepthook__: three positional
	arguments, or CPython's refusal (Python/clinic/sysmodule.c.h)."

	TypeError @env0:___refuseKeywordsIn___: keywords for: 'sys.excepthook'.
	positional @env0:size @env0:= 3 ifFalse: [
		^ TypeError ___signal___: (self @env0:class ___excepthookArityMessageFor: positional @env0:size)].
	^ self excepthook: (positional @env0:at: 1) _: (positional @env0:at: 2) _: (positional @env0:at: 3)

]

{ #category : 'Grail-Built-in Functions' }
sys >> _exit: positional kw: kwargs [
	"exit([arg]) - varargs form.  Same 0-argument rule as the ``exit'' fast path
	above: no argument means an EMPTY args tuple and a code of None, not
	``(0,)'' and 0.  exit takes one positional argument at most and no
	keyword, refused in argument clinic's words; the extras used to be dropped,
	so ``exit(42, 42)'' exited with 42 where CPython raises TypeError."

	(kwargs ~~ nil and: [kwargs ~~ None and: [kwargs @env0:isEmpty @env0:not]]) ifTrue: [
		^ TypeError ___signal___: 'sys.exit() takes no keyword arguments'].
	positional __len__ @env0:> 1 ifTrue: [
		^ TypeError ___signal___: ('exit expected at most 1 argument, got ' @env0:,
			positional __len__ @env0:printString)].
	^ (positional __len__ @env0:> 0)
		ifTrue: [self ___raiseSystemExitFor___: (positional @env0:at: 1)]
		ifFalse: [SystemExit ___signalNew___: #() kw: nil]

]

{ #category : 'Grail-Built-in Functions' }
sys >> _get_cpu_count_config [
	"The processor count given to python with -X cpu_count, or -1.  Grail takes
	no such option.  os.py asks it where os.sched_getaffinity exists."

	^ -1

]

{ #category : 'Grail-Built-in Functions' }
sys >> _getframe [
	"_getframe() -> the CALLER's frame.  CPython's default depth is 0, which
	means the frame of whoever called _getframe, not _getframe's own."

	^ self @env1:_getframe: 0

]

{ #category : 'Grail-Built-in Functions' }
sys >> _getframe: depth [
	"_getframe(depth) -> the frame ``depth'' levels above the caller.

	Grail has no interpreter frames to hand out, so this reconstructs them from
	the VM's raise-time stack capture -- see
	BaseException class>>___liveFrameChain___ for why raising is the only way a
	RUNNING gem can read its own stack.  The frames are real PyFrames, carrying
	f_code / f_lineno / f_back, which is what traceback.walk_stack and
	StackSummary.extract need.

	Deliberately NOT carrying f_locals.  A Python function's locals are Smalltalk
	method TEMPS, and the capture records only (method, ip, receiver) -- so the
	values are not in it, and their NAMES are not either.  Reporting an empty
	f_locals would be worse than having none: code that reads it would silently
	see a frame with no variables rather than an AttributeError telling it the
	truth."

	| frame n |
	frame := BaseException @env0:___liveFrameChain___.
	"Drop this implementation's own frames.  Both _getframe and _getframe: decode
	to the Python name ``_getframe'', so this skips either arrival route, and what
	is left innermost is the caller -- CPython's depth 0.  _getframemodulename,
	which asks here for its caller's frame, is skipped the same way."
	[(frame @env0:~~ nil) and: [(frame @env0:~~ None) and: [
		#('_getframe' '_getframemodulename') @env0:includes: (self @env1:___frameName___: frame)]]]
		whileTrue: [frame := frame @env0:dynamicInstVarAt: #'f_back'].
	n := depth.
	[(n @env0:notNil) and: [n @env0:> 0]] whileTrue: [
		((frame @env0:== nil) or: [frame @env0:== None]) ifTrue: [
			^ ValueError ___signal___: 'call stack is not deep enough'].
		frame := frame @env0:dynamicInstVarAt: #'f_back'.
		n := n @env0:- 1].
	((frame @env0:== nil) or: [frame @env0:== None]) ifTrue: [
		^ ValueError ___signal___: 'call stack is not deep enough'].
	^ frame

]

{ #category : 'Grail-Built-in Functions' }
sys >> _getframemodulename [
	"_getframemodulename() -> the module of the CALLER's frame (depth 0)."

	^ self @env1:_getframemodulename: 0

]

{ #category : 'Grail-Built-in Functions' }
sys >> _getframemodulename: depth [
	"_getframemodulename(depth) -> the name of the module of the frame ``depth''
	levels above the caller, or None when the stack is not that deep
	(Python/sysmodule.c:2597-2617).  CPython asks the frame's function for its
	__module__; a Grail frame knows its globals, whose __name__ that is, and
	which is what test_sys's test_getframemodulename compares it with.  There
	was no such function, and typing reads it to name the module a TypeVar is
	made in."

	| frame globals |
	frame := [self @env1:_getframe: depth]
		@env0:on: ValueError
		do: [:ex | ex @env0:return: nil].
	frame isNil ifTrue: [^ None].
	"A frame with no globals to read, or globals with no __name__ -- code
	exec'd in ``{}'' -- has no module to name, which is None, as CPython's
	PyFunction_GetModule answers it; typing's _caller then takes its default
	(test_typing NewTypeTests.test_missing__name__)."
	globals := frame @env1:f_globals.
	(globals isNil or: [globals == None]) ifTrue: [^ None].
	^ [globals @env1:__getitem__: '__name__']
		@env0:on: KeyError
		do: [:ex | ex @env0:return: None]

]

{ #category : 'Grail-Built-in Functions' }
sys >> _getrefcount: positional kw: kwargs [
	"Every call of sys.getrefcount through its namespace value, whatever its
	arguments: CPython's checks for a METH_O function -- keywords first, then
	exactly one argument."

	TypeError @env0:___refuseKeywordsIn___: kwargs for: 'sys.getrefcount'.
	positional @env0:size @env0:= 1 ifFalse: [
		^ TypeError ___signal___: 'sys.getrefcount() takes exactly one argument ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	^ self getrefcount: (positional @env0:at: 1)

]

{ #category : 'Grail-Built-in Functions' }
sys >> _getsizeof: positional kw: kwargs [
	"getsizeof(object[, default]) -- what the object's __sizeof__() answers, as
	CPython's sys.getsizeof asks it.  So a class that defines __sizeof__ is
	reported through it, and an int reports CPython's int model
	(Integer >> __sizeof__) rather than GemStone's physical size, which was
	read directly here and answered 0 for every small int.  Objects with no
	__sizeof__ of their own still report their physical size
	(Object >> __sizeof__).

	CPython adds the garbage collector's header for a GC-tracked object; a
	GemStone object has none, so nothing is added.  A TypeError from
	__sizeof__ answers ``default'' when one is given, and the answer must be a
	non-negative int -- CPython's checks and messages.

	A __sizeof__ that is a class attribute -- ``C.__sizeof__ = f'', a
	descriptor -- is found on the TYPE, as CPython's _PyObject_LookupSpecial
	finds it, and bound by the descriptor protocol: the compiled
	object.__sizeof__ every instance answers would otherwise win (test_descr
	test_special_method_lookup).  Not for a class, whose own attributes are
	not its type's.

	The arguments are read as argument clinic reads ``getsizeof(object,
	default)'' (Python/getargs.c, _PyArg_UnpackKeywords), with its checks in
	its order: too many in all, then a missing object, then an object given
	both ways, then a keyword it does not name.  A missing object used to be
	an OffsetError no except caught, and a third argument was ignored (#3111)."

	| nargs left absent obj default size fn |
	nargs := positional @env0:size.
	left := (kwargs == nil or: [kwargs == None])
		ifTrue: [0]
		ifFalse: [kwargs @env0:size].
	(nargs @env0:+ left) @env0:> 2 ifTrue: [
		^ TypeError ___signal___: 'getsizeof() takes at most 2 '
			@env0:, ((nargs @env0:= 0) ifTrue: ['keyword '] ifFalse: [''])
			@env0:, 'arguments (' @env0:, (nargs @env0:+ left) @env0:printString
			@env0:, ' given)'].
	absent := Object @env0:new.
	obj := nargs @env0:> 0 ifTrue: [positional @env0:at: 1] ifFalse: [absent].
	default := nargs @env0:> 1 ifTrue: [positional @env0:at: 2] ifFalse: [nil].
	obj == absent ifTrue: [
		left @env0:> 0 ifTrue: [obj := kwargs @env0:at: 'object' ifAbsent: [absent]].
		obj == absent ifTrue: [
			^ TypeError ___signal___: 'getsizeof() missing required argument ''object'' (pos 1)'].
		left := left @env0:- 1].
	(nargs @env0:< 2 and: [left @env0:> 0 and: [kwargs @env0:includesKey: 'default']]) ifTrue: [
		default := kwargs @env0:at: 'default'.
		left := left @env0:- 1].
	left @env0:> 0 ifTrue: [
		(nargs @env0:> 0 and: [kwargs @env0:includesKey: 'object']) ifTrue: [
			^ TypeError ___signal___: 'argument for getsizeof() given by name (''object'') and position (1)'].
		TypeError @env0:___refuseKeywordsIn___: kwargs otherThan: #('object' 'default') for: 'getsizeof'].
	fn := (obj @env0:isKindOf: Behavior)
		ifTrue: [nil]
		ifFalse: [obj @env1:___typeDunder___: #'__sizeof__'].
	size := [fn == nil
			ifTrue: [obj @env1:__sizeof__]
			ifFalse: [obj @env1:___callTypeAttr___: fn with: #()]]
		@env0:on: TypeError
		do: [:ex |
			default @env0:isNil ifTrue: [ex @env0:pass].
			^ default].
	(size @env0:isKindOf: Integer) ifFalse: [
		^ TypeError ___signal___: 'an integer is required'].
	size @env0:< 0 ifTrue: [
		^ ValueError ___signal___: '__sizeof__() should return >= 0'].
	^ size

]

{ #category : 'Grail-Built-in Functions' }
sys >> _is_gil_enabled [
	"True, as CPython answers on any build without free threading
	(Python/sysmodule.c, sys__is_gil_enabled_impl).  A gem runs one Python
	thread at a time, which is what the GIL guarantees."

	^ true

]

{ #category : 'Grail-Built-in Functions' }
sys >> _set_asyncgen_hooks: positional kw: kwargs [
	"sys.set_asyncgen_hooks(firstiter=..., finalizer=...) -- both keyword
	arguments optional, and CPython only changes the ones actually given.
	Stored session-locally, and captured by each async generator at its first
	drive (PythonAsyncGenerator>>___fireFirstiterIfNeeded___): firstiter fires
	then, which is how an event loop learns which generators to close in
	shutdown_asyncgens(), and the finalizer is bound then and fires if the
	generator is collected unfinished.

	None CLEARS a hook, as in CPython -- an event loop restores the hooks it
	found, and those are usually (None, None).  Storing None instead left a
	hook that every later first drive tried to call."

	kwargs @env0:ifNotNil: [
		#( #('firstiter' #'GrailAsyncgenFirstiter') #('finalizer' #'GrailAsyncgenFinalizer') )
			@env0:do: [:pair | | hook |
				hook := kwargs @env0:at: (pair @env0:at: 1) ifAbsent: [nil].
				hook == nil ifFalse: [
					hook == None
						ifTrue: [SessionTemps @env0:current @env0:removeKey: (pair @env0:at: 2) ifAbsent: [nil]]
						ifFalse: [SessionTemps @env0:current @env0:at: (pair @env0:at: 2) put: hook]]]].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> _setprofileallthreads: profilefunc [
	"Accepted and ignored, as setprofile: is."

	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> _settraceallthreads: tracefunc [
	"Accepted and ignored, as settrace: is."

	^ None

]

{ #category : 'Grail-Accessors' }
sys >> _stdlib_dir [
	"The directory Grail's standard library is read from, grailDir/src/python/
	stdlib, as CPython's sys._stdlib_dir is the directory of its own
	(Python/sysmodule.c).  importlib._bootstrap's
	FrozenImporter._resolve_filename names a frozen module's file under it,
	and _imp reads a frozen module's source from there.  None when no grailDir
	resolves, as CPython answers None when it knows no stdlib directory.

	Answered when read, not stored at sys's initialization, which the import
	machinery itself provokes before importlib can be asked anything."

	| dir |
	dir := importlib @env0:grailDir.
	dir == nil ifTrue: [^ None].
	^ dir @env0:asString @env0:, '/src/python/stdlib'

]

{ #category : 'Grail-Built-in Functions' }
sys >> _unraisablehook: positional kw: keywords [
	"Every call of sys.unraisablehook and sys.__unraisablehook__ but the
	one-argument sys.unraisablehook(x), which compiles to unraisablehook: --
	one argument, or CPython's refusal (Python/clinic/sysmodule.c.h)."

	TypeError @env0:___refuseKeywordsIn___: keywords for: 'sys.unraisablehook'.
	positional @env0:size @env0:= 1 ifFalse: [
		^ TypeError ___signal___: 'sys.unraisablehook() takes exactly one argument ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	^ self unraisablehook: (positional @env0:at: 1)

]

{ #category : 'Grail-Accessors' }
sys >> abiflags [
	^ self ___dataGlobalAt___: #abiflags

]

{ #category : 'Grail-Built-in Functions' }
sys >> addaudithook [
	"addaudithook(hook) - stub, auditing not implemented.  Kept UNARY so that
	reading the attribute stays harmless; a real call, which always carries
	the hook, lands on the varargs ``_addaudithook:kw:'' below and is refused
	there."
	^ None

]

{ #category : 'Grail-Accessors' }
sys >> api_version [
	^ self ___dataGlobalAt___: #api_version

]

{ #category : 'Grail-Accessors' }
sys >> argv [
	^ self ___dataGlobalAt___: #argv

]

{ #category : 'Grail-Built-in Functions' }
sys >> audit [
	"``sys.audit()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the built-in, which refuses it as
	CPython does, or what Python assigned.  This was an accessor answering the
	namespace entry, so the call answered the function itself (#3111).  A read
	of the name is no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #audit) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Accessors' }
sys >> base_exec_prefix [
	^ self ___dataGlobalAt___: #base_exec_prefix

]

{ #category : 'Grail-Accessors' }
sys >> base_prefix [
	^ self ___dataGlobalAt___: #base_prefix

]

{ #category : 'Grail-Built-in Functions' }
sys >> breakpoint [
   "Signal a Smalltalk Halt that will be signalled with _signalToDebugger, to be handled by the
    controlling GCI debugger.  Exception handlers on the stack will not be executed.

    Python invocation is like
      sys.breakpoint()

    AN INSTANCE METHOD, because ``sys'' in Python is the module OBJECT and an
    attribute read resolves against it.  This was a classmethod, so the method
    existed and was unreachable from the only place that calls it: pdb's
    set_trace() -- the default breakpointhook's target -- did ``sys.breakpoint()''
    and got ``'sys' object has no attribute 'breakpoint'.  Did you mean:
    'breakpointhook'?''.  So a bare breakpoint() with $PYTHONBREAKPOINT unset,
    which is the ordinary way to use it, raised an AttributeError naming the
    hook it had just come through.  Every other sys function here is an
    instance method for the same reason.

    A FUNCTION, filed with the others.  Filed as a value accessor, a plain
    read of sys.breakpoint performed it and halted the gem (#1233), and an
    assigned function never reached ``sys breakpoint'' (#1973)."
   self @env0:pause

]

{ #category : 'Grail-Accessors' }
sys >> builtin_module_names [
	^ self ___dataGlobalAt___: #builtin_module_names

]

{ #category : 'Grail-Accessors' }
sys >> byteorder [
	^ self ___dataGlobalAt___: #byteorder

]

{ #category : 'Grail-Built-in Functions' }
sys >> call_tracing [
	"``sys.call_tracing()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the built-in, which refuses it as
	CPython does, or what Python assigned.  This was an accessor answering the
	namespace entry, so the call answered the function itself (#3111).  A read
	of the name is no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #call_tracing) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> call_tracing: func _: args [
	"call_tracing(func, args) - call function (tracing not implemented).
	args must be a tuple, as argument clinic checks it."

	(args @env0:isKindOf: tuple) ifFalse: [
		^ TypeError ___signal___: 'call_tracing() argument 2 must be tuple, not '
			@env0:, ((Python @env0:at: #bytes) ___pyTypeNameOf___: args)].
	^ func value: args value: nil

]

{ #category : 'Grail-Accessors' }
sys >> copyright [
	^ self ___dataGlobalAt___: #copyright

]

{ #category : 'Grail-Built-in Functions' }
sys >> displayhook: value [
	"displayhook(value) -- CPython's sys_displayhook (Python/sysmodule.c:751-810):
	nothing for None; otherwise builtins._ is cleared, repr(value) and a
	newline go to sys.stdout, and builtins._ is set to the value.  A
	sys.stdout that is gone or None is ``lost sys.stdout''.

	It used to write the Smalltalk printString straight to the gem's stdout,
	so a REDIRECTED sys.stdout -- doctest's _SpoofOut, captured_stdout() --
	never saw anything, and the text was not the repr anyway.  Writing through
	print() is what fixes the first: print resolves sys.stdout at call time."

	| b |
	value == None ifTrue: [^ None].
	b := builtins @env1:instance.
	b @env1:___pyAttrStore___: #'_' put: None.
	(self ___requiredAttribute___: #stdout) == None ifTrue: [
		^ RuntimeError ___signal___: (self @env0:class ___lostAttributeMessageFor: #stdout)].
	b @env1:_print: { b @env1:repr: value } kw: nil.
	b @env1:___pyAttrStore___: #'_' put: value.
	^ None

]

{ #category : 'Grail-Accessors' }
sys >> dont_write_bytecode [
	^ self ___dataGlobalAt___: #dont_write_bytecode

]

{ #category : 'Grail-Built-in Functions' }
sys >> exc_info [
	"exc_info() -> (type, value, traceback) of the exception currently being
	handled in this session (set by TryAst around an except handler), or
	(None, None, None) outside any except block.  Grail populates a real
	traceback for comprehension iterator-protocol errors today; other raises
	still carry an empty (None) traceback until general traceback population
	lands."

	| e |
	e := BaseException @env0:___handledException___.
	e ifNil: [ ^ tuple @env0:withAll: {None. None. None} ].
	^ tuple @env0:withAll: { e @env0:class. e. e @env1:__traceback__ }

]

{ #category : 'Grail-Built-in Functions' }
sys >> excepthook [
	"``sys.excepthook()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the hook, which refuses it as CPython
	does, or what Python assigned.  This was an accessor answering the namespace
	entry, so the call answered the hook itself (#3537).  A read of the name is
	no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #excepthook) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> excepthook: excType _: excValue _: excTb [
	"sys.excepthook(type, value, traceback), and sys.__excepthook__, which is
	the same function: the exception and its traceback printed to sys.stderr,
	as CPython's PyErr_Display prints them through the traceback module
	(Python/pythonrun.c:1132-1218).  A traceback handed in goes onto an
	exception that has none, which is what makes it print (bpo-18776), and a
	None sys.stderr prints nothing.  A value that is not an exception is not
	raised about: CPython's fallback printer reports it on sys.stderr in one
	line, and the hook answers None.

	It logged ``'Exception: ', excValue printString'' to the GCI server log
	instead: nothing reached sys.stderr, and that printString is env 1, which
	no exception understands, so every call was an uncatchable
	MessageNotUnderstood (test_exceptions test_unhandled, test_issue45826)."

	| file printException |
	file := self ___pyAttrLoad___: #stderr.
	file == None ifTrue: [^ None].
	(excValue @env0:isKindOf: BaseException) ifFalse: [
		^ self ___printInvalidExceptionValue___: excValue on: file].
	((excValue @env0:isKindOf: BaseException) and: [excTb ~~ None
		and: [excValue __traceback__ == None]]) ifTrue: [excValue with_traceback: excTb].
	printException := (((Python @env0:at: #builtins) @env1:instance)
		@env1:___import__: { 'traceback' } kw: nil) ___pyAttrLoad___: #print_exception.
	printException
		value: { excValue }
		value: ((PyDict @env0:new) @env0:at: 'file' put: file; yourself).
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> exception [
	"exception() -> the exception instance currently being handled (CPython
	3.11+), or None outside any except block."

	^ (BaseException @env0:___handledException___) ifNil: [ None ]

]

{ #category : 'Grail-Accessors' }
sys >> exec_prefix [
	^ self ___dataGlobalAt___: #exec_prefix

]

{ #category : 'Grail-Accessors' }
sys >> executable [
	^ self ___dataGlobalAt___: #executable

]

{ #category : 'Grail-Built-in Functions' }
sys >> exit [
	"exit() -> 0-arg fast path.  NO constructor argument, so ``args'' is the
	EMPTY tuple and ``code'' is None -- CPython's sys_exit() calls
	PyErr_SetObject(PyExc_SystemExit, NULL) when unpacking finds no argument.

	Not ``___signal___: 0''.  That filled args with ``(0,)'' and made code 0,
	and both 0 and None mean success to a shell -- so the difference was
	invisible until something READ code, and then ``if e.code is None'' (the
	documented test for ``exited without a status'', and what a
	``sys.exit(main())'' wrapper branches on) took the wrong arm.  It also put
	a spurious ``0'' in the repr: ``SystemExit(0)'' where CPython renders
	``SystemExit()''.

	___signalNew___:kw: rather than ___signal___:, because ___signal___: always
	builds a 1-element args tuple from its argument and there is no argument to
	give it here."
	^ SystemExit ___signalNew___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> exit: code [
	"exit(code) -> 1-arg fast path; ___raiseSystemExitFor___: says how the
	argument becomes the exception."
	^ self ___raiseSystemExitFor___: code

]

{ #category : 'Grail-Accessors' }
sys >> flags [
	^ self ___dataGlobalAt___: #flags

]

{ #category : 'Grail-Accessors' }
sys >> float_info [
	^ self ___dataGlobalAt___: #float_info

]

{ #category : 'Grail-Accessors' }
sys >> float_repr_style [
	^ self ___dataGlobalAt___: #float_repr_style

]

{ #category : 'Grail-Built-in Functions' }
sys >> get_asyncgen_hooks [
	"Answers the (firstiter, finalizer) pair -- a plain 2-tuple where CPython
	answers a named one; the loop machinery only unpacks it positionally."

	^ { (SessionTemps @env0:current @env0:at: #'GrailAsyncgenFirstiter' otherwise: None).
		(SessionTemps @env0:current @env0:at: #'GrailAsyncgenFinalizer' otherwise: None) }

]

{ #category : 'Grail-Built-in Functions' }
sys >> get_coroutine_origin_tracking_depth [
	"get_coroutine_origin_tracking_depth() -> how many frames a new coroutine
	records in cr_origin; 0, the default, records nothing."

	^ PythonCoroutine @env1:___originTrackingDepth___

]

{ #category : 'Grail-Built-in Functions' }
sys >> get_int_max_str_digits [
	"get_int_max_str_digits() -> the per-session limit on the number of
	digits in an int<->str conversion (CPython's default is 4300; 0 means
	no limit).  Stored in SessionTemps so it resets per session and never
	commits to the DB."
	^ (SessionTemps @env0:current) @env0:at: #GrailIntMaxStrDigits ifAbsent: [4300]

]

{ #category : 'Grail-Built-in Functions' }
sys >> getallocatedblocks [
	"getallocatedblocks() -> 0 (GemStone manages memory differently)"
	^ 0

]

{ #category : 'Grail-Built-in Functions' }
sys >> getdefaultencoding [
	"getdefaultencoding() -> 'utf-8'"
	^ 'utf-8'

]

{ #category : 'Grail-Built-in Functions' }
sys >> getfilesystemencodeerrors [
	"getfilesystemencodeerrors() -> 'surrogateescape'"
	^ 'surrogateescape'

]

{ #category : 'Grail-Built-in Functions' }
sys >> getfilesystemencoding [
	"getfilesystemencoding() -> 'utf-8'"
	^ 'utf-8'

]

{ #category : 'Grail-Built-in Functions' }
sys >> getprofile [
	"getprofile() -> None"
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> getrecursionlimit [
	"getrecursionlimit() -> int: CPython's 1000, or what setrecursionlimit was
	given in this session.  It is not how deep a call can go; see there."

	^ SessionTemps @env0:current @env0:at: #GrailRecursionLimit otherwise: 1000

]

{ #category : 'Grail-Built-in Functions' }
sys >> getrefcount [
	"``sys.getrefcount()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the built-in, which refuses it as
	CPython does, or what Python assigned.  This was an accessor answering the
	namespace entry, so the call answered the function itself (#3111).  A read
	of the name is no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #getrefcount) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> getrefcount: obj [
	"getrefcount(object) -> 1 (GemStone uses GC, not refcounting)"
	^ 1

]

{ #category : 'Grail-Built-in Functions' }
sys >> getsizeof [
	"``sys.getsizeof()'', which Python code compiles to this send: a call with no
	arguments of what the name holds -- the built-in, which refuses it as
	CPython does, or what Python assigned.  This was an accessor answering the
	namespace entry, so the call answered the function itself (#3111).  A read
	of the name is no call: it answers the entry (___functionHandleFor___:)."

	^ (self ___pyAttrLoad___: #getsizeof) ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> getsizeof: obj [
	"getsizeof(obj) -> 1-arg fast path."
	^ self _getsizeof: { obj } kw: nil

]

{ #category : 'Grail-Built-in Functions' }
sys >> getswitchinterval [
	"getswitchinterval() -> float.  The thread switch interval in seconds,
	CPython's 0.005 default unless setswitchinterval changed it.

	Grail's threads are cooperative GsProcess green threads, so the value does
	not drive a preemption timer the way CPython's does -- but it has to
	round-trip, because test code saves it, lowers it to shake out races, and
	restores it (test.support.setswitchinterval).  Answering nothing at all
	made that an AttributeError before the test under it ever ran.

	Session-local, matching set_int_max_str_digits: the setting belongs to the
	running session, not the committed image."

	^ (SessionTemps @env0:current) @env0:at: #GrailSwitchInterval ifAbsent: [0.005]

]

{ #category : 'Grail-Built-in Functions' }
sys >> gettrace [
	"gettrace() -> None"
	^ None

]

{ #category : 'Grail-Accessors' }
sys >> hash_info [
	^ self ___dataGlobalAt___: #hash_info

]

{ #category : 'Grail-Accessors' }
sys >> hexversion [
	^ self ___dataGlobalAt___: #hexversion

]

{ #category : 'Grail-Accessors' }
sys >> implementation [
	"A types.SimpleNamespace, as CPython's is: CPython's types.py names the class
	by asking for this object's type.  It was the sys_implementation module
	itself, under the class's name, so it repr'd as a module, hashed, and had a
	__name__.

	Built at the first read, because the class is written in Python (_types.py)
	and cannot be had while sys initializes.  Read from inside _types' own
	import, it is still the module."

	| value cls names keywords |
	value := self ___dataGlobalAt___: #implementation.
	(value @env0:isKindOf: sys_implementation) ifFalse: [^ value].
	cls := importlib ___typesAttribute___: #SimpleNamespace.
	cls == nil ifTrue: [^ value].
	names := #(#name #'cache_tag' #version #hexversion #'_multiarch'
		#'supports_isolated_interpreters').
	keywords := dict ___new___.
	names @env0:do: [:each |
		keywords __setitem__: each @env0:asString _: (value @env0:dynamicInstVarAt: each)].
	value := cls ___pyCallValue___: #() kw: keywords.
	self ___dataGlobalAt___: #implementation put: value.
	^ value

]

{ #category : 'Grail-Initialization' }
sys >> initialize [
	"Initialize all module attributes with their default values"

	| displayhook excepthook breakpointhook unraisablehook |
	self
		initialize_version_info;
		initialize_platform_info;
		initialize_path_info;
		initialize_runtime_info;
		yourself.
	"Store original hooks as dunder attributes (BoundMethod wraps the
	receiver + selector so the hook can be called as a first-class value)."
	"breakpointhook is stored in the module dict, NOT answered by an accessor
	method: a test replaces it (``sys.breakpointhook = my_mock'') and the
	replacement has to be what the next breakpoint() finds.  Both names start
	as the same BoundMethod, whose fixed-arity probe misses -- there is no
	unary ``breakpointhook'' method any more -- so it lands on the varargs
	_breakpointhook:kw: below."
	breakpointhook := BoundMethod receiver: self selector: #breakpointhook everyCallTo: #'_breakpointhook:kw:'.
	self @env0:at: #breakpointhook put: breakpointhook.
	self @env0:at: #__breakpointhook__ put: breakpointhook.
	displayhook := BoundMethod receiver: self selector: #displayhook everyCallTo: #'_displayhook:kw:'.
	excepthook := BoundMethod receiver: self selector: #excepthook everyCallTo: #'_excepthook:kw:'.
	self @env0:at: #__displayhook__ put: displayhook.
	self @env0:at: #__excepthook__ put: excepthook.
	unraisablehook := BoundMethod receiver: self selector: #unraisablehook everyCallTo: #'_unraisablehook:kw:'.
	self @env0:at: #__unraisablehook__ put: unraisablehook.
	self @env0:at: #unraisablehook put: unraisablehook.
	"THE UNDECORATED NAMES NEED SEEDING TOO.  In CPython ``sys.excepthook''
	starts out identical to ``sys.__excepthook__'' -- ``sys.excepthook is
	sys.__excepthook__'' is True on a fresh interpreter -- and a program reads
	it to CHAIN: the documented way to install a handler is

	    previous = sys.excepthook
	    sys.excepthook = lambda *arguments: my_handler(previous, *arguments)

	Only the dunder twins were seeded here, while ``excepthook'' and
	``displayhook'' kept accessor methods that read a key nobody had put.  So
	the read raised a raw Smalltalk LookupError (error 2021,
	rtErrKeyNotFound) -- not an AttributeError, and therefore invisible to
	``except AttributeError'' and uncatchable from Python.  The chaining read
	above took the whole program down.

	ASSIGNMENT WAS NEVER THE PROBLEM: ``sys.excepthook = handler'' stores a
	dynamic instance variable which the read then finds, so the two round-trip
	correctly.  It is only the read BEFORE any assignment that had nothing to
	find.  breakpointhook was already seeded for the neighbouring reason its
	comment gives, which is why it alone survived."
	self @env0:at: #displayhook put: displayhook.
	self @env0:at: #excepthook put: excepthook.
	"displayhook has NO unary accessor, deliberately, and that is not a
	symmetry slip.  It owns a one-argument call form ``displayhook: value'',
	and a unary getter beside a one-argument method is exactly the shape
	___mayDispatchToSetter___ reads as a getter/setter PAIR -- so
	``sys.displayhook = my_handler'' dispatched to the CALL form and tried to
	DISPLAY the handler instead of installing it, dying inside printString
	with an uncatchable MessageNotUnderstood.

	excepthook keeps its unary method safely because its call form takes three
	arguments (``excepthook:_:_:''), which is not setter-shaped; breakpointhook
	had already lost its accessor for the neighbouring reason its comment
	gives.  The dict entry seeded just above is what answers the read now.
	The unary methods left, excepthook's and the dunder names', are the call
	without arguments, not accessors (#3537).

	What the dict entries hold sends EVERY call to the varargs form
	(_excepthook:kw:, _displayhook:kw:), which checks the arguments as
	CPython's clinic does: a zero-argument ``sys.__excepthook__()'' reached
	the fixed-arity accessor instead and answered the hook itself.  The plain
	name is seeded with the same object as its dunder twin, so ``sys.excepthook is
	sys.__excepthook__'' holds as it does in CPython." 
	"``audit'' is stored the same way and for the same reason: without a dict
	entry ``sys.audit()'' -- the zero-argument call CPython rejects with a
	TypeError -- fell through attribute lookup and raised a LookupError on the
	module dict instead.  It also makes ``hook = sys.audit'' a callable value."
	self @env0:at: #audit put: (BoundMethod receiver: self selector: #audit everyCallTo: #'_audit:kw:').
	"getrefcount and call_tracing had the excepthook defect exactly: an
	accessor reading a key nobody had put, so even ``getattr(sys,
	'getrefcount', None)'' raised the uncatchable LookupError -- and
	numpy.testing makes that read at import, so no numpy test module loaded.
	Seeded rather than the accessors removed: Rowan's reload cannot delete an
	env-1 method (it looks the method up in env 0).

	getsizeof had the same accessor and no entry (#3111).  The attribute read
	never reached the accessor, so ``sys.getsizeof'' worked, but a read
	through the namespace -- vars(sys)['getsizeof'], .get, .values() and
	.items() -- performs every accessor (module >> ___globalAt___:otherwise:),
	and the missing key ended the program: any walk over the loaded modules'
	namespaces stopped at sys.

	A BoundMethod of the name alone sent a zero-argument call to the unary
	method of that name, which was an accessor and answered the function
	itself, where CPython raises TypeError -- as the excepthook note above
	says of its own accessor.  So every call goes to the varargs form, which
	checks the arguments as CPython does, and the unary methods are now the
	zero-argument call itself."
	self @env0:at: #getrefcount put: (BoundMethod receiver: self selector: #getrefcount everyCallTo: #'_getrefcount:kw:').
	self @env0:at: #call_tracing put: (BoundMethod receiver: self selector: #call_tracing everyCallTo: #'_call_tracing:kw:').
	self @env0:at: #getsizeof put: (BoundMethod receiver: self selector: #getsizeof everyCallTo: #'_getsizeof:kw:').

]

{ #category : 'Grail-Initialization' }
sys >> initialize_path_info [
	"Initialize path-related attributes using GemStone info.

	sys.path is populated in CPython's ORDER, but from GRAIL-OWNED sources only:

	  0. the running script's directory -- installed separately, by
	     ``importlib class >> ___installScriptDir___:'', because a bare session
	     has no script and sys is initialised long before one runs;
	  1. $PYTHONPATH;
	  2. an active $VIRTUAL_ENV's site-packages;
	  3. Grail's own user site directory ($GRAIL_SITE_PACKAGES, else
	     ~/.grail/site-packages), when it exists.

	This used to be an EMPTY list, so ``pip install X; import X'' could not work
	at all -- every caller had to write sys.path.append() by hand, which nobody
	does in CPython.  The host CPython's own site-packages stay out; see
	___grailVenvSiteDirs___ for why.

	Nothing here can shadow Grail's stdlib: ``importlib class >>
	___moduleNameToPath___:'' searches sys.path LAST, deliberately, so a caller's
	directory cannot displace Grail's own ``os'' or ``traceback''."

	| gsVersionReport gemNativeCodePath dirs pathList sitePackages userSite spList metaPath hooks |
	gsVersionReport := System @env0:gemVersionReport.
	gemNativeCodePath := gsVersionReport @env0:at: 'gemNativeCodePath' ifAbsent: [''].
	self @env0:at: #prefix put: gemNativeCodePath.
	self @env0:at: #exec_prefix put: gemNativeCodePath.
	self @env0:at: #base_prefix put: gemNativeCodePath.
	self @env0:at: #base_exec_prefix put: gemNativeCodePath.
	self @env0:at: #executable put: self ___grailExecutable___.
	self @env0:at: #_base_executable put: (self @env0:at: #executable).
	sitePackages := (sys ___hasInterpreterOption___: 'S')
		ifTrue: [#()]
		ifFalse: [self ___grailVenvSiteDirs___].
	userSite := (sys ___hasInterpreterOption___: 'IsS')
		ifTrue: [nil]
		ifFalse: [self ___grailUserSiteDir___].
	dirs := OrderedCollection @env0:new.
	self ___grailPythonPathDirs___ @env0:do: [:d |
		(dirs @env0:includes: d) ifFalse: [dirs @env0:add: d]].
	sitePackages @env0:do: [:d |
		(dirs @env0:includes: d) ifFalse: [dirs @env0:add: d]].
	"The user site goes ON the path only when the directory EXISTS -- CPython's
	rule for a site directory -- but it is REPORTED either way, because
	site.getusersitepackages() answers WHERE TO INSTALL, which is exactly what a
	caller needs before the directory is made."
	((userSite ~~ nil) @env0:and: [(GsFile @env0:isServerDirectory: userSite) == true])
		ifTrue: [(dirs @env0:includes: userSite) ifFalse: [dirs @env0:add: userSite]].
	pathList := list ___new___.
	dirs @env0:do: [:d | pathList @env0:add: d].
	self @env0:at: #path put: pathList.
	"Read by the ``site'' module (src/python/stdlib/site.py) so that it reports
	GRAIL's directories rather than the host CPython's -- one source of truth
	instead of two implementations of the same rules."
	spList := list ___new___.
	sitePackages @env0:do: [:d | spList @env0:add: d].
	self @env0:at: #'__grail_site_packages__' put: spList.
	self @env0:at: #'__grail_user_site__' put:
		(userSite == nil ifTrue: [None] ifFalse: [userSite]).
	"Given zipimport.zipimporter at its first read: see sys >> path_hooks."
	hooks := list ___new___.
	self @env0:at: #path_hooks put: hooks.
	SessionTemps @env0:current @env0:at: #GrailUnseededPathHooks put: hooks.
	self @env0:at: #path_importer_cache put: (KeyValueDictionary @env0:new).
	"sys.meta_path is CONSULTED now (PEP 302/451 -- importlib class >>
	___findViaMetaPath___:), and its first entry is PINNED to Grail's own
	finder, the same way CPython pins BuiltinImporter ahead of PathFinder.
	That entry -- not the search order -- is what keeps a caller's finder from
	shadowing Grail's ``os'' or ``traceback''; see GrailBuiltinImporter's class
	comment for the CPython behaviour it was measured against.  It is an
	ordinary list entry, and REMOVING it is the opt-out: a caller who pops it
	gets CPython's behaviour with BuiltinImporter deleted, which is to say, no
	protection.  Re-ordering does not opt out -- ___findViaMetaPath___: asks
	this finder first wherever it sits, because ``meta_path.insert(0, f)'' is
	the ordinary spelling of ``ask mine first'' and must not silently displace
	Grail's own stdlib."
	metaPath := list ___new___.
	metaPath @env0:add: (GrailBuiltinImporter @env0:new).
	self @env0:at: #meta_path put: metaPath.
	"Given importlib.machinery.PathFinder at its first read: see sys >> meta_path."
	SessionTemps @env0:current @env0:at: #GrailUnseededMetaPath put: metaPath.
	self @env0:at: #pycache_prefix put: None.
	self @env0:at: #dont_write_bytecode put: true.

]

{ #category : 'Grail-Initialization' }
sys >> initialize_platform_info [
	"Initialize platform-related attributes using GemStone system info"
	| osName cpuArch |
	osName := System @env0:gemVersionAt: #osName.
	cpuArch := System @env0:gemVersionAt: #cpuArchitecture.
	self @env0:at: #platform put: ((osName @env0:= 'Darwin')
		ifTrue: ['darwin']
		ifFalse: [(osName @env0:= 'Linux')
			ifTrue: ['linux']
			ifFalse: [(osName @env0:= 'SunOS')
				ifTrue: ['sunos']
				ifFalse: [(osName @env0:= 'AIX')
					ifTrue: ['aix']
					ifFalse: [osName @env0:asLowercase]]]]).
	self @env0:at: #byteorder put: ((cpuArch @env0:= 'SPARC')
		ifTrue: ['big']
		ifFalse: ['little']).
	"PY_SSIZE_T_MAX of a 64-bit CPython, which is what code compares against:
	test_grammar's ``maxsize == 9223372036854775807'' branch, _pydecimal's choice
	of MAX_PREC.  It was SmallInteger maximumValue, 2^60-1, which no platform
	CPython runs on reports; Grail's ints are unbounded, so the larger value
	costs nothing where it is only a number, and the places that bound an index
	by it read it from here."
	self @env0:at: #maxsize put: 16r7FFFFFFFFFFFFFFF.
	self @env0:at: #maxunicode put: 16r10FFFF.
	self @env0:at: #platlibdir put: 'lib'.
	self @env0:at: #float_repr_style put: 'short'.
	"The ABI tag a POSIX CPython carries in its extension module names
	(Python/sysmodule.c:3897): empty for a release build with the GIL and no
	debug, which is the build sys.flags and sys._is_gil_enabled describe."
	self @env0:at: #abiflags put: ''.

]

{ #category : 'Grail-Initialization' }
sys >> initialize_runtime_info [
	"Initialize runtime information attributes from GemStone"
	| cmdArgs argvArgs |
	cmdArgs := System @env0:commandLineArguments.
	"``sys.orig_argv'' IS the interpreter's own command line in CPython
	(``python3 app.py a'' answers ['python3','app.py','a']), so the raw topaz
	arguments are the faithful value for it and are kept.

	``sys.argv'' is NOT that: CPython's launcher strips its own name and its own
	options and leaves the SCRIPT plus the script's arguments.  Grail fed the raw
	topaz command line to BOTH, so a script run by ./grail saw sys.argv[0] =
	'topaz' and sys.argv[1] = '-lq'.  That is not cosmetic -- the ordinary
	``dest = sys.argv[1]'' idiom then created a directory literally named ``-lq''.
	___argvFromCommandLine___: answers the CPython shape for a ./grail launch and
	nil for every other topaz session, whose argv is left exactly as it was."
	argvArgs := sys ___argvFromCommandLine___: cmdArgs.
	argvArgs == nil ifTrue: [argvArgs := cmdArgs].
	self ___dataGlobalAt___: #argv put: (list ___new___).
	self @env0:at: #orig_argv put: (list ___new___).
	argvArgs @env0:do: [:arg |
		(self ___dataGlobalAt___: #argv) append: (sys ___decodedArgument___: arg).
	].
	cmdArgs @env0:do: [:arg |
		(self @env0:at: #orig_argv) append: (sys ___decodedArgument___: arg).
	].
	"``sys.modules'' is served by the instance accessor (-> the session-local
	class-side registry), so do NOT snapshot the dict into a #modules instance
	slot here: a committed/deployed sys instance would otherwise pin a stale
	deploy-time dict (the canonical sys.modules seam)."
	"``sys.builtin_module_names'': the modules Grail implements in Smalltalk,
	the ones whose spec is built-in and whose loader is BuiltinImporter.  A
	constant, as CPython's is compiled into the interpreter, and kept in step
	by SysTestCase >> testBuiltinModuleNamesAreTheSmalltalkModules, which
	derives the set the way importlib class >> lookupModule: finds them: a
	module class in the Python dictionary under its own module name, not
	shadowed by a .py file.  The C shim's modules (_sre, _bisect, ...) are among
	them, as _sre is in every CPython and the others are in one built so: they
	have no file of their own, and their spec says built-in (#3603).
	It used to name eight modules, two of which (fractions, importlib) are .py
	files, so BuiltinImporter and _imp.is_builtin refused zlib, json and every
	other module whose own spec says built-in (#3448)."
	self @env0:at: #builtin_module_names put: (tuple @env0:withAll: {
		'_bisect'. '_crc32c'. '_grail_openssl'. '_json'. '_posixsubprocess'. '_random'.
		'_shimtest'. '_socket'. '_sre'. '_statistics'. '_thread'. '_weakref'. 'builtins'. 'cmath'. 'copyreg'. 'datetime'.
		'enum'. 'functools'. 'gc'. 'gemstone'. 'grail'. 'grp'. 'html'. 'io'. 'itertools'. 'math'.
		'numbers'. 'posix'. 'pwd'. 'resource'. 'secrets'. 'struct'. 'sys'. 'time'. 'unicode_names'.
		'warnings'. 'zlib'}).
	"CPython's ``sys.stdlib_module_names'' is a BUILD-TIME CONSTANT compiled into
	the interpreter, not a runtime scan of the stdlib directory, so vendoring the
	name list is the faithful implementation rather than a shortcut.  The names
	are the 297 of CPython 3.14.6, kept in scripts/cpython_314_stdlib_modules.txt
	-- which is the SOURCE OF TRUTH, shared with scripts/cpython_import_census.py;
	StdlibModuleNamesTestCase fails if this literal drifts from that file.

	It was an empty frozenset, which traceback.py reads to answer ``Did you forget
	to import 'io'?'' for a NameError naming a stdlib module -- so the hint could
	never fire.  Note the list describes PYTHON's standard library, not what Grail
	currently ships (there is no io.py or _io here yet): the hint is advice about
	the language, and a follow-up import of a module Grail lacks fails loudly on
	its own rather than silently."
	self @env0:at: #stdlib_module_names put: (frozenset @env0:withAll: {
		'__future__'. '_abc'. '_aix_support'. '_android_support'.
		'_apple_support'. '_ast'. '_ast_unparse'. '_asyncio'. '_bisect'.
		'_blake2'. '_bz2'. '_codecs'. '_codecs_cn'. '_codecs_hk'.
		'_codecs_iso2022'. '_codecs_jp'. '_codecs_kr'. '_codecs_tw'.
		'_collections'. '_collections_abc'. '_colorize'. '_compat_pickle'.
		'_contextvars'. '_csv'. '_ctypes'. '_curses'. '_curses_panel'.
		'_datetime'. '_dbm'. '_decimal'. '_elementtree'. '_frozen_importlib'.
		'_frozen_importlib_external'. '_functools'. '_gdbm'. '_hashlib'.
		'_heapq'. '_hmac'. '_imp'. '_interpchannels'. '_interpqueues'.
		'_interpreters'. '_io'. '_ios_support'. '_json'. '_locale'. '_lsprof'.
		'_lzma'. '_markupbase'. '_md5'. '_multibytecodec'. '_multiprocessing'.
		'_opcode'. '_opcode_metadata'. '_operator'. '_osx_support'.
		'_overlapped'. '_pickle'. '_posixshmem'. '_posixsubprocess'. '_py_abc'.
		'_py_warnings'. '_pydatetime'. '_pydecimal'. '_pyio'. '_pylong'.
		'_pyrepl'. '_queue'. '_random'. '_remote_debugging'. '_scproxy'. '_sha1'.
		'_sha2'. '_sha3'. '_signal'. '_sitebuiltins'. '_socket'. '_sqlite3'.
		'_sre'. '_ssl'. '_stat'. '_statistics'. '_string'. '_strptime'.
		'_struct'. '_suggestions'. '_symtable'. '_sysconfig'. '_thread'.
		'_threading_local'. '_tkinter'. '_tokenize'. '_tracemalloc'. '_types'.
		'_typing'. '_uuid'. '_warnings'. '_weakref'. '_weakrefset'. '_winapi'.
		'_wmi'. '_zoneinfo'. '_zstd'. 'abc'. 'annotationlib'. 'antigravity'.
		'argparse'. 'array'. 'ast'. 'asyncio'. 'atexit'. 'base64'. 'bdb'.
		'binascii'. 'bisect'. 'builtins'. 'bz2'. 'cProfile'. 'calendar'. 'cmath'.
		'cmd'. 'code'. 'codecs'. 'codeop'. 'collections'. 'colorsys'.
		'compileall'. 'compression'. 'concurrent'. 'configparser'. 'contextlib'.
		'contextvars'. 'copy'. 'copyreg'. 'csv'. 'ctypes'. 'curses'.
		'dataclasses'. 'datetime'. 'dbm'. 'decimal'. 'difflib'. 'dis'. 'doctest'.
		'email'. 'encodings'. 'ensurepip'. 'enum'. 'errno'. 'faulthandler'.
		'fcntl'. 'filecmp'. 'fileinput'. 'fnmatch'. 'fractions'. 'ftplib'.
		'functools'. 'gc'. 'genericpath'. 'getopt'. 'getpass'. 'gettext'. 'glob'.
		'graphlib'. 'grp'. 'gzip'. 'hashlib'. 'heapq'. 'hmac'. 'html'. 'http'.
		'idlelib'. 'imaplib'. 'importlib'. 'inspect'. 'io'. 'ipaddress'.
		'itertools'. 'json'. 'keyword'. 'linecache'. 'locale'. 'logging'. 'lzma'.
		'mailbox'. 'marshal'. 'math'. 'mimetypes'. 'mmap'. 'modulefinder'.
		'msvcrt'. 'multiprocessing'. 'netrc'. 'nt'. 'ntpath'. 'nturl2path'.
		'numbers'. 'opcode'. 'operator'. 'optparse'. 'os'. 'pathlib'. 'pdb'.
		'pickle'. 'pickletools'. 'pkgutil'. 'platform'. 'plistlib'. 'poplib'.
		'posix'. 'posixpath'. 'pprint'. 'profile'. 'pstats'. 'pty'. 'pwd'.
		'py_compile'. 'pyclbr'. 'pydoc'. 'pydoc_data'. 'pyexpat'. 'queue'.
		'quopri'. 'random'. 're'. 'readline'. 'reprlib'. 'resource'.
		'rlcompleter'. 'runpy'. 'sched'. 'secrets'. 'select'. 'selectors'.
		'shelve'. 'shlex'. 'shutil'. 'signal'. 'site'. 'smtplib'. 'socket'.
		'socketserver'. 'sqlite3'. 'sre_compile'. 'sre_constants'. 'sre_parse'.
		'ssl'. 'stat'. 'statistics'. 'string'. 'stringprep'. 'struct'.
		'subprocess'. 'symtable'. 'sys'. 'sysconfig'. 'syslog'. 'tabnanny'.
		'tarfile'. 'tempfile'. 'termios'. 'textwrap'. 'this'. 'threading'.
		'time'. 'timeit'. 'tkinter'. 'token'. 'tokenize'. 'tomllib'. 'trace'.
		'traceback'. 'tracemalloc'. 'tty'. 'turtle'. 'turtledemo'. 'types'.
		'typing'. 'unicodedata'. 'unittest'. 'urllib'. 'uuid'. 'venv'.
		'warnings'. 'wave'. 'weakref'. 'webbrowser'. 'winreg'. 'winsound'.
		'wsgiref'. 'xml'. 'xmlrpc'. 'zipapp'. 'zipfile'. 'zipimport'. 'zlib'.
		'zoneinfo' }).
	self @env0:at: #copyright put: 'Copyright (c) GemTalk Systems LLC. All rights reserved.'.
	self @env0:at: #flags put: PySysFlags @env0:___sysInstance___.
	self @env0:at: #float_info put: PySysFloatInfo @env0:___sysInstance___.
	self @env0:at: #_jit put: (sys__jit instance).
	self @env0:at: #int_info put: PySysIntInfo @env0:___sysInstance___.
	self @env0:at: #hash_info put: PySysHashInfo @env0:___sysInstance___.
	self @env0:at: #thread_info put: PySysThreadInfo @env0:___sysInstance___.
	self @env0:at: #warnoptions put: (list ___new___).
	self @env0:at: #tracebacklimit put: 1000.
	self @env0:at: #ps1 put: '>>> '.
	self @env0:at: #ps2 put: '... '.
	"``sys.stdout'' / ``sys.stderr'' -- writable stream objects, not None.
	Stored under the DUNDER names only: the ``stdout'' / ``stderr'' accessors
	already fall back through ``__stdout__'' / ``__stderr__'', so one entry
	serves both spellings and ``sys.stdout is sys.__stdout__'' holds, while a
	Python-level ``sys.stdout = buf'' still wins because it lands in the module
	instance's dynamic store, which ___pyAttrLoad___ consults FIRST.

	They were None, which is invisible while everything writes with print and
	fatal the moment vendored CPython source writes through the stream object:
	argparse's _print_message SWALLOWED the AttributeError (``--help'' rendered
	and printed nothing), traceback.print_exc raised it.  See PyConsoleStream
	for where the writes go and for why print does not change route."
	self @env0:at: #__stdout__ put: (PyConsoleStream @env0:___named___: '<stdout>').
	self @env0:at: #__stderr__ put: (PyConsoleStream @env0:___named___: '<stderr>').
	self @env0:at: #__stdin__ put: (PyConsoleStream @env0:___named___: '<stdin>').

]

{ #category : 'Grail-Initialization' }
sys >> initialize_version_info [
	"Initialize version-related attributes using GemStone version info"
	| gsVersion gsVersionReport grailVersion |
	gsVersionReport := System @env0:gemVersionReport.
	gsVersion := gsVersionReport @env0:at: #gsVersion ifAbsent: ['unknown'].
	grailVersion := '0.1.0'.
	self @env0:at: #version put: (((('Grail ' @env0:, grailVersion) @env0:, ' (GemStone/S ') @env0:, gsVersion) @env0:, ')').
	"version_info reports the CPython language level Grail emulates —
	packages (Django's PY310..PY314 gates, typing backports) branch on
	it, and the pre-3.10 branches assume interpreter features Grail
	never had.  The Grail release number stays in the version string."
	self @env0:at: #version_info put: (sys_version_info @env0:withAll: {3. 14. 0. 'final'. 0}).
	self @env0:at: #api_version put: 0.
	self @env0:at: #hexversion put: 16r030E00F0.
	self @env0:at: #implementation put: (sys_implementation instance).

]

{ #category : 'Grail-Accessors' }
sys >> int_info [
	^ self ___dataGlobalAt___: #int_info

]

{ #category : 'Grail-Built-in Functions' }
sys >> intern: aString [
	"intern(string) -> the canonical str equal to aString.

	This answered ``aString asSymbol asString'', a NEW string each call, so
	``sys.intern(a) is sys.intern(b)'' was never true -- which is the whole
	contract.  The canonical strings now live in one session table, shared with
	the key reads of an instance __dict__ (Symbol >> ___pyInterned___), so an
	interned name is also identical to the attribute key it names.

	CPython refuses a non-str and a str SUBCLASS.  A str holding lone
	surrogates cannot become a Symbol, so it is answered as it is."

	(aString @env0:isKindOf: CharacterCollection) ifFalse: [
		(aString @env0:isKindOf: PyStrSurrogate) ifTrue: [^ aString].
		^ TypeError ___signal___: 'intern() argument must be str, not '
			@env0:, aString ___pyTypeNameForError___ @env0:asString].
	((aString @env0:class @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
			environmentId: 1) @env0:notNil
		or: [aString @env0:___foreignProxy___ @env0:notNil]) ifTrue: [
		^ TypeError ___signal___: 'can''t intern ' @env0:, aString ___pyTypeNameForError___ @env0:asString].
	^ (aString @env0:asSymbol) @env0:___pyInternedAs___:
		((aString @env0:isKindOf: Symbol) ifTrue: [aString @env0:asString] ifFalse: [aString])

]

{ #category : 'Grail-Built-in Functions' }
sys >> is_finalizing [
	"is_finalizing() -> False"
	^ false

]

{ #category : 'Grail-Built-in Functions' }
sys >> is_remote_debug_enabled [
	"is_remote_debug_enabled() -> False.  New in 3.14 (PEP 768): whether a
	debugger may attach to this process through sys.remote_exec.  Grail has no
	remote_exec, so it never is.  test.support's support_remote_exec_only
	asks it while decorating, so test_sys could not even be imported."

	^ false

]

{ #category : 'Grail-Accessors' }
sys >> meta_path [
	"CPython's sys.meta_path is [BuiltinImporter, FrozenImporter,
	PathFinder], and PathFinder's place is what lets a caller choose when its
	finder is asked: inserted before it, ahead of the sys.path search;
	appended, only for what that search misses.  Grail's starts as
	[GrailBuiltinImporter], and is given importlib.machinery.PathFinder at
	its FIRST READ, as sys.path_hooks is given zipimporter: importlib.machinery
	is Python, which cannot be imported while sys initializes.  Only that list,
	once a session (SessionTemps #GrailUnseededMetaPath holds it until then):
	a list assigned before any read is the caller's, and is left as it is.

	The entry is remembered (#GrailMetaPathFinder, importlib class >>
	___pathFinderEntry___), and the import asks the finders after it only
	once the native search has missed (importlib class >>
	___findViaMetaPathAfterPath___:, #3091).  An append can only follow a
	read, so a finder appended by Python always lands after the entry.  A
	machinery that cannot be imported leaves the list as it was."

	| finders temps pristine pf |
	finders := self ___dataGlobalAt___: #meta_path.
	temps := SessionTemps @env0:current.
	pristine := temps @env0:at: #GrailUnseededMetaPath otherwise: nil.
	(pristine @env0:notNil and: [pristine == finders]) ifTrue: [
		temps @env0:removeKey: #GrailUnseededMetaPath.
		pf := [(((builtins @env0:___instance___) ___import__: { 'importlib.machinery' } kw: nil)
				___pyAttrLoad___: #machinery) ___pyAttrLoad___: #PathFinder]
			@env0:on: AbstractException do: [:ex |
				(ex @env0:isKindOf: Notification) ifTrue: [ex @env0:pass].
				ex @env0:return: nil].
		pf @env0:isNil ifFalse: [
			temps @env0:at: #GrailMetaPathFinder put: pf.
			finders append: pf]].
	^ finders

]

{ #category : 'Grail-Accessors' }
sys >> modules [
	"The Python-level ``sys.modules'' read.  Delegates to the class-side
	registry (SESSION-LOCAL, SessionTemps #GrailSysModules) so EVERY holder
	of a sys instance -- cold session-loaded modules AND canonical/deployed
	modules -- sees the SAME session dict.

	Without this instance accessor, ``sys.modules'' fell through
	``___pyAttrLoad___'' to the instance's captured ``#modules'' slot.  A
	deployed module (e.g. pickle) warm-binds a COMMITTED module instance whose
	``import sys'' global points at the DEPLOY session's sys instance, whose
	slot pins the DEPLOY session's (stale, committed) dict -- so the deployed
	module's ``sys.modules'' never saw a module the CURRENT session cold-loaded
	(via loadModuleFromPath:).  That broke pickle-by-reference of a cold class
	under canonical mode: pickle._find_global did ``sys.modules.get(modname)''
	against the stale dict.  Because method lookup is dynamic, this accessor
	shadows the stale slot even on a committed sys instance.

	A Python ``sys.modules = d'' is what this answers instead (issue #1973),
	as in CPython, where the attribute is rebound while the import system
	keeps its own registry -- here the class-side ``sys modules'', which
	importlib reads directly."

	^ self ___assignedGlobalAt___: #modules otherwise: [sys modules]

]

{ #category : 'Grail-Accessors' }
sys >> path_hooks [
	"CPython's sys.path_hooks starts as [zipimporter, FileFinder's hook].
	Grail's native search plays FileFinder, for directories, so the hook it
	lacks is zipimport.zipimporter -- and zipimport is Python, which cannot be
	imported while sys initializes.  So the list sys makes starts empty and is
	given zipimporter at its FIRST READ, as sys.implementation becomes a
	SimpleNamespace at its first read.  Only that list, once a session
	(SessionTemps #GrailUnseededPathHooks holds it until then): a list
	assigned before any read is the caller's, and is left as it is.

	Nothing in a module's build reads this.  importlib class >>
	___findViaPathHooks___: does, once the native search has missed, and so do
	pkgutil.get_importer and runpy.  A zipimport that cannot be imported leaves
	the list empty, which is what this answered before."

	| hooks temps pristine hook |
	hooks := self ___dataGlobalAt___: #path_hooks.
	temps := SessionTemps @env0:current.
	pristine := temps @env0:at: #GrailUnseededPathHooks otherwise: nil.
	(pristine @env0:notNil and: [pristine == hooks]) ifTrue: [
		temps @env0:removeKey: #GrailUnseededPathHooks.
		hook := [((builtins @env0:___instance___) ___import__: { 'zipimport' } kw: nil)
				___pyAttrLoad___: #zipimporter]
			@env0:on: AbstractException do: [:ex |
				(ex @env0:isKindOf: Notification) ifTrue: [ex @env0:pass].
				ex @env0:return: nil].
		hook @env0:isNil ifFalse: [hooks insert: 0 _: hook]].
	^ hooks

]

{ #category : 'Grail-Built-in Functions' }
sys >> set_coroutine_origin_tracking_depth: depth [
	"set_coroutine_origin_tracking_depth(depth) -- see PythonCoroutine's
	never-awaited section.  A negative depth is CPython's ValueError, and
	leaves the setting as it was."

	| n |
	n := depth ___asIndex___.
	n @env0:< 0 ifTrue: [^ ValueError ___signal___: 'depth must be >= 0'].
	PythonCoroutine @env1:___originTrackingDepth___: n.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> set_int_max_str_digits: maxdigits [
	"set_int_max_str_digits(maxdigits): set the per-session limit on the
	number of digits int(str) will convert.  0 disables the limit; CPython
	rejects a positive value below 640 (the minimum threshold), in its own
	words: ``maxdigits must be >= 640 or 0 for unlimited''."
	(maxdigits @env0:isKindOf: Integer) ifFalse: [
		TypeError ___signal___: 'an integer is required'].
	((maxdigits @env0:~= 0) and: [maxdigits @env0:< 640]) ifTrue: [
		ValueError ___signal___: 'maxdigits must be >= 640 or 0 for unlimited'].
	(SessionTemps @env0:current) @env0:at: #GrailIntMaxStrDigits put: maxdigits.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> setprofile: profilefunc [
	"setprofile(profilefunc) - accepted and ignored.

	Grail does not profile, but the ARGUMENT is not optional in CPython and
	this was declared with none, so every real call raised TypeError rather
	than doing nothing.  See settrace: for how that surfaced."

	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> setrecursionlimit: limit [
	"setrecursionlimit(limit).  1000 or more is accepted, and reported by
	getrecursionlimit; less raises NotImplementedError.

	CPython's limit is a COUNTER checked on every Python call.  Grail has no such
	counter: the limit is physical Smalltalk stack exhaustion, and the depth
	available is fixed at login by GEM_MAX_SMALLTALK_STACK_DEPTH -- a startup-only
	parameter, since System configurationAt:put: answers ImproperOperation for it
	(GemStone #52046).

	So the two directions differ.  RAISING the limit asks for permission to
	recurse deeper, which Grail never refuses, and CPython does not promise that
	depth either; programs do it when they start, and refusing stopped them.
	LOWERING it asks for a RecursionError at that depth, which Grail cannot
	give: a caller bounding a recursion would get no error and no effect.  1000,
	the default getrecursionlimit answers, is the line, so that a caller can put
	back what it read."

	| n |
	n := (os instance) ___asCInt: limit.
	n @env0:< 1 ifTrue: [
		^ ValueError ___signal___: 'recursion limit must be greater or equal than 1'].
	n @env0:< 1000 ifTrue: [
		^ NotImplementedError ___signal___:
			'sys.setrecursionlimit() cannot set a limit below 1000 (see GemStone issue #52046): Grail''s recursion limit is physical Smalltalk stack exhaustion, not a counter, and the depth is fixed at login by GEM_MAX_SMALLTALK_STACK_DEPTH'].
	SessionTemps @env0:current @env0:at: #GrailRecursionLimit put: n.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> setswitchinterval: interval [
	"setswitchinterval(n).  Stores the value for getswitchinterval to answer;
	see there for why a cooperative scheduler still keeps it.  CPython rejects
	a non-positive interval, so this does too rather than accept a value it
	would then report back as legitimate."

	| v |
	(interval @env0:isKindOf: Number) ifFalse: [
		TypeError ___signal___: 'a float is required'].
	v := interval @env0:asFloat.
	v @env0:<= 0.0 ifTrue: [
		ValueError ___signal___: 'switch interval must be strictly positive'].
	(SessionTemps @env0:current) @env0:at: #GrailSwitchInterval put: v.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
sys >> settrace: tracefunc [
	"settrace(tracefunc) - accepted and ignored.

	Grail does not trace, and gettrace deliberately keeps answering None
	rather than echoing what was set here: a caller that reads
	``sys.gettrace() is not None'' is asking whether tracing is ACTIVE, and
	answering yes would be a lie that no round-trip fidelity is worth.

	The argument, though, is required in CPython, and declaring this with none
	made the stub unusable: test.support.no_tracing is the standard way the
	CPython suite turns tracing off around a test, it calls
	``sys.settrace(None)'', and that raised TypeError.  The raise was invisible
	because no_tracing is used as a class-body decorator, where Grail drops a
	decorator whose application fails."

	^ None

]

{ #category : 'Grail-Accessors' }
sys >> stderr [
	"Current standard error stream.  SESSION-RESOLVED, for the reason
	``modules'' is: a canonical module warm-bound in this session keeps the
	COMMITTING session's sys instance as its ``sys'' global, so a per-instance
	stream is that other session's -- and its default PyConsoleStream writes to
	a sink nothing reads, while answering the character count, so nothing
	surfaces as an error.  Redirecting sys.stderr here would then be silently
	bypassed by anything that module writes (issue #924).

	Falls back through ``__stderr__'' and then the instance's own slots, so a
	sys instance predating the session registry still answers.  Returns the
	Python None singleton (not Smalltalk nil) so downstream local-assignment
	``errors_stream = sys.stderr'' doesn't fall foul of UnboundLocalError on
	subsequent reads -- the ___checkLocal: invariant treats nil as ``unbound''."

	| reg |
	reg := sys ___sessionStreams___.
	^ reg @env0:at: #'stderr' ifAbsent: [
		reg @env0:at: #'__stderr__' ifAbsent: [
			self @env0:at: #stderr ifAbsent: [
				self @env0:at: #__stderr__ ifAbsent: [None]]]]

]

{ #category : 'Grail-Accessors' }
sys >> stdin [
	"SESSION-RESOLVED -- see ``stderr'' for why (issue #924).  The default is
	the console's input stream, a PyConsoleStream named ``<stdin>'', as
	__stdout__ / __stderr__ are its output streams."

	| reg |
	reg := sys ___sessionStreams___.
	^ reg @env0:at: #'stdin' ifAbsent: [
		reg @env0:at: #'__stdin__' ifAbsent: [
			self @env0:at: #stdin ifAbsent: [
				self @env0:at: #__stdin__ ifAbsent: [None]]]]

]

{ #category : 'Grail-Accessors' }
sys >> stdout [
	"SESSION-RESOLVED -- see ``stderr'' for why (issue #924)."

	| reg |
	reg := sys ___sessionStreams___.
	^ reg @env0:at: #'stdout' ifAbsent: [
		reg @env0:at: #'__stdout__' ifAbsent: [
			self @env0:at: #stdout ifAbsent: [
				self @env0:at: #__stdout__ ifAbsent: [None]]]]

]

{ #category : 'Grail-Built-in Functions' }
sys >> unraisablehook: unraisable [
	"unraisablehook(args) - the DEFAULT hook: report an exception that had
	nowhere to propagate to, on sys.stderr: what was going on, the traceback and
	the exception, in the words of CPython's write_unraisable_exc_file
	(Python/errors.c:1449-1583).  No chained exception, no note and no colour, as
	there.  A None sys.stderr prints nothing.

	It wrote one line in GemStone's wording to the gem log, which is stdout
	under ./grail (#3852).

	A repr, a traceback or a str that cannot be had is replaced or left out, for
	there is no one to tell.  An error of the stream's own is raised: CPython's
	hook returns it, and ___callUnraisableHook___:object:errMsg: drops it.

	Any other argument is refused, as CPython refuses it
	(_PyErr_WriteUnraisableDefaultHook)."

	| obj msg type exc tb file write hasMsg text |
	(unraisable @env0:isKindOf: PyUnraisableHookArgs) ifFalse: [
		^ TypeError ___signal___: 'sys.unraisablehook argument type must be UnraisableHookArgs'].
	file := [self ___pyAttrLoad___: #stderr]
		@env0:on: AttributeError do: [:ex | ex @env0:return: None].
	file == None ifTrue: [^ None].
	write := [:aString | (file ___pyAttrLoad___: #write) value: { aString } value: nil].
	obj := unraisable ___pyAttrLoad___: #'object'.
	msg := unraisable ___pyAttrLoad___: #'err_msg'.
	type := unraisable ___pyAttrLoad___: #'exc_type'.
	exc := unraisable ___pyAttrLoad___: #'exc_value'.
	tb := unraisable ___pyAttrLoad___: #'exc_traceback'.
	hasMsg := msg ~~ None.
	obj == None
		ifFalse: [
			text := [(builtins @env1:instance) repr: obj]
				@env0:on: AbstractException do: [:ex | ex @env0:return: '<object repr() failed>'].
			write @env0:value: (hasMsg ifTrue: [msg __str__ @env0:, ': '] ifFalse: ['Exception ignored in: ']).
			write @env0:value: text.
			write @env0:value: (String @env0:with: Character @env0:lf)]
		ifTrue: [
			hasMsg ifTrue: [
				write @env0:value: msg __str__.
				write @env0:value: (':' @env0:, (String @env0:with: Character @env0:lf))]].
	tb == None ifFalse: [
		text := [self ___formattedTraceback___: tb]
			@env0:on: AbstractException do: [:ex | ex @env0:return: ''].
		write @env0:value: text].
	type == None ifTrue: [^ None].
	write @env0:value: (self ___unraisableTypeName___: type).
	exc == None ifFalse: [
		text := [exc __str__]
			@env0:on: AbstractException do: [:ex | ex @env0:return: '<exception str() failed>'].
		write @env0:value: ': '.
		write @env0:value: text].
	write @env0:value: (String @env0:with: Character @env0:lf).
	(file ___pyAttrLoad___: #flush) value: #() value: nil.
	^ None

]
