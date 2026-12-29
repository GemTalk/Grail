"Regression tests for the CPython regression-test harness plumbing:
runModule: (the python3 -m entry) and the score() discovery path that
scripts/run_one_cpython_module.gs drives.  Exercises the tiny fixture
test.grail_selfcheck (2 TestCase subclasses -> 3 tests: 1 pass, 1 skip,
1 fail).  See docs/CPython_Suite_Scoreboard.md."
Class {
	#name : 'CPythonHarnessTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
CPythonHarnessTestCase >> loadByName: aName [
	"Import a module under its real dotted name (NOT __main__), the way
	the scoring driver does."

	^ importlib
		loadModuleFromPath: (importlib @env1:___moduleNameToPath___: aName)
		name: aName

]

{ #category : 'Grail-Helpers' }
CPythonHarnessTestCase >> setUp [
	"Drop the fixture + harness modules (and any __main__ left by
	runModule:) from the registry so each test rebuilds them from
	source, matching the pattern used by ImportlibUnloadTestCase."

	| mods |
	mods := importlib @env1:modules.
	#('__main__' 'test.grail_selfcheck' 'test.grail_feature_check' 'test.grail_bigmem_check' 'test.grail_iter_check' 'test.grail_resource_skip_check' 'test.grail_subtest_check' 'test._grail_harness') do: [:name |
		mods removeKey: name asSymbol ifAbsent: []].

]

