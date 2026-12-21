"The functions a module BODY makes keep their def-time names where the module
is BOUND (#2407): tests/python/deployed_function_names.py, loaded on both
codegen arms, compared with CPython 3.14's answers, which the fixture records.

A def's names and code, and a functools.wraps wrapper's copied names and
__wrapped__, are stamped into ExecBlockAttrs' session tables.  A session that
binds the deployed module does not run its body, so they used to read
``<closure>''.  The body's end records them (importlib >>
___recordFunctionSlotsOf___:name:), and a read that misses merges the record
(ExecBlockAttrs class >> ___mergeCommittedSlots___).

Here the later session is SIMULATED: this session's stamps for the module's
functions are dropped, which is what a binding session starts without.
tests/scripts/runDeployedFunctionNamesTest.gs is the real thing, across a
commit and a fresh login."
Class {
	#name : 'DeployedFunctionSlotsTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'snapshot',
		'loaded'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
DeployedFunctionSlotsTestCase >> ___expectedSummary___ [
	^ '16 checks, 0 disagreeing []'

]

{ #category : 'Grail-Private' }
DeployedFunctionSlotsTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/deployed_function_names.py'

]

{ #category : 'Grail-Private' }
DeployedFunctionSlotsTestCase >> ___forgetSessionStampsOf___: aRecord [
	"What a session that binds the deployed module starts without: this
	session's def-site and per-object entries for the functions the body made,
	and any merge of the record."

	(aRecord at: 1) keysDo: [:meth |
		ExecBlockAttrs staticSlotTable removeKey: meth ifAbsent: []].
	(aRecord at: 2) keysDo: [:fn |
		ExecBlockAttrs slotTable removeKey: fn ifAbsent: [].
		ExecBlockAttrs table removeKey: fn ifAbsent: []].
	(SessionTemps current at: #'GrailFunctionSlotsMerged' otherwise: nil)
		ifNotNil: [:merged | merged remove: aRecord ifAbsent: []].
	ExecBlockAttrs ___committedSlotsStale___

]

{ #category : 'Grail-Private' }
DeployedFunctionSlotsTestCase >> ___load___: aName ir: aBoolean [
	(importlib @env1:modules) removeKey: aName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: aName.
	snapshot ifNil: [snapshot := importlib ___canonicalRegistrySnapshot___].
	loaded add: aName.
	importlib ___irCodegenForce___: aBoolean.
	^ importlib loadModuleFromPath: self ___fixturePath___ name: aName

]

{ #category : 'Grail-Private' }
DeployedFunctionSlotsTestCase >> ___namesSurviveTheBindOn___: aName ir: aBoolean [
	| rec |
	self ___load___: aName ir: aBoolean.
	self assert: (self ___summaryOf___: aName) equals: self ___expectedSummary___.
	rec := self ___recordOf___: aName.
	self assert: rec notNil.
	self ___forgetSessionStampsOf___: rec.
	"Without the record a binding session had only the placeholder -- which
	also shows the stamps really are gone."
	SessionTemps current at: #'GrailFunctionSlotsCurrent' put: true.
	self
		assert: (self eval: 'import ' , aName , '
' , aName , '.Shapes.guarded.__qualname__')
		equals: '<closure>'.
	ExecBlockAttrs ___committedSlotsStale___.
	self assert: (self ___summaryOf___: aName) equals: self ___expectedSummary___

]

{ #category : 'Grail-Private' }
DeployedFunctionSlotsTestCase >> ___recordOf___: aName [
	"aName's committed function-slot record, as a later session would read it."

	^ (importlib ___grailNamespace___ at: #'GrailCanonicalFunctionSlots' otherwise: nil)
		ifNotNil: [:reg | reg at: aName otherwise: nil]

]

{ #category : 'Grail-Private' }
DeployedFunctionSlotsTestCase >> ___summaryOf___: aName [
	^ (self eval: 'import ' , aName , '
' , aName , '.summary()') asString

]

{ #category : 'Grail-Setup' }
DeployedFunctionSlotsTestCase >> setUp [
	super setUp.
	loaded := OrderedCollection new

]

{ #category : 'Grail-Setup' }
DeployedFunctionSlotsTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	loaded do: [:each | (importlib @env1:modules) removeKey: each asSymbol ifAbsent: []].
	snapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		snapshot := nil].
	loaded do: [:each | self ___forgetCanonicalModule___: each].
	loaded := nil.
	super tearDown

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testABindReadsNothingUntilAReadMisses [
	"A bind only marks the merge due; the record is read by the first function
	attribute read that misses, and once."

	| rec merged |
	self ___load___: 'dfn_lazy' ir: true.
	rec := self ___recordOf___: 'dfn_lazy'.
	self ___forgetSessionStampsOf___: rec.
	importlib ___restoreCanonicalFunctionSlots___.
	merged := SessionTemps current at: #'GrailFunctionSlotsMerged' otherwise: nil.
	self deny: (merged notNil and: [merged includes: rec]).
	self assert: (self eval: 'import dfn_lazy
dfn_lazy.Shapes.guarded.__name__') equals: 'guarded'.
	merged := SessionTemps current at: #'GrailFunctionSlotsMerged' otherwise: nil.
	self assert: (merged notNil and: [merged includes: rec]).
	self deny: ExecBlockAttrs ___mergeCommittedSlots___

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testABodyRunThatMakesNoFunctionKeepsTheRecord [
	"A body run again over its committed globals -- an app's ``__main__'' --
	need not make every function again.  One it did not make keeps the names it
	was deployed with, and a run that changed nothing writes nothing: the
	record is the same object afterwards."

	| mod rec |
	mod := self ___load___: 'dfn_rerun' ir: true.
	rec := self ___recordOf___: 'dfn_rerun'.
	self assert: rec notNil.
	self ___forgetSessionStampsOf___: rec.
	importlib ___beginBodyRecordsOf___: 'dfn_rerun'.
	importlib ___recordFunctionSlotsOf___: mod name: 'dfn_rerun'.
	importlib ___endBodyRecordsOf___: 'dfn_rerun'.
	self assert: (self ___recordOf___: 'dfn_rerun') == rec.
	self assert: (self ___summaryOf___: 'dfn_rerun') equals: self ___expectedSummary___

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testADefHeldOnlyInAContainerIsRecorded [
	"A def site none of whose functions the record's walk of globals and classes
	reaches -- one held only in a dict, a list or a functools.partial -- is
	recorded because the body stamped it (#2936).  The simulated bind cannot
	show this: it drops only the def sites the record names, so one the record
	left out keeps this session's stamps and reads correctly anyway."

	| rec |
	self ___load___: 'dfn_container' ir: true.
	rec := self ___recordOf___: 'dfn_container'.
	self assert: rec notNil.
	#('TABLE["f"]' 'HOOKS[0]' 'PART.func' 'Shapes.handlers["h"]') do: [:each | | fn |
		fn := self eval: 'import dfn_container
dfn_container.' , each.
		self assert: ((rec at: 1) includesKey: fn method)]

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testADefSiteOfAnotherModuleIsNotRecorded [
	"A body runs other modules' code, and that makes their functions: the
	fixture's ``class Lazy[T: int]'' makes _typing's lazy-value ``evaluate''.
	The body stamps that def site, but it is _typing's, so this module's record
	leaves it out (#2936).  Recorded under typing, it was seeded into later
	sessions before they had stamped it, and _typing could no longer hide its
	frame from tracebacks.

	This session's stamps for the def site are dropped first, so that the
	body's run is what stamps it -- which is checked, or the test would pass
	with no note taken at all."

	| meth rec |
	meth := (self eval: 'import _typing
_typing._evaluate_function(''T'', lambda: 1, ''m'')') method.
	ExecBlockAttrs staticSlotTable removeKey: meth ifAbsent: [].
	self ___load___: 'dfn_container' ir: true.
	self assert: (ExecBlockAttrs staticSlotTable at: meth ifAbsent: [nil]) notNil.
	rec := self ___recordOf___: 'dfn_container'.
	self assert: rec notNil.
	self deny: ((rec at: 1) includesKey: meth)

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testForgettingTheModuleDropsItsRecord [
	self ___load___: 'dfn_forget' ir: true.
	self assert: (self ___recordOf___: 'dfn_forget') notNil.
	importlib ___forgetCanonicalModule___: 'dfn_forget'.
	self assert: (self ___recordOf___: 'dfn_forget') isNil

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testNamesSurviveTheBindOnIR [
	self ___namesSurviveTheBindOn___: 'dfn_ir' ir: true

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testNamesSurviveTheBindOnText [
	self ___namesSurviveTheBindOn___: 'dfn_text' ir: false

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testTheRecordHoldsNoActivationState [
	"A closure's cells and a defaults cell belong to the activation that made
	them, and a FunctionType's globals to its session: none is committed.  The
	cell TEMPLATE is, so a binding session builds __closure__ from the
	function's own context."

	| rec templates |
	self ___load___: 'dfn_state' ir: true.
	rec := self ___recordOf___: 'dfn_state'.
	self assert: rec notNil.
	templates := 0.
	(rec at: 1) do: [:slots |
		self deny: (slots includesKey: '__closure__').
		self deny: (slots includesKey: '__kwdefaults__').
		(slots includesKey: '___closureTemplate___') ifTrue: [templates := templates + 1]].
	self assert: templates > 0.
	(rec at: 2) do: [:pair |
		(pair at: 1) ifNotNil: [:slots |
			#('__closure__' '___grailGlobals___' '__kwdefaults__' '__defaults__') do: [:k |
				self deny: (slots includesKey: k)]]]

]

{ #category : 'Tests' }
DeployedFunctionSlotsTestCase >> testThisSessionsStampsWinOverTheRecord [
	"A def this session ran keeps its own stamps: the merge fills only what the
	session does not have."

	| rec fn |
	self ___load___: 'dfn_win' ir: true.
	rec := self ___recordOf___: 'dfn_win'.
	self ___forgetSessionStampsOf___: rec.
	fn := self eval: 'import dfn_win
dfn_win.Shapes.__dict__["guarded"]'.
	ExecBlockAttrs staticSlotAt: fn attr: '__name__' put: 'mine'.
	self assert: (self eval: 'import dfn_win
repr((dfn_win.Shapes.guarded.__name__, dfn_win.Shapes.prop.fget.__qualname__))')
		equals: '(''mine'', ''Shapes.prop'')'

]
