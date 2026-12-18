"
P4.6a of the IR-only codegen plan: rebuilding a class-body def from its
module's Python source by its def id ALONE -- importlib
___irBuilderForId___:check:ifRefused: -- and the install statement's use of it.

An install statement (importlib ___irInstallDef:on:or:category:) names its def
by a deterministic id, ``<module>|<classOffset>|<defOffset>|<name>|<side>''.
The session that generated the class statement registered that id; a session
that only RUNS it -- a committed class statement run again later -- has no
registration, and until P4.6 compiled the statement's text literal, uncounted.
Now it regenerates from this session's earlier build of the id (the id cache)
or rebuilds the def by id, and counts every install's outcome.

The rebuild has no method to compare its result against, so what vouches for
the source is the module: a TRACKED module's recorded source hash, or, for an
UNTRACKED one, the def's own check value carried beside the id (decision D8,
FunctionDefAst >> ___irDefCheck___) -- without it the rebuild refuses.

The fixture is tests/python/ir_rebuild_by_id.py, copied to this checkout's tmp
directory so the tests can change and delete it.
"
Class {
	#name : 'IRRebuildByIdTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot',
		'path'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
IRRebuildByIdTestCase >> ___class___: aName of: aModule [
	^ aModule @env1:___pyAttrLoad___: aName asSymbol

]

{ #category : 'Grail-Private' }
IRRebuildByIdTestCase >> ___idsOf___: aClass [
	"selector -> def id, for every IR-built class-body method of aClass on
	both sides (``class>>'' before a class-side selector)."

	| out |
	out := Dictionary new.
	{ aClass. aClass class } do: [:c |
		(c methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
			(importlib ___irDefIdOf___: meth) ifNotNil: [:id |
				(BaseException ___classBodyHelperClassNameFor___: sel) isNil ifTrue: [
					out at: (c isMeta ifTrue: ['class>>'] ifFalse: ['']) , sel put: id]]]].
	^ out

]

{ #category : 'Grail-Private' }
IRRebuildByIdTestCase >> ___load___ [
	"A fresh forced-IR import of a private copy of the fixture."

	| src |
	path := self tmp: 'ir_rebuild_by_id_copy.py'.
	src := (GsFile openReadOnServer: importlib grailDir , '/tests/python/ir_rebuild_by_id.py') contents.
	(GsFile openWriteOnServer: path) nextPutAll: src; close.
	"The per-session memo of each file's hash now: a test that changed the
	copy left its hash there."
	SessionTemps current removeKey: #'GrailSourceHashNow' ifAbsent: [].
	(importlib @env1:modules) removeKey: self ___moduleName___ asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: self ___moduleName___.
	registrySnapshot ifNil: [registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: true.
	importlib ___irStatsReset___.
	^ importlib loadModuleFromPath: path name: self ___moduleName___

]

{ #category : 'Grail-Private' }
IRRebuildByIdTestCase >> ___moduleName___ [
	^ 'ir_rebuild_by_id_copy'

]

{ #category : 'Grail-Private' }
IRRebuildByIdTestCase >> ___reasonFor___: anId check: aCheck [
	"The refusal reason for anId, or nil when it rebuilt."

	| why |
	why := nil.
	(importlib ___irBuilderForId___: anId check: aCheck ifRefused: [:r | why := r. nil])
		notNil ifTrue: [^ nil].
	^ why

]

{ #category : 'Grail-Private' }
IRRebuildByIdTestCase >> ___signatureOf___: aMethod depth: anInteger [
	"Everything a generated method holds, its block methods compared the same
	way rather than by identity (as IRRegenerateTestCase compares them), to any
	depth a def's closures reach."

	| out |
	out := OrderedCollection new.
	out add: aMethod sourceString; add: aMethod numArgs; add: aMethod size.
	1 to: aMethod size do: [:i |
		| e |
		e := aMethod at: i.
		(e isKindOf: ExecBlock) ifTrue: [e := e method].
		((e isKindOf: GsNMethod) and: [anInteger < 60])
			ifTrue: [e := self ___signatureOf___: e depth: anInteger + 1].
		out add: e].
	^ out asArray

]

{ #category : 'Grail-Setup' }
IRRebuildByIdTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irBuilderCacheReset___.
	(importlib @env1:modules) removeKey: self ___moduleName___ asSymbol ifAbsent: [].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	self ___forgetCanonicalModule___: self ___moduleName___.
	(path notNil and: [(GsFile existsOnServer: path) == true])
		ifTrue: [GsFile removeServerFile: path].
	SessionTemps current removeKey: #'GrailSourceHashNow' ifAbsent: [].
	super tearDown

]

{ #category : 'Grail-Tests' }
IRRebuildByIdTestCase >> testAChangedSourceIsRefused [
	"A tracked module whose file changed since its classes were built: the id's
	offsets may name another def now, so the rebuild refuses."

	| mod id src |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___.
	id := (self ___idsOf___: (self ___class___: 'Base' of: mod)) at: 'plain:'.
	importlib ___irBuilderCacheReset___.
	self assert: (self ___reasonFor___: id check: nil) isNil
		description: 'the unchanged file did not rebuild, so the refusal below proves nothing'.
	importlib ___irBuilderCacheReset___.
	src := (GsFile openReadOnServer: path) contents.
	(GsFile openWriteOnServer: path)
		nextPutAll: (src copyReplaceAll: '(''plain'', x)' with: '(''changed'', x)');
		close.
	SessionTemps current removeKey: #'GrailSourceHashNow' ifAbsent: [].
	self assert: (self ___reasonFor___: id check: nil) equals: 'hash-mismatch'

]

{ #category : 'Grail-Tests' }
IRRebuildByIdTestCase >> testAGoneFileIsRefused [
	| mod id |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___.
	id := (self ___idsOf___: (self ___class___: 'Base' of: mod)) at: 'plain:'.
	importlib ___irBuilderCacheReset___.
	GsFile removeServerFile: path.
	self assert: (self ___reasonFor___: id check: nil) equals: 'file-gone'

]

{ #category : 'Grail-Tests' }
IRRebuildByIdTestCase >> testAMethodLocalIdIsRebuiltFromItsEnclosingDef [
	"A method-local class's ids are registered by the build of its enclosing
	def, not by the module's own emit, so the harvest does not find them.
	With no memo, a rebuild by id rebuilds that def (P4.6c), which makes the
	memo again: the id's builder, carrying the id."

	| mod local id builder |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___.
	local := (mod @env1:___pyAttrLoad___: #'local') @env1:__call__: 7.
	id := (self ___idsOf___: local) at: 'm'.
	importlib ___irBuilderCacheReset___.
	SessionTemps current removeKey: #'___grailIRSharedMethods___' ifAbsent: [].
	self assert: (self ___reasonFor___: id check: nil) isNil.
	builder := importlib ___irBuilderForId___: id.
	self assert: builder defId equals: id asString.
	self assert: ((importlib ___irSharedMethodTable___ at: id asSymbol) at: 2) == builder

]

{ #category : 'Grail-Tests' }
IRRebuildByIdTestCase >> testAnIdWithNoModuleIsRefused [
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	self assert: (self ___reasonFor___: #'<doit>|3' check: nil) equals: 'doit'.
	self assert: (self ___reasonFor___: #'ir_rebuild_no_such_module|1|2|f|i' check: nil)
		equals: 'no-module'

]

{ #category : 'Grail-Tests' }
IRRebuildByIdTestCase >> testAnUnknownIdInstallsTheRebuiltDef [
	"The install statement run with an id this session never registered -- as
	in a later session -- rebuilds the def by id and installs it through IR
	(``rebuilt''); run again, it regenerates from that build (``id-cache'').
	An id it cannot rebuild compiles the statement's literal and says why."

	| mod base local id installs parts |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___.
	base := self ___class___: 'Base' of: mod.
	id := (self ___idsOf___: base) at: 'plain:'.
	importlib ___irBuilderCacheReset___.
	importlib ___irStatsReset___.
	importlib ___irInstallDef: id on: base or: 'p46_unused ^ 1' category: 'Grail-Class Methods'.
	importlib ___irInstallDef: id on: base or: 'p46_unused ^ 1' category: 'Grail-Class Methods'.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'rebuilt' otherwise: 0) equals: 1.
	self assert: (installs at: 'id-cache' otherwise: 0) equals: 1.
	self assert: (importlib ___irDefIdOf___: (base compiledMethodAt: #'plain:' environmentId: 1))
		equals: id asString.
	self deny: (base includesSelector: #'p46_unused' environmentId: 1).
	self assert: (self eval: 'B().plain(5)' with: { #B -> base }) printString
		equals: (self eval: '(''plain'', 5)') printString.
	"An id in a method-local class that its enclosing def does not register
	(P4.6c rebuilds that def, and the memo it makes has no such id): refused
	as memo-id, the literal compiled."
	local := (mod @env1:___pyAttrLoad___: #'local') @env1:__call__: 3.
	parts := ((self ___idsOf___: local) at: 'm') asString subStrings: '|'.
	parts at: 4 put: 'nosuch'.
	importlib ___irInstallDef: (String new: 0) , (parts inject: '' into: [:acc :p |
			acc isEmpty ifTrue: [p] ifFalse: [acc , '|' , p]])
		on: local or: 'p46_literal ^ 42' category: 'Grail-Class Methods'.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'rebuild-refused:memo-id' otherwise: 0) equals: 1.
	self assert: (local includesSelector: #'p46_literal' environmentId: 1)

]

{ #category : 'Grail-Tests' }
IRRebuildByIdTestCase >> testAnUntrackedModuleNeedsTheDefCheck [
	"D8.  With the module's registration gone its staleness cannot be judged,
	so a rebuild by id alone could build whatever def now sits at the id's
	offsets.  It refuses without the def's check value, builds with the right
	one, and refuses a wrong one."

	| mod id check |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___.
	id := (self ___idsOf___: (self ___class___: 'Base' of: mod)) at: '_kw:kw:'.
	importlib ___irBuilderCacheReset___.
	self assert: (importlib ___irBuilderForId___: id) notNil.
	check := ((importlib ___irRebuiltClasses___ values
		detect: [:built | built includesKey: id asString]) at: id asString) at: 2.
	self assert: check class == SmallInteger.
	importlib ___irBuilderCacheReset___.
	importlib ___forgetCanonicalModule___: self ___moduleName___.
	(importlib @env1:modules) at: self ___moduleName___ asSymbol put: mod.
	self deny: (importlib ___isTrackedModule___: self ___moduleName___).
	self assert: (self ___reasonFor___: id check: nil) equals: 'untracked'.
	self assert: (self ___reasonFor___: id check: check) isNil.
	self assert: (self ___reasonFor___: id check: check + 1) equals: 'check-mismatch'

]

{ #category : 'Grail-Tests' }
IRRebuildByIdTestCase >> testARebuildByIdMakesTheMethodTheBuildMade [
	"Every IR def of the module-level class, rebuilt by id with no method to
	compare against, generates the method the cold build's own builder
	generates, slot for slot."

	| mod base ids cached |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___.
	base := self ___class___: 'Base' of: mod.
	ids := self ___idsOf___: base.
	self assert: ids size >= 6 description: 'only ' , ids printString.
	cached := Dictionary new.
	ids keysAndValuesDo: [:sel :id |
		| meth |
		meth := (sel indexOfSubCollection: 'class>>') = 1
			ifTrue: [base class compiledMethodAt: (sel copyFrom: 8 to: sel size) asSymbol environmentId: 1]
			ifFalse: [base compiledMethodAt: sel asSymbol environmentId: 1].
		cached at: sel put: (importlib ___irBuilderCache___ at: meth otherwise: nil).
		self assert: (cached at: sel) notNil description: sel , ' was not cached'].
	importlib ___irBuilderCacheReset___.
	ids keysAndValuesDo: [:sel :id |
		| rebuilt owner |
		rebuilt := importlib ___irBuilderForId___: id.
		self assert: rebuilt notNil description: sel , ' could not be rebuilt by id'.
		owner := (sel indexOfSubCollection: 'class>>') = 1 ifTrue: [base class] ifFalse: [base].
		self
			assert: (self ___signatureOf___: (rebuilt ___irGenerateFor___: owner definer: nil) depth: 0)
			equals: (self ___signatureOf___: ((cached at: sel) ___irGenerateFor___: owner definer: nil) depth: 0)]

]

{ #category : 'Grail-Tests' }
IRRebuildByIdTestCase >> testAStatementRunAgainFindsTheIdCache [
	"A class statement in a module-level loop runs three times in one load.  The
	first run consumes its deferred registrations; the next two find this
	session's build of each id and regenerate from it, so every Looped class's
	methods are IR, and nothing fell back or was refused."

	| mod made installs n |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___.
	installs := importlib ___irStats___ at: #installs.
	made := mod @env1:___pyAttrLoad___: #'made'.
	n := (self ___idsOf___: (made @env1:__getitem__: 0)) size.
	self assert: n equals: 2.
	self assert: (installs at: 'id-cache' otherwise: 0) equals: 2 * n.
	0 to: 2 do: [:i |
		self assert: (self ___idsOf___: (made @env1:__getitem__: i)) size equals: n].
	installs keysDo: [:k |
		self assert: (#('deferred' 'memo' 'id-cache') includes: k)
			description: 'an install ran as ' , k , ': ' , installs printString]

]