{ #category : 'Grail-Tests - unittest features' }
CPythonHarnessTestCase >> testBigmemtestDecoratorInjection [
	"CPython's @bigmemtest / @bigaddrspacetest decorators wrap a test
	method and, in a dry run (no ``-M'' memory limit), call it with a
	small maxsize (5147).  Grail excludes this decorator from class-body
	decorator application (the def is normalised instead), so FunctionDefAst
	instead recognises it and injects that dry-run ``size'' default plus a
	unary forwarder: the method becomes callable with no arguments
	(size == 5147) AND discoverable by unittest's dir()-based
	getTestCaseNames.  Regresses both the bare-name (``@bigmemtest'')
	and attribute (``@support.bigaddrspacetest'') decorator shapes.
	Without the fix, test_math's test_isqrt_huge / test_log_huge_integer
	errored (required-argument) or vanished from discovery.  Fixture-
	based: a class can only be instantiated in a real module scope, not
	in PythonTestCase>>eval:."

	| mod result |
	mod := self loadByName: 'test.grail_bigmem_check'.
	result := mod @env1:RESULT.
	"Dry-run size default injected for a required trailing param."
	self assert: (result @env1:__getitem__: 0) equals: 5147.
	self assert: (result @env1:__getitem__: 1) equals: 5147.
	"Unary forwarder keeps the method visible to dir()-based discovery."
	self assert: (result @env1:__getitem__: 2) equals: true.
	self assert: (result @env1:__getitem__: 3) equals: true

]

{ #category : 'Grail-Tests - unittest features' }
CPythonHarnessTestCase >> testCodegenAndTestSupportEnableTheSameResources [
	"test.support's _ENABLED_RESOURCES answers requires() and
	is_resource_enabled() at run time; FunctionDefAst class >>
	enabledTestResources decides at compile time which @requires_resource
	tests keep their real body.  A resource in one list and not the other
	makes the two ways of asking disagree, as listing ``cpu'' in
	test.support alone once did (#2675)."

	| literal |
	literal := WriteStream on: String new.
	literal nextPut: $[.
	(FunctionDefAst enabledTestResources asSortedCollection: [:a :b | a <= b])
		do: [:each | literal nextPut: $'; nextPutAll: each; nextPut: $']
		separatedBy: [literal nextPutAll: ', '].
	literal nextPut: $].
	self assert: (self eval:
		'sorted(__import__(''test.support'', fromlist=[''_''])._ENABLED_RESOURCES) == '
			, literal contents) == true

]

{ #category : 'Grail-Tests - operator module' }
CPythonHarnessTestCase >> testOperatorParityAdditions [
	"operator.inv/call/is_none/is_not_none/countOf/indexOf/__all__ --
	the CPython names test_operator exercises beyond the original
	jinja2-driven surface."

	self assert: (self eval: 'import operator
[operator.inv(5), operator.call(len, [1, 2, 3]),
 operator.is_none(None), operator.is_not_none(None),
 operator.countOf([1, 2, 1, 3], 1), operator.indexOf([9, 8, 7], 8),
 "call" in operator.__all__]
') @env1:__repr__ equals: '[-6, 3, True, False, 2, 1, True]'.
	self assert: (self eval: 'import operator
try:
    operator.indexOf([1, 2], 5)
    r = "no-error"
except ValueError:
    r = "value-error"
r') equals: 'value-error'

]

{ #category : 'Grail-Tests - re conformance' }
CPythonHarnessTestCase >> testPatternReprLikeCPython [
	"repr(compiled_pattern) mirrors CPython pattern_repr: source repr
	plus flag names, implicit re.UNICODE dropped for str patterns."

	self assert: (self eval: 'import re
repr(re.compile("random pattern"))') equals: 're.compile(''random pattern'')'.
	self assert: (self eval: 'import re
repr(re.compile("p", re.I|re.S|re.X))')
		equals: 're.compile(''p'', re.IGNORECASE|re.DOTALL|re.VERBOSE)'

]

{ #category : 'Grail-Tests' }
CPythonHarnessTestCase >> testRequiresResourceDecoratorSkips [
	"CPython's @support.requires_resource(res) skips a test unless the named
	resource is enabled via regrtest's ``-u'' option; a default
	``python -m test'' run enables none, so it is SKIPPED.  Grail has no
	``-u'' mechanism, and this decorator is excluded from class-body decorator
	application (the body is replaced instead), so FunctionDefAst
	recognises the decorator and ClassDefAst emits a self.skipTest(...) body
	in place of the real one -- the method stays discoverable but is counted
	as skipped, matching CPython's default.  Regresses BOTH the bare-name
	(@requires_resource) and attribute (@support.requires_resource) shapes,
	and that an UNdecorated test in the same class still runs.  A resource
	Grail enables (FunctionDefAst class >> enabledTestResources: network)
	keeps its real body, under its other decorators.  This is what
	turns test_math's two @requires_resource('cpu') tests
	(test_sumprod_stress / test_sumprod_extended_precision_accuracy) from
	ERROR into SKIP.  Fixture-based (a class instantiates + is discovered
	only in real module scope, not in PythonTestCase>>eval:)."

	| mod result |
	mod := self loadByName: 'test.grail_resource_skip_check'.
	result := mod @env1:RESULT.
	"7 tests discovered and run..."
	self assert: (result @env1:__getitem__: 0) equals: 7.
	"...with no failures and no errors (a skipped body that RAN would
	self.fail into the failures column, and so would the enabled-resource
	test whose own @unittest.skip was dropped)..."
	self assert: (result @env1:__getitem__: 1) equals: 0.
	self assert: (result @env1:__getitem__: 2) equals: 0.
	"...the two @requires_resource('cpu') tests skipped, the
	@requires_resource('network') test stacked on @unittest.skip skipped by
	that, and the two that need network AND cpu skipped for cpu, whichever
	comes first; the plain one-decorator network test ran."
	self assert: (result @env1:__getitem__: 3) equals: 5

]

{ #category : 'Grail-Tests - harness' }
CPythonHarnessTestCase >> testRunModuleExecutesAsMain [
	"runModule: resolves a dotted name, runs the file as __main__, and
	the module body (RESULT = _run()) computes the expected outcome:
	3 tests run, 1 failure, 0 errors, 1 skip."

	| mod result |
	mod := importlib runModule: 'test.grail_selfcheck'.
	result := mod @env1:___pyAttrLoad___: #RESULT.
	self assert: (result @env1:__getitem__: 0) equals: 3.
	self assert: (result @env1:__getitem__: 1) equals: 1.
	self assert: (result @env1:__getitem__: 2) equals: 0.
	self assert: (result @env1:__getitem__: 3) equals: 1.

]

{ #category : 'Grail-Tests - harness' }
CPythonHarnessTestCase >> testRunModuleUnknownRaises [
	"An unresolvable dotted name signals a Python ModuleNotFoundError."

	self should: [importlib runModule: 'test.no_such_module_xyzzy']
		raise: ModuleNotFoundError

]

{ #category : 'Grail-Tests - harness' }
CPythonHarnessTestCase >> testRunOneScoresEachTestOnce [
	"A test is one verdict on the board, however many entries its TestResult
	holds: two failing subtests are one failure, and a failing subtest beside
	an error is one error.  CPython's unittest records each failing subtest,
	and counting entries made a row move when only the bookkeeping had.

	The tests are in a module, test.grail_subtest_check: unittest cleans a
	traceback by reading each frame's f_globals, and a method of a class this
	test evaluated has none."

	| res |
	res := self eval: 'from test import _grail_harness as h
from test.grail_subtest_check import SubtestCheck as T
[h.run_one(T(n))[:3] for n in ("test_two_failing_subtests", "test_failure_then_error")]'.
	self assert: res @env1:__repr__ equals: '[(1, 0, 0), (0, 1, 0)]'

]

{ #category : 'Grail-Tests - harness' }
CPythonHarnessTestCase >> testScorePathDiscoversTestCases [
	"The score() helper the shell driver calls discovers both TestCase
	subclasses in the fixture via unittest and returns the same
	(testsRun, failures, errors, skipped) 4-tuple: (3, 1, 0, 1).  This
	regresses the exact path run_one_cpython_module.gs depends on."

	| harnessMod mod res |
	harnessMod := self loadByName: 'test._grail_harness'.
	mod := self loadByName: 'test.grail_selfcheck'.
	res := harnessMod @env1:score: mod.
	self assert: (res @env1:__getitem__: 0) equals: 3.
	self assert: (res @env1:__getitem__: 1) equals: 1.
	self assert: (res @env1:__getitem__: 2) equals: 0.
	self assert: (res @env1:__getitem__: 3) equals: 1.

]

{ #category : 'Grail-Tests - vendored test deps' }
CPythonHarnessTestCase >> testTestIterImportAndSumprod [
	"The vendored test.test_iter imports cleanly (pulling in pickle,
	traceback, test.support.os_helper, and the check_free_after_iterating /
	BrokenIter support symbols), so ``from test.test_iter import
	BasicIterClass'' resolves -- test_math's testSumProd depends on it.
	math.sumprod also consumes the bare BasicIterClass iterator (values sum
	to 0).  Fixture-based: the import executes the whole test_iter body and
	instantiates BasicIterClass, which needs real module scope."

	| mod result |
	mod := self loadByName: 'test.grail_iter_check'.
	result := mod @env1:RESULT.
	self assert: (result @env1:__getitem__: 0) equals: 0.
	self assert: (result @env1:__getitem__: 1) equals: 0.
	self assert: (result @env1:__getitem__: 2) equals: 'BasicIterClass'

]

{ #category : 'Grail-Tests - unittest features' }
CPythonHarnessTestCase >> testUnicodedataLookup [
	"unicodedata.lookup resolves curated names case-insensitively and
	raises KeyError on unknown names (re._parser routes \N{...} pattern
	escapes through it)."

	self assert: (self eval: 'import unicodedata
[ord(unicodedata.lookup("LESS-THAN SIGN")), ord(unicodedata.lookup("less-than sign"))]
') @env1:__repr__ equals: '[60, 60]'.
	self assert: (self eval: 'import unicodedata
try:
    unicodedata.lookup("SPAM")
    r = "no-error"
except KeyError:
    r = "key-error"
r') equals: 'key-error'

]

{ #category : 'Grail-Tests - unittest features' }
CPythonHarnessTestCase >> testUnittestFeatureFixture [
	"subTest runs its body inline, addCleanup runs LIFO after tearDown,
	assertWarns passes on a triggered warning (incl. the
	warnings.warn(msg, cat, stacklevel=n) kwargs form) and FAILS when
	nothing warns.  17 test_re tests errored on missing subTest alone.
	Fixture-based: a TestCase subclass with a module base cannot be
	defined inside PythonTestCase>>eval: (module-scope classdef path)."

	| mod result |
	mod := self loadByName: 'test.grail_feature_check'.
	result := mod @env1:RESULT.
	self assert: (result @env1:__getitem__: 0) equals: 3.
	self assert: (result @env1:__getitem__: 1) equals: 1.
	self assert: (result @env1:__getitem__: 2) equals: 0.
	self assert: (result @env1:__getitem__: 3) equals: true

]
