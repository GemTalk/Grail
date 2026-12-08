"
#2362, #2390, #2411: deleting a top-level def unbinds its name for a bare
CALL as well as for a read, on both codegen arms.

A top-level def's function is a method of the module class, and an empty
slot means that method, so a delete that emptied the slot brought the def
back.  In a module built fresh the delete now stores the GrailUnboundDef a
def whose statement has not run holds (module >> ___unbindDeletedDef___:);
in a committed module it tombstones the name, session-locally, and writes
nothing (module >> ___mayMarkDeletedDef___).

tests/python/deleted_top_level_defs.py holds the checks, measured against
CPython 3.14; these tests load it on each arm and read its verdict.
"
Class {
	#name : 'ModuleDeletedDefTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ModuleDeletedDefTestCase >> ___committedModuleWithADef___ [
	"A deployed module -- committed, so shared by every session -- and the name
	of one of its own top-level defs, as an Array; nil when nothing is
	deployed.  Found rather than named, so the test does not depend on which
	modules a deploy's closure happens to hold."

	| reg |
	reg := importlib ___canonicalModules___.
	(reg keys asSortedCollection: [:a :b | a <= b]) do: [:k |
		| m |
		m := reg at: k otherwise: nil.
		(m notNil and: [m isCommitted and: [m class ~~ module]]) ifTrue: [
			((m class selectorsForEnvironment: 1) asSortedCollection: [:a :b | a <= b]) do: [:sel |
				| s name |
				s := sel asString.
				name := ((s beginsWith: '_') and: [s endsWith: ':kw:'])
					ifTrue: [(s copyFrom: 2 to: s size - 4) asSymbol]
					ifFalse: [(s includes: $:) ifTrue: [nil] ifFalse: [sel]].
				(name notNil and: [(m ___isOwnTopLevelDef___: name)
					and: [(m dynamicInstVarAt: name) isNil
					and: [(m @env1:___isDeletedGlobal___: name) not]]])
						ifTrue: [^ Array with: m with: name]]]].
	^ nil

]

{ #category : 'Grail-Private' }
ModuleDeletedDefTestCase >> ___disagreementsIn___: aModule [
	^ ((aModule @env1:___pyAttrLoad___: #'DISAGREEMENTS') @env1:__repr__) asString

]

{ #category : 'Grail-Private' }
ModuleDeletedDefTestCase >> ___loadIR: irBoolean [
	"The fixture, fresh, with the IR arm forced on or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/deleted_top_level_defs.py'
		name: 'deleted_top_level_defs'

]

{ #category : 'Grail-Private' }
ModuleDeletedDefTestCase >> ___reset___ [
	#('deleted_top_level_defs' 'deleted_top_level_defs_mod') do: [:n |
		(importlib @env1:modules) removeKey: n asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: n]

]

{ #category : 'Grail-Setup' }
ModuleDeletedDefTestCase >> tearDown [
	importlib ___irStrictForce___: nil.
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	self ___reset___.
	super tearDown

]

{ #category : 'Grail-Tests' }
ModuleDeletedDefTestCase >> testACommittedModuleKeepsTheTombstone [
	"A runtime ``global f; del f'' on a COMMITTED module -- here a deployed
	one -- must not write it for every session: the name is tombstoned in
	this session, so reads and globals() see it gone, and the slot stays as
	it was.  (A compiled bare call there still reaches the def's method: the
	divergence #2362 describes, kept for committed modules on purpose.)"

	| found mod name |
	found := self ___committedModuleWithADef___.
	self assert: found notNil description: 'needs a deployed module with a top-level def'.
	mod := found at: 1.
	name := found at: 2.
	self deny: mod ___mayMarkDeletedDef___.
	[mod @env1:___deleteGlobal___: name.
	self assert: (mod dynamicInstVarAt: name) isNil
		description: 'no marker is written into the committed module'.
	self assert: (mod @env1:___isDeletedGlobal___: name)
		description: 'the name is tombstoned for this session'.
	self deny: (mod @env1:___bindsGlobal___: name).
	self deny: ((mod @env1:___globalNames___) anySatisfy: [:n | n asString = name asString])]
		ensure: [mod @env1:___unmarkGlobalDeleted___: name].
	self assert: (mod @env1:___bindsGlobal___: name)
		description: 'and the tombstone is the session''s alone: lifting it restores the name'

]

{ #category : 'Grail-Tests' }
ModuleDeletedDefTestCase >> testADeleteLeavesTheMarkerInAFreshModule [
	"In a module built fresh, a deleted def's slot holds the GrailUnboundDef a
	def whose statement has not run holds, whichever delete emptied it: a
	module-body ``del'', ``global f; del f'' in a function, ``del
	globals()[...]'', delattr.  A def rebound later holds no marker."

	| mod |
	mod := self ___loadIR: importlib ___irCodegenSupported___.
	#(#k #p #q #s #countdown) do: [:each |
		self assert: (mod dynamicInstVarAt: each) class == GrailUnboundDef
			description: each , ' holds a marker'].
	#(#redefined #w #s2 #foo) do: [:each |
		self deny: (mod dynamicInstVarAt: each) class == GrailUnboundDef
			description: each , ' was bound again by a later def']

]

{ #category : 'Grail-Tests' }
ModuleDeletedDefTestCase >> testAgreesWithCPythonOnTheTextArm [
	| mod |
	mod := self ___loadIR: false.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'

]

{ #category : 'Grail-Tests' }
ModuleDeletedDefTestCase >> testAgreesWithCPythonThroughIR [
	"Strict, so an IR build that fails raises rather than falling back to the
	text it would otherwise agree with."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]
