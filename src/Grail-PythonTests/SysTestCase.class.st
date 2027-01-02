Class {
	#name : 'SysTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests - I/O Streams' }
SysTestCase >> _testStderr [
	"Test sys.stderr is a GsFile"

	| s result |
	s := sys @env1:instance.
	result := s @env1:stderr.

	self assert: result notNil.
	self assert: (result isKindOf: GsFile)

]

{ #category : 'Grail-Tests - I/O Streams' }
SysTestCase >> _testStdin [
	"Test sys.stdin is a GsFile"

	| s result |
	s := sys @env1:instance.
	result := s @env1:stdin.

	self assert: result notNil.
	self assert: (result isKindOf: GsFile)

]

{ #category : 'Grail-Tests - I/O Streams' }
SysTestCase >> _testStdout [
	"Test sys.stdout is a GsFile"

	| s result |
	s := sys @env1:instance.
	result := s @env1:stdout.

	self assert: result notNil.
	self assert: (result isKindOf: GsFile)

]

{ #category : 'Grail-Private' }
SysTestCase >> checkAudit: aName [
	"Load tests/python/sys_audit.py fresh and run one of its zero-argument
	checks, each of which answers True."

	| mods fixture |
	mods := importlib @env1:modules.
	mods removeKey: #'sys_audit' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/sys_audit.py')
		name: 'sys_audit'.
	^ (fixture @env1:___pyAttrLoad___: aName) @env1:value: #() value: nil

]

{ #category : 'Grail-Setup' }
SysTestCase >> setUp [
	"Initialize the modules registry before each test"
	sys @env1:modules.

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testANonStrAuditEventIsRefused [
	"NEGATIVE CONTROL.  A stub that accepted absolutely anything would pass
	every acceptance test above and still be wrong."

	self assert: (self checkAudit: #'a_non_str_event_is_refused') equals: true.

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testAOneArgumentAuditCallIsAccepted [
	self assert: (self checkAudit: #'a_one_argument_call_is_accepted') equals: true.

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgumentDecoding [
	"The VM answers an argument as its bytes; sys.argv has what os.fsdecode
	makes of them (#3991)."

	self assert: (sys @env1:___decodedArgument___: 'plain') equals: 'plain'.
	self
		assert: (sys @env1:___decodedArgument___: #[99 97 102 195 169] bytesIntoString)
		equals: ('caf' , (String with: (Character codePoint: 233))).
	self
		assert: ((sys @env1:___decodedArgument___: #[97 255 98] bytesIntoString) @env1:__repr__)
		equals: '''a\udcffb'''

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgv [
	"Test sys.argv is a list"

	| s result |
	s := sys @env1:instance.
	result := s @env1:argv.

	self assert: (result isKindOf: list)

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineCommand [
	"``grail -c code a'' -- CPython's sys.argv[0] is '-c', and the code is not in
	the list.  An argument '-c' of a script is the script's."

	self
		assert: (sys @env1:___argvFromCommandLine___:
			#('topaz' '-lq' '-S' 'scripts/grail.tpz' '--' '-I' '-c' 'print(1)' 'a' '-c' 'b'))
		equals: #('-c' 'a' '-c' 'b').
	self
		assert: (sys @env1:___argvFromCommandLine___:
			#('topaz' '-lq' '-S' 'scripts/grail.tpz' '--' 'app.py' '-c' 'b'))
		equals: #('app.py' '-c' 'b')

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineDropsEveryLauncherArgument [
	"Detection power: run the REAL ./grail command line through the parse and
	assert that NOTHING topaz was given survives into sys.argv.  Each of these
	strings was in sys.argv before the fix -- 'topaz' at [0], '-lq' at [1] -- so
	this test fails loudly if the split is ever dropped or narrowed."

	| result |
	result := sys @env1:___argvFromCommandLine___:
		#('topaz' '-lq' '-S' 'scripts/grail.tpz' '-T' '400000'
		  '-C' 'GEM_TEMPOBJ_CODE_SIZE=300000;' '--' 'app.py' 'one').

	#('topaz' '-lq' '-S' 'scripts/grail.tpz' '-T' '400000'
	  '-C' 'GEM_TEMPOBJ_CODE_SIZE=300000;' '--') do: [:leaked |
		self deny: (result includes: leaked)
			description: 'launcher argument leaked into sys.argv: ' , leaked].
	self assert: result equals: #('app.py' 'one')

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineIgnoresANonGrailSession [
	"NEGATIVE CONTROL.  ./grail is the only topaz invocation in the tree that
	passes ``--'', and the parse answers nil for every command line without one.
	That nil is what confines this change to ./grail: the SUnit shards, install.gs
	and the MCP gem all run plain ``topaz -lq -S <script>'' and keep the sys.argv
	they have always had.  If this ever starts answering an Array, the change has
	escaped the launcher."

	self assert: (sys @env1:___argvFromCommandLine___:
		#('topaz' '-lq' '-C' 'GEM_TEMPOBJ_CODE_SIZE=300000;' '-S' 'tests/scripts/runTestsShard.gs')) isNil.
	self assert: (sys @env1:___argvFromCommandLine___: #('topaz')) isNil.
	self assert: (sys @env1:___argvFromCommandLine___: #()) isNil.
	self assert: (sys @env1:___argvFromCommandLine___: nil) isNil

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineInteractive [
	"No script at all -- the REPL.  CPython's sys.argv for the interactive
	interpreter is a list holding ONE EMPTY STRING, not an empty list, so
	``sys.argv[0]'' keeps working."

	self
		assert: (sys @env1:___argvFromCommandLine___:
			#('topaz' '-lq' '-S' 'scripts/grail.tpz' '--'))
		equals: #('').
	"-D with nothing after it is the REPL too."
	self
		assert: (sys @env1:___argvFromCommandLine___:
			#('topaz' '-lq' '-S' 'scripts/grail.tpz' '--' '-D'))
		equals: #('')

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineKeepsSeveralScriptDashDashes [
	"Only the launcher's own separator is consumed, however many follow."

	| result |
	result := sys @env1:___argvFromCommandLine___:
		#('topaz' '-lq' '--' 'app.py' '--' 'a' '--' 'b').

	self assert: result equals: #('app.py' '--' 'a' '--' 'b')

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineKeepsTheScriptsOwnDashDash [
	"``grail app.py -- x'' -- the script's OWN ``--'' is an ordinary argument and
	CPython passes it through, so the split must take the FIRST ``--'' (./grail
	emits exactly one) and not the last.

	Taking the last was not merely a wrong argv: the launcher used the same scan,
	so it took the argument AFTER the script's separator as the file to run and
	died with ``can't open file 'x''' without running app.py at all."

	| result |
	result := sys @env1:___argvFromCommandLine___:
		#('topaz' '-lq' '-S' 'scripts/grail.tpz' '--' 'app.py' '--' 'x').

	self assert: result equals: #('app.py' '--' 'x')

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineModule [
	"``grail -m pkg.mod a'' drops the -m and keeps the arguments.  argv[0] is the
	dotted NAME here and not the module's file, because resolving needs importlib
	and sys's own initialization must not reach for it; scripts/grail.tpz refines
	it with ___setArgv0___: once ___moduleNameToPath___: has answered.  Verified
	end-to-end by running ``./grail -m'', which does answer the resolved path."

	| result |
	result := sys @env1:___argvFromCommandLine___:
		#('topaz' '-lq' '-S' 'scripts/grail.tpz' '--' '-m' 'pkg.mod' 'a').

	self assert: result equals: #('pkg.mod' 'a')

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineScript [
	"``grail app.py one two'' -> the script plus its own arguments, with argv[0]
	the path AS GIVEN (CPython does not absolutize it)."

	| result |
	result := sys @env1:___argvFromCommandLine___:
		#('topaz' '-lq' '-S' 'scripts/grail.tpz' '-T' '400000' '--' 'app.py' 'one' 'two').

	self assert: result equals: #('app.py' 'one' 'two')

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testArgvFromCommandLineStripsInterpreterOption [
	"``-D'' is Grail's own interpreter option (pass errors to topaz for
	interactive debugging), and CPython keeps its options out of sys.argv."

	| result |
	result := sys @env1:___argvFromCommandLine___:
		#('topaz' '-lq' '-S' 'scripts/grail.tpz' '--' '-D' 'app.py' 'one').

	self assert: result equals: #('app.py' 'one')

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testAuditAnswersNoneNotAMarker [
	"A stub answering something truthy would let a caller branch on
	``auditing is on''."

	self assert: (self checkAudit: #'it_answers_none_not_a_marker') equals: true.

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testAuditIsAFirstClassCallable [
	"Libraries cache it (``_audit = sys.audit'') rather than looking it up per
	call, so the NAME has to be a callable value and not only a call site.
	sys.audit has no unary method, so this is the module-dict BoundMethod that
	sys >> initialize installs -- the same device breakpointhook uses."

	self assert: (self checkAudit: #'it_is_a_first_class_callable') equals: true.

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testAuditKeywordArgumentsAreRefused [
	"NEGATIVE CONTROL, the other half: CPython's sys.audit takes no keywords."

	self assert: (self checkAudit: #'keyword_arguments_are_refused') equals: true.

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testBuiltinModuleNames [
	"Test sys.builtin_module_names contains expected modules"

	| s result |
	s := sys @env1:instance.
	result := s @env1:builtin_module_names.

	self assert: (result isKindOf: tuple)

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testBuiltinModuleNamesAreTheSmalltalkModules [
	"sys.builtin_module_names is a constant (sys >> initialize), as CPython's
	is, and this keeps it in step with the modules Grail implements in
	Smalltalk.  The set is derived the way importlib class >> lookupModule:
	finds such a module: a class in the Python dictionary that inherits from
	module, under its own module name, not a loaded .py module's class
	(PythonModules), and not shadowed by a .py file.  Two more rules keep out what is not a module of its
	own: a class whose instance answers another __name__ (___importlib___ is
	importlib), and a class that serves no one module (___standsForAModule___).  _grail_posixpath, which sys class >>
	initializeBuiltinModules seeds with the os_path class's module, is not
	one: that module answers __name__ posixpath, so the functions
	posixpath.py takes from it report posixpath, as CPython's do.  A new
	Smalltalk module fails this test
	until its name is added to the constant (#3448).

	posix is the one such module whose class has another name: os, which is
	also CPython's os.py."

	| py pm mod cands derived actual |
	py := System myUserProfile symbolList objectNamed: #Python.
	pm := System myUserProfile symbolList objectNamed: #PythonModules.
	mod := py at: #module.
	cands := OrderedCollection new.
	py keysAndValuesDo: [:k :v |
		((v isKindOf: Behavior) and: [v isMeta not and: [(v inheritsFrom: mod) and: [v ___standsForAModule___]]])
			ifTrue: [
				(pm notNil and: [(pm at: k otherwise: nil) == v])
					ifFalse: [cands add: k -> v]]].
	derived := SortedCollection new.
	derived add: ((py at: #os) @env1:instance @env1:__name__) asString.
	cands do: [:a | | k v nm |
		k := a key.
		v := a value.
		((importlib @env1:___moduleNameToPath___: k asString) notNil
			or: [cands anySatisfy: [:b | b value ~~ v and: [b value inheritsFrom: v]]])
				ifFalse: [
					nm := [v ___instance___ @env1:__name__] on: Error do: [:ex | ex return: nil].
					nm = k asString ifTrue: [derived add: k asString]]].
	actual := (sys @env1:instance @env1:builtin_module_names) asArray
		collect: [:each | each asString].
	self assert: actual asArray equals: derived asArray

]

{ #category : 'Grail-Tests - Platform Info' }
SysTestCase >> testByteorder [
	"Test sys.byteorder attribute"

	| s result |
	s := sys @env1:instance.
	result := s @env1:byteorder.

	self assert: ((result = 'little') or: [result = 'big'])

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testCopyright [
	"Test sys.copyright attribute"

	| s result |
	s := sys @env1:instance.
	result := s @env1:copyright.

	self assert: (result isKindOf: String).
	self assert: result size > 0

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testCPythonFixtureChecks [
	"tests/python/sys_modules_keys.py -- every check in it is measured against
	CPython by scripts/check_python_fixtures.sh, and two of them are CONTROLs
	proving the ``type(k) is str'' predicate can tell a str from something that
	only passes isinstance."

	| mods fixture results names |
	mods := importlib @env1:modules.
	mods removeKey: #'sys_modules_keys' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/sys_modules_keys.py')
		name: 'sys_modules_keys'.
	results := fixture @env1:___pyAttrLoad___: #RESULTS.
	names := OrderedCollection new.
	results @env0:keysDo: [:k | names add: k asString].
	self assert: names size >= 20.
	names asSortedCollection do: [:each |
		self assert: (results @env1:__getitem__: each) equals: true
			description: 'sys_modules_keys.py check failed: ' , each]

]

{ #category : 'Grail-Tests - Hooks' }
SysTestCase >> testDisplayhookExists [
	"Test sys.displayhook exists as a real method."

	self assert: ((sys methodDictForEnv: 1) includesKey: #'displayhook:')

]

{ #category : 'Grail-Tests - Hooks' }
SysTestCase >> testExcepthookExists [
	"Test sys.excepthook exists as a real method."

	self assert: ((sys methodDictForEnv: 1) includesKey: #'excepthook:_:_:')

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testExcInfo [
	"Test sys.exc_info() returns a tuple"

	| s result |
	s := sys @env1:instance.

	result := s @env1:exc_info.

	self assert: (result isKindOf: tuple).
	self assert: result size == 3

]

{ #category : 'Grail-Tests - Path Info' }
SysTestCase >> testExecutable [
	"sys.executable names the checkout's ./grail, which a program can start
	another Python with (#3985).  The launcher's tests do
	(tests/scripts/test_grail_launcher.sh)."

	| path |
	path := (sys @env1:instance) @env1:___pyAttrLoad___: #executable.
	self assert: path equals: importlib grailDir , '/grail'.
	self assert: (GsFile existsOnServer: path).
	self
		assert: ((sys @env1:instance) @env1:___pyAttrLoad___: #'_base_executable')
		equals: path

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testExit [
	"Test sys.exit raises SystemExit"

	| s |
	s := sys @env1:instance.

	self should: [s @env1:exit] raise: SystemExit

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testExitWithCode [
	"Test sys.exit(code) raises SystemExit with code"

	| s |
	s := sys @env1:instance.

	self should: [s @env1:exit: 42] raise: SystemExit.

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testGetattrFindsAudit [
	"The defensive spelling, which is how a library that must also run on a
	pre-3.8 interpreter reaches it."

	self assert: (self checkAudit: #'getattr_finds_it') equals: true.

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testGetdefaultencoding [
	"Test sys.getdefaultencoding() returns utf-8"

	| s result |
	s := sys @env1:instance.

	result := s @env1:getdefaultencoding.

	self assert: result equals: 'utf-8'

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testGetfilesystemencoding [
	"Test sys.getfilesystemencoding() returns utf-8"

	| s result |
	s := sys @env1:instance.

	result := s @env1:getfilesystemencoding.

	self assert: result equals: 'utf-8'

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testGetrecursionlimit [
	"Test sys.getrecursionlimit() returns a positive integer"

	| s result |
	s := sys @env1:instance.

	result := s @env1:getrecursionlimit.

	self assert: (result isKindOf: Integer).
	self assert: result > 0

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testGetsizeof [
	"Test sys.getsizeof() returns a size"

	| s result |
	s := sys @env1:instance.

	result := s @env1:getsizeof: 'hello'.

	self assert: (result isKindOf: Integer).
	self assert: result >= 0

]

{ #category : 'Grail-Tests - import_module' }
SysTestCase >> testImportSys [
	"Test importing sys module via importlib"

	| imp result |
	imp := importlib @env1:instance.

	result := imp @env1:import_module: 'sys'.

	self assert: result class equals: sys

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testInstallingAnAuditHookIsRefused [
	"DOCUMENTED DIVERGENCE, and the point of it.  CPython installs the hook and
	answers None; Grail has no dispatch to hand it to, so accepting it would
	report that auditing is on when it is off.  Refusing is also what makes the
	no-op sys.audit exactly right rather than merely convenient -- the hook list
	can never be non-empty.  The fixture prints this one as XFAIL under CPython."

	self assert: (self checkAudit: #'installing_an_audit_hook_is_refused') equals: true.

]

{ #category : 'Grail-Tests - Singleton' }
SysTestCase >> testInstance [
	"Test that sys module is a singleton"

	| s1 s2 |
	s1 := sys @env1:instance.
	s2 := sys @env1:instance.

	self assert: s1 == s2

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testIntern [
	"Test sys.intern() returns the same string"

	| s result |
	s := sys @env1:instance.

	result := s @env1:intern: 'hello'.

	self assert: result equals: 'hello'

]

{ #category : 'Grail-Tests - argv' }
SysTestCase >> testInterpreterOptions [
	"CPython's own options, which ./grail passes one by one after its ``--''
	and its -D.  A script's arguments are not among them, and a session that
	./grail did not start has none (#3985)."

	| options argv |
	options := [:args | (sys @env1:___interpreterOptions___: args) asArray].
	argv := [:args | sys @env1:___argvFromCommandLine___: args].
	self assert: (options value: #('topaz' '-lq' '--' '-I' '-S' 'app.py' '-E')) equals: #('-I' '-S').
	self assert: (argv value: #('topaz' '-lq' '--' '-I' '-S' 'app.py' '-E')) equals: #('app.py' '-E').
	self assert: (options value: #('topaz' '--' '-D' '-u' '-m' 'pkg.mod' '-B')) equals: #('-u').
	self assert: (argv value: #('topaz' '--' '-D' '-u' '-m' 'pkg.mod' '-B')) equals: #('pkg.mod' '-B').
	self assert: (argv value: #('topaz' '--' '-q')) equals: #('').
	self assert: (options value: #('topaz' '-lq' '-I' 'x')) equals: #().
	self assert: (options value: #()) equals: #().
	self deny: (sys @env1:___hasInterpreterOption___: 'IEPsSBqu')

]

{ #category : 'Grail-Tests - Functions' }
SysTestCase >> testIsFinalizing [
	"Test sys.is_finalizing() returns false during normal execution"

	| s result |
	s := sys @env1:instance.

	result := s @env1:is_finalizing.

	self assert: result equals: false

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testManyAuditArgumentsAreAccepted [
	"Variadic means variadic -- no arity is special."

	self assert: (self checkAudit: #'many_arguments_are_accepted') equals: true.

]

{ #category : 'Grail-Tests - Platform Info' }
SysTestCase >> testMaxsize [
	"Test sys.maxsize attribute"

	| s result |
	s := sys @env1:instance.
	result := s @env1:maxsize.

	self assert: (result isKindOf: Integer).
	self assert: result > 0

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testModuleKeysAreGenuineStrings [
	"Every key is a str -- not a Symbol that merely passes isinstance."

	| mods |
	mods := importlib @env1:modules.
	self assert: mods size > 0.

	mods keysDo: [:k |
		self deny: (k isKindOf: Symbol)
			description: 'sys.modules key ' , k asString , ' is a Symbol'.
		self assert: k class @env1:___pythonBuiltinTypeName___ equals: 'str']

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testModuleKeysSurviveReplace [
	"The concrete failure: ``mod.replace(x, y)'' over sys.modules.  A Symbol is
	invariant, so copyReplaceAll: on one raised an error no Python ``except''
	could catch.  A str copies fine."

	| mods |
	mods := importlib @env1:modules.
	self assert: mods size > 0.

	mods keysDo: [:k |
		self assert: (k @env1:replace: 's' _: 'S') notNil]

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testModuleRegistryIsAPythonDict [
	"CPython's sys.modules is a plain dict.  Grail's is a PyDict subclass (it
	normalises Symbol probes), and reports ``dict'' to Python -- it reported
	``SymbolDictionary'' while it was one."

	| mods |
	mods := importlib @env1:modules.

	self assert: (mods isKindOf: KeyValueDictionary).
	self assert: mods class == PySysModules.
	self assert: mods class @env1:___pythonBuiltinTypeName___ equals: 'dict'

]

{ #category : 'Grail-Tests - Path Info' }
SysTestCase >> testModules [
	"Test sys.modules attribute is shared with importlib"

	| s result importModules |
	s := sys @env1:instance.
	result := s @env1:modules.
	importModules := importlib @env1:modules.

	self assert: result == importModules

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testModuleUnloadsAndReimports [
	"Removal and re-import still behave -- the registry's whole job.  _json
	is a Smalltalk module, which lookupModule: imports on demand; json itself
	is a Python package now, which only an import brings in."

	| mods before after |
	before := importlib @env1:lookupModule: '_json'.
	self assert: before notNil.
	mods := importlib @env1:modules.
	self assert: (mods includesKey: '_json').

	mods removeKey: '_json' ifAbsent: [].
	self deny: (mods includesKey: '_json').
	self assert: (mods at: #'_json' otherwise: nil) isNil.

	after := importlib @env1:lookupModule: '_json'.
	self assert: after notNil.
	self assert: (mods includesKey: '_json').
	self assert: (mods includesKey: #'_json')

]

{ #category : 'Grail-Tests - Singleton' }
SysTestCase >> testNewRaisesError [
	"Test that sys.new raises TypeError"

	self should: [sys @env1:new] raise: TypeError

]

{ #category : 'Grail-Tests - Path Info' }
SysTestCase >> testPath [
	"Test sys.path attribute is a list"

	| s result |
	s := sys @env1:instance.
	result := s @env1:path.

	self assert: (result isKindOf: list)

]

{ #category : 'Grail-Tests - Platform Info' }
SysTestCase >> testPlatform [
	"Test sys.platform attribute"

	| s result |
	s := sys @env1:instance.
	result := s @env1:platform.

	self assert: (result isKindOf: String).
	self assert: ((result = 'darwin') or: [(result = 'linux') or: [result = 'win32']])

]

{ #category : 'Grail-Tests - Platform Info' }
SysTestCase >> testPlatformFromGemStone [
	"Test sys.platform is derived from GemStone osName"

	| s result osName |
	s := sys @env1:instance.
	result := s @env1:platform.
	osName := System gemVersionAt: #osName.

	"Platform should match OS"
	osName = 'Darwin' ifTrue: [self assert: result equals: 'darwin'].
	osName = 'Linux' ifTrue: [self assert: result equals: 'linux']

]

{ #category : 'Grail-Tests - Path Info' }
SysTestCase >> testPrefix [
	"Test sys.prefix is set"

	| s result |
	s := sys @env1:instance.
	result := s @env1:prefix.

	self assert: (result isKindOf: String)

]

{ #category : 'Grail-Tests - Runtime Info' }
SysTestCase >> testSetArgv0 [
	"___setArgv0___: replaces argv[0] and leaves the tail alone -- that is all
	the launcher needs for the -m case.  Restores what it found: sys.argv is
	session state and the other shards' tests read it."

	| s original |
	s := sys @env1:instance.
	original := s @env1:argv.
	[
		sys @env1:___setArgv0___: '/tmp/pkg/mod.py'.
		self assert: ((s @env1:argv) at: 1) equals: '/tmp/pkg/mod.py'.
		self assert: (s @env1:argv) size equals: original size.
		"nil is a no-op, not a crash and not a stored nil."
		self assert: (sys @env1:___setArgv0___: nil) isNil.
		self assert: ((s @env1:argv) at: 1) equals: '/tmp/pkg/mod.py'
	] ensure: [
		original isEmpty ifFalse: [sys @env1:___setArgv0___: (original at: 1)]
	]

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testSymbolProbesStillResolve [
	"Smalltalk callers pass Symbols.  Symbols and strings are NOT
	interchangeable in GemStone (``'sys' = #sys'' is false, and their hashes
	differ), so this only works because PySysModules normalises the probe."

	| mods |
	mods := importlib @env1:modules.

	self assert: (mods includesKey: #sys).
	self assert: (mods includesKey: 'sys').
	self assert: (mods at: #sys otherwise: nil) == (mods at: 'sys' otherwise: nil).
	self assert: (importlib @env1:lookupModule: #math)
		== (importlib @env1:lookupModule: 'math')

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testSymbolRemovalLeavesNoGhostKey [
	"PyDict keeps a parallel insertion-order list and drops from it with
	Smalltalk ``='', which a Symbol does not satisfy against the stored str.
	Normalising only the hash probe would empty the table and STRAND the key in
	that list, where the next keysDo: yields a key the table no longer has --
	so removal normalises too, and this is the test that says so."

	| mods walked |
	mods := importlib @env1:modules.
	mods at: 'sys_modules_ghost_probe' put: 7.
	mods removeKey: #'sys_modules_ghost_probe' ifAbsent: [].

	self deny: (mods includesKey: 'sys_modules_ghost_probe').
	walked := 0.
	mods keysDo: [:k | walked := walked + 1].
	self assert: walked equals: mods size.
	"valuesDo: reads each key back out of the table; a ghost key raises here."
	mods valuesDo: [:v | v == nil]

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testSymbolWriteStoresAStringKey [
	"A Symbol handed to at:put: is normalised on the way IN, so the stored key
	is a str even when the writer is Smalltalk."

	| mods stored |
	mods := importlib @env1:modules.
	mods removeKey: #'sys_modules_symbol_write_probe' ifAbsent: [].
	[mods at: #'sys_modules_symbol_write_probe' put: 42.
	stored := nil.
	mods keysDo: [:k |
		k asString = 'sys_modules_symbol_write_probe' ifTrue: [stored := k]].

	self assert: stored notNil.
	self deny: (stored isKindOf: Symbol).
	self assert: stored class @env1:___pythonBuiltinTypeName___ equals: 'str'.
	self assert: (mods at: 'sys_modules_symbol_write_probe' otherwise: nil) equals: 42]
		ensure: [mods removeKey: #'sys_modules_symbol_write_probe' ifAbsent: []]

]

{ #category : 'Grail-Tests - Module Registry' }
SysTestCase >> testSysInModuleRegistry [
	"Test that sys is registered in importlib modules"

	| modules |
	modules := importlib @env1:modules.

	self assert: (modules includesKey: #sys)

]

{ #category : 'Grail-Tests - audit' }
SysTestCase >> testTheUrllib3CallIsAccepted [
	"The exact shape urllib3 writes: an event name and three arguments."

	self assert: (self checkAudit: #'the_urllib3_call_is_accepted') equals: true.

]

{ #category : 'Grail-Tests - Version Info' }
SysTestCase >> testVersion [
	"Test sys.version attribute"

	| s result |
	s := sys @env1:instance.
	result := s @env1:version.

	self assert: (result isKindOf: String).
	self assert: result size > 0

]

{ #category : 'Grail-Tests - Version Info' }
SysTestCase >> testVersionContainsGemStone [
	"Test sys.version contains GemStone identifier"

	| s result |
	s := sys @env1:instance.
	result := s @env1:version.

	self assert: (result includesString: 'GemStone')

]

{ #category : 'Grail-Tests - Version Info' }
SysTestCase >> testVersionContainsGrail [
	"Test sys.version contains Grail identifier"

	| s result |
	s := sys @env1:instance.
	result := s @env1:version.

	self assert: (result includesString: 'Grail')

]

{ #category : 'Grail-Tests - Version Info' }
SysTestCase >> testVersionInfo [
	"Test sys.version_info attribute"

	| s result |
	s := sys @env1:instance.
	result := s @env1:version_info.

	self assert: (result isKindOf: tuple).
	self assert: result size >= 5

]
