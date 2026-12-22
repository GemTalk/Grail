Class {
	#name : 'PythonTestCase',
	#superclass : 'GsTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Testing' }
PythonTestCase class >> allTestSelectors [
	"The kernel's selectors, less the ones #skippedTests names on this gem.

	GemStone's SUnit has NO skip: TestCase understands neither #skip nor
	#skip:, and TestResult has no skip count -- so a ``^ self skip: ...'' in
	a test is a MessageNotUnderstood, scored as an ERROR, and an early
	``^ self'' is a PASS that checked nothing.  Leaving the test out of the
	suite is the honest middle: it is neither passed nor failed, and
	tests/scripts/runTestsShard.gs prints a GRAIL_SKIP line for it (from
	#skippedTests again), which scripts/run_tests.sh lists under the summary.
	Running the method directly still runs it."

	| skipped |
	skipped := self skippedTests.
	^ super allTestSelectors reject: [:each | skipped includesKey: each]

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> debug: aSelector [
  self initGrail.  
  ^ super debug: aSelector

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> debugEx [
  "execute all of the test cases."
  self initGrail .  
  ^ super debugEx

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> initGrail [
  "ensure initialization if executing directly from topaz"
  | dir |
  "ASK for the checkout root; never assign one.  importlib>>grailDir honours
  an explicit ``grailDir:'' and otherwise resolves lazily
  (___resolveGrailDir___), preferring a candidate that actually holds
  src/python/stdlib, and memoises the answer in SessionTemps.

  This used to compute its own guess -- $GRAIL_DIR, else the unvalidated CWD
  -- and hand it to ``importlib grailDir:''.  Since ``suite'', ``debugEx''
  and ``debug:'' all send this, merely BUILDING a suite overwrote a dir the
  session had deliberately set.  CI never saw it because run_tests.sh
  launches topaz from the checkout root, where the CWD guess is right."
  dir := importlib grailDir.

  "Export the resolved dir so the Python side agrees with us:
  src/python/stdlib/importlib/__init__.py>>find_spec reads
  os.environ['GRAIL_DIR'].  Write it when it is unset OR when it disagrees --
  a stale value contradicting an explicit ``grailDir:'' is the same defect one
  layer down, and ___resolveGrailDir___ ranks GRAIL_DIR ahead of the CWD, so
  leaving it wrong poisons every later resolution in this gem."
  dir ifNotNil: [
    (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
      System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]].

	"Initialize sys.modules to ensure all built-in modules are registered.
	We need to do this carefully to avoid circular dependencies.
	Call the class method directly in Python environment."
	[sys @env1:modules] on: Error do: [:ex | 
		"If initialization fails, continue anyway - individual tests will handle it"
		Transcript show: 'Warning: Could not initialize sys.modules: ', ex messageText; cr
	].

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> isAbstract [
	"Override to true if a TestCase subclass is Abstract and should not have
	TestCase instances built from it"

	^self sunitName == #PythonTestCase

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> runEx [
  ^ self suite run printString

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> runsInAFreshSession [
	"Whether the gate runs this class in a new session of its own, beside the
	shards, instead of in the shard GrailShardPlan places it on.  For a class
	that a long-lived session makes slow, or that makes the rest of a session
	slow -- see CPythonFixtureTestCase, the reason this exists.  A class that
	answers true is still placed on one shard, so exactly one CI job runs it
	(scripts/run_tests.sh, tests/scripts/listFreshClasses.gs)."

	^ false

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> skippedTests [
	"Tests of this class to leave out of the suite ON THIS GEM: a Dictionary of
	selector -> reason.  Override per class; the reason is printed in every
	run, so name the issue that has to be fixed for the skip to come out.
	Answer an empty Dictionary when nothing is skipped here -- the condition
	belongs in the override, so a skip that only applies to some gems (see
	#skipping:whenNativeCodeIsOffBecause:) is not taken on the others."

	^ Dictionary new

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> skipping: selectors whenNativeCodeIsOffBecause: reason [
	"A #skippedTests answer that skips selectors only on an INTERPRETED gem --
	GemNativeCodeEnabled = 0, which is every Darwin arm64 gem and Linux with
	GEM_NATIVE_CODE_ENABLED=0 -- and skips nothing where native code is on,
	which is what CI runs.  For VM defects that only the interpreter shows."

	| answer |
	answer := Dictionary new.
	(System configurationAt: #GemNativeCodeEnabled) == 0 ifTrue: [
		selectors do: [:each | answer at: each put: reason]].
	^ answer

]

{ #category : 'Grail-Testing' }
PythonTestCase class >> suite [
	"Return a test suite for all PythonTestCase subclasses."
  self initGrail .
	^ super suite

]

{ #category : 'Grail-helpers' }
PythonTestCase >> ___forgetCanonicalModule___: aModuleName [
	"Purge every canonical-registry trace of aModuleName, so the next
	``loadModuleFromPath:'' for it is a genuine COLD import that re-executes
	the module body.

	The counterpart to ___resetImportedFramework___:, and the opposite choice.
	That one deliberately KEEPS a deployed module bound, because a framework
	test wants per-session isolation and a deployed instance has no per-test
	state to isolate.  A fixture whose test asserts on what the IMPORT DID --
	compile counts, which codegen path ran -- needs the body to actually run,
	so for it a warm bind is a vacuous pass and the deployment has to go.

	Dropping the sys.modules key alone is not enough, and leaves a trap:
	loadModuleFromPath: also records the module instance and its source hash in
	the canonical registries (docs/Persistent_Modules_and_Classes.md par.10).
	With those still present the par.10.5 guard reads ``registered, but deleted
	from sys.modules this session'' and raises ``module '<name>' is canonical
	(deployed); it was removed from sys.modules in this session''.  Before that
	it does something quieter and worse: the FIRST import of the session warm-
	BINDS the committed instance, so the body never runs and any assertion on
	the import's own work passes vacuously.

	The registries live in UserGlobals and this does NOT commit -- a test must
	not -- so the purge heals the CURRENT session.  That is what makes a test
	self-healing on a stone where some earlier committing session deployed its
	fixture; curing the stone itself means running these same removals and
	committing.

	The removals themselves live on importlib, so this helper and the SELF-HEAL
	blocks in the tests/scripts topaz scripts share ONE implementation.  They
	were separate copies, and the scripts' copy was missing the class registry."

	importlib ___forgetCanonicalModule___: aModuleName

]

{ #category : 'Grail-helpers' }
PythonTestCase >> ___recordedFixture___: aRelativePath name: aModuleName [
	"The fixture at aRelativePath (under grailDir), imported as aModuleName at
	most ONCE per session while its file is unchanged.

	FOR A FIXTURE THAT RECORDS AND IS THEN ONLY READ.  Many fixtures do all
	their work in the module body -- build a tree, run the calls, store every
	answer in a RESULTS-style dict -- and their tests only read slices of it.
	Their setUp used to re-import in every test, redoing the whole body once
	per test to read the same answers: ArchiveMetadataTestCase did it twenty
	times (151s), and it and three others like it were what made one SUnit
	shard run twice as long as the next.  A class whose tests CHANGE module
	state, or assert on what the import did, must keep importing fresh.

	The cache is keyed by path and reused only while the file is byte-for-byte
	what was imported, so a long-lived session that edits a fixture reloads it.
	Session-local (SessionTemps): every shard is a fresh session, so each run
	still imports each fixture once."

	| path file source cache cached mods module |
	path := importlib grailDir , aRelativePath.
	file := GsFile openReadOnServer: path.
	source := file contents.
	file close.
	cache := SessionTemps current at: #GrailRecordedFixtures
		ifAbsentPut: [Dictionary new].
	cached := cache at: path otherwise: nil.
	(cached notNil and: [(cached at: 1) = source]) ifTrue: [^ cached at: 2].
	mods := importlib @env1:modules.
	mods removeKey: aModuleName asSymbol ifAbsent: [].
	module := importlib loadModuleFromPath: path name: aModuleName.
	cache at: path put: (Array with: source with: module).
	^ module

]

{ #category : 'Grail-helpers' }
PythonTestCase >> ___resetImportedFramework___: aPrefix [
	"Remove ``aPrefix`` and its ``aPrefix.*`` submodules from sys.modules
	for test isolation -- BUT skip any that are canonical-DEPLOYED
	(docs/Persistent_Modules_and_Classes.md par.10): a deployed module is
	a committed, shared, immutable instance, so there is no per-test state
	to isolate, and removing it would make the fixture's re-import trip the
	par.10.5 delete-and-reimport guard.  Leaving it lets the re-import
	warm-BIND the deployed instance.  With no deployment (the default test
	run) every match is removed exactly as before, forcing the fresh
	recompile these framework-import tests were written to exercise."

	| mods deployed prefixDot |
	mods := importlib @env1:modules.
	deployed := importlib ___canonicalModules___.
	prefixDot := aPrefix , '.'.
	(mods keys asArray) do: [:k | | ks |
		ks := k asString.
		((ks = aPrefix)
			or: [(ks size > prefixDot size)
				and: [(ks copyFrom: 1 to: prefixDot size) = prefixDot]])
			ifTrue: [
				"Skip only genuinely committed (deployed) instances."
				((deployed at: ks otherwise: nil) ifNil: [false] ifNotNil: [:m | m isCommitted])
					ifFalse: [mods removeKey: k ifAbsent: []]]]

]

{ #category : 'Grail-helpers' }
PythonTestCase >> ___unregisterDeployedModule___: aModuleName [
	"Un-register the deployed module aModuleName and its ``aModuleName.*''
	submodules IN THIS SESSION ONLY, and drop them from sys.modules, so the
	test's next import of it re-executes the body -- for a test that resets a
	stdlib module the framework deploy keeps deployed (re, dataclasses,
	threading, itertools) and wants a fresh build.

	The instance and source-hash entries go, which is all the par.10.5
	guard and the warm bind read; the module's classes stay registered, so
	the rebuild re-uses them as a cold import of an un-registered module
	always has.  scripts/deployFrameworks.gs used to do exactly this and
	COMMIT it, and committed code using those modules then found no
	registered instance in any later session (#2938).  Nothing here commits,
	and no test commits, so the deployment is untouched for every other
	session."

	| mods hashes prefix |
	mods := importlib ___canonicalModules___.
	hashes := importlib ___canonicalModuleHashes___.
	prefix := aModuleName , '.'.
	mods keys asArray do: [:k | | ks |
		ks := k asString.
		(ks = aModuleName or: [ks beginsWith: prefix]) ifTrue: [
			mods removeKey: k ifAbsent: [].
			hashes removeKey: k ifAbsent: []]].
	importlib removeModule: aModuleName

]

{ #category : 'Grail-helpers' }
PythonTestCase >> eval: pythonSource [
	"Parse and evaluate a Python source string, returning the result.

	Phase 4c: the previous version inserted `builtins ___instance___` at
	position 2 in the symbol list so bare-name builtin references could
	resolve through the SymbolDictionary protocol. With Phase 4 codegen,
	all builtin calls go through `((builtins instance) name: …)` or
	BoundMethod, and bare-name resolution for builtins is no longer used.
	The insertion has been removed."

	| moduleScope scope module |
	moduleScope := SymbolDictionary new.
	scope := importlib ___grailCompileSymbolList___.
	scope insertObject: moduleScope at: 1.
	module := ModuleAst parseSource: (self expandTmpTokensIn: pythonSource).
	module useTempsForBlock: false.
	module ensureModuleScope: moduleScope.
	^module evaluateWithScope: scope

]

{ #category : 'Grail-helpers' }
PythonTestCase >> eval: pythonSource filename: aStringOrNil [
	"As eval:, with the ``co_filename'' every code object the source produces
	will carry -- the embedder's spelling, ModuleAst >> evaluateWithScope:filename:.
	Nil is eval: exactly, which keeps the '<grail>' placeholder."

	| moduleScope scope module |
	moduleScope := SymbolDictionary new.
	scope := importlib ___grailCompileSymbolList___.
	scope insertObject: moduleScope at: 1.
	module := ModuleAst parseSource: (self expandTmpTokensIn: pythonSource).
	module useTempsForBlock: false.
	module ensureModuleScope: moduleScope.
	^module evaluateWithScope: scope filename: aStringOrNil

]

{ #category : 'Grail-helpers' }
PythonTestCase >> eval: pythonSource with: aCollectionOfAssociations [
	"As eval:, with extra names pre-bound into the evaluation's own module
	scope -- so the Python source can NAME a Smalltalk object that Python has
	no global for.

	WHY THIS EXISTS.  DecimalTestCase's storage-level tests check that a
	GemStone ScaledDecimal behaves correctly WHEN PYTHON TOUCHES IT, which is
	the interop contract those tests are for, so they have to run real Python
	expressions over one.  They used to write a bare ``Decimal(...)'', which
	worked only because install.gs bound the Python name ``Decimal'' to
	ScaledDecimal; that binding is gone (two unrelated classes cannot answer
	to one name once decimal.Decimal is CPython's own class), and no Python
	global names ScaledDecimal now -- deliberately.

	Binding the name HERE instead of globally is the point: the alias is
	local to the one evaluation, and the ``with: {#ScaledDecimal ->
	ScaledDecimal}'' clause at the call site says so in the test, where a
	reader can see it.  Nothing outside that expression gains a name.

	Takes a collection of Associations, so the call site reads as a literal:

	  self eval: 'str(ScaledDecimal(''1.50''))'
	        with: {#ScaledDecimal -> ScaledDecimal}

	eval: is left exactly as it was rather than reimplemented in terms of
	this -- PythonTestCase is shared by several hundred tests, and an
	additive method cannot change any of them."

	| moduleScope scope module |
	moduleScope := SymbolDictionary new.
	aCollectionOfAssociations do: [:assoc |
		moduleScope at: assoc key asSymbol put: assoc value].
	scope := importlib ___grailCompileSymbolList___.
	scope insertObject: moduleScope at: 1.
	module := ModuleAst parseSource: (self expandTmpTokensIn: pythonSource).
	module useTempsForBlock: false.
	module ensureModuleScope: moduleScope.
	^module evaluateWithScope: scope

]

{ #category : 'Grail-helpers' }
PythonTestCase >> expandTmpTokensIn: aString [
	"Replace the ``$TMP'' token with this checkout's tmpRoot.

	Fixture Python source says $TMP/thing rather than a hardcoded
	/tmp/grail_thing, so that concurrent checkouts do not write to, and
	rmtree, one another's fixtures.  A token rather than Smalltalk string
	concatenation keeps multi-line embedded Python readable and cannot break
	the surrounding Smalltalk literal.  ``$'' is not otherwise special in
	Python or in a Smalltalk string.

	Guarded on includesString: so the common no-token case does not copy the
	source at all."

	^ (aString includesString: '$TMP')
		ifTrue: [aString copyReplaceAll: '$TMP' with: self tmpRoot]
		ifFalse: [aString]

]

{ #category : 'Grail-testing' }
PythonTestCase >> performTest [

	[
		super performTest.
	] on: BaseException do: [:ex |
		Error signal: ex description.
	].

]

{ #category : 'Grail-testing' }
PythonTestCase >> runCase [
	"As TestCase>>runCase, but with setUp and tearDown covered by the same
	BaseException -> Error bridge that performTest gives the test method.

	Grail's Python exceptions are NOT kinds of Error:

	    ModuleNotFoundError -> ImportError -> Exception -> BaseException
	                        -> Exception -> AbstractException -> Object

	and SUnit's TestResult>>runCase: handler is
	``self class failure , self class error'' = ``TestFailure , Error''.
	Stock TestCase>>runCase is

	    [self setUp. self performTest] ensure: [self tearDown]

	so setUp and tearDown sit OUTSIDE the performTest bridge.  A Python
	exception raised in either matched neither arm of that handler, escaped
	to the top level, and took the WHOLE run down -- a CI shard, or an
	interactive ``PythonTestCase suite run'' -- instead of being recorded as
	one test error.  ShutilTestCase>>setUp did exactly that in a session
	whose grailDir was never set: `import shutil' raised
	ModuleNotFoundError, and 4000-odd unrelated tests never ran.

	Wrapping super is not double-wrapping: an exception out of the test
	METHOD has already been converted to an Error by performTest, so it is
	no longer a BaseException when it reaches this handler.  A TestFailure
	from ``self assert:'' is a sibling of Error under Exception, not a Python
	exception, so it passes through untouched and still reports as a FAILURE
	rather than an error.

	super's own ensure: still runs tearDown before the exception gets here."

	"Start every test with no exception BEING HANDLED.  sys.exc_info() reads a
	per-thread slot (BaseException class >> ___threadExceptionState___) that TryAst sets on
	except-handler entry and restores on exit with an ensure: block.  That
	restore is skipped when the unwind would cross a C primitive, user action
	or FFI frame -- GemStone refuses to run ensure: blocks across one
	(UncontinuableError) -- so an error escaping the CPython shim leaves the
	slot set for the rest of that thread -- for the main thread, the REST OF THE SESSION.  Every later test that asserts
	sys.exc_info() is empty then fails for a reason that has nothing to do with
	it: one shim fault in DunderNewTestCase produced two failures over in
	TracebackTestCase, which is most of why that run was hard to read.
	Clearing here keeps a leak contained to the test that caused it."
	BaseException ___setCurrentException___: nil.
	[ super runCase ]
		on: BaseException
		do: [:ex | Error signal: ex description]

]

{ #category : 'Grail-helpers' }
PythonTestCase >> tmp: aName [
	"A path for a fixture named aName inside this checkout's tmpRoot.  Use
	this from SMALLTALK code; Python source passed to eval: should say
	``$TMP/<name>'' instead, which eval: expands."

	^ (self tmpRoot , '/') , aName

]

{ #category : 'Grail-helpers' }
PythonTestCase >> tmpRoot [
	"This checkout's private fixture directory, ``/tmp/Grail<N>'', created on
	demand.  Four checkouts share one stone on the dev host as four users, so
	an absolute fixture path shared between them is a real collision -- see
	importlib class>>grailTmpDir for what it cost."

	^ importlib grailTmpDir

]
