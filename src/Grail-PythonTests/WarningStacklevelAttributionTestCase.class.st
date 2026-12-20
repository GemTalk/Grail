"Which frame a warning BLAMES: overrun, imports, and skip_file_prefixes.

RUNNING OFF THE TOP IS ``<sys>``, line 0 (measured; the first cut assumed 1).
Grail kept the OUTERMOST frame instead, blaming an arbitrary caller, and its
no-frame case reported a private ``<unknown>'/0 spelling.

A MODULE BODY IS A FRAME.  ``warnings.warn(..., stacklevel=2)' at module
level during an import must blame the IMPORTER (issue #24305).  Module-init
codegen emits no position markers, so the generated-Python probe honestly
said ``not Python' and the live walk dropped the frame entirely -- the real
origin of ``module-level code has no Python frame'.  The walk now
recognises a module init by what it IS (a module instance's #initialize)
rather than by the marker it lacks, and names it ``<module>' as CPython
does, line 0.

A LIBRARY CAN REFUSE THE BLAME.  skip_file_prefixes (3.12) makes each hop
land on the next frame whose filename does not start with a prefix, and
forces stacklevel to at least 2.  The subtlety: CPython takes the starting
frame AS IT COMES and lets the first hop advance past it -- a separate
pre-skip double-counts and lands one frame too far out, measured as
unittest/__init__.py where the test file was expected.

FILTERS SEE THE BLAMED FRAME.  A filter's module= and lineno= are matched
against the frame stacklevel chose.  Grail matched module= against the
warn() call site and passed line 0, so a library warning with stacklevel=2
was matched as the library, and test_argparse's ignore of argparse.FileType,
scoped to its own module, never applied.

Also: _deprecated's _version keyword, with the alpha clause -- RuntimeError
when _version[:2] > remove, or equal with the release level past alpha.

See tests/python/warning_stacklevel_attribution.py and its helpers under
tests/python/stacklevel_helpers/."
Class {
	#name : 'WarningStacklevelAttributionTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'testModule'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
WarningStacklevelAttributionTestCase >> assertAll: keys [
	keys do: [:each |
		| v |
		v := self resultAt: each.
		self assert: v == true description: each , ' -> ' , v printString]

]

{ #category : 'Grail-Helpers' }
WarningStacklevelAttributionTestCase >> resultAt: aKey [
	^ (testModule @env1:___pyAttrLoad___: #RESULTS) @env1:__getitem__: aKey

]

{ #category : 'Grail-Setup' }
WarningStacklevelAttributionTestCase >> setUp [
	| mods |
	mods := importlib @env1:modules.
	#(#'warning_stacklevel_attribution' #'stacklevel_helpers.mod_warns'
	  #'stacklevel_helpers.chain_probe' #'stacklevel_helpers.skip_pkg.api'
	  #'stacklevel_helpers.lib_warns')
		do: [:m | mods removeKey: m ifAbsent: []].
	testModule := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/warning_stacklevel_attribution.py')
		name: 'warning_stacklevel_attribution'.

]

{ #category : 'Grail-Tests - skip_file_prefixes' }
WarningStacklevelAttributionTestCase >> testALibraryCanRefuseTheBlame [
	self assertAll: #('skip_file_prefixes_blames_the_caller'
		'a_low_stacklevel_is_forced_to_two' 'prefixes_must_be_a_tuple_of_str')

]

{ #category : 'Grail-Tests - the module frame' }
WarningStacklevelAttributionTestCase >> testAModuleLevelWarningBlamesTheImporter [
	"issue #24305 -- and the frame Grail used to drop entirely."

	self assertAll: #('a_module_level_warning_blames_the_importer'
		'the_module_body_has_a_frame')

]

{ #category : 'Grail-Tests - filters' }
WarningStacklevelAttributionTestCase >> testFiltersSeeTheBlamedFrame [
	"module= and lineno= are matched against the frame stacklevel chose, not
	the warn() call site: test_argparse scopes an ignore of argparse.FileType's
	deprecation to its own module, and test___all__ imports it with every
	other warning made visible."

	self assertAll: #('a_module_filter_matches_the_blamed_module'
		'a_module_filter_does_not_match_the_warn_call_site'
		'a_wrapper_can_ignore_a_library_warning_it_causes'
		'a_lineno_filter_matches_the_blamed_line'
		'an_overrun_is_matched_as_module_sys')

]

{ #category : 'Grail-Tests - overrun' }
WarningStacklevelAttributionTestCase >> testOverrunReportsSys [
	self assertAll: #('overrun_reports_sys_line_0')

]

{ #category : 'Grail-Tests - _deprecated versions' }
WarningStacklevelAttributionTestCase >> testTheVersionKeywordDrivesTheRemovalRule [
	"Synthetic versions, every branch -- including the alpha clause."

	self assertAll: #('a_future_removal_warns' 'a_far_future_removal_warns'
		'a_past_removal_raises' 'the_same_final_version_raises'
		'the_same_alpha_version_still_warns')

]
