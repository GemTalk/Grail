"Python importlib module.

This class provides the implementation of the import statement.
It enables programmatic importing of modules.

Key functions:
- import_module(name, package=None): Import a module by name
- reload(module): Reload a previously imported module
- invalidate_caches(): Invalidate finder caches
- __import__(name, globals, locals, fromlist, level): Low-level import function

Class methods for loading modules from files:
- astForPath: - Create a ModuleAst from a Python file
- astForSource: - Create a ModuleAst from Python source
- runPath: - Execute a Python file as __main__
- runModule: - Execute a module by dotted name as __main__ (like python3 -m)

The module registry is maintained in sys.modules (accessed via sys class>>modules).

See https://docs.python.org/3/library/importlib.html for documentation.

"
Class {
	#name : 'importlib',
	#superclass : 'NativeModule',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Class Enumeration' }
importlib class >> ___addMiEntry___: anEntry to: aCollection [
	"Private to the enumeration API: add every class an ___miRegistry___ value
	names -- {basesArray. mroArray} -- to aCollection.  The mro slot is optional
	and either slot may be nil, so both are probed rather than assumed."

	anEntry isNil ifTrue: [^ self].
	anEntry size >= 1 ifTrue: [
		(anEntry at: 1) ifNotNil: [:bases | bases do: [:b | b ifNotNil: [aCollection add: b]]]].
	anEntry size >= 2 ifTrue: [
		(anEntry at: 2) ifNotNil: [:mro | mro do: [:m | m ifNotNil: [aCollection add: m]]]].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___adoptMovedClass___: aModuleName name: aClassName [
	"The class a module's class statement is to rebuild when Grail has moved that
	class into the module from another of its own (___movedClassSource___:), or
	nil.  It leaves the other module's key in the registry for this one's.

	A database made before the move holds the class under its old name, with
	whatever is stored against it: a types.SimpleNamespace an app committed.
	Nothing else would connect the two.  The class statement would mint a second
	class and leave the stored instances on the first, and the old module could
	not be rebuilt at all, for it no longer defines the class
	(___grailRefuseVanishedClasses___:).  So every import of types failed on
	such a database, and of everything that imports it."

	| source reg oldKey cls |
	source := self ___movedClassSource___: aModuleName.
	source isNil ifTrue: [^ nil].
	reg := self ___canonicalClassRegistry___.
	oldKey := source , '.' , aClassName asString.
	cls := reg at: oldKey otherwise: nil.
	(cls isKindOf: Behavior) ifFalse: [^ nil].
	reg removeKey: oldKey ifAbsent: [].
	reg at: aModuleName asString , '.' , aClassName asString put: cls.
	"The records kept beside the class, module first: the end of the class
	statement writes them again under this module
	(___canonicalClassRegister___:name:value:)."
	{ self ___canonicalMetaclasses___. self ___canonicalClassStructure___ } do: [:records |
		(records at: source otherwise: nil) ifNotNil: [:inner |
			inner removeKey: aClassName asString ifAbsent: []]].
	^ cls

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___adoptRecordedInstanceOf___: aModuleClass [
	"The LAZY FIRST-TOUCH bind's second look (___canonicalInstanceForModuleClass___:),
	for a module class no registry the session reads names: adopt the committed
	instance the class's module recorded when it was deployed
	(___recordModuleInstance___:named:), and answer it -- or nil when there is
	none, and the caller mints an instance that does not run the module's body
	(module class >> ___initializesOnFirstTouch___).

	Two shapes reach here, and both used to run the module's whole body in the
	calling session:

	  * a module whose registry entry was dropped while its classes and its
	    instance stay committed.  scripts/deployFrameworks.gs does that to
	    itertools, threading, re and dataclasses, so the SUnit suite can reset
	    them; a deployed Flask closure's ``from itertools import chain'' then
	    reached itertools through chain's methods and rebuilt its committed
	    classes on the first request (#2768).
	  * an app's module, called through the app's committed code from a
	    session that has not joined the app.  The registry scan reads only the
	    shared base and the current app (#2853).

	ADOPTED AS IT STANDS: no hash or generation check, so nothing is rebuilt.
	A registered module that is stale is still rebuilt by the scan before
	this is reached; a recorded one is not registered under any name the
	session imports by, so there is no import this stands in for.

	NOT ENTERED IN sys.modules.  The session holds the instance as its class's
	singleton (module ___sessionInstances___), which is all a method's global
	read goes through.  An app's module must not take a name in a session
	outside the app, where that name may be its own module's; and an
	un-registered module keeps the import it had: ``import itertools'' after
	this still loads itertools as before, and that load's instance replaces
	this one as the singleton.

	WRITES NOTHING.  The adoption and the restores are session state, read
	from the namespace the module was deployed in."

	| found ns aName inst |
	found := self ___recordedInstanceOf___: aModuleClass.
	found isNil ifTrue: [^ nil].
	ns := found at: 1.
	aName := found at: 2.
	inst := found at: 3.
	"First, so a restore or session hook that reads the module's own globals
	finds this instance instead of coming back here."
	aModuleClass ___adoptInstance___: inst.
	"A namespace the session does not read (an app it has not joined): the
	lazy function-slot merge (___mergeCommittedFunctionSlots___) has to look
	there too.  Session state only."
	(ns == UserGlobals
		or: [ns == (SessionTemps current at: #'GrailCurrentApp' otherwise: nil)])
			ifFalse: [
				(SessionTemps current at: #'GrailAdoptedNamespaces' otherwise: nil)
					ifNil: [SessionTemps current at: #'GrailAdoptedNamespaces' put: (IdentitySet with: ns)]
					ifNotNil: [:set | set add: ns]].
	self ___grailReadingNamespace___: ns do: [
		self ___restoreCanonicalMetaclasses___: aName.
		self ___restoreCanonicalClassStructure___: aName.
		self ___restoreCanonicalMiRecords___.
		self ___restoreAllCanonicalMetaclasses___.
		self ___restoreAllBodyClassAttrs___.
		self ___restoreCanonicalFunctionSlots___.
		inst ___replayDefaultsAssignments___.
		self ___replayExitCallbacksOf___: aName].
	self ___runSessionInit___: inst.
	^ inst

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___allowBaseChange___: aKey while: aBlock [
	"Run aBlock with the base-change refusal lifted for aKey."

	| st allowed |
	st := SessionTemps current.
	allowed := st at: #'GrailBaseChangeAllowed' otherwise: nil.
	allowed isNil ifTrue: [allowed := Set new. st at: #'GrailBaseChangeAllowed' put: allowed].
	allowed add: aKey asString.
	^ aBlock ensure: [allowed remove: aKey asString ifAbsent: []]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___allowBaseChanges___: keys while: aBlock [
	"Run aBlock with the base-change refusal lifted for every key in keys: what
	an install's redeploy does for the base changes no stored instance depends
	on (___grailUninhabitedClassKeys___:)."

	| st allowed |
	st := SessionTemps current.
	allowed := st at: #'GrailBaseChangeAllowed' otherwise: nil.
	allowed isNil ifTrue: [allowed := Set new. st at: #'GrailBaseChangeAllowed' put: allowed].
	keys do: [:k | allowed add: k asString].
	^ aBlock ensure: [keys do: [:k | allowed remove: k asString ifAbsent: []]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___allowVanished___: aModuleName while: aBlock [
	"Run aBlock with the vanished-class refusal lifted for aModuleName."

	| st allowed |
	st := SessionTemps current.
	allowed := st at: #'GrailVanishedAllowed' otherwise: nil.
	allowed isNil ifTrue: [allowed := Set new. st at: #'GrailVanishedAllowed' put: allowed].
	allowed add: aModuleName asString.
	^ aBlock ensure: [allowed remove: aModuleName asString ifAbsent: []]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___aModuleBodyIsBuilding___ [
	"Is a module's body running now -- the innermost import on the stack --
	and is it not ``__main__''?  docs/Persistent_Modules_and_Classes.md §4:
	what a body makes, and what the code it calls makes, commits with the
	module.  A program's ``__main__'' is the program, not a module being
	built: what it does is the session's, whether or not it is on the stack
	(an app's ``__main__'' runs its body every run).  Asked by
	Object >> ___sessionLocalAttrAt___:put: (D15)."

	| stack innermost |
	stack := SessionTemps @env0:current @env0:at: #'GrailInitializingModules' otherwise: nil.
	(stack == nil or: [stack @env0:isEmpty]) ifTrue: [^ false].
	innermost := stack @env0:last.
	^ (innermost @env0:asString @env0:= '__main__') @env0:not

]

{ #category : 'Grail-Class Keywords' }
importlib class >> ___applyClassKeywords___: aDict to: aClass [
	"What the class-keyword loop does for a named ``boundary='' and
	``metaclass='', for a header with a ``**splat'' (ClassDefAst >>
	___hasKeywordSplat___): aDict is the header's one keyword dict
	(___classKeywordsFrom___:), so whether either is there is asked now."

	(aDict @env0:includesKey: 'boundary') ifTrue: [
		aClass @env1:___grailSetClassBoundary___: (aDict @env0:at: 'boundary')].
	(aDict @env0:includesKey: 'metaclass') ifTrue: [
		aClass @env1:___grailSetKeywordMetaclass___: (aDict @env0:at: 'metaclass')].
	^ aClass

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___applyMroOverrideDispatch___: aClass [
	"Make aClass's instances find their methods in the order its metaclass's
	mro() answered, where that is not the C3 order the class was built for.
	``class X(D, B, C, A, metaclass=PerverseMetaType)'', whose mro() reverses
	the list, finds A's ``f'' first (test_descr test_altmro).

	Grail dispatches through the Smalltalk chain plus the methods
	___mergeSecondaryBases___: copies onto a class, so another order is another
	round of copies.  For each def name, the first class in the answered order
	that DEFINES it -- a Python class, and its own def, not a copy some merge
	made -- wins, and its method is copied onto aClass unless the chain already
	reaches it there.

	Two things a copy cannot do are left as they were: aClass's own defs stay
	first wherever the order puts aClass itself, and a Smalltalk-written class
	in the order (object, dict) takes nothing away from the chain."

	| mro natural decided own |
	mro := self ___mroOverrideRegistry___ at: aClass otherwise: nil.
	mro isNil ifTrue: [^ self].
	natural := [self ___c3Linearize___: aClass bases: (self ___basesOf___: aClass)]
		on: Error, BaseException do: [:ex | ex return: nil].
	natural = mro ifTrue: [^ self].
	decided := IdentitySet new.
	own := aClass methodDictForEnv: 1.
	mro do: [:k |
		((k ~~ aClass and: [k isKindOf: Behavior])
			and: [k includesSelector: #'___pyDefinedClass___' environmentId: 1]) ifTrue: [
				(k methodDictForEnv: 1) ifNotNil: [:md |
					md keysDo: [:sel |
						((decided includes: sel) not
							and: [(k categoryOfSelector: sel environmentId: 1) = #'Grail-Class Methods'])
								ifTrue: [
									decided add: sel.
									((own notNil and: [own includesKey: sel])
										and: [(aClass categoryOfSelector: sel environmentId: 1) ~= #'Grail-MI-Inherited'])
											ifFalse: [
												(aClass whichClassIncludesSelector: sel environmentId: 1) == k
													ifFalse: [
														self ___copyMethod___: sel from: k to: aClass
															category: 'Grail-MI-Inherited']]]]]]].
	^ self
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___assignBases___: newBases to: aClass [
	"``aClass.__bases__ = newBases'', once Object >> ___grailAssignBases___: has
	made CPython's argument checks: the rest of type_set_bases
	(Objects/typeobject.c).

	The new bases are recorded FIRST, as tp_bases is set first.  Then every MRO
	from aClass down is recomputed (___mroHierarchy___:into:visited:), which
	runs a metaclass's mro() for each class that has one -- and an mro() may
	itself assign __bases__.  Only when all of that has succeeded is anything
	rebuilt to dispatch the new way: aClass re-rooted at its new solid base, and
	the classes that copy methods in (multiple inheritance, a custom mro())
	merged again (___restructureForBases___:).

	A FAILURE ANYWHERE puts every MRO it recomputed and the bases back BEFORE
	the exception reaches a handler.  A Python ``except'' runs on top of the
	stack, before anything unwinds, so putting things back from an ensure: block
	would come too late for it: test_mutable_bases_with_failing_mro checks
	E.__mro__ inside its ``except RuntimeError''.

	A REENTRANT assignment -- an mro() that assigns aClass.__bases__ again --
	replaces the record this one made, and then this one leaves everything as
	the inner one left it.  CPython tells the two apart the same way
	(``lookup_tp_bases(type) == new_bases''), and it is what keeps the inner,
	later assignment the one that stands (MroTest
	test_tp_subclasses_cycle_in_update_slots and its error-path twin)."

	| reg newArray oldEntry records below dispatched |
	reg := self ___miRegistry___.
	newArray := Array withAll: newBases.
	newArray do: [:b |
		(self ___base___: b reaches: aClass) ifTrue: [
			^ TypeError @env1:___signal___: 'a __bases__ item causes an inheritance cycle']].
	self ___rootForBases___: newArray of: aClass.
	oldEntry := reg at: aClass otherwise: nil.
	reg at: aClass put: {
		newArray.
		oldEntry isNil ifTrue: [self ___mroOf___: aClass] ifFalse: [oldEntry at: 2] }.
	records := OrderedCollection new.
	[self ___mroHierarchy___: aClass into: records visited: IdentitySet new]
		on: Error, BaseException
		do: [:ex |
			records reverseDo: [:each | self ___restoreMro___: each].
			(self ___basesRecordOf___: aClass) == newArray ifTrue: [
				oldEntry isNil
					ifTrue: [reg removeKey: aClass ifAbsent: [nil]]
					ifFalse: [reg at: aClass put: oldEntry]].
			PyKnownCall forgetAll.
			ex pass].
	(self ___basesRecordOf___: aClass) == newArray ifFalse: [^ self].
	"The known method calls are of what the old bases had: now, for the steps
	below may run Python code, and again after them."
	PyKnownCall forgetAll.
	below := aClass ___grailClassesBelow___.
	records do: [:each | below add: (each at: 1)].
	below := below asArray.
	dispatched := below collect: [:each | self ___reopenToStores___: each].
	self ___restructureForBases___: aClass.
	records do: [:each |
		(each at: 1) == aClass ifFalse: [self ___restructureForBases___: (each at: 1)]].
	"A base may have brought a data descriptor for an attribute that aClass, or a
	class below it, keeps in a slot."
	aClass ___grailClassesBelow___ do: [:each | each ___grailForwardMergedDataDescriptors___].
	below with: dispatched do: [:each :names |
		names do: [:name | each ___grailInstallSelfSendDispatchers___: name].
		#(#'__setattr__' #'__delattr__') do: [:name | self ___settleStoreHook___: name on: each]].
	(aClass whichClassIncludesSelector: #'__setattr__:_:' environmentId: 1) ifNotNil: [:owner |
		owner @env1:___grailIsPythonClass___ ifTrue: [
			aClass @env1:___grailForwardSlotSettersToSetattr___:
				(aClass @env1:___classAttrOverlayApplies___: aClass)]].
	self ___rehomeSubclass___: aClass.
	Behavior _clearLookupCaches: 1; _clearLookupCaches: 0.
	self ___forgetHandlesInheritedBy___: aClass.
	PyKnownCall forgetAll
]

{ #category : 'Grail-Naming' }
importlib class >> ___asSmalltalkClassName___: aPythonName [
	"Encode a Python CLASS name as its GemStone class name (ClassDefAst, the
	type() builtin).  The GemStone class name IS the class's identity, and
	cls.__name__ / cls.__qualname__ read it straight back -- so it must be the
	Python name unchanged.  Grail does NOT change case: GemStone accepts
	lower-case (and even reserved-word) class names, and a Python class is
	anonymous (in no SymbolDictionary) and never referenced by its bare
	Smalltalk name, so a lower-case name collides with nothing.  Capitalizing
	was pure Smalltalk convention; it made cls.__name__ wrong ('Base_set' for
	``base_set'') and forced a session-local mangled->original registry to
	patch it back -- both now gone.

	MODULE names take ___asSmalltalkModuleName___:, which now applies the SAME
	transform (only `.` -> `_`, no case change) so a module's backing class name
	also matches its Python name.  That backing class DOES land in the
	PythonModules SymbolDictionary -- which IS in the compile symbol list -- so
	the single call site (___buildModuleClass:name:) guards the rare name that
	would shadow a builtin or curated kernel class; the module name itself is no
	longer capitalized.

	The one transform GemStone forces on a class name: `.` is illegal, so a
	dotted Python name replaces each `.` with `_`.

	Examples:
	  ``hello``         → ``hello``
	  ``base_set``      → ``base_set``
	  ``re._parser``    → ``re__parser``
	  ``MyClass``       → ``MyClass``
	  ``_constants``    → ``_constants``"

	^ (aPythonName asString copyReplaceAll: '.' with: '_') asSymbol

]

{ #category : 'Grail-Naming' }
importlib class >> ___asSmalltalkModuleName___: aPythonName [
	"Encode a Python MODULE name as its backing GemStone class name in
	PythonModules.  Same transform as a user class (___asSmalltalkClassName___:):
	the only change is the GemStone-required `.` -> `_`, and case is PRESERVED so
	the Smalltalk class name matches the Python module name (``operator`` ->
	``operator``, ``re._parser`` -> ``re__parser``).  Module names used to be
	capitalized to dodge a collision with Globals in the compile symbol list;
	Globals is no longer in that list (see ___grailCompileSymbolList___), so the
	one remaining hazard -- a name that shadows a builtin or curated kernel class
	-- is handled at the call site (___buildModuleClass:name:), not by mangling
	every module name.

	A module name need not be an identifier, and GemStone takes only
	identifiers as class names: ``__import__('@test_1_tmp')'' was ArgumentError
	2149 (test_source_encoding test_file_parse), as was any module named
	``my-module''.  Such a name is escaped (___escapedModuleName___:), and so
	is a name that already starts as an escaped one does, so that no module
	takes the class another's escape names; every other name GemStone accepts
	keeps its spelling."

	| encoded |
	encoded := self ___asSmalltalkClassName___: aPythonName.
	((self ___isLegalClassName___: encoded)
		and: [(encoded asString beginsWith: self ___escapedModulePrefix___) not])
			ifTrue: [^ encoded].
	^ (self ___escapedModuleName___: aPythonName) asSymbol

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___attrAccessorsEnabled___ [
	"Whether the GRAIL_ATTR_ACCESSORS flag is on (stage 3 of the object-model
	refactor): AttributeAst then compiles a Python READ ``recv.x'' on a receiver
	that is not the method's own self (and not a statically known module or
	class) to the direct env-1 unary send ``(recv) ___pyattr_x___'' instead of
	``(recv) ___pyAttrLoad___: #x''; ClassDefAst runs the #965 attribute
	inference for every class (dynamic storage unless GRAIL_INFERRED_SLOTS is
	also on) and emits read accessors for the class's methods and class-body
	attributes (object class>>___grailInstallAttrReadAccessors___:); the
	doesNotUnderstand hooks answer a ``___pyattr_x___'' miss through the loader;
	and, with GRAIL_DIRECT_CALLS also on, a bare unary send is always a CALL --
	CallAst lifts #967's exclusion 6 and module's hook calls what a unary miss
	loads.  Cached in session-state slot 27 (25 = direct calls, 26 = its
	selector memo).  OFF by default -- on only when set to a non-empty value
	other than ``0'' / ``false'' / ``no'' / ``off'' -- and every runtime branch
	this flag adds is gated on it."

	| raw on |
	on := System __sessionStateAt: 27.
	on == nil ifFalse: [^ on].
	raw := System gemEnvironmentVariable: 'GRAIL_ATTR_ACCESSORS'.
	on := raw notNil
		and: [raw isEmpty not
		and: [(#('0' 'false' 'FALSE' 'no' 'NO' 'off' 'OFF') includes: raw) not]].
	System __sessionStateAt: 27 put: on.
	^ on

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___attrAccessorsEnabledForSource___: aPathOrNil [
	"Whether the class statements of the source at aPathOrNil get inference-
	driven attribute accessors: the flag is on AND the file is not one of
	Grail's bundled Python sources -- the same exclusion, for the same reason,
	as ___inferredSlotsEnabledForSource___: (the inferred SETTER is a raw store
	that bypasses __setattr__ / the dispatcher installer, and the runtime peeks
	at those classes' dynamic instVars).  The READ emission has no source gate:
	a bundled class reached from user code simply misses into the hook."

	self ___attrAccessorsEnabled___ ifFalse: [^ false].
	^ (self ___bundledRuntimeSource___: aPathOrNil) not

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___attrAccessorsForce___: aBoolean [
	"Seed the cached GRAIL_ATTR_ACCESSORS flag directly, bypassing the env-var
	read, so an SUnit test can drive read accessors without touching the OS
	environment.  Paired with ___attrAccessorsInvalidate___ (call it in tearDown)."

	System __sessionStateAt: 27 put: aBoolean.

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___attrAccessorsInvalidate___ [
	"Forget the cached GRAIL_ATTR_ACCESSORS flag so the next
	___attrAccessorsEnabled___ re-reads the environment."

	System __sessionStateAt: 27 put: nil.

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___awaitModuleInit___: aName [
	"A sys.modules HIT on a module whose body ANOTHER GsProcess is still
	running: wait until that body finishes, as CPython's import does on the
	module's lock -- unless waiting would deadlock, which CPython detects too
	and answers the partial module (two threads importing each other's
	modules).  Its own process's body is a circular import and passes, as
	before.

	The common case is one dictionary probe: nothing is being initialized
	(the table is empty outside imports), or nothing by anyone else.  The wait
	polls rather than parking on a semaphore -- it is reached only when two
	threads really race one import -- and stops if the owner dies without
	releasing.

	Answers whether it waited, so the caller looks in sys.modules again only
	then: the module it found before the wait is gone from there if the
	owner's body raised (#3211)."

	| owners owner me waits |
	owners := SessionTemps current at: #'GrailModuleInitOwners' otherwise: nil.
	(owners == nil or: [owners isEmpty]) ifTrue: [^ false].
	owner := owners at: aName asString otherwise: nil.
	owner == nil ifTrue: [^ false].
	"The THREAD, not the process: a generator in the module's own body is the
	same thread importing it circularly."
	me := self ___pythonThreadOf___: Processor activeProcess.
	owner == me ifTrue: [^ false].
	waits := SessionTemps current at: #'GrailImportWaits'
		ifAbsentPut: [IdentityKeyValueDictionary new].
	(self ___importWaitFrom___: me on: owner wouldDeadlock: waits owners: owners)
		ifTrue: [^ false].
	waits at: me put: aName asString.
	[[(owners at: aName asString otherwise: nil) == owner
		and: [owner _isTerminated not]]
			whileTrue: [(Delay forMilliseconds: 1) wait]]
		ensure: [waits removeKey: me ifAbsent: []].
	^ true

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___base___: aBase reaches: aClass [
	"Would naming aBase as one of aClass's bases make a cycle?  True when aBase
	is aClass, has it in its MRO, or reaches it through the bases each class has
	NOW.

	The last clause is the one CPython adds for reentrance
	(type_is_subtype_base_chain in type_set_bases): an mro() running inside
	another class's assignment sees that class's new bases recorded but its MRO
	not recomputed yet, so the MRO alone would let ``B1.__bases__ = (B2,)''
	through while B2's new base is B1 (MroTest
	test_reent_set_bases_tp_base_cycle)."

	| seen todo |
	aBase == aClass ifTrue: [^ true].
	(aBase isKindOf: Behavior) ifFalse: [^ false].
	((self ___mroOf___: aBase) includesIdentical: aClass) ifTrue: [^ true].
	seen := IdentitySet new.
	todo := OrderedCollection with: aBase.
	[todo isEmpty] whileFalse: [ | k entry |
		k := todo removeFirst.
		k == aClass ifTrue: [^ true].
		((k isKindOf: Behavior) and: [(seen includes: k) not]) ifTrue: [
			seen add: k.
			entry := self ___miRegistry___ at: k otherwise: nil.
			entry isNil
				ifTrue: [k superclass ifNotNil: [:s | todo add: s]]
				ifFalse: [todo addAll: (entry at: 1)]]].
	^ false
]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___baseChangeAllowed___: aKey [
	"Whether the base-change refusal is lifted for this registry key -- set for
	the duration of the reload gemdb.schema.rebase drives, and cleared in its
	ensure: block.  A session-local flag, because the allowance belongs to the
	one operation that knows what to do with the stranded instances."

	| allowed |
	allowed := SessionTemps current at: #'GrailBaseChangeAllowed' otherwise: nil.
	allowed isNil ifTrue: [^ false].
	^ allowed includes: aKey asString

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___basesOf___: aClass [
	"aClass's bases: the ones recorded for it -- a multiple-inheritance class, or
	one whose __bases__ were assigned -- else the ones __bases__ derives."

	| entry |
	entry := self ___miRegistry___ at: aClass otherwise: nil.
	entry isNil ifFalse: [^ entry at: 1].
	^ Array withAll: aClass @env1:__bases__
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___basesRecordOf___: aClass [
	"The bases Array recorded for aClass, or nil.  Compared BY IDENTITY to tell
	whether a reentrant assignment replaced it (___assignBases___:to:)."

	| entry |
	entry := self ___miRegistry___ at: aClass otherwise: nil.
	^ entry isNil ifTrue: [nil] ifFalse: [entry at: 1]
]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___beginBodyRecordsOf___: aModuleName [
	"aModuleName's body is about to run (___pushInitializingModule___:), so the
	committed records its PREVIOUS run left -- function signatures, annotations
	and defaults (module >> ___recordFunctionMeta___:name:value:), body class
	attribute stores, deleted defs, direct metaclasses (___bodyRecordKeys___) --
	are about to be superseded.  This run records into a FRESH, session-local
	set instead; ___endBodyRecordsOf___: writes it over the committed one when
	the body is done, and only where it differs.

	They used to be dropped here and written again as the body ran.  Each of
	those is a write even when the record comes out the same, and an app's
	``__main__'' runs its body on every run, so a top file with one function
	taking parameters never re-ran clean -- and ``with gemdb.transaction():''
	refuses a dirty session (#1862).  A deployed module rebuilt in place took
	the same two writes for nothing.

	A session-local module (``__main__'' outside an app) records nothing, so it
	gets no set; a body run again before it finished (a re-entrant import)
	starts the set afresh, as dropping the record did.

	The entry is { namespace. records. discarded }: a body that fails marks it
	discarded (___discardBodyRecordsOf___:), and its records are then never
	written."

	| pend |
	pend := SessionTemps current at: #'GrailPendingBodyRecords' otherwise: nil.
	(self ___isSessionLocalModule___: aModuleName) ifTrue: [
		pend isNil ifFalse: [pend removeKey: aModuleName asString ifAbsent: []].
		^ self].
	pend isNil ifTrue: [
		pend := KeyValueDictionary new.
		SessionTemps current at: #'GrailPendingBodyRecords' put: pend].
	pend at: aModuleName asString put: { self ___grailNamespace___ . KeyValueDictionary new . false }

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___beginDepCollection___: aName [
	"A Set: a body that runs a long loop -- a reloader serving an app from
	module level -- imports the same modules over and over, and every one of
	those imports lands here."
	self ___depCollectorStack___ addLast: { aName asString . Set new }

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___bind: aChildModule onParent: aParent as: anAttrName [
	"Bind aChildModule on aParent under anAttrName.  Writes to
	BOTH the parent's SymbolDictionary slot (so `self at:`
	fallbacks see it) AND the parent's dynamic instVar storage (so
	Phase A attribute reads via `dynamicInstVarAt:ifAbsent:` find
	the child module).  Both writes matter for cross-module
	resolution: SymbolDictionary inheritance still backs legacy
	read paths, and dynamic instVars are the Phase A canonical
	storage that NameAst / AssignAst codegen consult."

	| sym |
	sym := anAttrName asSymbol.
	"A meta-path finder may put ANY object in sys.modules -- six's ``six.moves''
	is an instance of a plain class, not of Grail's ``module'' -- and the two
	stores below are module storage: SymbolDictionary slot plus dynamic instVar.
	CPython's machinery does one thing here, ``setattr(parent, child, mod)'', so
	a foreign parent gets exactly that and nothing else: the builtin, so a
	__setattr__ of its class runs and can refuse.  A direct store skipped it,
	and a package that replaced itself with an object refusing attributes
	still held the submodule (#3507).  Guarded: a module with no body to run
	is bound here, at registration, and one with a body goes through
	___bindOnCurrentParent___:named:, which reports a refusal."
	(aParent isKindOf: SymbolDictionary) ifFalse: [
		^ [(builtins ___instance___) @env1:setattr: aParent _: sym asString _: aChildModule]
			on: AbstractException do: [:e | e return: nil]].
	"Don't let a like-named submodule clobber a NATIVE parent module's
	own attribute accessor.  ``html'' (Smalltalk html.gs) compiles an
	``entities'' method returning Grail's curated HTML-entities table
	(which Grail's ``unescape'' and HtmlTestCase validate — its keys
	are semicolon-less, e.g. ``acE'' not CPython's ``acE;'').  Django's
	``from html.parser import HTMLParser'' pulls in the vendored
	``html.entities'' submodule; that submodule stays reachable through
	sys.modules (``from html.entities import html5'' still resolves by
	name, so the parser gets the full CPython table) but must NOT
	overwrite html's native ``entities'' attribute.

	Scoped to NATIVE modules (hand-written Smalltalk module subclasses
	in the ``Python'' dictionary): a LOADED Python module's class lives
	in ``PythonModules'' and its top-level ``def''s are genuine
	attributes that a like-named submodule legitimately shadows — e.g.
	twilio's ``from twilio.base import values'' must see the ``values''
	SUBMODULE, so binding there must proceed normally."
	(((aParent class whichClassIncludesSelector: sym environmentId: 1) notNil)
		and: [(self ___grailModuleClassAt___: aParent class name asSymbol) isNil])
		ifTrue: [^ self].
	"Idempotence: when both stores already hold this exact child there is
	nothing to write -- and on a COMMITTED parent (a canonically deployed
	package) the unconditional re-store dirtied every session that ran a
	dotted import: ``import gemdb.sessions'' marked the transaction as
	needing a commit before the user had changed anything, tripping
	gemdb's transaction-entry check (docs/GemDB_Module.md, session
	hygiene).  ``from gemdb import sessions'' never wrote; the two import
	spellings should leave the same session state."
	(((aParent at: sym otherwise: nil) == aChildModule)
		and: [(aParent dynamicInstVarAt: sym) == aChildModule])
		ifTrue: [^ self].
	aParent at: sym put: aChildModule.
	"Binding the child is part of building it, so it commits with the
	deployment even on a parent whose later stores are session-local:
	otherwise a session binding a deployed ``xml'' finds no ``xml.etree''."
	module ___withPersistentGlobalStores___: [
		aParent dynamicInstVarAt: sym put: aChildModule].

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___bindBodySubmodulesOf___: aName [
	"Import, through the ordinary path, each module of aName's own PACKAGE TREE
	its body imported -- the ``top.*'' entries of its dependency record, top
	being aName's top-level package -- that this session has not imported yet
	(issue #1475).  Called by the warm bind.

	The warm bind does not run the body, so neither do the body's imports: a
	package whose ``__init__'' does ``from . import api'' bound with
	``pkg.api'' reachable as an attribute but missing from sys.modules, and
	with api's __session_init__ never run -- so the session saw api's
	committed state without the hook meant to re-bind its files, sockets and
	environment snapshots.  CPython re-executes the body, so the import
	happens; this makes it.  Each one is current (the package being current
	says its dependencies are), so its load is a warm bind of its own, which
	registers it, adopts it and runs its hook -- and binds what ITS body
	imported in turn.

	The package TREE and not only aName's children, because a submodule's
	body imports its siblings: asyncio's __init__ imports asyncio.events,
	whose ``from . import format_helpers'' is what puts asyncio.format_helpers
	in sys.modules.  Each module is registered before this runs for it, so a
	cycle among siblings stops at the lookup.  Modules outside the tree
	(``import json'') are left to whatever imports them next: an import of one
	binds it then.

	Parents first, then by name: the record is a set and keeps no order, and
	``pkg.sub.mod'' needs ``pkg.sub'' registered before it.

	A failure propagates, as the body's own import would have raised it."

	| rec prefix names |
	rec := self ___canonicalModuleDeps___ ifNotNil: [:reg | reg at: aName asString otherwise: nil].
	rec isNil ifTrue: [^ self].
	prefix := (aName asString subStrings: '.') first , '.'.
	names := ((rec at: 2) collect: [:pair | (pair at: 1) asString])
		select: [:n | n size > prefix size and: [(n copyFrom: 1 to: prefix size) = prefix]].
	"With the packages on the way to each: the record never names a namespace
	package, which has no file, and ``pkg.ns.mod'' bound without ``pkg.ns''
	is a module whose package is missing from sys.modules."
	names := self ___withEnclosingPackages___: names below: prefix.
	"Parents first: a dependency outside aName's own subtree can sit at any
	depth, and binding it binds its parents' body imports too."
	names := names asSortedCollection: [:x :y |
		| dx dy |
		dx := x occurrencesOf: $..
		dy := y occurrencesOf: $..
		dx = dy ifTrue: [x <= y] ifFalse: [dx < dy]].
	names do: [:n | | path |
		(self @env1:lookupModule: n) isNil ifTrue: [
			path := self @env1:___moduleNameToPath___: n.
			path isNil
				ifTrue: [self @env1:___loadNamespacePackageIfAny___: n]
				ifFalse: [self loadModuleFromPath: path name: n]]]

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___bindOnCurrentParent___: aModule named: moduleName [
	"Bind aModule -- what an import of moduleName answers once its body has
	run -- on the package sys.modules holds for its parent NOW.  CPython's
	_find_and_load_unlocked does ``setattr(sys.modules[parent], child,
	module)'' after the load, and warns with ImportWarning when the parent
	refuses the attribute.

	This is the only binding a module with a body gets (registerModule:with:
	bindOnParent:).  Both are read from sys.modules now, because the body may
	have replaced either: a module that replaces itself (#3428), or a body that
	pops its PARENT and imports it again (#3507; test_import's
	test_import_from_unloaded_package)."

	| parts parentName child parent b |
	parts := $. split: moduleName asString.
	parts size > 1 ifFalse: [^ self].
	parentName := '.' join: (parts copyFrom: 1 to: parts size - 1).
	child := parts last.
	parent := self @env1:modules at: parentName ifAbsent: [nil].
	(parent isNil or: [parent == None]) ifTrue: [^ self].
	"A parent that is not a module -- a meta-path finder's object, or a
	package's replacement of itself -- gets setattr and nothing else, as in
	___bind:onParent:as:, which registration called silently.  Here it is
	the builtin, so a __setattr__ of the parent's class runs, as in CPython.
	Its AttributeError is CPython's ImportWarning (test_import's
	test_unwritable_module), and any other exception propagates."
	(parent isKindOf: SymbolDictionary) ifFalse: [
		b := builtins ___instance___.
		^ [b @env1:setattr: parent _: child _: aModule]
			on: AttributeError do: [:ex |
				((Python at: #warnings) ___instance___)
					@env1:warn: 'Cannot set an attribute on '
						, (b @env1:repr: parentName) asString
						, ' for child module ' , (b @env1:repr: child) asString
					_: (Python at: #'ImportWarning').
				ex return: nil]].
	self ___bind: aModule onParent: parent as: child

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___bindOrphansOf___: aName on: aModule [
	"Bind onto aModule, just registered as aName, each submodule of it
	registered while no module of that name was in sys.modules, and forget
	them (registerModule:with: records them in ___orphanedSubmodules___).

	CPython binds a submodule onto its package as it imports it, and it
	always imports the package first.  Grail has entry points that can load a
	submodule before its package -- loadModuleFromPath: on pkg._leaf and then
	on pkg/__init__.py (SubmoduleAutoBindTestCase) -- and this gives the
	package the binding CPython's order would have.  An orphan that sys.modules
	no longer holds, or holds a different module for, is dropped unbound.

	It used to bind EVERY aName.child key in sys.modules, which also bound a
	child an earlier module of this name had left there: after a test deleted
	sys.modules['spam'] and kept 'spam.ham', the next, unrelated spam got a
	ham attribute (test_importlib's ReloadTests)."

	| orphans prefix found mods |
	orphans := self ___orphanedSubmodules___.
	orphans isEmpty ifTrue: [^ self].
	prefix := aName asString , '.'.
	found := orphans keys select: [:k |
		(k size > prefix size)
			and: [(k copyFrom: 1 to: prefix size) = prefix
			and: [(k indexOf: $. startingAt: prefix size + 1) = 0]]].
	found isEmpty ifTrue: [^ self].
	mods := self @env1:modules.
	found do: [:k | | child |
		child := orphans removeKey: k.
		(mods at: k otherwise: nil) == child ifTrue: [
			self ___bind: child onParent: aModule as: (k copyFrom: prefix size + 1 to: k size)]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___bodyBoundNamesOf___: moduleAst functions: functionNames [
	"The names a module body binds by its own statements: its top-level defs
	(functionNames, when the build has them), every variable it assigns, its
	class statements and the names its imports bind.  What a build may treat as
	the module's own, for the stale-method sweep (___removeStaleModuleMethods___:
	from:boundBy:functions:) and a rebuild's leftover globals
	(___dropGlobalsNotRebound___:name:ast:path:rebound:staleDefs:)."

	| bound |
	bound := IdentitySet new.
	functionNames do: [:n | bound add: n asSymbol].
	moduleAst body variables do: [:n | bound add: n asSymbol].
	moduleAst body body do: [:stmt |
		((stmt isKindOf: ClassDefAst) or: [stmt isKindOf: FunctionDefAst])
			ifTrue: [bound add: stmt name asSymbol]].
	(moduleAst body ___importBoundNamesInto___: IdentitySet new)
		do: [:n | bound add: n asSymbol].
	^ bound

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___bodyRecord___: aRegistryKey of: aModuleName [
	"aModuleName's record in the registry aRegistryKey names (one of
	___bodyRecordKeys___), or nil: while its body runs in this session, the
	record that run is building (___beginBodyRecordsOf___:), otherwise the
	committed one.  PEEKS."

	| recs reg |
	recs := self ___pendingBodyRecordsOf___: aModuleName.
	recs isNil ifFalse: [^ recs at: aRegistryKey otherwise: nil].
	reg := self ___grailNamespace___ at: aRegistryKey otherwise: nil.
	reg isNil ifTrue: [^ nil].
	^ reg at: aModuleName asString otherwise: nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___bodyRecord___: aRegistryKey of: aModuleName put: aRecord [
	"Make aRecord aModuleName's record in the registry aRegistryKey names: the
	running body's own set when there is one (___beginBodyRecordsOf___:),
	committed by ___endBodyRecordsOf___: if it changed anything, otherwise the
	committed registry itself."

	| recs reg |
	recs := self ___pendingBodyRecordsOf___: aModuleName.
	recs isNil ifFalse: [^ recs at: aRegistryKey put: aRecord].
	reg := self ___grailNamespace___ at: aRegistryKey otherwise: nil.
	reg isNil ifTrue: [
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: aRegistryKey put: reg].
	^ reg at: aModuleName asString put: aRecord

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___bodyRecordKeys___ [
	"The registries a module body's run records into, each an
	RcKeyValueDictionary in the module's namespace keyed by the module's name:
	what a session that binds the deployed module, and so never runs its body,
	needs from it (docs/Persistent_Modules_and_Classes.md par.4.3)."

	^ #(#'GrailCanonicalFunctionMeta' #'GrailCanonicalBodyClassAttrs'
		#'GrailCanonicalBodyDeletedDefs' #'GrailCanonicalDirectMetaclasses'
		#'GrailCanonicalFunctionSlots' #'GrailCanonicalFunctionHandles'
		#'GrailCanonicalExitCallbacks')

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___bodyRecordsIn___: ns key: aRegistryKey do: aBlock [
	"Evaluate aBlock with each module name and its record in ns's registry
	aRegistryKey, as ___bodyRecord___:of: reads them: a module whose body is
	running in this session contributes the record that run is building, not
	its superseded committed one."

	| reg pend |
	pend := SessionTemps current at: #'GrailPendingBodyRecords' otherwise: nil.
	reg := ns at: aRegistryKey otherwise: nil.
	reg isNil ifFalse: [
		reg keysAndValuesDo: [:modName :rec | | entry |
			entry := pend isNil ifTrue: [nil] ifFalse: [pend at: modName asString otherwise: nil].
			(entry notNil and: [(entry at: 1) == ns]) ifFalse: [aBlock value: modName value: rec]]].
	pend isNil ifFalse: [
		pend keysAndValuesDo: [:modName :entry |
			(entry at: 1) == ns ifTrue: [
				((entry at: 2) at: aRegistryKey otherwise: nil)
					ifNotNil: [:rec | aBlock value: modName value: rec]]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___buildAgain___: pathString name: moduleName file: aFile [
	"Build the deployed module moduleName from its source for THIS SESSION, and
	answer the new module.  The deployed one is left as it is, and nothing is
	recorded: it is the build import_fresh_module gets
	(___isSessionLocalModule___:), except that the new module stays in
	sys.modules, as a module an import statement built does."

	| fresh classes mod |
	fresh := SessionTemps current at: #'GrailFreshImports' ifAbsentPut: [Set new].
	fresh add: moduleName.
	^ [mod := self ___loadModuleFromPath___: pathString name: moduleName file: aFile]
		ensure: [
			fresh remove: moduleName ifAbsent: [].
			"Not left where generated code looks a module's class up by name,
			ahead of PythonModules (grail >> _end_fresh_import:)."
			mod == nil ifFalse: [
				classes := self ___sessionModuleClasses___.
				(classes keys select: [:k | (classes at: k) == mod class])
					do: [:k | classes removeKey: k]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___buildModuleClass: moduleAst name: moduleName [
	"Announce the module's source path to codegen for the duration of the
	compile, then do the work.

	This is the single seam where a ModuleAst carrying a path reaches codegen
	(both loadModuleFromPath: and reload: come through here), so it is the one
	place that has to set CallAst >> sourcePath -- which the PyCode emitters
	read for ``co_filename''.  Restored in an ensure: so a failed compile cannot
	leak a stale path into an unrelated one, and so a nested compile (a module
	whose body imports another) puts its parent's path back on the way out.

	A thin wrapper rather than an indented block around the 260-line body: the
	re-indent would have swamped the change.  It also counts the builds in
	progress, for the frame-size guard's warnings (P4.6d,
	___frameLimitFlushWarnings___)."

	| saved temps result |
	saved := CallAst sourcePath.
	CallAst sourcePath: moduleAst path.
	"Builds in progress, so the frame-size guard queues its warnings until
	the build ends (___frameLimitFlushWarnings___)."
	temps := SessionTemps current.
	temps at: #'___grailIRFrameLimitBuildDepth___'
		put: (temps at: #'___grailIRFrameLimitBuildDepth___' otherwise: 0) + 1.
	result := [self ___buildModuleClassBody: moduleAst name: moduleName]
		ensure: [
			CallAst sourcePath: saved.
			temps at: #'___grailIRFrameLimitBuildDepth___'
				put: ((temps at: #'___grailIRFrameLimitBuildDepth___' otherwise: 1) - 1 max: 0)].
	(temps at: #'___grailIRFrameLimitBuildDepth___' otherwise: 0) = 0
		ifTrue: [self ___frameLimitFlushWarnings___].
	^ result

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___buildModuleClassBody: moduleAst name: moduleName [
	"Compile a Python module's parsed AST into its Smalltalk class and return
	the class.  Creating the class via ``module subclass:`` re-parents (reuses)
	an existing class of the same name, so calling this again on reload
	recompiles the SAME class in place -- preserving the module instance's
	identity.  Shared by loadModuleFromPath: and reload:."

	| moduleClass moduleClassName classes variables variableNames stream methodSource sl topLevelDefs functionNames lf savedFuture previousMethods seam |
	"The module's classes are about to be made anew: release the builders the
	previous build cached for them (___irBuilderCache___)."
	self ___irBuilderCacheForgetModule___: moduleName.
	"Collect declared variable names from the module body"
	variables := moduleAst body variables.
	variableNames := variables asArray.

	"Build the Smalltalk class name from the Python module name -- the same
	encoding as a user class, so the class name matches the Python module name.
	Guard the ONE hazard a module class has that a user class does not: it lands
	in PythonModules, which IS in the Grail compile symbol list, so a module
	whose encoded name matches a Python builtin or one of the curated kernel
	classes that generated code references by bare name would shadow it -- e.g.
	a module named 'Array' would capture the tuple instantiator's Array
	reference.  In that rare case prefix 'Py'.  (User classes -- ClassDefAst --
	are anonymous, in no dictionary, so they never shadow; Globals is
	deliberately NOT in the compile list, so kernel names Python never sees
	cannot be shadowed.)"
	moduleClassName := self ___asSmalltalkModuleName___: moduleName.
	((self ___moduleNameShadowsCompileScope___: moduleClassName)
		or: [self ___moduleDefinesItsOwnName___: moduleAst as: moduleClassName])
			ifTrue: [moduleClassName := ('Py' , moduleClassName asString) asSymbol].
	classes := (self ___isSessionLocalModule___: moduleName)
		ifTrue: [self ___sessionModuleClasses___]
		ifFalse: [self ___grailModuleClassesIn___: self ___grailNamespace___ create: true].
	moduleClassName := self ___moduleClassKeyFor___: moduleName spelled: moduleClassName in: classes.

	"Create or recreate the Smalltalk class for this module.  Always go
	through ``module subclass:`` rather than reusing a previously-
	registered binding — when the Grail class hierarchy has shifted
	(e.g. a new instVar on ``module``), Smalltalk's ``subclass:``
	re-parents the existing class on the current ``module``, sweeping
	up the orphan and restoring the singleton invariant for any code
	path that flows through this class.

	Phase A: module globals live in dynamicInstVarAt: storage on the
	instance — NOT in static instVar slots.  This matches Python's
	module-as-dict semantics: setattr/delattr/hasattr all reach the
	same backing store, and `del x` truly removes the binding rather
	than nilling a slot."
	"A session-local module (``__main__'') is filed in a SESSION dictionary,
	not PythonModules: filing it there is a repository write under a name every
	session's script shares (issue #851; ___isSessionLocalModule___:)."
	moduleClass := module subclass: moduleClassName
		instVarNames: #()
		classVars: #()
		classInstVars: #()
		poolDictionaries: #()
		inDictionary: classes
		options: #().
	(moduleClass _extraDictAt: #'GrailModuleName') = moduleName asString ifFalse: [
		moduleClass _extraDictAt: #'GrailModuleName' put: moduleName asString].
	"``__transient__'' names: kept per session, never committed (§5.3)."
	self ___installTransientGlobals___: (self ___transientNamesIn___: moduleAst) on: moduleClass.
	"What the PREVIOUS build generated, when this is a rebuild -- swept at the
	end of the build for whatever this one does not compile again (#1219)."
	previousMethods := self ___moduleGeneratedMethodsOf___: moduleClass.

	"Compile top-level `def` statements as real methods on the
	module class. Scan for FunctionDefAst nodes, pre-register stubs so
	inter-function calls resolve, then compile real methods."
	lf := Character lf asString.
	sl := self ___grailCompileSymbolList___.
	topLevelDefs := moduleAst body body select: [:stmt |
		stmt isKindOf: FunctionDefAst].
	"Only the LAST top-level def of a name is a method (#2166): an earlier one
	is built as a closure its statement stores in the slot, as a def in a
	module-level ``if'' is (FunctionDefAst >> isModuleLevelDef), so code
	between the two sees it.  Compiling it as a method too left the method
	dict holding whichever of its selectors the last def did not replace.

	That covers an @overload STUB followed by its implementation, which used
	to need a rule of its own: the stub's fixed-arity selector survived an
	implementation compiled only as the varargs form, so ``f(1)'' ran the stub
	(pydantic's computed_field answered None).  The stub's statement still
	runs, and overload() now receives the stub itself.  A stub with no
	implementation after it is the last def of its name and keeps its method."
	[ | last |
	last := Dictionary new.
	topLevelDefs do: [:stmt | last at: stmt name asString put: stmt].
	topLevelDefs := topLevelDefs select: [:stmt | (last at: stmt name asString) == stmt]] value.
	"Nor is a ``def _'' (#2854): it binds ``_'', which no selector can spell,
	and is built as a closure its statement stores there, as
	FunctionDefAst >> isModuleLevelDef says."
	topLevelDefs := topLevelDefs reject: [:stmt | NameAst ___isUnderscoreBinding___: stmt name].
	functionNames := IdentitySet new.
	topLevelDefs do: [:stmt | functionNames add: stmt name asSymbol].

	"Pre-register stub methods for each function so inter-function calls
	resolve during codegen (avoids forward-reference timing issues)."
	topLevelDefs do: [:stmt |
		moduleClass compileMethod: stmt generateModuleMethodStubSource
			dictionaries: sl
			category: 'Grail-Methods'
			environmentId: 1.
	].

	"Class definitions are emitted as runtime statements in the module
	body; no install-time class creation is required."

	"Set compile-time context so CallAst and FunctionDefAst emit module-
	aware code (self-sends, BoundMethod assignments).  Phase A:
	moduleVariableNames tells NameAst/AssignAst/DeleteAst which bare
	names are module-scope (route through dynamicInstVarAt:) versus
	function-local (Smalltalk temps).  Include function names too —
	their BoundMethod handles live in the same dynamic-instVar store
	as plain values, so bare-name reads of ``add'' (`f = add`) emit
	the same dynamicInstVarAt:ifAbsent: probe.  Direct call sites
	`add(...)` are intercepted by CallAst's bare-call dispatcher
	separately and rewritten to ``self add:'' self-sends."
	CallAst moduleClassBeingCompiled: moduleClass.
	"The Python module NAME as well: FunctionDefAst stamps it onto a closure's
	__module__, which a closure cannot otherwise know.  The class's Smalltalk
	name is mangled from the dotted Python one, so the class alone will not do."
	CallAst moduleNameBeingCompiled: moduleName.
	CallAst moduleFunctionNames: functionNames.
	CallAst moduleVariableNames: variables.
	"The module-level ``class'' statement names, for the direct-call emitter's
	class-like-receiver exclusion (GRAIL_DIRECT_CALLS; CallAst>>___directCallSelector___):
	``Outer.Inner(1)'' on such a name must keep load-then-call, because the direct
	1-arg send would land on the class-side data-attribute SETTER accessor."
	CallAst moduleClassNames: (IdentitySet withAll:
		((moduleAst body body select: [:stmt | stmt isKindOf: ClassDefAst])
			collect: [:stmt | stmt name asSymbol])).
	"...and the names module-scope import statements bind (nested in if/try
	arms too, not inside defs/classes): a zero-argument direct call through one
	of them must keep load-then-call -- see CallAst>>___receiverIsImportBound___:."
	CallAst moduleImportNames: (moduleAst body ___importBoundNamesInto___: IdentitySet new).
	CallAst moduleReboundDefNames: moduleAst ___reboundDefNames___.
	"``from __future__ import annotations'' for the WHOLE compile, not only the
	 module body's emit (ModuleAst >> printSmalltalkOn: sets it there): a
	 top-level def is compiled below, as a method of its own, and a class nested
	 in it read the flag as false -- its annotations came out EVALUATED where
	 PEP 563 stores strings (test_annotationlib's nested() generic class)."
	savedFuture := CallAst futureAnnotations.
	CallAst futureAnnotations: moduleAst ___hasFutureAnnotations___.
	[
		| debugStream debugClassName tpzPath irPath traceDir irEnabled |
		"Accumulate every method source we hand to compileMethod: into a
		Topaz-style input file under <traceDir>/.  One file per module
		(``__main__'' for the script under runPath:, plus every
		transitively imported module), keyed by Python name, so a
		reader can see all the generated Smalltalk in one place.

		The file is NOT a literal replay of what loadModuleFromPath:
		does — the module class is created here at runtime via
		``module subclass: ...'', not via a topaz ``doit''.  The
		``category:'' / ``method:'' / ``%'' framing is a debugging aid
		that mirrors what GemStone would see if you compiled the
		methods by hand.

		Tracing is OPT-IN: ``___codegenTraceDir___'' returns the value
		of the ``GRAIL_CODEGEN_TRACE_DIR'' env var, or nil if unset.
		When nil, every ``traceDir ifNotNil:'' block below is skipped —
		no debug-stream writes, no file I/O, no IR snapshot.  The
		compile path is unaffected."
		traceDir := self ___codegenTraceDir___.
		traceDir ifNotNil: [
			tpzPath := traceDir , '/' , moduleName , '.tpz'.
			irPath := traceDir , '/' , moduleName , '.ir'.
			debugStream := PrettyWriteStream on: Unicode7 new.
			debugClassName := moduleClassName asString.
			debugStream
				nextPutAll: '! '; nextPutAll: tpzPath;
				nextPutAll: ' — methods compiled by loadModuleFromPath:'; lf;
				nextPutAll: '! Module: '; nextPutAll: moduleName;
				nextPutAll: '   Class: '; nextPutAll: debugClassName; lf; lf;
				"The subclass: call that loadModuleFromPath: makes to create
				the module class.  Phase A: instVarNames is empty — module
				globals live in dynamicInstVarAt: storage.  The parser-seen
				names are emitted as a header comment for reference."
				nextPutAll: '! Phase A module-scope names ('.
			variableNames do: [:n |
				debugStream space; nextPutAll: n asString].
			debugStream
				nextPutAll: ' ) — stored via dynamicInstVarAt:put:'; lf;
				nextPutAll: 'doit'; lf;
				nextPutAll: 'module subclass: '''; nextPutAll: debugClassName; nextPutAll: ''''; lf;
				nextPutAll: '  instVarNames: #()'; lf;
				nextPutAll: '  classVars: #()'; lf;
				nextPutAll: '  classInstVars: #()'; lf;
				nextPutAll: '  poolDictionaries: #()'; lf;
				nextPutAll: '  inDictionary: PythonModules'; lf;
				nextPutAll: '  options: #()'; lf;
				nextPutAll: '%'; lf; lf;
				nextPutAll: 'set compile_env: 1'; lf; lf.
		].

		self ___compileOwnBuiltinNames___: (functionNames asArray , variables asArray)
			on: moduleClass.

		"Compile real methods for each top-level def.
		Resume CompileWarning because function params may shadow module-
		level instVars (e.g. `def f(x)` where `x` is also a module var).
		Block temps can shadow instVars in GemStone but produce a warning."
		irEnabled := self ___irCodegenEnabled___.
		topLevelDefs do: [:stmt |
			| methodStream methodSource2 usedIR textMeth |
			"Direct-to-IR path (GRAIL_IR_CODEGEN, experimental).  Try it only for
			an ___irEligible___ def; on ANY error fall back to text compilation,
			so a gap in eligibility or the emitter never costs correctness.  The
			pre-registered arity stub already made the env-1 dict, so an
			IR-built method simply replaces the stub."
			usedIR := false.
			irEnabled ifTrue: [
				"Eligibility AND install both run inside the handler: a raise from
				___irEligible___ (e.g. a node whose predicate has a side effect)
				must fall back to text just like an emit error, never escape to
				break the whole module compile."
				"A top-level def's build has never fallen back: an error raises
				(e647f739) and stops the module.  Strict mode only gives that
				error the def's name, file and line (___irStrictFail___:...)."
				usedIR := (self ___irAdmits___: stmt)
						       and: [
								self ___irStrict___
									ifTrue: [
										[stmt ___installIRMethodOn___: moduleClass]
											on: Error do: [:ex |
												(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
												self ___irStrictFail___: 'passed the IR eligibility check, but its IR build failed: '
														, (self ___irErrorText___: ex)
													def: stmt file: CallAst sourcePath]]
									ifFalse: [stmt ___installIRMethodOn___: moduleClass].
								true] .
				usedIR ifTrue: [self ___irNoteCompiled___: stmt]].
			self ___irCensusOn___ ifTrue: [
				self ___irCensusTopLevelDef___: stmt module: moduleName usedIR: usedIR].
			usedIR ifFalse: [
				methodStream := PrettyWriteStream on: Unicode7 new.
				methodStream markStartOfMethod.
				stmt generateModuleMethodSourceOn: methodStream.
				methodStream writeMapAsComment.
				methodSource2 := methodStream contents.
				self ___irCensusOn___ ifTrue: [
					self ___irCensusText: methodSource2 kind: 'topLevelDef'].
				traceDir ifNotNil: [
					debugStream
						nextPutAll: 'category: ''Grail-Methods'''; lf;
						nextPutAll: 'method: '; nextPutAll: debugClassName; lf.
					self ___writeMethodSource: methodSource2 on: debugStream.
					debugStream nextPutAll: '%'; lf; lf.
				].
				textMeth := [moduleClass compileMethod: methodSource2
					dictionaries: sl
					category: 'Grail-Methods'
					environmentId: 1.
				] on: CompileWarning do: [:ex | ex resume].
				"The frame-size guard, text arm (P4.6d); the IR arm's is in
				PyMethodIRBuilder >> generatedMethod."
				(textMeth isKindOf: GsNMethod) ifTrue: [
					self ___checkFrameLimitOf___: textMeth kind: 'def'
						label: ['def ' , (self ___irDefLabel___: stmt file: CallAst sourcePath)]].
			].
			"Keyword-call companion: a simple-positional module function
			also gets a varargs ``_name:kw:'' forwarder so a keyword
			call site (django's URL dispatcher passes captured groups as
			kwargs: ``view(request, name='x')'') binds by name instead of
			DNU-ing on the missing varargs selector."
			stmt needsVarargsForwarder ifTrue: [
				| fwdSource |
				fwdSource := stmt generateModuleMethodVarargsForwarderSource.
				self ___irCensusOn___ ifTrue: [
					self ___irCensusText: fwdSource kind: 'support:moduleForwarder'].
				traceDir ifNotNil: [
					debugStream
						nextPutAll: 'category: ''Grail-Methods'''; lf;
						nextPutAll: 'method: '; nextPutAll: debugClassName; lf.
					self ___writeMethodSource: fwdSource on: debugStream.
					debugStream nextPutAll: '%'; lf; lf.
				].
				[moduleClass compileMethod: fwdSource
					dictionaries: sl
					category: 'Grail-Methods'
					environmentId: 1.
				] on: CompileWarning do: [:ex | ex resume].
			].
		].

		"Class-side ``___methodCodeTable___'' (function name -> PyCode) for the
		module's top-level defs, the module-scope twin of the table ClassDefAst
		compiles for a class body.  A top-level def is compiled just above as a
		real method on the module class, so -- like a class-body def, and unlike
		a nested def -- it has no ExecBlock to carry the def-time
		``___pyCode___:'' cascade, and ``f.__code__'' would raise AttributeError.
		BoundMethod >> __code__ finds this by walking from the receiver's class,
		which for a module-level function IS this module class."
		topLevelDefs isEmpty ifFalse: [
			| codeTblSrc |
			codeTblSrc := WriteStream on: String new.
			codeTblSrc nextPutAll: '___methodCodeTable___'; nextPutAll: lf.
			codeTblSrc nextPutAll: '	^ ((KeyValueDictionary @env0:new)'.
			topLevelDefs do: [:stmt |
				codeTblSrc nextPutAll: ' @env0:at: '''; nextPutAll: stmt name asString;
					nextPutAll: ''' put: '.
				stmt emitPyCodeExprOn: codeTblSrc qualname: stmt name asString.
				codeTblSrc nextPut: $;].
			codeTblSrc nextPutAll: ' @env0:yourself)'.
			self ___irCensusOn___ ifTrue: [
				self ___irCensusText: codeTblSrc contents kind: 'support:moduleTables'].
			traceDir ifNotNil: [
				debugStream
					nextPutAll: 'category: ''Grail-Tracebacks'''; lf;
					nextPutAll: 'classmethod: '; nextPutAll: debugClassName; lf.
				self ___writeMethodSource: codeTblSrc contents on: debugStream.
				debugStream nextPutAll: '%'; lf; lf.
			].
			[moduleClass class compileMethod: codeTblSrc contents
				dictionaries: sl
				category: 'Grail-Tracebacks'
				environmentId: 1.
			] on: CompileWarning do: [:ex | ex resume].
		].

		"Class-side ``___methodTypeParamsTable___'' (function name -> PEP 695
		type-parameter names) for the module's generic top-level defs -- the
		module-scope twin of ClassDefAst >> emitMethodTypeParamsTableOn:.  A
		top-level def is a method on the module class, so it has no ExecBlock to
		carry ``___pyTypeParams___:''; BoundMethod >> __type_params__ reads this."
		[:generic | generic isEmpty ifFalse: [
			| tpSrc |
			tpSrc := WriteStream on: String new.
			tpSrc nextPutAll: '___methodTypeParamsTable___'; nextPutAll: lf.
			tpSrc nextPutAll: '	^ ((KeyValueDictionary @env0:new)'.
			generic do: [:stmt |
				tpSrc nextPutAll: ' @env0:at: '''; nextPutAll: stmt name asString;
					nextPutAll: ''' put: #('.
				stmt type_params do: [:n |
					tpSrc nextPut: $'; nextPutAll: n asString; nextPutAll: ''' '].
				tpSrc nextPutAll: ');'].
			tpSrc nextPutAll: ' @env0:yourself)'.
			self ___irCensusOn___ ifTrue: [
				self ___irCensusText: tpSrc contents kind: 'support:moduleTables'].
			traceDir ifNotNil: [
				debugStream
					nextPutAll: 'category: ''Grail-Python Metadata'''; lf;
					nextPutAll: 'classmethod: '; nextPutAll: debugClassName; lf.
				self ___writeMethodSource: tpSrc contents on: debugStream.
				debugStream nextPutAll: '%'; lf; lf.
			].
			[moduleClass class compileMethod: tpSrc contents
				dictionaries: sl
				category: 'Grail-Python Metadata'
				environmentId: 1.
			] on: CompileWarning do: [:ex | ex resume].
		]] value: (topLevelDefs select: [:stmt |
			stmt type_params notNil and: [stmt type_params notEmpty]]).

		"The module's own docstring, as a class-side method, so ``mod.__doc__''
		answers the module's docstring instead of inheriting Object's through the
		superclass chain -- measured before this, EVERY module answered ``The base
		class of the class hierarchy...''.

		ON THE CLASS, not stamped straight onto an instance, because the AST only
		exists on a COLD load: a warm bind reuses a committed module class and
		never parses.  Compiled here, the docstring rides the class, and
		registerModule:with: copies it onto whichever instance a session ends up
		with -- so both paths agree.  Same reason ___methodCodeTable___ above sits
		on the class.

		EMITTED ONLY WHEN THERE IS ONE.  A module without a docstring leaves the
		selector absent, which module >> __doc__ reads as None -- CPython's answer
		for that case, and distinguishable from a docstring that is the empty
		string."
		(moduleAst ___docString___) ifNotNil: [:docNode |
			| docSrc |
			docSrc := WriteStream on: String new.
			docSrc nextPutAll: '___pyModuleDoc___'; nextPutAll: lf.
			docSrc nextPutAll: '	^ '.
			moduleAst emitStringLiteral: docNode value on: docSrc.
			self ___irCensusOn___ ifTrue: [
				self ___irCensusText: docSrc contents kind: 'support:moduleTables'].
			traceDir ifNotNil: [
				debugStream
					nextPutAll: 'category: ''Grail-Python Metadata'''; lf;
					nextPutAll: 'classmethod: '; nextPutAll: debugClassName; lf.
				self ___writeMethodSource: docSrc contents on: debugStream.
				debugStream nextPutAll: '%'; lf; lf.
			].
			[moduleClass class compileMethod: docSrc contents
				dictionaries: sl
				category: 'Grail-Python Metadata'
				environmentId: 1.
			] on: CompileWarning do: [:ex | ex resume].
		].

		"The DEFS' docstrings, as a class's are (ClassDefAst >>
		emitMethodDocTableOn:className:): a module-level def compiles to a
		METHOD of the module class, so it cannot carry the def-time stamp a
		nested def's __doc__ rides on, and BoundMethod >> __doc__ looks for a
		___methodDocTable___ on the class -- which modules never had.  Every
		module-level function answered __doc__ None, and numpy.ma, which edits
		np.fromfunction's docstring as it imports, failed.  The LAST def of a
		name is the function, so its docstring or its lack of one is the one.
		Emitted only when a def has one; a table too large to compile leaves
		the docstrings out rather than the module."
		[:documented |
			documented isEmpty ifFalse: [
				| tblSrc |
				tblSrc := WriteStream on: String new.
				tblSrc nextPutAll: '___methodDocTable___'; nextPutAll: lf;
					nextPutAll: '	^ ((KeyValueDictionary @env0:new)'.
				documented do: [:def |
					tblSrc nextPutAll: ' @env0:at: '''; nextPutAll: def name asString;
						nextPutAll: ''' put: '.
					moduleAst emitStringLiteral: def ___docString___ on: tblSrc.
					tblSrc nextPut: $;].
				tblSrc nextPutAll: ' @env0:yourself)'.
				self ___irCensusOn___ ifTrue: [
					self ___irCensusText: tblSrc contents kind: 'support:moduleTables'].
				traceDir ifNotNil: [
					debugStream
						nextPutAll: 'category: ''Grail-Python Metadata'''; lf;
						nextPutAll: 'classmethod: '; nextPutAll: debugClassName; lf.
					self ___writeMethodSource: tblSrc contents on: debugStream.
					debugStream nextPutAll: '%'; lf; lf].
				[[moduleClass class compileMethod: tblSrc contents
					dictionaries: sl
					category: 'Grail-Python Metadata'
					environmentId: 1.
				] on: CompileWarning do: [:ex | ex resume]]
					on: CompileError do: [:ex | ex return: nil]]]
			value: ([:last |
					(topLevelDefs reject: [:stmt | stmt isOverloadStub])
						do: [:stmt | last at: stmt name asString put: stmt].
					last values select: [:stmt | stmt ___docString___ notNil]]
				value: Dictionary new).

		"THE STATEMENT SEAM (P4.1), on the IR arm: ``initialize'' is built through
		IR as a list of sends, one per statement helper (ModuleBodySeam).  The body
		is emitted ONCE either way.  A seam that fails after the emit -- a helper
		that will not compile, the dispatcher's build -- removes its helpers and
		compiles the one text ``initialize'' cut from that same emit, as a counted
		IR fallback (a raise in strict mode).  The text arm keeps the one text
		method, unchanged: it is the oracle the seam's frames are held to."
		seam := nil.
		methodSource := nil.
		"An EMPTY body -- a namespace package, the implicit ``__main__'',
		module_from_spec's module, each built from ``ModuleAst parseSource: ''''
		with useTempsForBlock left true -- goes through the seam too: its
		``initialize'' is the IR dispatcher with no helper to send, not a text
		method with no Python in it."
		(irEnabled and: [moduleAst useTempsForBlock ~~ true
			or: [moduleAst body notNil and: [(moduleAst body body ifNil: [#()]) isEmpty]]]) ifTrue: [
			seam := ModuleBodySeam module: moduleAst class: moduleClass.
			seam traceIR: traceDir notNil.
			seam emit.
			[seam installHelpers; installDispatcher]
				on: Error do: [:ex |
					(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
					seam removeHelpers.
					methodSource := seam monolithicSource.
					seam := nil.
					self ___irNoteModuleSeamFallback___: moduleName error: ex.
					ex return: nil]].
		(seam isNil and: [methodSource isNil]) ifTrue: [
			"Generate the module body as Smalltalk source for the initialize method.
			Top-level defs emit BoundMethod assignments; calls emit self-sends."
			stream := PrettyWriteStream on: Unicode7 new.
			stream markStartOfMethod.
			moduleAst printSmalltalkOn: stream.
			"The map is CONCATENATED here rather than written onto the stream, and
			the selector line stays outside it too.  A module body's stream holds
			~900 KB by this point, and one more write can push its backing
			collection over a growth boundary: measured on a zipfile.py import,
			appending the map to the stream cost 4.00 MB of peak temp object space
			against 2.02 MB for concatenating it -- the doubled buffer and the old
			one are both live while the copy runs.  Small methods are written
			in place (writeMapAsComment); only this one is big enough to care.

			``initialize'' and its newline PREFIX the recorded text, so every offset
			in the body's map moves right by that much."
			methodSource := 'initialize' , lf , stream contents
				, (stream mapCommentShiftedBy: 'initialize' size + lf size)].
		self ___irCensusOn___ ifTrue: [
			self ___irCensusStatements: moduleAst body body prefix: 'ms:' def: '<module>'.
			self ___irCensusModuleClasses___: moduleAst.
			seam notNil ifTrue: [
				self ___irCensusNote___: #'mh:helper' module: self ___irCensusModuleName___
					def: '<module>' count: seam helpers size.
				self ___irCensusNote___: #'mh:split' module: self ___irCensusModuleName___
					def: '<module>' count: seam splits.
				self ___irCensusNote___: #'mh:overBudget' module: self ___irCensusModuleName___
					def: '<module>' count: seam overBudget.
				self ___irCensusModuleStatements___: seam]].
		seam notNil ifTrue: [
			"The seam compiled (and censused) its helpers.  The trace dump gets each
			helper, then the IR dispatcher's attached source, and the .ir file each
			helper's compiled IR in turn."
			traceDir ifNotNil: [
				seam helpers do: [:h |
					(h at: 6) == #ir ifTrue: [
						debugStream
							nextPutAll: '! '; nextPutAll: (h at: 1);
							nextPutAll: ' is built through IR (ModuleBodySeam); its attached source:'; lf].
					debugStream
						nextPutAll: 'category: ''Grail-Module Body'''; lf;
						nextPutAll: 'method: '; nextPutAll: debugClassName; lf.
					self ___writeMethodSource: ((h at: 6) == #ir
							ifTrue: [(h at: 3) sourceString]
							ifFalse: [h at: 2])
						on: debugStream.
					debugStream nextPutAll: '%'; lf; lf].
				debugStream
					nextPutAll: '! initialize is built through IR (ModuleBodySeam); its attached source:'; lf;
					nextPutAll: 'category: ''Grail-Module Body'''; lf;
					nextPutAll: 'method: '; nextPutAll: debugClassName; lf.
				self ___writeMethodSource: seam dispatcherSource on: debugStream.
				debugStream nextPutAll: '%'; lf.
				(self ___openServerFile___: tpzPath mode: 'wb')
					nextPutAll: debugStream contents encodeAsUTF8;
					close.
				"ONE write of one string, as the single-method path does: a
				snapshot holding a wide character is a Unicode16 String, and
				writing the pieces one by one mixed byte widths in one file."
				[:irs |
					seam irSnapshots do: [:assoc |
						irs nextPutAll: '! '; nextPutAll: assoc key; nextPutAll: lf;
							nextPutAll: assoc value; nextPutAll: lf].
					(self ___openServerFile___: irPath mode: 'w')
						nextPutAll: irs contents;
						close] value: (PrettyWriteStream on: Unicode7 new)]].
		methodSource notNil ifTrue: [ | bodyMeth |
			"Compile the body as an env-1 `initialize` method on the new class.
			Resume CompileWarning the same way the per-def compilation above
			does — module-level docstrings and other expression statements
			that the Smalltalk compiler flags as `statement with no effect`
			are valid Python (Python evaluates the expression and discards
			the result)."
			self ___irCensusOn___ ifTrue: [
				self ___irCensusText: methodSource kind: 'moduleBody'].
			traceDir ifNotNil: [
				debugStream
					nextPutAll: 'category: ''Grail-Module Body'''; lf;
					nextPutAll: 'method: '; nextPutAll: debugClassName; lf.
				self ___writeMethodSource: methodSource on: debugStream.
				debugStream nextPutAll: '%'; lf.
				"Write as UTF-8 bytes so editors that don't auto-detect
				UTF-16 (most of them) render the file correctly."
				(self ___openServerFile___: tpzPath mode: 'wb')
					nextPutAll: debugStream contents encodeAsUTF8;
					close.
			].
			bodyMeth := [moduleClass compileMethod: methodSource
				dictionaries: sl
				category: 'Grail-Module Body'
				environmentId: 1.
			] on: CompileWarning do: [:ex | ex resume].
			"The frame-size guard (P4.6d) for the one-method body."
			(bodyMeth isKindOf: GsNMethod) ifTrue: [
				self ___checkFrameLimitOf___: bodyMeth kind: 'moduleBody'
					label: ['the module body of ''' , moduleName asString , ''' ('
						, (moduleAst path ifNil: ['<unknown file>']) asString , ')']].

			"Debug aid: capture the IR tree for the body's initialize method
			(the last thing compiled here, before the accessor sweep below).
			Snapshot now so subsequent compileMethod: calls don't overwrite
			__sessionStateAt: 19.  One IR file per module under <traceDir>/."
			traceDir ifNotNil: [
				(self ___openServerFile___: irPath mode: 'w')
					nextPutAll: (System __sessionStateAt: 19) printString;
					close.
			]].
		"GRAIL_ATTR_ACCESSORS (stage 3), AFTER the IR-trace snapshot above (these compiles would
		overwrite session-state slot 19 -- ImportlibTestCase>>testRunPathWritesDebugFiles):
		a READ accessor on the module class for
		every module-level class, def and assigned name, so ``mod.x'' through a
		dynamic receiver and codegen's own lexical-class reads
		(CallAst ___moduleClassReadSelector___:) land on a method rather than
		the hook.  Getter only: it probes the module's dynamic instVars (the
		globals' home) and falls into the loader (a def -> BoundMethod)."
		importlib ___attrAccessorsEnabled___ ifTrue: [ | modNames |
			modNames := OrderedCollection new.
			CallAst moduleClassNames do: [:n | modNames add: n].
			functionNames do: [:n | (modNames includes: n asSymbol) ifFalse: [modNames add: n asSymbol]].
			variables do: [:n | (modNames includes: n asSymbol) ifFalse: [modNames add: n asSymbol]].
			moduleClass @env1:___grailInstallAttrReadAccessors___: modNames].
	] ensure: [
		CallAst moduleClassBeingCompiled: nil.
		CallAst moduleNameBeingCompiled: nil.
		CallAst moduleFunctionNames: nil.
		CallAst moduleVariableNames: nil.
		CallAst moduleClassNames: nil.
		CallAst moduleImportNames: nil.
		CallAst moduleReboundDefNames: nil.
		CallAst futureAnnotations: savedFuture.
	].
	self ___removeStaleModuleMethods___: previousMethods
		from: moduleClass
		boundBy: moduleAst
		functions: functionNames.
	self ___renewDispatchersOf___: moduleClass.
	^ moduleClass

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___builtinImplementationAncestors___ [
	"The kernel classes the built-in types are implemented ON: every strict
	Smalltalk superclass of a class that builtins exposes, minus the exposed
	classes themselves and anything defined in Python.  See ___visibleMroOf___:.

	Read from builtins by NAME and compared by IDENTITY.  KeyValueDictionary
	answers ``dict'' for its __name__ and the kernel Exception answers
	``Exception'', but builtins binds those names to PyDict and to the Python
	Exception -- so a name test could not tell the visible class from the one
	under it.  Values are read with ___pyAttrLoad___:, never performed: a
	unary send of a builtin's name can CALL it (``input'').

	Computed once per session.  builtins does not change shape within one, and
	the answer is the same for every class.  A failed enumeration is not
	cached, and answers empty -- which leaves __mro__ exactly as unfiltered as
	it was before this existed."

	| cached bi exposed hidden |
	cached := SessionTemps current at: #GrailBuiltinImplAncestors otherwise: nil.
	cached isNil ifFalse: [^ cached].
	exposed := IdentitySet new.
	[bi := (Python @env0:at: #builtins) @env1:instance.
	 bi @env1:__dir__ do: [:n | | v |
		v := [bi @env1:___pyAttrLoad___: n asString asSymbol]
			on: AbstractException do: [:ex | ex return: nil].
		(v isKindOf: Behavior) ifTrue: [exposed add: v]]]
		on: AbstractException do: [:ex | ^ #()].
	exposed isEmpty ifTrue: [^ #()].
	hidden := IdentitySet new.
	exposed do: [:cls | | c |
		c := cls superclass.
		[c == nil] whileFalse: [
			((exposed includes: c) not
				and: [(c whichClassIncludesSelector: #'___pyDefinedClass___' environmentId: 1) isNil])
					ifTrue: [hidden add: c].
			c := c superclass]].
	SessionTemps current at: #GrailBuiltinImplAncestors put: hidden.
	^ hidden

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___builtinImporter___ [
	"importlib._bootstrap.BuiltinImporter, the loader of a built-in module, or
	nil while it cannot be had.

	A built-in module is made before any Python module can be, so the spec
	___stampBuiltinSpecOn___: gives it has no loader, and ModuleSpec >> loader
	asks here when that loader is read.  The first such read of a session
	imports importlib._bootstrap.  A read while that import runs answers nil,
	and so does an import that fails; neither is remembered.

	Kept in SessionTemps rather than stored in the spec: a built-in module's
	spec can be committed with the module, and a class from a module one
	install deployed must not outlive the next install."

	| temps found |
	temps := SessionTemps current.
	found := temps at: #'GrailBuiltinImporterClass' otherwise: nil.
	found isNil ifFalse: [^ found].
	found := [(((builtins ___instance___)
			@env1:___import__: { 'importlib._bootstrap' } kw: nil)
				@env1:___pyAttrLoad___: #'_bootstrap')
					@env1:___pyAttrLoad___: #'BuiltinImporter']
		on: AbstractException do: [:e | e return: nil].
	found isNil ifFalse: [temps at: #'GrailBuiltinImporterClass' put: found].
	^ found

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___builtinIndexOf___: aClass in: anMro [
	"Where anMro has the built-in collection that aClass helps to implement, or
	0.  Python's list is one class; Grail's is OrderedCollection and the
	kernel classes above it, SequenceableCollection and Collection, and only
	the first of them is in an MRO.  So each stands where list does.

	str is in the MRO as Unicode7, and a subclass is built on Unicode32
	(___widenStrBase___:).

	Of two that share aClass, as list and tuple share SequenceableCollection,
	the first: that is the one whose method Python would find."

	(aClass == Collection or: [aClass inheritsFrom: Collection]) ifFalse: [^ 0].
	anMro doWithIndex: [:each :i |
		((each isKindOf: Behavior)
			and: [each @env1:___grailIsPythonClass___ not]) ifTrue: [ | impl |
			impl := self ___widenStrBase___: each.
			(impl == aClass or: [impl inheritsFrom: aClass]) ifTrue: [^ i]]].
	^ 0

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___builtinNamesInNativeModule___: aModuleName [
	"The builtins' names that a native module has too: posix's open, math's pow.

	A star import of that module binds them when it runs, over the builtins.
	The compiler reads the builtin for such a name unless the module being
	compiled declares it (NameAst >> isFastPathBuiltinName), so
	expandStarImports: declares these.  Python then finds the module's own
	binding first, and the builtin where there is none."

	| cls |
	cls := System myUserProfile symbolList objectNamed:
		(aModuleName asString = 'posix' ifTrue: [#os] ifFalse: [aModuleName asSymbol]).
	((cls isKindOf: Behavior) and: [cls inheritsFrom: module]) ifFalse: [^ #()].
	^ builtins ___builtinNamespaceNames___ select: [:each |
		(each at: 1) ~= $_ and: [
			(NameAst isFastPathBuiltinName: each on: cls)
				or: [(cls methodDictForEnv: 1) includesKey: each]]]

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___builtinsModuleOrNil___ [
	"The builtins MODULE instance from sys.modules, or nil before it is
	registered.  Distinct from the PyModuleDict VIEW of it that
	___stampBuiltinsOn___: writes: the two are never identical, which is
	exactly what made an earlier guard comparing against the view stamp the
	builtins module along with every other."

	^ [(self @env1:modules) @env0:at: #'builtins' otherwise: nil]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___builtinSpecFor___: aName locations: locsOrNil [
	"The spec of a module implemented in Smalltalk: origin 'built-in', and
	BuiltinImporter as its loader.  A Python module defines BuiltinImporter,
	and this spec may be made before any Python module can be.  So the loader
	is left nil, which ModuleSpec >> loader reads as BuiltinImporter."

	| spec |
	spec := self ___specFor___: aName origin: 'built-in' loader: nil locations: locsOrNil.
	spec dynamicInstVarAt: #'loader' put: nil.
	^ spec

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___builtSubclassOf: aParent name: aSymbol pyName: aName module: aModuleName instVarNames: ivNames classInstVarNames: civNames [
	"MINT (or identity-reuse) a class built by CALLING something while a module's
	body runs: collections.namedtuple, whose class statement runs inside the
	function, and a direct type(name, bases, ns) -- which is also what a metaclass
	call and a metaclass that rewrites a class statement's bases come down to.
	Reached only through a claim (___claimBuiltClass___:), taken by the very next
	class creation (Class >> ___subclass___:...).

	The module-level class statement's rule, applied to them (#1802).  A class
	statement keeps its class across a rebuild of its module through
	___canonicalSubclassOf:..., keyed ``module.Class''; a built class had no key,
	so every rebuild -- and since D7 every install is one -- minted a new class and
	left every stored instance on the old one, named by nothing:
	``isinstance(stored, Pair)'' false, and pickle unable to find the class.

	THE KEY is ``module.Name()'': the module whose body is running, the name the
	caller asked for, and a suffix of its own, because ``class Point(namedtuple(
	'Point', 'x y'))'' builds both a ``Point'' class statement and a ``Point''
	namedtuple in one module, and they must not share an entry.  Kept in the class
	registry beside the statement keys, so everything that sweeps a module's
	entries by its prefix (an abort, a dropped module, an app namespace) sweeps
	these too; ___grailRefuseVanishedClasses___: skips them.

	REUSE, exactly as a class statement's: the same identity, a fresh namespace
	(___grailResetClassNamespace___), and the build re-run onto it, marked
	rebuilding until the module body ends (___finishBuiltClasses___:).  Only when
	the shape still fits -- the same superclass, and every instVar the build asks
	for already there -- and only for the FIRST claim of a key in one body run: a
	second ``namedtuple('P', ...)'' in the same body is a second class, as in
	CPython, and is neither reused nor recorded.  A class something else is
	already rebuilding in this session is never handed out twice.

	Unlike a class statement's, a built class does NOT join the canonical class
	set: a store on it after the build commits with it, as it always has (D3
	makes runtime stores session-local only for a class statement's class)."

	| key reg existing claimed rebuilding reuse built root |
	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [self ___builtSubclassOf: aParent name: aSymbol pyName: aName module: aModuleName instVarNames: ivNames classInstVarNames: civNames]].
	"A session-local module (``__main__'') records nothing: see
	___canonicalSubclassOf:..."
	(self ___isSessionLocalModule___: aModuleName) ifTrue: [
		^ aParent @env1:___subclass___: aSymbol instVarNames: ivNames classInstVarNames: civNames].
	key := aModuleName asString , '.' , aName asString , '()'.
	reg := self ___canonicalClassRegistry___.
	existing := reg at: key otherwise: nil.
	built := self ___builtThisLoad___: aModuleName.
	claimed := (built at: 1) includes: key.
	"Rooted where Class >> ___subclass___: roots it: a float or int base is
	replaced by its storage class (see ___canonicalSubclassOf:..., #1863)."
	root := self ___subclassRootOf___: aParent.
	"No key yet, but a previous build of this module may still hold the class:
	a module deployed by a Grail before #1802, which recorded none."
	(existing isNil and: [claimed not]) ifTrue: [
		existing := self ___previousBuiltClass___: aName module: aModuleName parent: root].
	rebuilding := SessionTemps current at: #'GrailRebuildingClasses' otherwise: nil.
	reuse := (existing isKindOf: Behavior)
		and: [claimed not
		and: [existing superclass == root
		and: [(rebuilding notNil and: [rebuilding includes: existing]) not
		and: [(ivNames allSatisfy: [:n |
				(existing allInstVarNames detect: [:m | m asString = n asString] ifNone: [nil]) notNil])
		and: [civNames allSatisfy: [:n |
				(existing class allInstVarNames detect: [:m | m asString = n asString] ifNone: [nil]) notNil]]]]]].
	reuse ifTrue: [
		(built at: 1) add: key.
		(built at: 2) add: existing.
		"Out of the canonical set, if a class statement put it there --
		``class Emp(typing.NamedTuple)'' registers the namedtuple its metaclass
		returns.  That statement's ___canonicalClassRegister___ puts it back; until
		then the metaclass's stores on it are definitional, as on a first build."
		(UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil) ifNotNil: [:bag |
			[bag includes: existing] whileTrue: [bag remove: existing]].
		existing @env1:___grailResetClassNamespace___.
		self ___forgetBasesOf___: existing.
		(SessionTemps current at: #'GrailRebuildingClasses' ifAbsentPut: [IdentitySet new])
			add: existing.
		"The subclass link, which ___subclass___ records for a new class and the
		body re-run has just dropped (see ___canonicalSubclassOf:...)."
		self ___registerSubclass___: existing of: root.
		^ existing].
	existing := aParent @env1:___subclass___: aSymbol instVarNames: ivNames classInstVarNames: civNames.
	claimed ifFalse: [
		(built at: 1) add: key.
		reg at: key put: existing].
	^ existing

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___builtThisLoad___: aModuleName [
	"What the current body run of aModuleName has built by a claim: { the keys
	claimed. the classes reused, a class statement's among them }.  Session-local, reset with ___mintedThisLoad___:
	right before the body runs; separate from it, because a key in that set is a
	class STATEMENT the body bound, which ___grailRefuseVanishedClasses___: reads."

	| map entry |
	map := SessionTemps current at: #'GrailBuiltThisLoad' ifAbsentPut: [SymbolKeyValueDictionary new].
	entry := map at: aModuleName asString asSymbol otherwise: nil.
	entry isNil ifTrue: [
		entry := { Set new. IdentitySet new }.
		map at: aModuleName asString asSymbol put: entry].
	^ entry

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___bundledRuntimeSource___: aPathOrNil [
	"True when aPathOrNil is one of Grail's bundled Python sources whose
	classes the Smalltalk RUNTIME reaches into (grailDir/src/python/...,
	the stdlib and Grail's own modules): the sources
	___inferredSlotsEnabledForSource___: and
	___attrAccessorsEnabledForSource___: keep on dynamic-instVar storage.

	The CPython test corpus vendored under src/python/stdlib/test/ lives
	under that prefix but is NOT such a source: it is test code the runtime
	never peeks into, and the whole point of running it is to measure the
	storage user code gets.  Excluding it left the flag-on conformance run
	exercising positions only through exec/eval-built classes, so it is
	carved back out here: its classes are laid out exactly like user code.

	nil (an exec/eval doit, an in-memory module) and an unknown grailDir
	answer false: user code."

	| gd path |
	aPathOrNil isNil ifTrue: [^ false].
	gd := self grailDir.
	gd isNil ifTrue: [^ false].
	path := aPathOrNil asString.
	(path beginsWith: gd asString , '/src/python/') ifFalse: [^ false].
	^ (path beginsWith: gd asString , '/src/python/stdlib/test/') not

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___c3Linearize___: aClass bases: basesArray [
	"C3 linearization: L(C) = C + merge(L(B1), ..., L(Bn), [B1..Bn]).
	At each step take the head of the first sequence that appears in no
	other sequence's TAIL; failure to find one means the hierarchy has
	no consistent linearization (CPython raises TypeError at class
	creation).

	A C extension's type among the bases is no Behavior.  ShimForeignSubclass
	stands for it here, as it does in the MRO of a class built on one;
	left out, ``type('T', (numpy.float64,), {})'' had an MRO of T alone."

	| bases seqs result head |
	bases := OrderedCollection new.
	basesArray do: [:b |
		(b isKindOf: Behavior) ifTrue: [bases add: b].
		((b isKindOf: ShimForeignObject) and: [(bases includesIdentical: ShimForeignSubclass) not])
			ifTrue: [bases add: ShimForeignSubclass]].
	seqs := OrderedCollection new.
	bases do: [:b | seqs add: (OrderedCollection withAll: (self ___mroOf___: b))].
	seqs add: bases.
	result := OrderedCollection with: aClass.
	[seqs anySatisfy: [:s | s isEmpty not]] whileTrue: [
		head := nil.
		seqs do: [:s |
			(head == nil and: [s isEmpty not]) ifTrue: [
				| cand inTail |
				cand := s first.
				inTail := seqs anySatisfy: [:t | (t indexOf: cand) > 1].
				inTail ifFalse: [head := cand]]].
		head == nil ifTrue: [
			TypeError @env1:___signal___: (self ___mroConflictMessageFor___:
				(seqs collect: [:s | s collect: [:each |
					each == ShimForeignSubclass
						ifTrue: [self ___foreignTypeAmong___: basesArray]
						ifFalse: [each]]]))].
		result add: head.
		seqs do: [:s |
			(s isEmpty not and: [s first == head]) ifTrue: [s removeFirst]]].
	^ Array withAll: result

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___cachedPathFor___: anOrigin [
	"CPython's _bootstrap_external._get_cached(anOrigin), for a spec the
	machinery builds (___specFor___:origin:loader:locations:): the bytecode
	path cache_from_source names for a source file, the file itself for a
	``.pyc'', and nil for anything else -- an extension module, a built-in.

	COMPUTED HERE, NOT BY CALLING importlib.util.cache_from_source.  Every
	module's spec is built through ___specFor___:, including the modules that
	function needs (importlib, importlib.util, importlib.machinery, warnings),
	so calling it from here would run code of a module still being built.  The
	arithmetic is CPython 3.14.8's cache_from_source with no optimization
	argument -- <dir>/__pycache__/<base>.<cache_tag>[.opt-N].pyc -- and it reads
	sys.implementation.cache_tag, sys.flags.optimize and sys.pycache_prefix
	when it runs, as CPython does.  A cache_tag of None is no path, the
	NotImplementedError _get_cached turns into None.  A pycache_prefix puts the
	file under the prefix, at the source's absolute directory.

	IT IMPORTS NOTHING, for the same reason.  sys.implementation becomes a
	SimpleNamespace at its first read (sys >> implementation), which imports
	_types; read here, that ran an import in the middle of whichever module was
	being built.  So the cache tag is read from what sys holds, converted or
	not.  Any failure answers nil, and the module gets no __cached__.

	NOTHING READS OR WRITES THE FILE.  Grail compiles to methods and writes no
	bytecode.  CPython's path does not promise a file either: there is none
	under -B or in a read-only directory, and ``__cached__'' names it anyway."

	| origin sysInst impl tag optimize prefix cut head tail dot base fileName join lastIndex |
	(anOrigin isNil or: [anOrigin == None]) ifTrue: [^ nil].
	"A source under a directory whose name is not UTF-8 (#3314): the same
	arithmetic, over a String standing in for it, and the answer holds its
	surrogate escapes again, as CPython's does."
	(anOrigin isKindOf: PyStrSurrogate) ifTrue: [
		^ anOrigin ___withPlaceholdersDo___: [:text | self ___cachedPathFor___: text]].
	origin := anOrigin asString.
	(origin endsWith: '.pyc') ifTrue: [^ origin].
	(origin endsWith: '.py') ifFalse: [^ nil].
	"CPython's posix _path_join: empty parts are skipped and each part loses
	its trailing separators, so a source in the current directory has no
	leading slash (CacheTagAndJoinTestCase)."
	join := [:parts | | kept |
		kept := (parts select: [:each | each notEmpty])
			collect: [:each | | end |
				end := each size.
				[end > 0 and: [(each at: end) == $/]] whileTrue: [end := end - 1].
				each copyFrom: 1 to: end].
		'/' join: kept].
	"The index of the last aCharacter in aString, or 0."
	lastIndex := [:aString :aCharacter | | i |
		i := aString size.
		[i > 0 and: [(aString at: i) ~~ aCharacter]] whileTrue: [i := i - 1].
		i].
	^ [
		sysInst := sys ___instance___.
		impl := sysInst @env1:___dataGlobalAt___: #'implementation'.
		tag := (impl isKindOf: sys_implementation)
			ifTrue: [impl dynamicInstVarAt: #'cache_tag']
			ifFalse: [impl @env1:___pyAttrLoad___: #'cache_tag'].
		(tag isNil or: [tag == None])
			ifTrue: [nil]
			ifFalse: [
				optimize := (sysInst @env1:___pyAttrLoad___: #'flags') @env1:___pyAttrLoad___: #'optimize'.
				prefix := sysInst @env1:___pyAttrLoad___: #'pycache_prefix'.
				cut := lastIndex value: origin value: $/.
				cut = 0
					ifTrue: [head := ''. tail := origin]
					ifFalse: [
						head := origin copyFrom: 1 to: cut - 1.
						tail := origin copyFrom: cut + 1 to: origin size].
				"tail.rpartition('.'): tail ends in ``.py'', so the base is what is
				before that dot, and ``py'' when nothing is (a file named ``.py'')."
				dot := lastIndex value: tail value: $..
				base := tail copyFrom: 1 to: dot - 1.
				base isEmpty ifTrue: [base := 'py'].
				fileName := base , '.' , tag asString.
				(optimize notNil and: [optimize ~= 0])
					ifTrue: [fileName := fileName , '.opt-' , optimize printString].
				fileName := fileName , '.pyc'.
				(prefix isNil or: [prefix == None])
					ifTrue: [join value: { head. '__pycache__'. fileName }]
					ifFalse: [
						(head notEmpty and: [(head at: 1) == $/]) ifFalse: [
							head := join value: { ((os ___instance___) @env1:getcwd) asString. head }].
						[head notEmpty and: [(head at: 1) == $/]]
							whileTrue: [head := head copyFrom: 2 to: head size].
						join value: { prefix asString. head. fileName }]]]
		on: AbstractException do: [:ex | ex return: nil]

]

{ #category : 'Grail-Class Construction' }
importlib class >> ___calledMetaclass: aMetaclass winnerOver: bases [
	"The metaclass a class statement goes on with when its ``metaclass='' is a
	class that is only called (___isCallableMetaclass___:).  CPython's
	__build_class__ asks _PyType_CalculateMetaclass of ANY class, not only of a
	type: each base's type must be a subclass or a superclass of the winner so
	far, or the statement is refused before its body runs.

	    class Meta(int): ...
	    class A(0, 1, metaclass=Meta): pass      # int is Meta's base: Meta
	    class B(object, metaclass=Meta): pass    # type and Meta: refused

	Every base counts, a class or not: type(0) is int.  type class >>
	___grailCalculateMetaclass___:from: answers such a class unchanged, and
	must go on doing so for the stubs ___isCallableMetaclass___: names."

	| bi winner |
	(aMetaclass isKindOf: Behavior) ifFalse: [^ aMetaclass].
	(bases isKindOf: SequenceableCollection) ifFalse: [^ aMetaclass].
	bi := builtins @env1:instance.
	winner := aMetaclass.
	bases do: [:base | | candidate |
		candidate := bi @env1:type: base.
		(bi @env1:issubclass: winner _: candidate) == true ifFalse: [
			(bi @env1:issubclass: candidate _: winner) == true ifFalse: [
				^ TypeError @env1:___signal___:
					'metaclass conflict: the metaclass of a derived class must be a (non-strict) subclass of the metaclasses of all its bases'].
			winner := candidate]].
	^ winner

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___callMroOf___: aClass hooked: hooked [
	"aClass's linearization, as CPython's mro_invoke and mro_check produce it:
	what its metaclass's mro() answers when hooked, else type.mro's C3 over the
	bases aClass has now.

	CPython stores whatever ITERABLE of classes the hook answers, as a tuple --
	it need not start with the class, and need not contain it (that is refused
	later, at class creation only: ___initialMroOf___:) -- and refuses the rest
	with its own words: tuple()'s TypeError for something not iterable,
	``mro() returned a non-class ('int')'', and ``mro() returned base with
	unsuitable layout ('dict')'' for a class whose instances aClass's could not
	stand in for (test_descr test_altmro)."

	| method result seq out running |
	method := hooked ifTrue: [self ___mroHookMethodFor___: aClass] ifFalse: [nil].
	method isNil ifTrue: [
		^ self ___c3Linearize___: aClass bases: (self ___basesOf___: aClass)].
	"Running, for ___mroForCall___:, until it answers."
	running := SessionTemps current at: #'GrailMroRunning' ifAbsentPut: [IdentityBag new].
	result := [running add: aClass. aClass performMethod: method]
		ensure: [running remove: aClass ifAbsent: [nil]].
	seq := self ___withoutForeignMro___: (tuple @env1:___pyCallValue___: { result } kw: nil)
		of: aClass.
	out := OrderedCollection new.
	seq do: [:each |
		(each isKindOf: Behavior) ifFalse: [
			^ TypeError @env1:___signal___: 'mro() returned a non-class ('''
				, (each @env1:___pyTypeNameForError___) asString , ''')'].
		(self ___layoutOf___: aClass suits: each) ifFalse: [
			^ TypeError @env1:___signal___: 'mro() returned base with unsuitable layout ('''
				, (each @env1:___grailPyNameForError___) asString , ''')'].
		out add: each].
	^ Array withAll: out
]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalBodyNames___ [
	"Committed (module dotted-name -> Array of Symbols) map: the globals each
	deployed module's last build bound, or nil before any build has recorded
	one (___recordBodyNamesOf___:instance:ast:rebound:).  A rebuild in place
	drops a global the previous build bound and this one does not; the record
	is how it tells such a global from one something else stored into the
	module, which it keeps (#2779).

	Read-only, as ___canonicalModuleDeps___ is: a read never creates it."

	self ___canonicalGenerationCheck___.
	^ self ___grailNamespace___ at: #'GrailCanonicalBodyNames' otherwise: nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalBodyNamesForWrite___ [
	| reg |
	reg := self ___canonicalBodyNames___.
	reg isNil ifTrue: [
		"Reduced-conflict, like the hash registry: concurrent first importers
		of different modules merge."
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailCanonicalBodyNames' put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalClassKnown___: aClass [
	"Whether aClass is a canonical class -- a module-level class the registry
	backs, registered by ___canonicalClassRegister___. A class built inside a
	FUNCTION is not (collections.namedtuple's is the one that matters), and a
	subclass of one re-mints on every rebuild by construction, so the
	base-change refusal must not fire for it."

	| set |
	aClass isNil ifTrue: [^ false].
	set := UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil.
	set isNil ifTrue: [^ false].
	^ set includes: aClass

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalClassProbe___: aModuleName name: aClassName [
	"Fast-path probe for the emitted class-build guard: return the canonical
	(final, post-decorator) object for module.class when it can be reused
	WITHOUT re-running any of the build -- else nil, which sends the emitted
	code down the full build path.

	Reusable means: THIS session's load of the module found its source
	hash equal to the committed hash (recorded by
	loadModuleFromPath: in the session-local hash-state map -- an edited
	source, or a module that never recorded a hash, probes nil and
	rebuilds), and the registry has the key.  On a hit the class binds with
	ZERO ___compileMethod: sends, so a warm import never modifies the
	committed class -- no write-write conflicts between concurrent
	importers, and nothing new for the developer's next commit to sweep up."

	| state |
	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [self ___canonicalClassProbe___: aModuleName name: aClassName]].
	"A session-local module (``__main__'') is never deployed, so there is
	nothing committed to reuse -- see ___isSessionLocalModule___:."
	(self ___isSessionLocalModule___: aModuleName) ifTrue: [^ nil].
	state := SessionTemps current at: #'GrailModuleHashState' otherwise: nil.
	state isNil ifTrue: [^ nil].
	((state at: aModuleName asString asSymbol otherwise: nil) == #'match')
		ifFalse: [^ nil].
	^ self ___canonicalClassRegistry___
		at: (aModuleName asString , '.' , aClassName asString)
		otherwise: nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalClassRegister___: aModuleName name: aClassName value: anObject [
	"Record the FINAL object a module-scope class statement bound -- after
	the ___pyClassDefined___: metaclass hook and any class decorators (which
	may return a wrapper rather than the class).  Emitted at the end of the
	class-build guard, so the probe hands back exactly what the original
	build produced.  Never commits."

	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [self ___canonicalClassRegister___: aModuleName name: aClassName value: anObject]].
	"Nothing of a session-local module (``__main__'') is recorded: the
	registry key would be the same in every session, which is the write #851
	removes.  See ___isSessionLocalModule___:."
	(self ___isSessionLocalModule___: aModuleName) ifTrue: [^ anObject].
	self ___canonicalClassRegistry___
		at: (aModuleName asString , '.' , aClassName asString)
		put: anObject.
	"A rebuild of a reused class ends here too (___canonicalSubclassOf:...)."
	(SessionTemps current at: #'GrailRebuildingClasses' otherwise: nil) ifNotNil: [:rebuilding |
		rebuilding remove: anObject ifAbsent: []].
	"Membership in the canonical-class set is what routes RUNTIME
	class-attribute stores into the session-local overlay
	(object >> ___classAttrOverlayStore___).  Added HERE -- at the end of
	the build, after the class body / metaclass hook / decorators ran --
	so definitional class-body stores land on (and commit with) the class,
	while post-definition mutation stays session-local."
	(anObject isKindOf: Behavior) ifTrue: [
		| set |
		set := UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil.
		set isNil ifTrue: [
			"Reduced-conflict (doc par.10.7 phase 8): concurrent sessions
			cold-importing DIFFERENT modules must not conflict on the shared
			membership structure.  A bag admits duplicates; the only consumer
			is includes: (___classAttrOverlayStore___), so duplicates are
			harmless -- the includes:-guard below merely bounds same-session
			re-registration growth."
			set := RcIdentityBag new.
			UserGlobals at: #'GrailCanonicalClassSet' put: set].
		(set includes: anObject) ifFalse: [set add: anObject]].
	"PERSIST THE ``metaclass='' RECORD alongside the class, for the sessions
	that will BIND this module instead of building it -- see
	___canonicalMetaclasses___ for why the session-local record is not enough.
	Recorded here, at the end of the build, for the same reason the class
	itself is: the metaclass hook and the decorators have run, so this is the
	record the finished class actually carries.

	OWN record only (___grailOwnMetaclass___, no inheriting walk): a subclass
	needs no entry of its own, because ___grailMetaclass___ walks the
	superclass chain on read once the declaring class has been restored.

	A build that records NONE takes the previous build's entry out, here and
	for the bases below.  A class that lost its ``metaclass='', or the base it
	had it from, was handed it back by every later session that bound the
	module.  One that had been an ABC still answered ABCMeta for type(C), and
	issubclass(x, C) then raised for the ``_abc_registry'' it has not got."
	self ___canonicalRecordIn___: self ___canonicalMetaclasses___ module: aModuleName name: aClassName
		put: ((anObject isKindOf: Behavior) ifTrue: [
			| own |
			own := anObject @env1:___grailOwnMetaclass___.
			(own isKindOf: Behavior) ifTrue: [own] ifFalse: [nil]]).
	"PERSIST THE DECLARED BASES + MRO of a MULTIPLE-INHERITANCE class, for the
	same reason and at the same point as the metaclass record above: the
	session-local ___miRegistry___ is written only by the class BUILD, so a
	session that BINDS this module would otherwise see __bases__ / __mro__ fall
	back to the Smalltalk superclass chain (par.4.3).  Single-inheritance classes
	answer correctly from that chain and get no entry."
	self ___canonicalRecordIn___: self ___canonicalClassStructure___ module: aModuleName name: aClassName
		put: ((anObject isKindOf: Behavior)
			ifTrue: [self ___miRegistry___ at: anObject otherwise: nil]).
	^ anObject

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalClassRegistry___ [
	"Committed (module.qualname -> class) map backing canonical-class reuse.
	Lives in UserGlobals so it survives sessions.  Reduced-conflict (doc
	par.10.7 phase 8): two sessions concurrently cold-importing and
	committing DIFFERENT modules add disjoint keys, which an
	RcKeyValueDictionary merges instead of conflicting; a same-module race
	resolves last-writer-wins on replay -- one build becomes canonical and
	the next session binds it (the loser's session-local classes simply
	never get committed reuse).  Created lazily in the current transaction;
	persists only when that transaction commits."

	| reg |
	self ___canonicalGenerationCheck___.
	reg := self ___grailNamespace___ at: #'GrailCanonicalClasses' otherwise: nil.
	reg isNil ifTrue: [
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailCanonicalClasses' put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalClassStructure___ [
	"Committed (module dotted-name -> (class name -> Array{bases. mro})) registry:
	the DECLARED Python bases and the C3 linearization of a module's
	MULTIPLE-INHERITANCE classes.  The persistent half of a record that is
	otherwise session-local, exactly as ___canonicalMetaclasses___ is.

	WHY THIS HAS TO BE COMMITTED.  ``class C(A, B)'' is recorded by
	___registerBases___: into ___miRegistry___, which lives in SessionTemps
	because a committed classInstVar dirtied importlib at every MI class
	definition.  The only code that writes it is the class BUILD -- and a warm
	bind (par.4) deliberately does not run the module body, so nothing wrote it
	and there was nothing committed to read back.  A bound MI class then
	answered ``__bases__'' from its SMALLTALK superclass alone: measured on a
	deployed collections.abc, ``Collection.__bases__'' was ('Sized',) instead of
	('Sized', 'Iterable', 'Container') and its ``__mro__'' lost Iterable and
	Container with it.  That is not cosmetic -- functools.singledispatch resolves
	through _compose_mro, which walks exactly those -- so dispatch silently chose
	a different implementation (test_compose_mro) or raised a spurious ambiguity
	(test_mro_conflicts).

	Only MI classes get an entry: a single-inheritance class needs none, because
	__bases__ and __mro__ derive correctly from the Smalltalk chain.  Keyed
	module-first, one inner dictionary per module, so a bind restores its own
	module in one lookup and two sessions deploying DIFFERENT modules touch
	disjoint outer keys -- the same reduced-conflict argument the sibling
	registries make."

	| reg |
	self ___canonicalGenerationCheck___.
	reg := self ___grailNamespace___ at: #'GrailCanonicalClassStructure' otherwise: nil.
	reg isNil ifTrue: [
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailCanonicalClassStructure' put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalGenerationCheck___ [
	"RUNTIME-GENERATION GUARD (docs/Persistent_Modules_and_Classes.md D7).
	Every install bumps ``GrailRuntimeGeneration''.  An install KEEPS Grail's
	classes -- Rowan patches the loaded project in place -- so a deployed
	module's classes, instance and stored instances stay valid; what may not
	is its compiled code, built by the previous install's codegen against the
	previous runtime.  So nothing is discarded here: each deployed module
	records the runtime generation it was built under
	(___recordDepsOf___:srcHash:names:changed:), ___isCurrentModule___:
	answers false for one built under another, and its next import rebuilds
	it INTO its committed instance and classes, as a source edit does (D2).

	This only stamps the deploy generation current, and installs the
	self-send dispatchers committed overrides need (object class >>
	___grailInstallRecordedSelfSendOverrides___), which wait for it.

	Memoised per session via SessionTemps -- one check per gem, not one
	per import."

	| st runtimeGen |
	st := SessionTemps current.
	(st at: #'GrailCanonicalGenChecked' otherwise: nil) == true ifTrue: [^ self].
	st at: #'GrailCanonicalGenChecked' put: true.
	self ___ensureStackErrorFlavour___.
	runtimeGen := UserGlobals at: #'GrailRuntimeGeneration' otherwise: 0.
	(UserGlobals at: #'GrailCanonicalDeployGeneration' otherwise: nil) == runtimeGen
		ifFalse: [UserGlobals at: #'GrailCanonicalDeployGeneration' put: runtimeGen].
	object ___grailInstallRecordedSelfSendOverrides___.
	^ self

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___canonicalInstanceForModuleClass___: aModuleClass [
	"LAZY FIRST-TOUCH bind (doc par.10.4): committed code can reach a
	dependency module's globals through the session-singleton path
	(module class >> instance) without any import having run in this
	session -- a deployed Flask closure resolves contextvars' _MISSING
	sentinel that way while serving a request.  Minting a fresh instance
	there re-runs the module body and re-mints its singletons, breaking
	identity checks against committed state (the exact par.10.1 failure,
	resurfacing through the singleton path instead of import).

	When the registry holds a COMMITTED instance of aModuleClass that is
	CURRENT: adopt it as the session singleton FIRST (so a __session_init__
	that reads its own module's globals does not recurse back here),
	register it in sys.modules (a later explicit import is then a cache hit
	on the same instance), run the session hook, and answer it.  Answers nil
	when nothing applies -- the caller keeps the old mint-fresh behavior.

	A STALE one is rebuilt into its committed instance first, as the import
	this path stands in for would (___rebuildStaleLazyBind___:instance:), and refused
	with an ImportError when that rebuild fails (issue #1805).  It used to be
	adopted as it stood -- ``staleness is the next explicit import's
	concern'' -- which was harmless while only a source edit made a module
	stale.  Since D7 every install does, so a module whose redeploy was
	skipped or failed ran the previous install's compiled code against the
	new runtime, in exactly the sessions that never import it."

	| found |
	"In every namespace the session reads: the class may be the shared base's
	or the app's (docs/App_Namespaces_Design.md §3.1).  Found first and acted
	on after, so a rebuild never writes the registry being enumerated."
	self ___grailSessionNamespacesDo___: [:ns |
		found isNil ifTrue: [
			self ___canonicalModules___ keysAndValuesDo: [:aName :inst |
				(found isNil and: [(inst class == aModuleClass) and: [inst isCommitted]])
					ifTrue: [found := { ns . aName asString . inst }]]]].
	"Nothing registered under any name the session reads: the module may still
	have a committed instance it can serve, recorded by its class
	(___adoptRecordedInstanceOf___:)."
	found isNil ifTrue: [^ self ___adoptRecordedInstanceOf___: aModuleClass].
	^ self ___grailInNamespace___: (found at: 1) do: [ | aName inst |
		aName := found at: 2.
		inst := found at: 3.
		self ___grailRecordNamespace___: (found at: 1) of: aName.
		(self ___lazyBindIsStale___: aName)
			ifTrue: [self ___rebuildStaleLazyBind___: aName instance: inst]
			ifFalse: [
				aModuleClass ___adoptInstance___: inst.
				self registerModule: aName with: inst.
				self ___restoreCanonicalMetaclasses___: aName.
				self ___restoreCanonicalClassStructure___: aName.
				self ___restoreCanonicalMiRecords___.
				self ___restoreAllCanonicalMetaclasses___.
				self ___restoreAllBodyClassAttrs___.
				self ___restoreCanonicalFunctionSlots___.
				inst ___replayDefaultsAssignments___.
				self ___replayExitCallbacksOf___: aName.
				self ___runSessionInit___: inst.
				inst]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalMetaclasses___ [
	"Committed (module dotted-name -> (class name -> METACLASS)) registry, the
	persistent half of a record that is otherwise session-local.

	WHY THIS HAS TO BE COMMITTED.  ``class C(metaclass=M)'' is recorded by
	object >> ___grailSetMetaclass___ in SessionTemps, because a Smalltalk Class
	cannot hold dynamic instVars -- and the only code that writes it is the
	class BUILD.  A warm bind (loadModuleFromPath:, par.10.2) deliberately does
	not re-run the module body, so nothing wrote the record, and there was
	nothing committed to read it back from: every session after the one that
	deployed the module saw its metaclass classes with NO metaclass at all.
	type(C), C.__class__, isinstance(C, M) and every method M defines went
	missing together -- ``type object 'TextIOBase' has no attribute 'register'''
	is that failure with abc.ABCMeta as M.

	Keyed module-first, one inner dictionary per module, so a bind restores its
	own module in one lookup rather than scanning every canonical class; and so
	two sessions deploying DIFFERENT modules touch disjoint outer keys, which is
	the same reduced-conflict argument ___canonicalClassRegistry___ makes."

	| reg |
	self ___canonicalGenerationCheck___.
	reg := self ___grailNamespace___ at: #'GrailCanonicalMetaclasses' otherwise: nil.
	reg isNil ifTrue: [
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailCanonicalMetaclasses' put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalModuleDeps___ [
	"Committed (module dotted-name -> dependency record) map, or nil before
	any cold load has recorded one.  A record is
	{ generation . { { depName . depGenerationAtBuild } ... } }.

	WHY IT EXISTS.  The source hash decides whether a deployed module's
	committed instance can be reused, but it covers only that module's own
	file.  A module body also captures values out of the modules it imports
	-- ``from D import x'', but equally ``X = D.CONST * 2'' or a class built
	on D.Base -- so a deployed module whose own source is unchanged is still
	stale when anything it imported has changed.  CPython never needs to ask:
	a new process re-executes everything.  A persistent module is never
	re-executed unless something decides it must be, and this record is what
	decides.

	The GENERATION names one build of the module, and moves only when a build
	was caused by a change (___recordDepsOf___:srcHash:names:changed:).  A
	dependent records each dependency's generation at build time, and is
	current only while each dependency is itself current and still has that
	generation (___isCurrentModule___:) -- so a change anywhere below makes
	everything above it stale, and a module rebuilt in some other session
	since is noticed too.

	Read-only: a read never creates the registry, because creating it would
	be a write in a session that imported nothing cold (deployGemdb.gs says
	why that matters).  ___canonicalModuleDepsForWrite___ creates it."

	self ___canonicalGenerationCheck___.
	^ self ___grailNamespace___ at: #'GrailCanonicalModuleDeps' otherwise: nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalModuleDepsForWrite___ [
	| reg |
	reg := self ___canonicalModuleDeps___.
	reg isNil ifTrue: [
		"Reduced-conflict, like the hash registry: concurrent first importers
		of different modules merge."
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailCanonicalModuleDeps' put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalModuleHashes___ [
	"Committed (module dotted-name -> source sha1Sum) map.  A later
	session's import compares the current source hash against this to
	decide warm (reuse committed classes, skip parse) vs cold (rebuild,
	re-register, update hash).  Lives beside the class registry in
	UserGlobals; persists only when the developer / deploy action commits."

	| reg |
	self ___canonicalGenerationCheck___.
	reg := self ___grailNamespace___ at: #'GrailCanonicalModuleHashes' otherwise: nil.
	reg isNil ifTrue: [
		"Reduced-conflict (doc par.10.7 phase 8): non-overlapping module
		keys from concurrent first importers merge instead of conflicting."
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailCanonicalModuleHashes' put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalModuleRedirects___ [
	"Committed (module dotted-name -> module dotted-name) map, or nil before any
	deployed module has needed one: a module whose body replaced its own
	sys.modules entry with a module sys.modules also holds under another name,
	mapped to that name.  CPython's decimal.py is one: with no _decimal it runs
	``sys.modules[__name__] = _pydecimal'', so 'decimal' maps to '_pydecimal'.

	A warm bind does not run the body, so nothing replaces the entry: without
	this record a later session's ``import decimal'' bound the module decimal.py
	built, which holds only ``sys'' and ``_pydecimal''.  With it, the warm bind
	imports the name recorded and binds that instead
	(___moduleAfterWarmBindOf___:instance:).

	Written and cleared by each cold build that records the module's canonical
	entry, beside it (___moduleAfterBodyOf___:built:deployed:), so the two
	describe the same build.  Read-only: every warm bind reads it, and creating
	it would be a write in a session that imported nothing cold.
	___canonicalModuleRedirectsForWrite___ creates it."

	^ self ___grailNamespace___ at: #'GrailCanonicalModuleRedirects' otherwise: nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalModuleRedirectsForWrite___ [
	| reg |
	reg := self ___canonicalModuleRedirects___.
	reg isNil ifTrue: [
		"Reduced-conflict, like the hash and dependency registries."
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailCanonicalModuleRedirects' put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalModules___ [
	"Committed (module dotted-name -> module INSTANCE) registry -- the unit
	of warm-bind import semantics (doc par.10).  A cold flag-on import
	records its instance here IN-TRANSACTION (import never commits, par.4.1);
	the instance -- and, via reachability, its whole globals graph: the
	classes AND the module-level state they captured at definition time --
	persists when the developer/deploy next commits.  A later session's
	import that finds an entry (source hash matching) BINDS it instead of
	re-running the module body, so definition-time wiring (@dataclass
	against its MISSING sentinel, @enum.global_enum name injection,
	decorator registrations) is never torn from the state it captured.
	Lives beside the class registry; same lazy-create-in-transaction
	pattern."

	| reg |
	self ___canonicalGenerationCheck___.
	reg := self ___grailNamespace___ at: #'GrailCanonicalModules' otherwise: nil.
	reg isNil ifTrue: [
		"Reduced-conflict, same rationale as ___canonicalClassRegistry___."
		reg := RcKeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailCanonicalModules' put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalRecordIn___: reg module: aModuleName name: aClassName put: aRecordOrNil [
	"File aRecordOrNil under a class's name in reg, a committed (module ->
	(class name -> record)) registry, or take out what a previous build of the
	class filed there when this one has nothing to record."

	| inner |
	inner := reg at: aModuleName asString otherwise: nil.
	aRecordOrNil isNil ifTrue: [
		(inner notNil and: [inner includesKey: aClassName asString])
			ifTrue: [inner removeKey: aClassName asString].
		^ self].
	inner isNil ifTrue: [
		inner := KeyValueDictionary new.
		reg at: aModuleName asString put: inner].
	inner at: aClassName asString put: aRecordOrNil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalRegistryRestore___: aSnapshot [
	"Remove every canonical-registry entry, class-set member, and
	PythonModules class added since aSnapshot (___canonicalRegistrySnapshot___).
	Pre-existing entries -- e.g. a standing framework deployment -- are
	untouched.  The caller commits.

	A class the registry still holds stays in the class set, snapshot or
	not.  The registry is restored by KEY and the set by IDENTITY, so a class
	re-minted under a key the snapshot had, as a rebuild of a standing module
	can, is kept by the one and was dropped by the other.  Out of the set,
	every later runtime store on it went to the committed class instead of the
	session overlay: after a full run_tests.sh, three of flask.sessions'
	classes were re-minted ABCs, each new session reset their caches on the
	committed classes, and its first Flask request had something to commit
	(#1731)."

	| snap reg kept |
	snap := aSnapshot.
	reg := self ___canonicalClassRegistry___.
	reg keys do: [:k |
		((snap at: 1) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]].
	reg := self ___canonicalModuleHashes___.
	reg keys do: [:k |
		((snap at: 2) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]].
	reg := self ___canonicalModules___.
	reg keys do: [:k |
		((snap at: 3) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]].
	kept := self ___canonicalClassRegistry___ values asIdentitySet.
	(UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil) ifNotNil: [:bag |
		bag asIdentitySet do: [:cls |
			(((snap at: 4) includes: cls) or: [kept includes: cls]) ifFalse: [
				[bag removeAll: (Array with: cls)] on: Error do: [:e | nil]]]].
	PythonModules keys do: [:k |
		((snap at: 5) includes: k) ifFalse: [PythonModules removeKey: k ifAbsent: []]].
	"Slots 6 and 7 are newer than the others; tolerate a snapshot taken before
	either existed rather than failing the cleanup an ensure: block depends on."
	snap size >= 6 ifTrue: [
		reg := self ___canonicalMetaclasses___.
		reg keys do: [:k |
			((snap at: 6) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]]].
	snap size >= 7 ifTrue: [
		reg := self ___canonicalClassStructure___.
		reg keys do: [:k |
			((snap at: 7) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]]].
	(snap size >= 8 and: [self ___canonicalModuleDeps___ notNil]) ifTrue: [
		reg := self ___canonicalModuleDeps___.
		reg keys do: [:k |
			((snap at: 8) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]]].
	(snap size >= 9 and: [self ___canonicalBodyNames___ notNil]) ifTrue: [
		reg := self ___canonicalBodyNames___.
		reg keys do: [:k |
			((snap at: 9) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]]].
	(snap size >= 10
		and: [(reg := self ___grailNamespace___ at: #'GrailCanonicalInstancesByClass' otherwise: nil) notNil])
			ifTrue: [
				reg keys do: [:k |
					((snap at: 10) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]]].
	(snap size >= 11 and: [self ___canonicalModuleRedirects___ notNil]) ifTrue: [
		reg := self ___canonicalModuleRedirects___.
		reg keys do: [:k |
			((snap at: 11) includes: k) ifFalse: [reg removeKey: k ifAbsent: []]]].

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalRegistrySnapshot___ [
	"Snapshot of everything the canonical machinery can COMMIT: the key
	sets of the three registries, the class-set membership, and
	PythonModules' keys.  A test that deploys (commits) module closures
	stores this snapshot first and hands it to
	___canonicalRegistryRestore___: afterwards, so the test removes
	EXACTLY what it added -- a standing framework deployment (doc par.4.1
	deploy action) survives the regression scripts instead of being nuked
	by wholesale registry-key removal."

	"More slots than Array class>>with: takes (it stops at five), so the tail is
	appended with copyWith:."
	^ ((((((Array
		with: self ___canonicalClassRegistry___ keys asIdentitySet
		with: self ___canonicalModuleHashes___ keys asIdentitySet
		with: self ___canonicalModules___ keys asIdentitySet
		with: ((UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil)
			ifNil: [IdentitySet new]
			ifNotNil: [:bag | bag asIdentitySet])
		with: PythonModules keys asIdentitySet)
		copyWith: self ___canonicalMetaclasses___ keys asIdentitySet)
		copyWith: self ___canonicalClassStructure___ keys asIdentitySet)
		copyWith: (self ___canonicalModuleDeps___
			ifNil: [IdentitySet new]
			ifNotNil: [:deps | deps keys asIdentitySet]))
		copyWith: (self ___canonicalBodyNames___
			ifNil: [IdentitySet new]
			ifNotNil: [:names | names keys asIdentitySet]))
		copyWith: ((self ___grailNamespace___ at: #'GrailCanonicalInstancesByClass' otherwise: nil)
			ifNil: [IdentitySet new]
			ifNotNil: [:reg | reg keys asIdentitySet]))
		copyWith: (self ___canonicalModuleRedirects___
			ifNil: [IdentitySet new]
			ifNotNil: [:reg | reg keys asSet])

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___canonicalSubclassOf: aParent name: aName module: aModuleName instVarNames: ivNames classInstVarNames: civNames [
	"Phase 1 of persistent modules (docs/Persistent_Modules_and_Classes.md).
	MINT (or identity-reuse) the backing class for a module-scope class
	definition.  Runs only on the BUILD path -- when the class-build guard's
	___canonicalClassProbe___:name: missed (flag off, no registry entry, or
	stale source hash).

	NEVER commits -- import must not own the commit boundary (see the doc); the
	registry entry (and the class) persist only when the developer, or an
	explicit deploy action, next commits.

	When the registry already holds a CLASS for this key (a stale-source
	rebuild, or an eval redefinition), reuse its IDENTITY when it still
	descends from the same parent -- the emitted compiles then refresh its
	methods in place, so already-persisted instances see the updated
	behaviour rather than being stranded on a divergent old class.  A
	changed base (or a non-class registry value, e.g. a decorator wrapper)
	means a changed definition: re-mint.  The final post-decorator object is
	(re)registered by the guard's ___canonicalClassRegister___ epilogue.

	Reuse is a HYBRID -- reused structure, re-executed body -- and the two
	halves have to be reconciled, in opposite directions, or the class ends
	up describing neither revision (docs/Persistent_Modules_and_Classes.md
	Sect. 9.2):

	  - an attribute the new body DROPS has to go.  Nothing in the rebuild
	    removes it: the accessor pair and its slot value are both still
	    there from the previous body, so ``C.doomed'' kept answering the
	    old revision's value.  ___grailResetClassNamespace___ clears the
	    class's own attribute namespace here, BEFORE the emitted accessor
	    compiles and attr stores repopulate it, which is the point in the
	    rebuild that corresponds to CPython handing the class statement a
	    fresh namespace.

	  - an attribute the new body ADDS used to need a classInstVar slot, which
	    a reused class cannot grow (a metaclass is never modifiable), so
	    ___canonicalSlotsSatisfied___ declined the reuse and the class
	    re-minted, stranding persisted instances.  Retired: a class attribute
	    is an entry in the per-class ___dynInstVars___ holder behind an
	    accessor pair, the metaclass shape is constant, and an added attribute
	    reuses the identity like a dropped one
	    (docs/Class_Attribute_Single_Home.md)."

	| key reg existing minted supersedesLive root parent standIn |
	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [self ___canonicalSubclassOf: aParent name: aName module: aModuleName instVarNames: ivNames classInstVarNames: civNames]].
	"A session-local module's class (``__main__'') mints fresh every run, as
	CPython's does, and is neither reused from nor recorded in the registry:
	its key is the same in every session's script, so reuse would hand one
	script another's class and the record is the write #851 removes."
	(self ___isSessionLocalModule___: aModuleName) ifTrue: [
		^ aParent @env1:___subclass___: aName instVarNames: ivNames classInstVarNames: civNames].
	key := aModuleName asString , '.' , aName asString.
	reg := self ___canonicalClassRegistry___.
	existing := reg at: key otherwise: nil.
	"...or the class of a module Grail has since divided (___movedClassSource___:)."
	existing isNil ifTrue: [existing := self ___adoptMovedClass___: aModuleName name: aName].
	"Identity-reuse applies ACROSS body executions (the edit workflow, and
	class stability for re-imports) -- never WITHIN one: a second ``class
	Bar`` statement in the same body run must mint a distinct class, as
	CPython does (each statement is a fresh type).  ___mintedThisLoad___:
	is reset by loadModuleFromPath:/reload: right before the body runs."
	minted := self ___mintedThisLoad___: aModuleName.
	"The parent the class is ROOTED at, which is not always the one the
	statement names: ``class PF(float)'' and ``class PI(int)'' are rooted at a
	storage class, AbstractPyFloat or AbstractPyInt (Class >> ___subclass___:).
	Compared with the named parent, a float or int subclass -- and an enum
	mixed with either -- was a base change on every rebuild, minted afresh,
	and left its stored instances and members on the old class (#1863)."
	"...nor is it when the base is no class: ``class S(Generic[T])'' and ``class
	T(dict[str, int])'' name an alias, whose __mro_entries__ says what to
	subclass.  Compared with the alias, such a class was replaced on every
	rebuild, an install's included, with its stored instances left on the old
	one (#3858).  Asked here, once, for the reuse and the new class both."
	parent := aParent.
	standIn := (aParent isKindOf: Behavior)
		ifTrue: [nil]
		ifFalse: [aParent @env1:___standInForSoleBase___].
	standIn == nil ifFalse: [parent := standIn at: 1].
	root := self ___subclassRootOf___: parent.
	"...or the class of a module-level ``class C[T]'' committed without a key."
	(existing isNil and: [(minted includes: key) not]) ifTrue: [
		existing := self ___previousGenericClass___: aName module: aModuleName parent: root].
	"...and never a class something else in this session is rebuilding right
	now: a class built by a call reused this run (___builtSubclassOf:...) can
	also be what a class statement registered -- the class a metaclass or a
	decorator built through type() -- and handing it out twice would reset its
	namespace in the middle of the other build.

	...and never a class type() built at all.  The registry records the
	statement's DECORATED object, and ``@dataclass(slots=True)'' answers a
	replacement type() built -- with the same superclass, so nothing above
	tells it from the statement's own class.  Reused here, it became the
	class the statement's body was compiled onto, still holding the forwarders
	type() had compiled on it, so the decorator ran on its own output: S's
	``__init__'' was the forwarder calling itself, and ``S(1)'' recursed until
	the stack ran out on the second load of the module.  It also kept the
	replacement from keeping its identity: the build marked it rebuilding,
	so the decorator's type() call could not reuse it either, and every
	rebuild minted a new class.  Its identity belongs to its own key,
	``module.Name()'' (___builtSubclassOf:...); the statement mints afresh,
	and type() then reuses the replacement."
	((existing isKindOf: Behavior)
		and: [(minted includes: key) not
		and: [existing superclass == root
		and: [(existing includesSelector: #'___pyTypeBuiltClass___' environmentId: 1) not
		and: [((SessionTemps current at: #'GrailRebuildingClasses' otherwise: nil)
			ifNil: [false] ifNotNil: [:r | r includes: existing]) not]]]])
			ifTrue: [
				minted add: key.
				"Reused structure, fresh namespace -- see the comment above."
				existing @env1:___grailResetClassNamespace___.
				self ___forgetBasesOf___: existing.
				"Out of the canonical set until ___canonicalClassRegister___ puts it
				back at the end of this class statement.  Membership is what makes a
				class-attribute store session-local (D3), and a decorator runs
				after the body: a NEW class is not a member yet then, so
				``@dataclass'' stamps __hash__ and __eq__ onto it, and they commit
				with it.  A REUSED class still was, from the build before, so the
				stamps went to this session's overlay -- and once the rebuild
				committed, a later session's FrozenPoint hashed by identity and
				every stored key of one went missing from its dict."
				(UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil) ifNotNil: [:bag |
					[bag includes: existing] whileTrue: [bag remove: existing]].
				"...and marked as rebuilding until then, so what the body and its
				decorators compile onto it is compiled as for a new class: see
				object >> ___grailClassIsRebuilding___.  Noted for the end of the
				module's body too (___finishBuiltClasses___:): a statement that
				raises never reaches the register, and a class still marked is not
				reused, so the next build of the module replaced it and left its
				stored instances on the old one (asyncio.Lock, upgrading from
				c8cbc92: its first rebuild could not copy a mixin's method)."
				(SessionTemps current at: #'GrailRebuildingClasses' ifAbsentPut: [IdentitySet new])
					add: existing.
				((self ___builtThisLoad___: aModuleName) at: 2) add: existing.
				"Re-register the subclass link.  This branch does NOT go through
				___subclass___, which is where creation normally records it, and
				the body re-run has just had its previous registrations dropped
				(___forgetSubclassesFromModule___:) -- so without this a reused
				class would vanish from its base's __subclasses__() on the second
				import.  Idempotent, like the registration itself."
				self ___registerSubclass___: existing of: root.
				standIn == nil ifFalse: [aParent @env1:___noteStandIn___: standIn for: existing].
				^ existing].
	"A DECLARED BASE CHANGE is refused (docs/Schema_Evolution_Design.md cut 4).
	Re-minting strands every persisted instance on the old class, silently:
	the new class is a different object, the registry forgets the old one, and
	only the developer can say what should happen to the data.  Three
	conditions, each measured on 2026-09-21, and the last two are what keep
	ordinary code importable:

	  - the registry holds a live class for this key that this load has not
	    already bound, and its superclass is not the one the body just named
	    (the two tests above, which otherwise fall through to the re-mint);
	  - the NEW parent is a CANONICAL class.  A computed base is not: ``class
	    Point(namedtuple('Point', 'x y'))'' builds a fresh local class every
	    time the body runs, so its subclass has always re-minted on every
	    rebuild and must keep doing so;
	  - the new parent was not itself re-minted earlier in this session.  A
	    re-mint CASCADES -- a subclass of a re-minted class sees a different
	    parent object under the same name at its own class statement, which is
	    not a base change of its own.  Measured: Mid(namedtuple(...)) re-mints,
	    and then Leaf(Mid) does too.

	Measured with the refusal off over the whole CPython corpus: ZERO classes
	reach this branch with a live previous class, because a module whose source
	is unchanged binds warm and never enters the build path. The refusal
	therefore fires on an EDIT, in the session of the developer who made it."
	(((existing isKindOf: Behavior) and: [(minted includes: key) not])
		and: [existing superclass ~~ root
		and: [(self ___canonicalClassKnown___: parent)
		and: [(self ___remintedThisSession___ includes: parent) not
		and: [(self ___baseChangeAllowed___: key) not
		and: [(self ___isMetaclassBuilt___: existing) not
		and: [(self ___isMetaclassBuilt___: parent) not]]]]]]) ifTrue: [
			"Recorded, so the session that owns a clean transaction -- an
			install's redeploy -- can find which keys were refused, and rebuild
			those no stored instance depends on (___grailUninhabitedClassKeys___:)."
			(SessionTemps current at: #'GrailRefusedBaseChanges' ifAbsentPut: [Set new]) add: key.
			^ ImportError @env1:___signal___:
				'class ' , key , ' changed its bases (' ,
				(existing superclass isNil ifTrue: ['nil'] ifFalse: [existing superclass name asString]) ,
				' -> ' , (parent isNil ifTrue: ['nil'] ifFalse: [parent name asString]) ,
				'), and its instances are stored against the old class: run ' ,
				'gemdb.schema.rebase(''' , key , ''') under a clean transaction, or restore the base'].
	"A re-mint that supersedes a LIVE class is recorded, so the subclasses
	whose class statements follow are not refused for inheriting the change."
	supersedesLive := (existing isKindOf: Behavior) and: [(minted includes: key) not].
	existing := parent @env1:___subclass___: aName instVarNames: ivNames classInstVarNames: civNames.
	standIn == nil ifFalse: [aParent @env1:___noteStandIn___: standIn for: existing].
	supersedesLive ifTrue: [self ___remintedThisSession___ add: existing].
	reg at: key put: existing.
	minted add: key.
	^ existing

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___carriesSlots___: b [
	"Does base b's nearest ``__slots__'' declaration name at least one slot?

	The DECLARATION, not the slot layout: Grail also lays out the attributes it
	infers from ``self.x = ...'', so nearly every class has a layout, and
	counting those would let any mixin that assigns an attribute displace the
	substantial base ___selectStorageBase___: exists to find.  A declared slot
	is different in kind -- a strict-slots instance has no __dict__, so a
	declared name that does not reach the superclass layout has nowhere to go.

	The nearest declaration is what the class attribute reads, which is the
	one that matters for b itself: ``class Set(Collection): __slots__ = ()''
	answers false, ``class MappingView: __slots__ = '_mapping''' answers true."

	| decl |
	(b isKindOf: Behavior) ifFalse: [^ false].
	decl := [b @env1:___pyAttrLoad___: #'__slots__']
		on: AbstractException do: [:ex |
			BaseException ___passStackOverflow___: ex.
			ex return: nil].
	decl == nil ifTrue: [^ false].
	^ [(decl @env1:__len__) > 0]
		on: AbstractException do: [:ex |
			BaseException ___passStackOverflow___: ex.
			ex return: false]

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___changeRowsOf___: changes [
	"Rowan source changes as Python reads them: { kind ('added', 'changed', 'removed') . qualified name . text before, or None . text after, or None }"

	^ (changes
		collect: [ :change |
			{(change kind asString).
			(change qualifiedName).
			(change oldText ifNil: [ None ]).
			(change newText ifNil: [ None ])} ]) asArray
]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___checkFrameLimitOf___: aMethod kind: aKind label: aLabelBlock [
	"The frame-size build guard (plan P4.6d, decision D9): answer aMethod, a
	GsNMethod Grail just generated or compiled, after checking that a
	traceback can place every frame of it.

	THE LIMIT IS ON THE IP.  The kernel's debug info answers a step point for
	an ip up to 65,535 and raises error 2258 from 65,536 on (P4.6a measured
	it: _previousStepPointForIp:), and BaseException class >>
	___mapSpanForMethod___:ip: answers nil on that error, so a traceback
	through a frame paused past it loses the frame.  Whether any frame of a
	method can get there is known when it is built: from its LAST step point's
	ip (___frameLimitLastIpOf___:).  A block is a GsNMethod of its own with
	its own ips, so each block method is checked too (___frameLimitOverOf___:).

	Over the limit, the method is counted (___irStats___ #frameLimit, census
	row ``fl:<aKind>''); a module-body statement or exec/eval code is ONLY
	counted, in rows of its own (#frameLimitCountOnly;
	___frameLimitExceeded___:kind:label: says why).  Any other kind, then, in
	strict mode (___irStrict___: run_tests.sh and
	CI, IR arm), a SystemError names it, and without strict mode a
	RuntimeWarning does, once per label, and the method is kept: it runs
	correctly and only a traceback through that frame is short.  Raising
	always would make a module with one huge def unimportable, where it
	otherwise imports and loses one frame.

	aKind is the census row's suffix (``def'', ``classHelper'',
	``moduleBody'', ``doit''); aLabelBlock answers how the error names the
	method, and is evaluated only for a method over the limit (or, with the
	census on, a new largest one).

	The common case costs a size compare per method and block method: an ip is
	a byte offset into the method object, so a method smaller than
	___frameLimitPrefilterWords___ cannot reach the limit and its last ip is
	never read."

	| over |
	self ___irCensusOn___ ifTrue: [
		self ___irCensusFrameSizeOf___: aMethod kind: aKind label: aLabelBlock].
	over := self ___frameLimitOverOf___: aMethod.
	over isNil ifTrue: [^ aMethod].
	self ___frameLimitExceeded___: over kind: aKind label: aLabelBlock value.
	^ aMethod

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___checkTextModelResult___: aResult for: aSelector named: aName [
	"What str.encode / bytes.decode may hand back from a registered codec:
	bytes from an encoder, str from a decoder -- CPython's text-model check
	(unicodeobject.c), with its message.

	The stdlib's non-text codecs are refused before they are called
	(___refuseNonTextCodec___:named:for:), but a third-party codec is not
	flagged, and one whose encode answered a str made ``'x'.encode(name)''
	return that str (test_codecs ExceptionNotesTest
	test_unflagged_non_text_codec_handling).  codecs.encode / codecs.decode
	do NOT come through here, and must not check: they are the documented
	way to reach a codec with arbitrary types.

	A bytearray from an encoder is accepted and answered as bytes, as
	CPython converts it; a surrogate-carrying str is a str.  AbstractPyStr
	is resolved at run time, as ___isStrLike___ does: it is not in scope
	when this class compiles."

	| isEncode ok wanted boxed verb |
	isEncode := aSelector @env0:asString @env0:= 'encode'.
	isEncode
		ifTrue: [
			(aResult @env0:isKindOf: bytearray) ifTrue: [^ bytes @env0:withAll: aResult].
			ok := aResult @env0:isKindOf: ByteArray.
			wanted := 'bytes'.
			verb := 'encode']
		ifFalse: [
			boxed := Python @env0:at: #'AbstractPyStr' otherwise: nil.
			ok := (aResult @env0:isKindOf: CharacterCollection)
				@env0:or: [boxed @env0:notNil @env0:and: [aResult @env0:isKindOf: boxed]].
			wanted := 'str'.
			verb := 'decode'].
	ok ifTrue: [^ aResult].
	^ TypeError @env1:___signal___: ('''' @env0:, aName @env0:asString
		@env0:, ''' ' @env0:, verb @env0:, 'r returned '''
		@env0:, (bytes @env1:___pyTypeNameOf___: aResult) @env0:asString
		@env0:, ''' instead of ''' @env0:, wanted @env0:, '''; use codecs.'
		@env0:, verb @env0:, '() to ' @env0:, verb @env0:, ' to arbitrary types')

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___claimBuiltClass___: aName [
	"The NEXT class created in this session is built by a call -- namedtuple or
	type() -- under the name aName: key it by the module whose body is running, so
	a rebuild of that module reuses it (___builtSubclassOf:...).  Taken, whatever
	it turns out to be, by that next creation (Class >> ___subclass___:...): so a
	claim never outlives the call that made it.

	No module body running -- a call at run time, after every import -- claims
	nothing, and clears a claim left over, so the class is minted fresh, as
	CPython's always is."

	| mod |
	mod := self ___initializingModuleName___.
	(mod isNil or: [(aName isKindOf: CharacterCollection) not]) ifTrue: [
		SessionTemps current removeKey: #'GrailBuiltClassClaim' ifAbsent: [].
		^ self].
	SessionTemps current at: #'GrailBuiltClassClaim' put: { mod asString. aName asString }

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___claimModuleInit___: aName [
	self ___moduleInitOwners___ at: aName asString
		put: (self ___pythonThreadOf___: Processor activeProcess)

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___classAttrBinding___: aSelector ofClass: aClass comesAfter: aSource [

	"Does aClass read the class attribute aSelector from a class its MRO puts
	AFTER aSource?  Then aSource's own binding is the one CPython reads, and
	the value pass of ___mergeSecondaryBases___:bases:resolved: copies it.

	That pass used to skip a value whenever aClass's metaclass answered the
	name at all.  In the diamond

	    class A: x = 'A'
	    class B(A): pass
	    class C(A): x = 'C'
	    class D(B, C): pass

	D's metaclass answers x through B, from A, so C's value was never copied
	and D.x read 'A' where CPython reads 'C' (#1769).  itsdangerous is that
	shape, which is how Flask sessions met it.  ___metaChainProvides___:
	forClass:mergingFrom: asks the MRO the same way for the class-side
	METHODS (#1479).

	Only for a binding a class written in Python owns: the linearization is
	exact only for those (___primaryChainProvides___:forClass:mergingFrom:
	says why).  And never for a dunder, which a class keeps per class, as
	Object >> ___secondaryBaseAttr___:name: found."

	| owner linearization sourceIndex |

	(self @env1:___grailIsDunderName___: aSelector) ifTrue: [^ false].
	owner := aClass class whichClassIncludesSelector: aSelector environmentId: 1.
	(owner notNil and: [owner isMeta]) ifFalse: [^ false].
	(owner thisClass includesSelector: #'___pyDefinedClass___' environmentId: 1)
		ifFalse: [^ false].
	linearization := [self ___mroOf___: aClass] on: Error do: [:error | error return: #()].
	sourceIndex := linearization indexOf: aSource.
	^ sourceIndex > 0 and: [(linearization indexOf: owner thisClass) > sourceIndex]

]

{ #category : 'Grail-Class Keywords' }
importlib class >> ___classKeyword___: aName in: aDict [
	"The value of the class keyword aName in a header with a ``**splat''
	(___classKeywordsFrom___:), or nil when the header has none -- what
	ClassDefAst reads from the keyword's own temp when every name is written."

	^ aDict @env0:at: aName otherwise: nil

]

{ #category : 'Grail-Class Keywords' }
importlib class >> ___classKeywords___: aDict withholding: someNames [
	"The keywords of a header with a ``**splat'' (___classKeywordsFrom___:)
	other than someNames, as a new dict in header order, or nil when none are
	left -- what ClassDefAst >> printClassKeywordsDictOn:withholding: writes
	out at compile time when every keyword has a name.  A new dict each time:
	__prepare__ and __init_subclass__ are each handed their own, as CPython
	hands each its own copy."

	| d |
	d := PyDict @env0:new.
	aDict @env0:keysAndValuesDo: [:k :v |
		(someNames @env0:includes: k) ifFalse: [d @env0:at: k put: v]].
	d @env0:isEmpty ifTrue: [^ nil].
	^ d

]

{ #category : 'Grail-Class Keywords' }
importlib class >> ___classKeywordsFrom___: pairs [
	"Every keyword of a class header that has a ``**splat'' -- ``class
	C(*bases, metaclass=M, **kwds)'' -- as one new dict (ClassDefAst >>
	___hasKeywordSplat___).  pairs is {name. value. name. value ...} in header
	order, the name nil for a splat.

	Built as CPython's compiler builds a call's keywords and with its errors,
	named for __build_class__ as CPython names them: a splat must be a mapping
	(``argument after ** must be a mapping, not int''), its keys strings
	(``keywords must be strings''), and a name given twice is refused
	(``got multiple values for keyword argument 'metaclass'''), however the
	two were written.  The splatted mapping is the caller's and is only read:
	test_metaclass checks that ``class C(**kwds)'' leaves kwds as it was."

	| d callee |
	callee := (builtins @env1:instance) @env1:___pyAttrLoad___: #'__build_class__'.
	d := PyDict @env0:new.
	1 to: pairs @env0:size by: 2 do: [:i |
		| k v |
		k := pairs @env0:at: i.
		v := pairs @env0:at: i + 1.
		k == nil
			ifTrue: [
				| m |
				m := v @env1:___pyKwargsSplatFor___: callee.
				m @env0:keysDo: [:key |
					(key @env0:isKindOf: CharacterCollection) ifFalse: [
						^ TypeError @env1:___signal___: 'keywords must be strings']].
				d @env1:___pyMergeKeywords___: m for: callee]
			ifFalse: [d @env1:___pyKeyword___: k put: v for: callee]].
	^ d

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___classMethodDictsWritten___: aClass in: aWrittenSet [
	"True when this transaction recompiled a method of aClass -- the signature
	of a stale-hash REBUILD of an already-deployed module (doc §5 D2 reuses
	the committed class's identity, so the class itself is not written).

	Measured: the rebuild writes the env-1 GsMethodDictionary of BOTH the
	class and its metaclass, and leaves the class object untouched.  Both
	sides are checked, and env 0 with them, so a rebuild that touched only one
	is not missed."

	#(0 1) do: [:envId |
		{ aClass. aClass class } do: [:b | | md |
			md := b persistentMethodDictForEnv: envId.
			(md notNil and: [aWrittenSet includes: md]) ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___clearInitializing___: aSpec [
	"Leave aSpec without the mark ___setInitializing___:to: stores."

	(aSpec class == ModuleSpec and: [(aSpec dynamicInstVarAt: #'_initializing') notNil])
		ifTrue: [aSpec removeDynamicInstVar: #'_initializing']

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___clearSessionCachesFor___: aName [
	"Remove every SessionTemps entry that backs a ``SessionDict'' belonging
	to module ``aName'' — both the exact name and any ``aName.<cache>''
	sub-name.  Keys follow gemstone>>sessionDict:'s convention:
	``___GrailSessionDict___'' , <cacheName>.  A module ``re'' owns caches
	named ``re._cache'', ``re._cache2'', ``re._compile_template'', so the
	dotted-prefix match sweeps all three when aName is ``re''."

	| temps exact dotPrefix toRemove |
	temps := SessionTemps current.
	exact := ('___GrailSessionDict___' , aName) asSymbol.
	dotPrefix := ('___GrailSessionDict___' , aName) , '.'.
	toRemove := OrderedCollection new.
	temps keysDo: [:key |
		| k |
		k := key asString.
		((key == exact)
			or: [(k size > dotPrefix size)
				and: [(k copyFrom: 1 to: dotPrefix size) = dotPrefix]])
			ifTrue: [toRemove add: key]].
	toRemove do: [:key | temps removeKey: key ifAbsent: []].

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___codecFunctionIn___: aCodecInfo for: aSelector [
	"The encoder or the decoder of aCodecInfo -- by POSITION, as CPython takes
	them (Python/codecs.c, _PyCodec_EncoderTuple), because a search function
	may answer any 4-tuple and only a CodecInfo has the names.  Reading
	``.decode'' off a plain tuple was an AttributeError (test_str
	test_codecs_errors)."

	^ aCodecInfo @env1:__getitem__: ((aSelector @env0:asString @env0:= 'encode') ifTrue: [0] ifFalse: [1])

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___codecMustAnswerATupleMessageFor: aSelector [
	"CPython's two wordings, the decoder's without the space
	(Python/codecs.c:426-431, :470-475)."

	^ (aSelector @env0:asString @env0:= 'encode')
		ifTrue: ['encoder must return a tuple (object, integer)']
		ifFalse: ['decoder must return a tuple (object,integer)']

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___codecOutputOf___: aResult for: aSelector [
	"The output a codec function answered, which must come as an (output,
	length consumed) pair -- CPython refuses anything else before it looks at
	the output, and adds no codec note to that refusal: the codec did not
	fail, it answered the wrong shape.  Grail took the first element of
	whatever came back."

	((aResult @env0:isKindOf: tuple) and: [aResult @env0:size @env0:= 2]) ifFalse: [
		^ TypeError @env1:___signal___: (self ___codecMustAnswerATupleMessageFor: aSelector)].
	^ aResult @env0:at: 1

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___codecRoundTrip___: aName selector: aSelector with: aValue errors: errors [
	"aName AS WRITTEN -- see the four-keyword variant."

	^ self
		___codecRoundTrip___: aName
		selector: aSelector
		with: aValue
		errors: errors
		asWritten: aName

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___codecRoundTrip___: aName selector: aSelector with: aValue errors: errors asWritten: writtenName [
	"Look a registered codec up and CALL it, holding the re-entrancy key
	across both.

	The key has to span the call, not just the lookup: an encodings module
	implements its codec by calling back into str.encode / bytes.decode with
	the SAME name -- that is how utf_32_le_decode and the utf_16 entry
	points are written -- so releasing the key when the lookup returns lets
	the pair recurse until the VM gives up with ``return from on:do: block
	would cross frame of C primitive''.  Answers nil for a miss, and for a
	re-entry, which leaves the caller to raise its own unknown-encoding.

	Keyed by NAME rather than one flag, so resolving a wrapper codec that
	legitimately needs another one still works."
	| key active info |
	key := aName @env0:asString @env0:asSymbol.
	active := SessionTemps @env0:current
		@env0:at: #GrailCodecResolving ifAbsent: [nil].
	active == nil ifTrue: [
		active := IdentitySet @env0:new.
		SessionTemps @env0:current @env0:at: #GrailCodecResolving put: active].
	(active @env0:includes: key) ifTrue: [^ nil].
	active @env0:add: key.
	^ [info := self ___registeredCodecInfoFor___: aName.
		info == nil
			ifTrue: [nil]
			ifFalse: [
				self ___refuseNonTextCodec___: info named: writtenName for: aSelector.
				"A codec that RAISES gets a PEP 678 note naming it, as CPython's
				wrap_codec_error does.  Wrapped around the CALL only: a lookup
				miss and the non-text refusal both happen before it and are not
				codec failures.  ``pass'' re-raises the original exception, so
				nothing is swallowed -- see the AlmostOutOfStack rule."
				self ___checkTextModelResult___:
					(self ___codecOutputOf___:
						([(self ___codecFunctionIn___: info for: aSelector)
							@env1:___pyCallValue___: { aValue. errors } kw: nil]
							@env0:on: AbstractException
							do: [:ex |
								self ___noteCodecFailure___: ex for: aSelector named: writtenName.
								ex @env0:pass])
						for: aSelector)
					for: aSelector named: writtenName]]
				@env0:ensure: [active @env0:remove: key ifAbsent: [nil]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___codecsModule___ [
	"_codecs, imported if nothing has imported it yet."

	^ ((Python at: #builtins) @env1:instance) @env1:___import__: { '_codecs' } kw: nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___codeFilenameOf___: aFile [
	"aFile -- a module's __file__ -- as it is compiled into the module's code:
	co_filename, and so every frame's and traceback's filename.

	That is aFile itself, except for a path holding surrogate escapes, which
	names a file under a directory whose name is not UTF-8 (#3314).  A method's
	source cannot hold one, so its code carries the path as CPython's stderr
	writes it (___backslashReplaced___), while __file__ keeps the str
	os.fsdecode gave.  Everything that finds a module by matching a frame's
	filename against __file__ compares through this, so the two meet; sending
	such a __file__ asString raises instead.

	The str is remembered for its code form, so that Python reads it back as
	co_filename (___pythonFilenameOf___:).  Every path becomes a code form
	here, the loader's included, so a module loaded in this session has been
	through."

	| code |
	(aFile isKindOf: PyStrSurrogate) ifFalse: [^ aFile].
	code := aFile ___backslashReplaced___.
	(SessionTemps current at: #'___grailSurrogateFilenames___' ifAbsent: [
		SessionTemps current at: #'___grailSurrogateFilenames___' put: Dictionary new])
			at: code asString put: aFile.
	^ code

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___codegenTraceDir___ [
	"Return the codegen-trace output directory, or nil if tracing is
	off.  Reads ``GRAIL_CODEGEN_TRACE_DIR'' from the gem environment
	the first time it's asked per session and caches the result in
	SessionTemps so repeated calls don't re-poll the OS.  Storing in
	SessionTemps (not a classInstVar) means each gem process reads
	its own env var and two sessions never conflict on the same
	committed slot.

	When set, loadModuleFromPath: writes:
	  <dir>/<module>.tpz  — Topaz-style source dump
	  <dir>/<module>.ir   — initialize method IR snapshot

	When unset (default), no debug capture happens — saves O(generated-
	source-size) PrettyWriteStream work per module load.  Reset the
	cache with ``importlib ___codegenTraceDirInvalidate___'' after
	changing the env var mid-session."

	| temps dir |
	temps := SessionTemps current.
	(temps includesKey: #'___grailCodegenTraceDirChecked___')
		ifTrue: [^ temps at: #'___grailCodegenTraceDir___' ifAbsent: [nil]].
	dir := System gemEnvironmentVariable: 'GRAIL_CODEGEN_TRACE_DIR'.
	(dir notNil and: [dir isEmpty]) ifTrue: [dir := nil].
	dir ifNotNil: [
		"== true: existsOnServer: answers nil when the probe errors (a
		trace dir under a path whose parent is a plain file), and nil
		reaching the inlined ifFalse: is error 2085."
		(GsFile existsOnServer: dir) == true ifFalse: [
			GsFile createServerDirectory: dir
		].
		temps at: #'___grailCodegenTraceDir___' put: dir.
	].
	temps at: #'___grailCodegenTraceDirChecked___' put: true.
	^ dir

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___codegenTraceDirInvalidate___ [
	"Clear the cached trace-dir value so the next ``___codegenTraceDir___''
	re-reads the env variable.  Useful when toggling the variable from
	a topaz session for ad-hoc debugging."

	| temps |
	temps := SessionTemps current.
	temps removeKey: #'___grailCodegenTraceDir___' ifAbsent: [].
	temps removeKey: #'___grailCodegenTraceDirChecked___' ifAbsent: [].

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___commandLinesFor___: aCode [
	"The lines of the code given to ./grail -c, as a list, when aCode is a
	function of it, and an empty list otherwise.  Code that exec() runs is named
	<string> too: the first def from aCode's line on has to be aCode's."

	| source lines first defName i |
	source := SessionTemps current at: #'GrailCommandSource' otherwise: nil.
	(source ~~ nil and: [(aCode dynamicInstVarAt: #'co_filename') = '<string>'])
		ifFalse: [^ list withAll: #()].
	first := aCode @env1:___pyAttrLoad___: #'co_firstlineno'.
	defName := (aCode @env1:___pyAttrLoad___: #'co_name') asString.
	lines := source @env1:splitlines: true.
	(first between: 1 and: lines size) ifFalse: [^ list withAll: #()].
	(defName beginsWith: '<') ifTrue: [^ lines].
	i := first.
	[i <= lines size and: [(lines at: i) includesString: 'def ']] whileFalse: [
		i := i + 1.
		i > lines size ifTrue: [^ list withAll: #()]].
	^ ((lines at: i) includesString: 'def ' , defName)
		ifTrue: [lines]
		ifFalse: [list withAll: #()]

]

{ #category : 'Grail-Class Enumeration' }
importlib class >> ___committedCanonicalClassesDo: aBlock [
	"Private to the enumeration API: evaluate aBlock with every CLASS in the
	committed canonical registry.

	Not every value there is a class.  The registry keeps the FINAL object a
	module-scope class statement bound, after its decorators, and a decorator
	may bind something else: CPython's own genericpath declares ALLOW_MISSING
	with ``@object.__new__'', which binds an instance.  The registry is right to
	keep it -- a warm probe must hand back exactly what the build produced -- and
	an enumeration of classes is right to skip it.

	Read WITHOUT ___canonicalClassRegistry___, which would create an empty
	RcKeyValueDictionary in UserGlobals and dirty the transaction for what is
	supposed to be a read.  The generation check still runs, so a registry left
	over from a previous runtime is dropped rather than over-reported."

	self ___canonicalGenerationCheck___.
	self ___grailSessionNamespacesDo___: [:ns |
		(ns at: #'GrailCanonicalClasses' otherwise: nil) ifNotNil: [:registry |
			registry keysAndValuesDo: [:key :value |
				(value isKindOf: Behavior) ifTrue: [aBlock value: value]]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___committedInstanceToRebuild___: moduleName class: moduleClass [
	"The committed instance a stale deployed module should be rebuilt into,
	or nil for a fresh one: a module never deployed, one recorded only in this
	transaction (a session that has not committed keeps the old cold
	semantics, and its forced re-imports keep working), or one whose class
	the rebuild replaced rather than recompiled."

	| inst |
	inst := self ___canonicalModules___ at: moduleName otherwise: nil.
	inst isNil ifTrue: [^ nil].
	(inst isCommitted and: [inst class == moduleClass]) ifFalse: [^ nil].
	^ inst

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___committedModuleNamed___: aName [
	"The COMMITTED module instance registered as aName in any namespace this
	session reads, or nil.  For a function's __globals__
	(PyModuleDict class >> ___forModuleNamed___:), after sys.modules has
	missed (#2848).

	A warm bind does not run a module's body, so it does not run the body's
	imports either: difflib's ``from heapq import nlargest as _nlargest''
	binds the committed function, and heapq itself is never imported this
	session.  __globals__ resolves a function's namespace from its
	__module__ through sys.modules, so it found nothing and raised
	AttributeError, for every function a warm-bound module had imported
	from a module this session had not imported yet.  test_pyclbr reads
	__globals__ on everything difflib and random hold, and errored whenever
	the stone had them deployed.

	READ-ONLY, for the reason ___committedModuleWithFile___: gives: reading
	an attribute is not an import.  It neither adopts nor registers what it
	finds.  A later import adopts this same committed instance, and
	PyModuleDict on: memoizes one view per instance in SessionTemps, so the
	namespace is the same object either way.  The registries are read with
	``at:otherwise:'' and never created.  Their keys are Strings."

	| key found |
	aName isNil ifTrue: [^ nil].
	key := aName asString.
	found := nil.
	self ___grailSessionNamespacesDo___: [:ns | | reg inst |
		found isNil ifTrue: [
			reg := ns at: #'GrailCanonicalModules' otherwise: nil.
			reg isNil ifFalse: [
				inst := reg at: key otherwise: nil.
				(inst notNil and: [inst isCommitted]) ifTrue: [found := inst]]]].
	^ found

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___committedModuleWithFile___: aPath [
	"The COMMITTED module instance whose __file__ is aPath, in any namespace
	this session reads, or nil.  For PyFrame >> f_globals, after sys.modules
	and the session's adopted instances have missed.

	A warm bind does not run a module's body, so it does not run the body's
	imports either: pluggy._manager's ``from ._callers import _multicall''
	binds the committed function, and pluggy._callers itself is never
	imported this session.  Its code still runs -- on its committed instance,
	which is what that instance's globals ARE -- but nothing has registered or
	adopted it until the code reads a global.  So a frame of it found no
	module, answered f_globals None, and pytest's unittest support ended the
	session with an INTERNALERROR.

	READ-ONLY.  It neither adopts nor registers what it finds: a frame
	attribute read is not an import.  When the code later reads a global,
	module class >> instance adopts this same committed instance, so the
	identity holds.  The registry is read with ``at:otherwise:'' and never
	created -- ___canonicalModules___ would create it, and a read must not
	write."

	| found |
	aPath isNil ifTrue: [^ nil].
	found := nil.
	self ___grailSessionNamespacesDo___: [:ns | | reg |
		found isNil ifTrue: [
			reg := ns at: #'GrailCanonicalModules' otherwise: nil.
			reg isNil ifFalse: [
				reg keysAndValuesDo: [:aName :inst |
					(found isNil
						and: [inst isCommitted
						and: [((self ___moduleCodeFilename___: inst) = aPath) == true]])
							ifTrue: [found := inst]]]]].
	^ found

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___compilationSymbolList___ [
	"Symbol list used as the `dictionaries:` argument for compileMethod
	calls emitted by ClassDefAst codegen."

	^ self ___grailCompileSymbolList___

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___compileOwnBuiltinNames___: someNames on: aModuleClass [
	"Tell aModuleClass which of someNames, the globals its source binds, are
	builtins' names (module class >> ___ownBuiltinNames___)."

	| known src |
	known := builtins ___builtinNamespaceNames___.
	src := WriteStream on: String new.
	src nextPutAll: '___ownBuiltinNames___'; lf; nextPutAll: '	^ #('.
	someNames do: [:n |
		(known includes: n asSymbol) ifTrue: [
			src nextPutAll: ' #'''; nextPutAll: n asString; nextPut: $']].
	src nextPutAll: ' )'.
	self ___compileUnstamped___: src contents on: aModuleClass class
		category: 'Grail-Shadowed Builtins'

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___compileUnstamped___: aSource on: aClass category: aCategory [
	"Compile aSource into aClass's own environment-0 method dictionary, as
	Behavior >> compileMethod:dictionaries:category:environmentId: does for a
	method that is not a session method -- WITHOUT the change stamp it records
	beside it.

	With a GsPackagePolicy enabled, as it is for every Grail user (the kernel
	extensions are session methods), that compile also stamps the method in the
	user's session-method package: GsPackage >> setStamp:forBehavior:forMethod:
	adds aClass to a COMMITTED dictionary.  So compiling a module's
	``__transient__'' readers (___installTransientGlobals___:on:) wrote to the
	repository: a session-local ``__main__'' that declared any made its script
	start dirty, and a script that then committed made its throwaway class
	persistent through the stamp.  A top file choosing its app with
	gemdb.use_namespace() is built session-local first, so it never re-ran clean
	(#1861).  Nothing reads the stamp of a method no package holds.

	The kernel's own unpackaged path, minus the stamp: under the class's
	security policy, into the class's persistent dictionary."

	| meth |
	GsObjectSecurityPolicy
		setCurrent: aClass objectSecurityPolicy
		while: [
			meth := aClass
				compileMethod: aSource
				dictionaries: System myUserProfile symbolList
				category: aCategory asSymbol
				intoMethodDict: nil
				intoCategories: nil
				environmentId: 0
				methodDictEnvId: 0].
	^ meth

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___compilingFile___: pathString do: aBlock [
	"Answer what aBlock answers -- the reading or compiling of the module at
	pathString -- with that file named wherever the compile names one, as
	CPython's loader hands compile() the module's path
	(Lib/importlib/_bootstrap_external.py:822-827, 896-897).  Grail's parser
	and source decoding locate an error knowing only the text, so an imported
	module's SyntaxError said ``<string>'', and so did its tokenizer warnings
	(PythonTokenizer >> ___compileFilename___, which compile() sets the same
	way).

	Only an error naming no file of its own is restamped: a star import parses
	the module it names (expandStarImports:), whose errors its own
	astForPath: has named already.  The previous filename is back before any
	handler of the error runs, because a Python ``except'' body runs before
	the ensure: does.

	The module is compiled at the interpreter's optimize level, as CPython's
	loader compiles it, whatever level compile() gave the code that imports
	it: a module first imported by optimize=2 code had lost its docstrings
	(#3877)."

	| previousFilename previousLevel |
	previousFilename := SessionTemps current at: #'GrailCompileFilename' ifAbsent: [nil].
	previousLevel := SessionTemps current at: #'GrailOptimizeLevel' otherwise: -1.
	SessionTemps current at: #'GrailCompileFilename' put: pathString.
	SessionTemps current at: #'GrailOptimizeLevel' put: -1.
	^ [aBlock
		on: SyntaxError
		do: [:ex |
			self ___restoreCompileFilename___: previousFilename.
			SessionTemps current at: #'GrailOptimizeLevel' put: previousLevel.
			(self ___namesNoFile___: ex) ifFalse: [ex pass].
			ex dynamicInstVarAt: #'filename' put: pathString.
			ModuleAst ___resignalSyntaxError___: ex]]
		ensure: [
			self ___restoreCompileFilename___: previousFilename.
			SessionTemps current at: #'GrailOptimizeLevel' put: previousLevel]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___copyDecoratorRebinding___: aSelector from: aBase to: aClass [
	"Copy the class-body decorator rebinding for aSelector, if the base has
	one, alongside the compiled method ___mergeSecondaryBases___ just copied.

	``@classproperty def MAX(cls)'' compiles to a method AND stores the
	decorated object under #MAX in the base's class-side ___dynInstVars___ holder;
	___pyAttrLoad___ reads that holder (via ___classChainAttrLookup___:) before
	it falls back to wrapping the method, so the holder entry IS the attribute.

	The holder is keyed by the BARE PYTHON NAME, so the selector has to be
	mapped back to it (___pythonNameForSelector___).  This method used to bail
	on every keyword selector, on the reasoning that ``the unary selector in the
	same method dictionary already carries it''.  That holds only for a def whose
	Python signature is ``(self)'' -- the sole shape that compiles to a unary
	selector.  Give the def a DEFAULT (``def helper(self, cleanup=None)'') and it
	compiles to the varargs ``_helper:kw:'' form with NO unary variant, so the
	bail dropped the rebinding on the floor and the subclass got the RAW,
	undecorated function.

	What that cost, concretely: test_traceback's TracebackFormatMixin puts
	``@cpython_only'' on ``check_traceback_format(self, cleanup_func=None)''.
	Through ``class TestTracebackFormat(unittest.TestCase, TracebackFormatMixin)''
	-- mixin SECOND, so it is merged by copy rather than inherited -- the skip
	vanished, the real body ran, and its ``from _testcapi import ...'' raised
	ModuleNotFoundError.  Two tests scored ERROR that CPython itself skips on any
	non-CPython implementation.  Nothing about this is specific to _testcapi or
	to cpython_only: ANY decorator on ANY secondary-base method taking arguments
	was silently discarded.

	Copying under the bare name makes the arity variants converge on ONE key,
	which the ``already present'' guard below makes idempotent -- so the dedup the
	old bail was reaching for still holds, without losing the entry.  Nothing is
	overwritten: an entry already on aClass came from its own class body or from
	an earlier (higher-precedence) secondary base."

	| pyName baseHolder deco holder |
	pyName := self ___pythonNameForSelector___: aSelector.
	pyName isNil ifTrue: [^ self].
	baseHolder := [aBase perform: #___dynInstVars___ env: 1] on: Error do: [:e | nil].
	baseHolder isNil ifTrue: [^ self].
	deco := [baseHolder dynamicInstVarAt: pyName] on: Error do: [:e | nil].
	deco isNil ifTrue: [^ self].
	holder := [aClass perform: #___dynInstVars___ env: 1] on: Error do: [:e | nil].
	holder isNil ifTrue: [
		holder := GrailClassAttrHolder new.
		[aClass perform: #___dynInstVars___: env: 1 withArguments: { holder }]
			on: Error do: [:e | holder := nil]].
	holder isNil ifTrue: [^ self].
	([holder dynamicInstVarAt: pyName] on: Error do: [:e | nil]) isNil ifTrue: [
		[holder dynamicInstVarAt: pyName put: deco.
		 holder ___noteInherited___: pyName] on: Error do: [:e | nil]].
	^ self

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___copyIRMethod___: meth as: aSelector from: aProvider to: aClass category: aCategory site: aSite [
	"Put a copy of meth -- an IR-built method of aProvider -- in aClass's env-1
	dictionary under aSelector, for ___copyMethod___:from:to:category:.

	FROM ITS IR, NEVER FROM TEXT (P2.3b).  Until P2.3b every IR class carried
	a class-side ___irTextSources___ table holding the Smalltalk text each IR
	method replaced, and the copiers fell back to recompiling it.  The table
	was a fifth of all the Smalltalk Grail compiled (120 MB on the CPython
	test corpus) and is gone; the copy is generated from the def's IR builder,
	the session's cached one or one rebuilt from the def's Python source
	(___irBuilderForMethod___:).

	  * Onto ANOTHER CLASS under its own selector -- the MI merge and the enum
	    gap-fill -- it is regenerated there with aClass as its inClass
	    (___irRegenerate___:onto:category:, which also files the class
	    statements' helpers the def sends).
	  * Under ANOTHER SELECTOR -- an entry a walk finds keyed by other than
	    its method's selector -- it is generated under that selector, which the
	    copy must answer as its own.
	  * With no builder to be had (the def's module changed on disk or is
	    gone, an exec'd class whose builder was evicted, a method with no def
	    id) it is SHARED where aClass is its own class, with a
	    ``cp:<site>:shared'' row.  Onto any other class a shared method is wrong --
	    whichClassIncludesSelector: answers its inClass, which declines the
	    @property accessor pair and the dispatcher's own-shadow check -- so
	    the copy raises a TypeError naming the module and the cause
	    (___irCopyRefused___:site:onto:)."

	| copy |
	(aSelector == meth selector and: [aClass ~~ aProvider]) ifTrue: [
		(self ___irRegenerate___: meth onto: aClass category: aCategory) notNil ifTrue: [
			self ___irCensusCopy___: aSite route: 'regen' source: nil of: meth.
			^ self]].
	aSelector ~~ meth selector ifTrue: [
		copy := self ___irMethodFor___: meth on: aClass as: aSelector.
		copy notNil ifTrue: [
			self ___irCensusCopy___: aSite route: 'regen' source: nil of: meth.
			^ self ___installMethod___: copy in: aClass as: aSelector category: aCategory]].
	aClass == meth inClass ifFalse: [
		^ self ___irCopyRefused___: meth site: aSite onto: aClass].
	self ___irCensusCopy___: aSite route: 'shared' source: nil of: meth.
	^ self ___installMethod___: meth in: aClass as: aSelector category: aCategory

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___copyMethod___: sel from: aProvider to: aClass category: aCategory [
	"Give aClass its own copy of aProvider's env-1 method sel (the MI merge and
	the enum gap-fill), under aCategory.

	A TEXT-compiled method is recompiled from its source, as these walks have
	always done -- the sources are storage-agnostic.  An IR-built method
	(GRAIL_IR_CODEGEN, cut 36) carries its PYTHON source, which the Smalltalk
	compiler cannot take: recompiling it installed the codegen-gap stub on the
	subclass, and the first call raised ``NameError: method compile failed
	[]'' -- 1044 flag-on errors, the whole of collections.abc's MI classes
	first.  Such a method is GENERATED for aClass from its IR builder (P2.2),
	cached or rebuilt from the def's Python source: there is no text to
	recompile (P2.3b, ___copyIRMethod___:as:from:to:category:site:).

	A text copy that cannot be made leaves the subclass to inheritance.

	Of a method with a self-send dispatcher over it, the method:
	___copyShadowsOf___:in:from:to: gives aClass a dispatcher of its own."

	| meth src site |
	meth := (self ___defUnderDispatcher___: sel of: aProvider)
		ifNil: [[aProvider compiledMethodAt: sel environmentId: 1] on: Error do: [:e | e return: nil]].
	meth isNil ifTrue: [^ self].
	site := aCategory asString = 'Grail-MI-Inherited'
		ifTrue: [aClass isMeta ifTrue: ['mi-class'] ifFalse: ['mi']]
		ifFalse: ['enum'].
	"A method-local class's HELPER (``___irClassDef_<n>_<C>___'') is never
	copied on its own: it ARRIVES WITH ITS DEF.  It is not a def -- it has no
	def id, so no builder can be had for it -- and a def regenerated onto
	aClass installs its class statements' helpers there
	(PyMethodIRBuilder >> ___installDeferredClassHelpersOn___:).  Copying it
	as well made the result depend on the method dictionary's order, which
	follows symbol hashes and differs between databases: met before its def,
	the helper was SHARED (inClass the provider, a refused rebuild on the
	way) until the def's regeneration replaced it; met after, the shared copy
	REPLACED the def's own (#2255's IRRegenerateTestCase failure, in the
	merge)."
	(BaseException ___classBodyHelperClassNameFor___: sel) notNil ifTrue: [
		self ___irCensusCopy___: site route: 'helper' source: nil of: meth.
		^ self].
	(BaseException ___isIRPythonMethod___: meth) ifTrue: [
		^ self ___copyIRMethod___: meth as: sel
			from: aProvider to: aClass category: aCategory site: site].
	src := self ___textSourceFor___: meth in: aProvider selector: sel.
	self ___irCensusCopy___: site route: (src isNil ifTrue: ['shared'] ifFalse: ['text'])
		source: src of: meth.
	src notNil ifTrue: [
		src := self ___unshadowInstVarsIn___: src for: aClass.
		"With the scope the original was compiled with: a method from exec'd
		source reads the exec's globals through it (Behavior >>
		___grailRememberCompileScope___:)."
		^ [aClass perform: #'___compileMethod:category:scope:' env: 1
			withArguments: { src. aCategory. self ___copyScopeFor___: meth in: aProvider }]
				on: Error do: [:e | e return: nil]].
	"A text method whose source cannot be read: share the method object."
	^ self ___installMethod___: meth in: aClass as: sel category: aCategory

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___copyScopeFor___: aMethod in: aClass [
	"What a recompile of aMethod's text, a method of aClass, resolves names in
	first (Behavior >> ___grailRuntimeCompileDictionaries___:): the class the
	def was written in, which the copy reads its closure cells and defaults
	from, and an exec's globals when aClass was defined in exec'd source
	(Behavior >> ___grailRememberCompileScope___:)."

	| scopes definer module |
	definer := self ___definingClassOf___: aMethod.
	scopes := SymbolList with: (SymbolDictionary new
		at: PyMethodIRBuilder definingClassName put: definer;
		yourself).
	"The module instance of a function-local class's method (#2586) is its
	defining class's, wherever the copy goes."
	module := definer isNil ifTrue: [nil] ifFalse: [definer @env1:___grailDefiningModule___].
	module notNil ifTrue: [
		scopes first at: PyMethodIRBuilder definingModuleName put: module].
	(aClass @env1:___grailCompileScope___) ifNotNil: [:scope | scopes add: scope].
	^ scopes

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___copySessionMethod___: sel from: aProvider to: aClass prefix: aPrefix [
	"___copyMethod___:from:to:category: with the copy installed under the
	selector aPrefix , sel, as a TRANSIENT session method (Behavior >> ___installSessionMethod:as:) -- the
	self-send dispatcher's shadow, which belongs to the patch that asked for
	it and so to this session only.  A text method is recompiled from its
	source, prefixed; a method with none is shared under the prefixed key.  An
	IR method is generated for aClass under the prefixed selector (P2.2).
	Errors installing the copy leave aClass without one, which the caller
	checks for."

	| meth src ownShadow site own |
	"A PROVIDER THAT IS ITSELF PATCHED answers its DISPATCHER for sel, and a
	copy of that as aClass's shadow falls through to itself: patch an instance
	of C, then an instance of a subclass D, and D's first self-send recursed to
	the stack limit.  Its pristine original is its own shadow, shared as is --
	sharing a compiled method under another key is sound here (see
	___installMethod___:in:as:category:), and its varargs forward was
	already pointed at the shadow when it was made."
	ownShadow := (aPrefix , sel asString) asSymbol.
	(aProvider includesSelector: ownShadow environmentId: 1) ifTrue: [
		^ [aClass perform: #'___installSessionMethod:as:' env: 1
			withArguments: { aProvider compiledMethodAt: ownShadow environmentId: 1. ownShadow }]
				on: Error do: [:e | e return: nil]].
	meth := [aProvider compiledMethodAt: sel environmentId: 1] on: Error do: [:e | e return: nil].
	meth isNil ifTrue: [^ self].
	site := (aPrefix beginsWith: '___grailDirect') ifTrue: ['direct'] ifFalse: ['dispatch-shadow'].
	"Never a method-local class's helper on its own: it arrives with its def
	(see ___copyMethod___:from:to:category:)."
	(BaseException ___classBodyHelperClassNameFor___: sel) notNil ifTrue: [
		self ___irCensusCopy___: site route: 'helper' source: nil of: meth.
		^ self].
	"An IR method needs no text (P2.2): it is GENERATED for aClass under the
	prefixed selector (___irMethodFor___:on:as:), from the session's cached
	builder or one rebuilt from the def's Python source.  Not shared where
	it can be generated.  Onto another class -- the dispatcher's shadow on a
	SUBCLASS of the definer, UnboundMethod's direct copy onto an unrelated
	class -- whichClassIncludesSelector: answers a method's inClass, not the
	class whose dictionary holds it, so a shared shadow reads as not this
	class's own and the dispatcher's ``no shadow, no dispatcher'' check
	declines the patch.  And on any class the copy has to answer the
	prefixed selector as its own, which UnboundMethod and the traceback read
	the original name back from.  A def that defines a class goes too: a
	class that cannot reach the def's class-statement helper performs one
	generated for it (P2.3a).

	There is no text twin to fall back on (P2.3b).  With no builder to be had
	-- a source changed or gone, an exec'd class whose builder was evicted --
	the method is SHARED on its own class (the dispatcher's shadow on the
	definer), with a ``cp:<site>:shared'' row, and anywhere else the copy
	raises a TypeError naming the module and the cause
	(___irCopyRefused___:site:onto:)."
	(BaseException ___isIRPythonMethod___: meth) ifTrue: [
		"THE DISPATCHER'S SHADOW IS THE DEFINER'S METHOD ITSELF (P2.3b), on the
		definer and on any subclass of it: the original, shared under the
		shadow key, generated for nothing and rebuilt from nothing.

		Why share.  A session reinstalls the dispatchers of every committed
		override at its start (object class >>
		___grailInstallRecordedSelfSendOverrides___) -- typing's @_tp_cache'd
		__getitem__s, pathlib's WindowsPath, ipaddress's IPv4Network,
		werkzeug's NullSession -- and a warm session has no builder cached.
		The text twin compiled in milliseconds; a rebuild re-runs the class's
		emit from source, 0.3-0.6 s a class: measured, a warm session's start
		went from 1.1-1.5 s to 7-19 s.

		Why it is sound.  The dispatcher's own-shadow checks look in the
		class's own dictionary (includesSelector:), not at
		whichClassIncludesSelector:, which answers a method's inClass.  What
		the method does does not depend on its inClass either: super() reads
		the DEFINING class through the module, which is the class whose MRO
		CPython's super() walks from; a slot is read through an accessor sent
		to the receiver; and a Smalltalk super send in it starts above the
		definer, where the original's would.  A copy generated for a subclass
		would start that lookup above the SUBCLASS and find the definer's
		method again.  The readers of a shadow's name take it from an
		unprefixed selector (BaseException's traceback naming, UnboundMethod
		>> ___grailDeletedOriginalNargs:kwOk:).

		A shadow onto a class that does not inherit the method's class -- a
		stale method shared into another class's dictionary -- is generated
		for it (cached builder, else a rebuild); failing that, there is no
		shadow, so no dispatcher, and a RuntimeWarning says the patch will not
		reach the class's own methods (___irShadowRefused___:onto:)."
		(site = 'dispatch-shadow'
			and: [aClass == meth inClass or: [aClass inheritsFrom: meth inClass]]) ifTrue: [
				self ___irCensusCopy___: site route: 'shared' source: nil of: meth.
				^ [aClass perform: #'___installSessionMethod:as:' env: 1
					withArguments: { meth. ownShadow }]
						on: Error do: [:e | e return: nil]].
		own := self ___irMethodFor___: meth on: aClass as: ownShadow.
		own isNil ifTrue: [
			site = 'dispatch-shadow' ifTrue: [
				^ self ___irShadowRefused___: meth onto: aClass].
			aClass == meth inClass ifFalse: [
				^ self ___irCopyRefused___: meth site: site onto: aClass].
			self ___irCensusCopy___: site route: 'shared' source: nil of: meth.
			own := meth]
			ifFalse: [self ___irCensusCopy___: site route: 'regen' source: nil of: meth].
		^ [aClass perform: #'___installSessionMethod:as:' env: 1
			withArguments: { own. ownShadow }]
				on: Error do: [:e | e return: nil]].
	src := self ___textSourceFor___: meth in: aProvider selector: sel.
	self ___irCensusCopy___: site route: (src isNil ifTrue: ['shared'] ifFalse: ['text'])
		source: src of: meth.
	src notNil ifTrue: [
		"With the original's scope, as ___copyMethod___:from:to:category:."
		^ [aClass perform: #'___compileSessionMethod:category:scope:' env: 1
			withArguments: { aPrefix , src. 'Grail-Dynamic Rebinding Originals'.
				self ___copyScopeFor___: meth in: aProvider }]
				on: Error do: [:e | e return: nil]].
	[aClass perform: #'___installSessionMethod:as:' env: 1
		withArguments: { meth. ownShadow }]
			on: Error do: [:e | e return: nil]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___copyShadowsOf___: selectors in: methodDict from: aProvider to: aClass [
	"selectors were copied from aProvider, whose env-1 methods are methodDict, to
	aClass.  Those aProvider has a self-send dispatcher over, because a value was
	stored under their name on a class in its MRO, need one on aClass too, and
	its shadow (object class >> ___grailInstallOneDispatcher___:definedIn:name:).

	Where the def itself was copied (___defUnderDispatcher___:of:), as the store
	would have installed them had aClass been there.  Copies of aProvider's were
	wrong a class further down: theirs were copies of copies, which ran the
	replaced def or could not be made (#4149).

	Otherwise the dispatcher was copied, and its shadow goes with it or not at
	all: alone, beside a method of aClass's own or one merged from another base,
	the shadow passed for that method's saved original."

	| names target |
	names := IdentitySet new.
	selectors do: [:sel | | shadow |
		shadow := ('___grailOrig_' , sel asString) asSymbol.
		(methodDict includesKey: shadow) ifTrue: [
			(self ___defUnderDispatcher___: sel of: aProvider) == nil
				ifTrue: [
					self ___copyMethod___: shadow from: aProvider to: aClass
						category: 'Grail-MI-Inherited']
				ifFalse: [names add: (self ___pythonNameFamilyOf___: sel) first]]].
	target := aClass isMeta ifTrue: [aClass thisClass] ifFalse: [aClass].
	names do: [:name |
		target ___grailForgetSelfSendNameConsidered___: name.
		target ___grailInstallSelfSendDispatchers___: name]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___currencyMemo___ [
	"Session-local (module name -> Boolean) verdicts of ___isCurrentModule___:."

	^ SessionTemps current at: #'GrailModuleCurrency' ifAbsentPut: [KeyValueDictionary new]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___decode___: someBytes as: anEncoding callingHandler: aHandlerName [
	"someBytes decoded by bytes.decode's own anEncoding, calling the handler
	registered as aHandlerName at each error, or None for a codec it leaves
	to bytes.decode -- see _codecs _decode_calling_handler."

	^ self ___codecsModule___
		@env1:_decode_calling_handler: someBytes
		_: anEncoding
		_: aHandlerName

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___decodedNames___: aListing [
	"The names in aListing, which GsFile class >> _contentsOfServerDirectory:
	expandPath:utf8Results: answered, as Strings: a name that is not ASCII
	comes back from it as a Utf8.

	One that is not valid UTF-8 is left out.  No module can be spelled with
	it, and decoding it raises an ArgumentError no Python handler sees, so on
	Linux a single such file in a sys.path directory stopped every import
	that listed the directory (#3314)."

	| names |
	names := OrderedCollection new.
	aListing do: [:each |
		(each isKindOf: Utf8)
			ifTrue: [ | name |
				name := [each decodeToUnicode] on: Error do: [:ex | ex return: nil].
				name isNil ifFalse: [names add: name]]
			ifFalse: [names add: each asString]].
	^ names asArray

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___dedented___: aString [
	"aString without the white space that starts every line of it, blank lines
	apart: CPython's _PyUnicode_Dedent."

	| lines margin stream blank |
	(aString isEmpty or: [(aString at: 1) ~= Character space and: [(aString at: 1) ~= Character tab
		and: [(aString at: 1) ~= Character lf]]]) ifTrue: [^ aString].
	lines := aString @env1:split: (String with: Character lf).
	blank := [:line | line allSatisfy: [:c | c = Character space or: [c = Character tab]]].
	margin := nil.
	lines do: [:line | | n |
		(blank value: line) ifFalse: [
			n := 0.
			margin == nil
				ifTrue: [
					[(line at: n + 1) = Character space or: [(line at: n + 1) = Character tab]]
						whileTrue: [n := n + 1].
					margin := line copyFrom: 1 to: n]
				ifFalse: [
					[n < margin size and: [(line at: n + 1) = (margin at: n + 1)]]
						whileTrue: [n := n + 1].
					margin := margin copyFrom: 1 to: n]]].
	(margin == nil or: [margin isEmpty]) ifTrue: [^ aString].
	stream := WriteStream on: aString class new.
	lines doWithIndex: [:line :i |
		i > 1 ifTrue: [stream nextPut: Character lf].
		(blank value: line) ifFalse: [
			stream nextPutAll: (line copyFrom: margin size + 1 to: line size)]].
	^ stream contents

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___defaultMroOf___: aClass [
	"``type.mro(aClass)'': C3 over the bases aClass has NOW, as Python reports it.

	For almost every class that is simply its __mro__.  It is not for a class
	whose metaclass mro() answered something else -- and that is the class
	whose mro() asks for this, to start from: answering the stored answer would
	hand the hook its own previous result, and after a __bases__ assignment the
	order of the bases it no longer has (MroTest)."

	(self ___mroOverrideRegistry___ includesKey: aClass)
		ifFalse: [^ self ___visibleMroOf___: aClass].
	^ self ___visibleMro___: (self ___c3Linearize___: aClass bases: (self ___basesOf___: aClass))
		of: aClass
]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___definingClassNamedIn___: aMethod [
	"The class aMethod's code names as the one it was written in, or nil when
	it names none -- it reads no closure cell and no default.  A block's
	literals are its own, and a class statement's helper is a literal of the
	method that performs it, so both are asked."

	aMethod literals do: [:literal |
		((literal isKindOf: SymbolAssociation)
			and: [literal key == PyMethodIRBuilder definingClassName])
				ifTrue: [^ literal value].
		(literal isKindOf: GsNMethod) ifTrue: [
			(self ___definingClassNamedIn___: literal) ifNotNil: [:aClass | ^ aClass]]].
	^ nil

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___definingClassOf___: aMethod [
	"The class whose body the def of aMethod was written in: the one its code
	names, which a copy on another class keeps (PyMethodIRBuilder >>
	definingClassNode), else the class it was compiled for."

	| aClass |
	aClass := (self ___definingClassNamedIn___: aMethod)
		ifNil: [self @env1:___grailDefiningClassOf___: aMethod].
	^ aClass isMeta ifTrue: [aClass thisClass] ifFalse: [aClass]

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___definitionTextOf___: aValue [
	"The source text of the def that made aValue, when aValue is a function a doit of this session defined -- a notebook cell, a shell line, an exec() -- or nil: any other value, a lambda, or a function whose doit is gone (ModuleAst class >> ___doitSourceFor:). Reparses that doit's source, so it is paid once per edit, never per call."

	| code source |
	(aValue isKindOf: ExecBlock) ifFalse: [ ^ nil ].
	code := ExecBlock ___pyAttrsClass___ slotAt: aValue attr: '__code__'.
	code isNil ifTrue: [ ^ nil ].
	source := ModuleAst ___doitSourceFor: aValue method.
	source isNil ifTrue: [ ^ nil ].
	^ [ GrailSourceModuleReader
		definitionTextIn: (ModuleAst parseSource: source)
		named: (code dynamicInstVarAt: #'co_name') asString
		line: (code dynamicInstVarAt: #'co_firstlineno') ]
		on: AbstractException
		do: [ :ex | ex return: nil ]
]

{ #category : 'Grail-Self-Send Overrides' }
importlib class >> ___defUnderDispatcher___: aSelector of: aClass [
	"The method aClass has of its own, under the session's self-send dispatcher
	for aSelector, or nil when there is no dispatcher or no such method."

	| methods |
	(aClass includesSelector: ('___grailOrig_' , aSelector asString) asSymbol environmentId: 1)
		ifFalse: [^ nil].
	methods := aClass transientMethodDictForEnv: 1.
	(methods == nil or: [(methods at: aSelector otherwise: nil) == nil]) ifTrue: [^ nil].
	methods := aClass persistentMethodDictForEnv: 1.
	^ methods == nil ifTrue: [nil] ifFalse: [methods at: aSelector otherwise: nil]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___depCollectorStack___ [
	"Session-local stack of { moduleName . namesImported } for the module
	bodies executing right now, innermost last.  Separate from the
	initializing-module stack because reload: records dependencies too and
	does not push that one."

	^ SessionTemps current
		at: #'GrailModuleDepCollectors'
		ifAbsentPut: [OrderedCollection new]

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___deployCheck___: aModuleName [
	"Pre-deploy audit (docs/Persistent_Modules_and_Classes.md §6.3):
	walk what committing module aModuleName would make persistent and
	report every SESSION-BOUND value in it (___deploySessionBound___:),
	each as a Python-style path from the module -- ``m.conn._sock (a
	socket) -> GsSocket (...)''.  These are the values a deploy commit
	would sweep into the repository, where they fault dead / NULL in a
	later session, or that make the commit fail outright.  Run it BEFORE
	committing a module you intend to deploy; an empty result means the
	module's new closure is commit-clean.

	The walk (___grailSessionBoundFrom___:written:limit:) follows objects
	not yet committed AND committed objects this transaction has written
	(System _writtenObjects), so a new socket stored in an already-committed
	dict is found too.  Returns a Python list of description strings.
	Never commits, never mutates."

	| mod written |
	mod := self @env1:lookupModule: aModuleName.
	mod isNil ifTrue: [
		^ list withAll: {
			('deploy_check: module ''' , aModuleName asString
				, ''' is not imported in this session') }].
	written := IdentitySet withAll: System _writtenObjects.
	^ list withAll: ((self
		___grailSessionBoundFrom___: mod
		written: written
		limit: 300000)
			addAll: (self ___grailWrittenClassContainersOf___: aModuleName written: written);
			yourself)

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___deployDescribe___: obj [
	"A one-line description of a flagged session-bound object."

	| cn |
	cn := obj class name asString.
	(cn = 'SrePattern') ifTrue: [
		^ 'SrePattern (no compileArgs -- cannot recompile in a later session)'].
	(obj isKindOf: GsFile) ifTrue: [^ 'GsFile (open OS file handle -- dead after commit/logout)'].
	(obj isKindOf: GsSocket) ifTrue: [^ cn , ' (open socket -- dead after commit/logout)'].
	(obj class instancesNonPersistent) ifTrue: [^ cn , ' (non-persistable -- commit will FAIL, error 2407)'].
	((obj isKindOf: GsProcess)) ifTrue: [^ 'GsProcess (session thread -- not persistable)'].
	((obj isKindOf: CPointer) or: [obj isKindOf: CByteArray]) ifTrue: [
		^ cn , ' (raw C address -- NULL after commit/logout)'].
	(cn = 'SreMatch') ifTrue: [^ 'SreMatch (match object -- has no recompile path)'].
	(cn = 'WeakReference') ifTrue: [^ 'WeakReference (faults in DEAD in a later session)'].
	^ cn , ' (session-bound)'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___deployedSourcePathOf___: aModuleName [
	"The source file the COMMITTED module aModuleName was built from -- its
	__spec__ origin, the canonical record its __file__ mirrors -- or nil when
	no committed instance exists (never deployed, or deployed only in this
	session's open transaction) or it records no location."

	| inst spec origin none |
	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [self ___deployedSourcePathOf___: aModuleName]].
	inst := self ___canonicalModules___ at: aModuleName asString otherwise: nil.
	(inst isNil or: [inst isCommitted not]) ifTrue: [^ nil].
	spec := [inst dynamicInstVarAt: #'__spec__'] on: Error do: [:e | e return: nil].
	spec isNil ifTrue: [^ nil].
	origin := [self @env1:___specAttr___: spec named: #'origin']
		on: AbstractException do: [:e | e return: nil].
	none := System myUserProfile symbolList objectNamed: #'None'.
	(origin isNil or: [origin == none]) ifTrue: [^ nil].
	^ origin asString

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___deploySessionBound___: obj [
	"True when the audit should flag obj: every session-bound kind
	(___grailSessionBoundKind___:), plus values that commit but are wrong in
	a later session -- an SrePattern that cannot recompile, an SreMatch, a
	WeakReference (faults in dead), a GsProcess that is not a continuation."

	| cn |
	(self ___grailSessionBoundKind___: obj) notNil ifTrue: [^ true].
	((obj isKindOf: GsProcess) and: [obj isContinuation not]) ifTrue: [^ true].
	cn := obj class name.
	cn == #SreMatch ifTrue: [^ true].
	cn == #WeakReference ifTrue: [^ true].
	cn == #SrePattern ifTrue: [^ (self ___grailRebuildsSessionState___: obj) not].
	^ false

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___directCallsEnabled___ [
	"Whether the GRAIL_DIRECT_CALLS flag is on: CallAst then compiles an attribute
	call whose receiver is not statically resolvable -- ``recv.foo(a, b)'' -- to
	the direct env-1 keyword send ``(recv) foo: a _: b'' instead of the
	load-then-call ``((recv) ___pyAttrLoad___: #foo) value: {a. b} value: nil''.
	Read from the env var once per session and cached in session-state slot 25
	(see below for why not SessionTemps).

	ON BY DEFAULT since #1408, read with GRAIL_IR_CODEGEN's rule
	(___irCodegenFlagFor___:): unset or empty is on, and only ``0'' / ``false''
	/ ``no'' / ``off'', in any case, turn it off.  So a flag-off arm has to say
	``GRAIL_DIRECT_CALLS=0'', and ``=1'' is a no-op that still reads as the
	flag-on arm.  ___directCallsForce___: seeds it for tests;
	___directCallsInvalidate___ resets the cache.

	The flag chooses how a call COMPILES and nothing else.  The runtime that
	makes a direct send mean the Python call -- the doesNotUnderstand:args:envId:
	hooks' recovery (object>>___directCallRecover___:args:), the synthesized
	setters' divert (object class>>___grailClassAttrSetterDiverts___), and the
	dispatchers a class-body store or a monkeypatch installs -- runs whatever
	the flag says.  It used to be gated on the session's value, so code
	compiled with the flag on (the deployed stdlib, after a default install)
	answered wrongly in a session started with it off: ``a.h(x)'' on a stored
	callable raised AttributeError, ``K.attr(x)'' stored x over the class
	attribute.  Now any mix of install-time and run-time values runs the same
	Python; tests/python/direct_calls_mixed.py pins it."

	"ONE PRIMITIVE READ on the cached path -- ``System __sessionStateAt: 25'' (a
	per-session slot, 16 ns measured; SessionTemps current at:otherwise: was 82)
	-- because CallAst asks it for every attribute call it compiles.  Slot 25
	is otherwise unused by Grail (only 19 is, for the IR trace); nil means not
	yet read."
	| on |
	on := System __sessionStateAt: 25.
	on == nil ifFalse: [^ on].
	on := self ___irCodegenFlagFor___: (System gemEnvironmentVariable: 'GRAIL_DIRECT_CALLS').
	System __sessionStateAt: 25 put: on.
	^ on

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___directCallsForce___: aBoolean [
	"Seed the cached GRAIL_DIRECT_CALLS flag directly, bypassing the env-var
	read, so an SUnit test can drive direct calls without touching the OS
	environment.  Paired with ___directCallsInvalidate___ (call it in tearDown)."

	System __sessionStateAt: 25 put: aBoolean.

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___directCallsInvalidate___ [
	"Forget the cached GRAIL_DIRECT_CALLS flag so the next
	___directCallsEnabled___ re-reads the environment."

	System __sessionStateAt: 25 put: nil.

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___directoryNames___: aPath [
	"The bare names of what is in the directory aPath, or nil when it cannot
	be listed.  aPath may hold surrogate escapes (___fsPath___:).

	NOT GsFile class >> contentsOfDirectory:onClient:, which prefixes the
	directory's own path to every name and then decodes the whole: for a
	directory whose name is not UTF-8 every entry raises (#3314)."

	| listing |
	listing := GsFile
		_contentsOfServerDirectory: (self ___fsPath___: aPath)
		expandPath: false
		utf8Results: true.
	(listing isKindOf: Array) ifFalse: [^ nil].
	^ self ___decodedNames___: listing

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___discardBodyRecordsOf___: aModuleName [
	"aModuleName's body failed: what it recorded (___beginBodyRecordsOf___:) is
	not to be written when it is popped (___endBodyRecordsOf___:).

	The pop is in the load's ensure:, and an ensure: runs when the stack
	UNWINDS -- after any handler further out has run, not before.  A caller
	that handles the failure by aborting (scripts/redeployModules.gs does,
	then asks for a clean transaction to count stored instances) therefore
	saw the failed run's records written into the committed registries after
	its abort.  The session was dirty again, so the count answered nothing,
	and a base change the install had always rebuilt stayed refused:
	email.message's, upgrading from c8cbc92."

	| pend entry |
	pend := SessionTemps current at: #'GrailPendingBodyRecords' otherwise: nil.
	pend isNil ifTrue: [^ self].
	entry := pend at: aModuleName asString otherwise: nil.
	entry isNil ifFalse: [entry at: 3 put: true]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___dropGlobalsNotRebound___: aModule name: aModuleName ast: moduleAst path: pathString rebound: rebound staleDefs: staleDefs [
	"After a deployed module's body has re-run over its committed instance (a
	rebuild in place, ___loadModuleFromPath___:name:), remove each global the
	previous build bound and this one did not, so the rebuilt module holds what
	a fresh build of its source would: what CPython's fresh import gives, and
	what CI's fresh extent gives.  Answers the names dropped.

	The rebuild calls it BEFORE the body too, with nothing rebound, so that the
	body runs without those globals, as a fresh build does (#3097); the call
	after it then takes out only what the body itself left.

	It used to keep them all, as importlib.reload() keeps the old names, and a
	committed module then differed from its source for good, in every later
	session (#2779): http.server kept eight names of Grail's earlier shim, a
	NameError a fresh build raises was hidden by the old global, and a class
	the source stopped defining stayed inhabited by the old instances its
	leftover globals held, so the install could not drop it.  reload() itself
	still keeps them, as CPython's does.

	A name is dropped only when this run did not bind it -- neither a statement
	of the new source (___bodyBoundNamesOf___:functions:) nor a store the body
	made (rebound, which module >> dynamicInstVarAt:put: filled) -- and the
	previous build did: the record of what it bound (___canonicalBodyNames___)
	names it.  Kept whatever else holds: the import system's dunders, Grail's
	own ``___'' names, a submodule bound on a package
	(___isLeftoverGlobalName___:value:in:), a name __persistent__ lists or
	__transient__ declares, and anything another module or a program stored
	into the module, which no build's record names.  With no record yet (a
	module built before records were kept) only Grail's own sources
	(___grailSharedSource___:) count every leftover as the previous build's:
	nothing but Grail builds those.  Even there a dunder stays (an
	``__all__'' the old source assigned goes only once a record names it).
	Anyone else's module keeps its leftovers this once and is recorded for the
	next rebuild.

	A dropped name that was a top-level def is also a METHOD of the module
	class, which answers the name whenever its slot is empty
	(module >> ___isOwnTopLevelDef___:): the build's sweep keeps those for
	unbound names (staleDefs, {side. selector. method. name}), and they go
	with the name.

	A top-level def of the NEW source does not protect its name's slot, for
	the same reason: the def is that method, and the body stores nothing for
	it.  So when the previous build bound the name another way -- ``from . import
	find_spec'' become ``def find_spec'' -- the slot still held the old value,
	which answered every read in place of the def, in every later session
	(#3047).  Such a slot goes like any other leftover, and the method stays.
	A def the body does store (a decorated one) is rebound, as an assignment
	is.

	The removals are the build's, not a program's edit: they go to the module
	and are not reported to Rowan (module class >> ___withPersistentGlobalStores___:).

	A global the drop takes out goes from BOTH of a module's homes: its dynamic
	instVars, and its own dictionary entries, which module >>
	___globalAt___:otherwise: reads when the first has nothing.  Until #3693 a
	star import bound each name in both, so in a database built before then
	``socket'' held ``AF_UNIX'' from ``from _socket import *'' twice over.  The
	drop took out the instVar, the entry answered every read after it, in every
	later session, and the body saw it too, which is how
	``IntEnum._convert_'' made it a member again (#3192).  A name with only an
	entry left -- its instVar removed some other way -- is dropped by the same
	rule, when the record names it.  An entry no record names stays: the import
	system writes that home too (a package's submodules, importlib's
	``_ModuleSpec''), and it is not this build's to remove."

	| prev staticBound defs persistent transient stored candidates entryOnly drop |
	prev := self ___canonicalBodyNames___ ifNotNil: [:reg | reg at: aModuleName asString otherwise: nil].
	(prev isNil and: [(self ___grailSharedSource___: pathString) not]) ifTrue: [^ #()].
	staticBound := self ___bodyBoundNamesOf___: moduleAst functions: #().
	defs := IdentitySet new.
	moduleAst body body do: [:stmt |
		(stmt isKindOf: FunctionDefAst) ifTrue: [defs add: stmt name asSymbol]].
	persistent := aModule dynamicInstVarAt: #'__persistent__'.
	persistent := (persistent isKindOf: Collection)
		ifTrue: [persistent asArray collect: [:e | e asString asSymbol]]
		ifFalse: [#()].
	transient := self ___transientNamesIn___: moduleAst.
	stored := aModule ___storedGlobalPairs___.
	candidates := IdentityKeyValueDictionary new.
	1 to: stored size by: 2 do: [:i | candidates at: (stored at: i) asSymbol put: (stored at: i + 1)].
	staleDefs do: [:each |
		(candidates includesKey: (each at: 4)) ifFalse: [candidates at: (each at: 4) put: nil]].
	"An entry the record names whose instVar is gone (#3192).  Never one no
	record names, which the import system may have written."
	entryOnly := IdentitySet new.
	prev isNil ifFalse: [
		aModule keysAndValuesDo: [:k :v | | n |
			n := k asSymbol.
			((prev includes: n) and: [(candidates includesKey: n) not]) ifTrue: [
				entryOnly add: n.
				candidates at: n put: v]]].
	drop := IdentitySet new.
	candidates keysAndValuesDo: [:n :v |
		((self ___isLeftoverGlobalName___: n value: v in: aModuleName)
			and: [((staticBound includes: n) not or: [defs includes: n])
			and: [(rebound includes: n) not
			and: [(persistent includes: n) not
			and: [(transient includes: n) not
			and: [prev isNil
				ifTrue: [(self ___isDunderName___: n) not]
				ifFalse: [prev includes: n]]]]]]) ifTrue: [drop add: n]].
	drop isEmpty ifTrue: [^ #()].
	"nil here means a stale def with no slot: a global holding None is stored
	as a NoneType marker, never as nil, which is the primitive's absent marker."
	module ___withPersistentGlobalStores___: [
		drop do: [:n |
			((candidates at: n) == nil or: [entryOnly includes: n])
				ifFalse: [aModule dynamicInstVarAt: n put: _remoteNil].
			aModule removeKey: n ifAbsent: []]].
	staleDefs do: [:each | | side pmd |
		(drop includes: (each at: 4)) ifTrue: [
			side := each at: 1.
			pmd := side persistentMethodDictForEnv: 1.
			(pmd ~~ nil and: [(pmd at: (each at: 2) otherwise: nil) == (each at: 3)])
				ifTrue: [side @env1:___removeSelector: (each at: 2) environmentId: 1]]].
	^ drop asArray

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___dropMergedMethods___: aClass [
	"Remove what ___mergeSecondaryBases___: and ___applyMroOverrideDispatch___:
	copied onto aClass, so it can be made again for bases that have changed: the
	methods, from both sides -- both file their copies under
	``Grail-MI-Inherited'', which nothing else uses -- and the attribute VALUES
	the merge copied into the class's holder, which it marks as copies
	(GrailClassAttrHolder >> ___noteInherited___:).  A value the class stored
	for itself is not marked, and stays.

	And the forwarders to a value a secondary base holds (___forwardCallsToValues___:
	in:).  One left on a class whose bases no longer have the value kept the new
	base's def out.  And the fixed-arity ones of a copy
	(___installMergedArityForwarders___:on:from:), which sent what is gone: those
	of a name that no def of aClass's own has."

	| holder |
	{ aClass. aClass class } do: [:side |
		(side methodDictForEnv: 1) ifNotNil: [:md |
			(md keys select: [:sel | | category |
				category := side categoryOfSelector: sel environmentId: 1.
				(category = #'Grail-MI-Inherited'
					or: [category = #'Grail-Attr Method Shadows' and: [ | name |
						name := (self ___pythonNameFamilyOf___: sel) first.
						(self @env1:___ownHolderValue___: name of: aClass) == nil
							and: [(self @env1:___ownBodyAttr___: name of: aClass) == nil]]])
					or: [category = #'Grail-Fixed Arity Forwarders' and: [
						((self ___pythonNameFamilyOf___: sel) anySatisfy: [:each |
							(side includesSelector: each environmentId: 1)
								and: [(side categoryOfSelector: each environmentId: 1) = #'Grail-Class Methods']]) not]]])
					do: [:sel | side @env1:___removeSelector: sel environmentId: 1]]].
	holder := [aClass perform: #'___dynInstVars___' env: 1] on: Error do: [:e | nil].
	(holder isKindOf: GrailClassAttrHolder) ifTrue: [holder ___removeInheritedCopies___]
]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___dropUnbuiltClasses___: aModuleName [
	"After a body run that completed: forget the built-class keys
	(``module.Name()'', ___builtSubclassOf:...) of aModuleName that this run did
	not claim.  A class the body no longer builds is not refused as a vanished
	class statement is (___grailRefuseVanishedClasses___:) -- a call's result
	can legitimately depend on more than the source -- but neither is a later
	build of the same name handed a class from long ago."

	| claimed prefix reg |
	claimed := (self ___builtThisLoad___: aModuleName) at: 1.
	prefix := aModuleName asString , '.'.
	reg := self ___canonicalClassRegistry___.
	reg keys asArray do: [:k | | ks tail |
		ks := k asString.
		((ks size > (prefix size + 2)) and: [(ks copyFrom: 1 to: prefix size) = prefix]) ifTrue: [
			tail := ks copyFrom: prefix size + 1 to: ks size.
			(((tail endsWith: '()') and: [(tail includes: $.) not])
				and: [(claimed includes: ks) not])
					ifTrue: [reg removeKey: k ifAbsent: []]]].
	(SessionTemps current at: #'GrailBuiltThisLoad' otherwise: nil)
		ifNotNil: [:map | map removeKey: aModuleName asString asSymbol ifAbsent: []]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___encode___: aStr as: anEncoding callingHandler: aHandlerName [
	"aStr encoded by str.encode's own anEncoding, calling the handler
	registered as aHandlerName at each error, or None for a codec it leaves
	to str.encode -- see _codecs _encode_calling_handler."

	^ self ___codecsModule___
		@env1:_encode_calling_handler: aStr
		_: anEncoding
		_: aHandlerName

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___endBodyRecordsOf___: aModuleName [
	"aModuleName's body has finished (___popInitializingModule___): write what it
	recorded (___beginBodyRecordsOf___:) over its committed records, registry by
	registry, and only where the two differ (___sameBodyRecord___:as:), so a run
	that recorded what the last one did writes nothing.  A record the run did
	not make again is dropped, as dropping it before the run did.

	A body that failed (___discardBodyRecordsOf___:) writes nothing: its
	committed records stay as the last completed run left them."

	| pend entry ns recs |
	pend := SessionTemps current at: #'GrailPendingBodyRecords' otherwise: nil.
	pend isNil ifTrue: [^ self].
	entry := pend removeKey: aModuleName asString ifAbsent: [nil].
	(entry isNil or: [entry at: 3]) ifTrue: [^ self].
	ns := entry at: 1.
	recs := entry at: 2.
	self ___bodyRecordKeys___ do: [:key |
		| reg old new |
		new := recs at: key otherwise: nil.
		reg := ns at: key otherwise: nil.
		old := reg isNil ifTrue: [nil] ifFalse: [reg at: aModuleName asString otherwise: nil].
		(self ___sameBodyRecord___: old as: new) ifFalse: [
			new isNil
				ifTrue: [reg removeKey: aModuleName asString ifAbsent: []]
				ifFalse: [
					reg isNil ifTrue: [
						reg := RcKeyValueDictionary new.
						ns at: key put: reg].
					reg at: aModuleName asString put: new]]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___endDepCollection___: aName [
	"Pop aName's collector and answer the names its body imported (nil when
	the top is not aName's, which only an unbalanced begin/end would cause)."

	| stack top |
	stack := self ___depCollectorStack___.
	stack isEmpty ifTrue: [^ nil].
	top := stack last.
	(top at: 1) = aName asString ifFalse: [^ nil].
	stack removeLast.
	^ top at: 2

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___ensureClassAttrHolder___: aClass [
	"Give aClass the ``___dynInstVars___'' accessor pair a class attribute is stored
	through, if it does not have one.  Answers aClass.

	``___pyAttrStore___'' puts a class attribute in a per-class holder reached
	by that pair, and ClassDefAst emits it for every class it compiles.  A class
	built WITHOUT going through ClassDefAst has no such pair, and the first
	store raises -- which is what made ``type('B', (), {'z': 5})'' die inside
	the constructor with ``'B' object has no attribute 'z'''.  The error
	escaping construction rather than the read is why a Python ``try/except''
	around the attribute could not catch it.

	Idempotent, and it looks for an INHERITED pair too: a subclass of a
	ClassDefAst-built class already reaches one through its metaclass chain, and
	compiling a second would give it a holder that shadows the parent's.

	``___compileMethod:category:'' is sent @env1: DELIBERATELY.  It is an env-1
	method on Behavior, so an env-0 send is a doesNotUnderstand -- and with the
	guard below that DNU is swallowed, leaving a class with no holder and the
	original raise still in place.  Which is exactly what happened when this was
	first written, and it looked like the fix simply not working.

	The compiles are guarded because this runs on kernel-adjacent classes whose
	metaclass may refuse a new method; a refusal leaves the class exactly as it
	was, which is the pre-existing behaviour."

	| src |
	(aClass @env0:class @env0:whichClassIncludesSelector: #'___dynInstVars___'
		environmentId: 1) @env0:notNil ifTrue: [^ aClass].
	src := '___dynInstVars___
	^ ___dynInstVars___'.
	[aClass @env0:class @env1:___compileMethod: src category: 'Grail-Class Attrs']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	src := '___dynInstVars___: ___1
	___dynInstVars___ := ___1.'.
	[aClass @env0:class @env1:___compileMethod: src category: 'Grail-Class Attrs']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	^ aClass

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___ensureStackErrorFlavour___ [
	"Ask the VM for the ERROR flavour of stack exhaustion, once per session.

	By default the VM signals AlmostOutOfStack, a NOTIFICATION under
	Admonition/Notification/Exception.  ``AlmostOutOfStackError enable'' (which is
	System _updateSignalErrorStatus: 10 toState: true) switches it to
	AlmostOutOfStackError, error 2519, an ordinary Error.  A Notification is the
	wrong shape for exhausting the stack: that is not advice, and Admonition's
	default action is to RESUME.

	EVERY conversion site moved to an ExceptionSet in the same change --
	___recursionGuard___ plus the six comparison/hash sites -- because enabling this
	makes ``on: AlmostOutOfStack'' stop matching, SILENTLY.  The frame-walk handlers
	went the other way: they were narrowed to ``on: Error'' precisely BECAUSE the
	notification was not an Error, so they now pass AlmostOutOfStackError explicitly
	or they would swallow it.  Neither half breaks a test loudly on its own;
	together they are the change.

	Called from BOTH ___canonicalGenerationCheck___ (the path an ordinary import
	takes) and loadModuleFromPath:name: (the path fixtures and both test harnesses
	take).  One alone was not enough, and the asymmetry was measured: with the enable
	only on the first, an import through loadModuleFromPath: left the flavour OFF,
	so every SUnit and CPython-suite session would have run the OTHER configuration
	from the one a real program gets.

	Guarded: a product without the selector, or a refusal, must not stop an import.
	Memoised in SessionTemps, so it costs one dictionary probe per import."

	| st verdict |
	st := SessionTemps @env0:current.
	"VERIFY, do not assume.  ``AlmostOutOfStackError enabled'' answers
	 ``System _signalErrorStatus: 10'' -- the live setting -- so whether this
	 worked is a question with an answer, and the previous version of this
	 method did not ask it.  It marked the memo done BEFORE attempting the
	 enable and swallowed any failure with no record, which gave three ways to
	 end up in the wrong configuration and no way to notice:
	   * a failed enable was memoised as success and never retried;
	   * nothing downstream could tell the flavour was off, though EVERY
	     conversion site depends on it (___recursionGuard___ and the six
	     comparison/hash sites);
	   * a silent no-op -- an enable that raises nothing and changes nothing --
	     was indistinguishable from success.
	 That third one is not hypothetical.  test.test_copy's
	 test_deepcopy_reflexive_dict compares two distinct self-referential dicts,
	 which recurses without bound by design (CPython answers RecursionError and
	 the test asserts it).  In the nightly it instead killed the session with
	 ``AlmostOutOfStack ... Red Zone'' -- NOTIFICATION 2502, which is the flavour
	 this method exists to replace, at a Smalltalk depth of 115778.  A 2502 is an
	 Admonition, and an Admonition's default action is to RESUME, so the yellow
	 zone is stepped over and the next stop is the fatal Red Zone.  Locally the
	 same path signals 2519 and converts cleanly, so the crash reports a
	 configuration this code believed it had set.

	 Memoise only a VERIFIED true, so a session where the enable did not take
	 hold retries at the next boundary instead of being permanently mislabelled.
	 The outcome is left in SessionTemps under ``GrailStackErrorFlavour'' --
	 true, false, or the failure's messageText -- because a caller that wants to
	 report the configuration (the CPython harness does) needs to read it rather
	 than re-derive it."
	(st @env0:at: #'GrailStackErrorFlavourSet' otherwise: nil) @env0:== true
		ifTrue: [^ self].
	[AlmostOutOfStackError enable] @env0:on: Error do: [:ex |
		st @env0:at: #'GrailStackErrorFlavour' put: ('enable raised: ',
			ex @env0:messageText @env0:printString).
		ex @env0:return: nil].
	"MEMOISE WHAT HAPPENED, NOT WHAT WAS ATTEMPTED.  The enable is deliberately
	guarded -- a product without the selector, or a refusal, must not stop an
	import -- and the memo used to be set BEFORE the attempt, so a session whose
	enable did not take effect ran every later import, test and recursion guard
	in the NOTIFICATION flavour and never tried again.  Nothing said so.  The
	first symptom is a gem dying on a Red Zone overflow that should have been a
	RecursionError, which is what the nightly CPython suite has been showing for
	test_copy (test_deepcopy_reflexive_dict).

	So ASK the VM instead of assuming.  Three answers, three treatments: enabled
	-> memoise; NOT enabled -> leave the memo unset so the next import retries;
	cannot tell (an older product with no ``enabled'') -> memoise, because
	retrying forever buys nothing when the answer is unknowable."
	verdict := [AlmostOutOfStackError enabled]
		@env0:on: Error do: [:ex | ex @env0:return: #'unknown'].
	verdict == false
		ifFalse: [st @env0:at: #'GrailStackErrorFlavourSet' put: true].
	"RECORD THE VERDICT, not just act on it, so a harness can REPORT the
	 configuration rather than re-derive it -- see ___stackErrorFlavour___ and
	 the GRAIL_STACK_FLAVOUR line the CPython suite prints per module.  A
	 recorded ``enable raised: ...'' is left alone: it says more about why than a
	 bare false does."
	(verdict == false and: [(st @env0:at: #'GrailStackErrorFlavour' otherwise: nil) notNil])
		ifFalse: [st @env0:at: #'GrailStackErrorFlavour' put: verdict].
	^ self

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___escapedModuleName___: aPythonName [
	"A class name GemStone accepts for a module whose name it would refuse:
	the prefix (___escapedModulePrefix___) and the name, with ``_'' doubled
	and every character that is not an ASCII letter or digit spelled
	``_x<hex>_'' -- the spelling the ast module gives a name source cannot
	hold (_grail_identifier).  Two names never meet in one spelling, and it
	starts with ``_'', so it is always legal: test_source_encoding imports a
	module named ``@test_<pid>_tmp''."

	| out |
	out := WriteStream on: String new.
	out nextPutAll: self ___escapedModulePrefix___.
	aPythonName asString do: [:each | | k |
		k := each codePoint.
		k = 95
			ifTrue: [out nextPutAll: '__']
			ifFalse: [
				((k between: 65 and: 90) or: [(k between: 97 and: 122) or: [k between: 48 and: 57]])
					ifTrue: [out nextPut: each]
					ifFalse: [out nextPutAll: '_x'; nextPutAll: (k printStringRadix: 16) asLowercase; nextPut: $_]]].
	^ out contents

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___escapedModulePrefix___ [
	"How the class name of a module whose name GemStone refuses begins
	(___escapedModuleName___:).  A module whose own name begins so is escaped
	as well (___asSmalltalkModuleName___:), so the two can never share a class."

	^ '__grail_'

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___exceptionLayoutBase___: bases [
	"The exception base whose instance layout the new class has to extend, or
	nil when the bases do not decide it.

	Only when EVERY class among the bases is a Python exception, and exactly
	ONE of them has the largest instance size (named instVars, i.e. fields such
	as a group's message and exceptions or OSError's errno).  Equal layouts --
	the common ``class DivisionByZero(DecimalException, ZeroDivisionError)''
	shape -- answer nil and leave the choice to chain depth, unchanged.  CPython
	refuses two bases with DIFFERENT extended layouts outright (instance
	lay-out conflict); a tie at the maximum is left to the depth rule rather
	than refused here."

	| be classes best bestSize tied |
	be := Python at: #BaseException otherwise: nil.
	be == nil ifTrue: [^ nil].
	classes := bases select: [:b | b isKindOf: Behavior].
	classes size < 2 ifTrue: [^ nil].
	(classes detect: [:b | (b == be or: [b inheritsFrom: be]) not] ifNone: [nil]) == nil
		ifFalse: [^ nil].
	best := nil.
	bestSize := -1.
	tied := false.
	classes do: [:b |
		| size |
		"The fields of these four take no named instVar here -- StopIteration's
		value, SystemExit's code, AttributeError's name and obj, NameError's name
		-- but they are layout in CPython, and only the superclass chain reaches
		the methods that keep them (#3846)."
		size := b instSize.
		({ StopIteration. SystemExit. AttributeError. NameError }
			anySatisfy: [:each | b == each or: [b inheritsFrom: each]]) ifTrue: [size := size + 1].
		size > bestSize
			ifTrue: [best := b. bestSize := size. tied := false]
			ifFalse: [size = bestSize ifTrue: [tied := true]]].
	tied ifTrue: [^ nil].
	^ best

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___exitCallbacksRegistered___ [
	"The names of the modules whose exit callbacks this session has: registered
	by the body, or in its place (___replayExitCallbacksOf___:)."

	^ SessionTemps current at: #'GrailExitCallbacksRegistered' ifAbsentPut: [Set new]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___exposedBuiltinFor___: aClass [
	"The class builtins exposes that aClass STANDS IN for -- AbstractPyInt for
	int, Unicode32 for str -- or nil when aClass is itself exposed, is written
	in Python, or names no builtin type.  Cached per session: the answer is
	fixed for the life of one."

	| cache hit n b |
	cache := SessionTemps current at: #'GrailExposedBuiltinFor' otherwise: nil.
	cache isNil ifTrue: [
		cache := IdentityKeyValueDictionary new.
		SessionTemps current at: #'GrailExposedBuiltinFor' put: cache].
	hit := cache at: aClass otherwise: #'___miss___'.
	hit == #'___miss___' ifFalse: [^ hit].
	b := nil.
	((aClass isKindOf: Behavior)
		and: [(aClass includesSelector: #'___pyDefinedClass___' environmentId: 1) not])
		ifTrue: [
			n := [aClass @env1:___pythonBuiltinTypeName___]
				on: AbstractException do: [:ex | ex return: nil].
			n isNil ifFalse: [
				b := [((Python at: #builtins) ___instance___)
						@env1:___pyAttrLoad___: n asString asSymbol]
					on: AbstractException do: [:ex | ex return: nil].
				((b isKindOf: Behavior) and: [b ~~ aClass]) ifFalse: [b := nil]]].
	cache at: aClass put: b.
	^ b

]

{ #category : 'Grail-Class Creation' }
importlib class >> ___finalClassNames___ [
	"The Smalltalk classes that stand for CPython types without
	Py_TPFLAGS_BASETYPE, which none can be a base of -- NoneType, range
	(Interval), a generator, a code object and the rest.  bool and
	typing.Union refuse on their own, as the storage base."

	^ #( #NoneType #NotImplementedType #ellipsis #Interval #slice #memoryview
		#mappingproxy #PythonGenerator #PythonCoroutine #PythonAsyncGenerator
		#PyCode #PyCell #PyFrame #PyTraceback )

]

{ #category : 'Grail-Class Creation' }
importlib class >> ___finalTypesModuleNames___ [
	"The canonical registry's keys for the CPython types without
	Py_TPFLAGS_BASETYPE that Grail writes in Python, as stand-ins over its own
	callables (src/python/stdlib/_types.py)."

	^ #( '_types.FunctionType' '_types.MethodType' '_types.BuiltinFunctionType'
		'_types.MethodDescriptorType' '_types.WrapperDescriptorType'
		'_types.MethodWrapperType' '_types.ClassMethodDescriptorType'
		'_types.getset_descriptor' '_types.member_descriptor' )

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___finishBuiltClasses___: aModuleName [
	"The end of a body run, whether it completed or raised: the classes it rebuilt,
	by a claim or by a class statement that raised, are built, so they stop being marked rebuilding (which let the build
	compile onto a committed class, object >> ___grailClassIsRebuilding___) and
	under construction (the mark a nested class statement opens and nothing at
	function scope closes, object >> ___grailBeginClassBuild___)."

	| entry rebuilding |
	entry := (SessionTemps current at: #'GrailBuiltThisLoad' otherwise: nil)
		ifNotNil: [:map | map at: aModuleName asString asSymbol otherwise: nil].
	entry isNil ifTrue: [^ self].
	rebuilding := SessionTemps current at: #'GrailRebuildingClasses' otherwise: nil.
	(entry at: 2) do: [:cls |
		rebuilding isNil ifFalse: [rebuilding remove: cls ifAbsent: []].
		cls @env1:___grailEndClassBuild___].
	(entry at: 2) removeAll: (entry at: 2) copy

]

{ #category : 'Grail-Persistent State' }
importlib class >> ___flushPersistentState___ [
	"Write every loaded module's ``__persistent__''-listed globals into the
	committed store.  Called by gemstone.system.commit() just before the
	GemStone commit -- the developer's OWN commit boundary is the
	write-through point for persistent-name REBINDS (in-place mutations of
	persistent objects need no flush).  Direct Smalltalk ``System commit''
	bypasses this; the Python-visible commit is the supported API."

	"Each module's state goes to the store of the namespace it was loaded into
	-- an app's own, or the shared base's (docs/App_Namespaces_Design.md §3.1)."
	(self @env1:modules) keysAndValuesDo: [:modKey :mod |
		| names inner |
		names := [mod dynamicInstVarAt: #'__persistent__']
			on: Error do: [:ex | ex return: nil].
		(names ~~ nil and: [names isKindOf: Collection]) ifTrue: [
			self ___grailInNamespaceOf___: modKey do: [
				| store |
				store := self ___persistentModuleState___.
				inner := store at: modKey asString otherwise: nil.
				inner isNil ifTrue: [
					inner := KeyValueDictionary new.
					store at: modKey asString put: inner].
				names do: [:each |
					| current |
					current := mod dynamicInstVarAt: each asString asSymbol.
					current == nil ifFalse: [
						inner at: each asString put: current]]]]].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___foreignBaseProvides___: aName forClass: aClass mergingFrom: aSource [
	"Does the C type aClass is built on have aName, from a place the MRO puts
	ahead of aSource?  Then aSource's is not merged.

	Asked of each class the type inherits: reading the type follows its first
	base only.  One that only has object's has none of its own, and aSource
	comes before object.  __new__ is always the type's: nothing else can make
	its instances.  A C type's repr, str and hash are asked for by slot
	(CPythonShim >> foreignType:hasOwn:), for reading them answers object's.
	And a built-in's __init__ is not asked for: Grail's str has one, where
	CPython's has object's."

	| mro sourceIdx types objects |
	(aClass inheritsFrom: ShimForeignSubclass) ifFalse: [^ false].
	mro := [self ___mroOf___: aClass] on: Error do: [:e | e return: #()].
	sourceIdx := mro indexOf: aSource.
	(sourceIdx > 0 and: [(mro indexOf: ShimForeignSubclass) > sourceIdx]) ifTrue: [^ false].
	aName == #'__new__' ifTrue: [^ true].
	types := ShimForeignSubclass ___foreignMroOf: aClass.
	"With no C type to ask, ShimForeignSubclass's own operators stand for it --
	but not its __init__, which is the type's only when the type has one
	(ShimForeignSubclass>>___init__:kw:)."
	types isEmpty ifTrue: [
		^ aName ~~ #'__init__' and: [ShimForeignSubclass includesSelector: aName environmentId: 1]].
	objects := [Object @env1:___pyAttrLoad___: aName]
		on: AbstractException do: [:ex | ex return: nil].
	^ types anySatisfy: [:each |
		(each ~~ Object and: [aName ~~ #'__init__' or: [each isKindOf: ShimForeignObject]]) and: [
			((each isKindOf: ShimForeignObject)
				and: [CPythonShim current foreignType: each cPtr hasOwn: aName])
			or: [
				[(objects @env1:__eq__: (each @env1:___pyAttrLoad___: aName)) ~~ true]
					on: AbstractException do: [:ex | ex return: false]]]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___foreignTypeAmong___: someBases [
	"The C type the first of someBases to have one is, or is built on."

	someBases do: [:each |
		(each isKindOf: ShimForeignObject) ifTrue: [^ each].
		((each isKindOf: Behavior) and: [each inheritsFrom: ShimForeignSubclass])
			ifTrue: [^ ShimForeignSubclass ___foreignBaseOf: each]].
	^ nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___forgetBasesOf___: aClass [
	"aClass is kept by a rebuild, whose class statement (or call of type()) is
	about to say what its bases are.  Only a class with SEVERAL bases records
	them, so nothing would take out what the previous build recorded: edited
	from ``class C(A, B)'' to ``class C(A)'', C still answered B in __bases__
	and __mro__, and ``except B:'' still caught it."

	self ___miRegistry___ removeKey: aClass ifAbsent: [nil].
	(Python at: #BaseException otherwise: nil) ifNotNil: [:be |
		be ___forgetMiSecondaryBasesOf___: aClass]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetBodyClassAttrsOf___: aModuleName [
	"Drop aModuleName's committed record of its body's class-attribute stores
	-- see ___recordBodyClassAttr___:name:value:.  A body that runs again
	supersedes it through ___beginBodyRecordsOf___: instead.  PEEKS the
	registry."

	| reg |
	reg := self ___grailNamespace___ at: #'GrailCanonicalBodyClassAttrs' otherwise: nil.
	reg isNil ifTrue: [^ self].
	(reg includesKey: aModuleName asString) ifTrue: [reg removeKey: aModuleName asString]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetBodyDeletedDefsOf___: aModuleName [
	"Drop aModuleName's committed record of the defs its body deleted -- see
	___recordBodyDeletedDef___:of:.  For an un-deploy
	(___forgetCanonicalModule___:); a body that runs again supersedes it
	through ___beginBodyRecordsOf___: instead.  PEEKS the registry."

	| reg |
	reg := self ___grailNamespace___ at: #'GrailCanonicalBodyDeletedDefs' otherwise: nil.
	reg isNil ifTrue: [^ self].
	(reg includesKey: aModuleName asString) ifTrue: [reg removeKey: aModuleName asString]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetCanonicalModule___: aModuleName [
	"Purge EVERY canonical-registry trace of aModuleName, so the next import of
	it is a genuine COLD import that re-executes the module body.  The shared
	implementation behind PythonTestCase >> ___forgetCanonicalModule___: and the
	SELF-HEAL blocks in the tests/scripts topaz scripts.

	Removing the module instance and its source hash is NOT enough, and what is
	left behind fails silently.  ``GrailCanonicalClasses'' is keyed
	``<module>.<class>'', so a CLASS entry outlives the MODULE entry that
	produced it -- and a later cold import then reuses that committed class (the
	identity reuse of doc §5 D2) while every module-level probe still reports a
	clean cold import.  A test asserting that two sessions built DIFFERENT
	classes ends up comparing one committed class against itself.  It is also
	self-perpetuating whenever the caller snapshots the registries afterwards:
	the snapshot records the residue as pre-existing, so
	___canonicalRegistryRestore___: is obliged to preserve it, and one dirty run
	poisons every run after it.

	Does NOT commit -- a test must not -- so this heals the CURRENT session.
	Curing the stone itself means running this and committing."

	"``name'' would shadow a Class instance variable here -- this is a CLASS-side
	method, so self is a Class and the compiler refuses the temp (error 1030)."
	| modName prefix reg victims |
	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [self ___forgetCanonicalModule___: aModuleName]].
	modName := aModuleName asString.
	prefix := modName , '.'.
	"Instance + source hash: together these are the warm-vs-cold decision."
	self ___canonicalModules___ removeKey: modName ifAbsent: [].
	self ___canonicalModuleHashes___ removeKey: modName ifAbsent: [].
	"...and the record a method of its classes is served its instance from
	without an import (___adoptRecordedInstanceOf___:)."
	self ___forgetRecordedInstancesNamed___: modName.
	"Per-module records, keyed by the module name."
	self ___canonicalModuleDeps___ ifNotNil: [:deps | deps removeKey: modName ifAbsent: []].
	self ___canonicalBodyNames___ ifNotNil: [:names | names removeKey: modName ifAbsent: []].
	self ___forgetCanonicalRedirectOf___: modName.
	self ___sourceRegistry___ ifNotNil: [:sources | sources forget: modName].
	self ___forgetBodyDeletedDefsOf___: modName.
	self ___forgetFunctionSlotsOf___: modName.
	self ___forgetFunctionHandlesOf___: modName.
	(self ___grailNamespace___ at: #'GrailCanonicalExitCallbacks' otherwise: nil)
		ifNotNil: [:callbacks | callbacks removeKey: modName ifAbsent: []].
	self ___canonicalMetaclasses___ removeKey: modName ifAbsent: [].
	self ___canonicalClassStructure___ removeKey: modName ifAbsent: [].
	"Class registry is keyed ``<module>.<class>''.  Collect the classes as we go:
	they are ALSO members of the canonical-class set, and that membership is what
	routes class-attribute stores into the session overlay."
	reg := self ___canonicalClassRegistry___.
	victims := IdentitySet new.
	reg keys asArray do: [:k | | ks |
		ks := k asString.
		((ks size > prefix size)
			and: [(ks copyFrom: 1 to: prefix size) = prefix]) ifTrue: [
				(reg at: k otherwise: nil) ifNotNil: [:v | victims add: v].
				reg removeKey: k ifAbsent: []]].
	(UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil) ifNotNil: [:bag |
		victims do: [:cls |
			[bag removeAll: (Array with: cls)] on: Error do: [:e | e return: nil]]].
	"...and from the classes whose transient class attributes each session
	seeds, or the set would pin them (object class >>
	___grailRecordTransientClassAttrs___:)."
	(self ___grailNamespace___ at: #'GrailTransientClassAttrClasses' otherwise: nil) ifNotNil: [:set |
		victims do: [:cls | set remove: cls ifAbsent: []]].
	"This session's hash-state verdict -- the other half of the doc §5 D6 guard."
	self _stateMap removeKey: modName asSymbol ifAbsent: [].
	"And the generated module class, from the dictionary of the namespace it
	was filed in (an app's own, or PythonModules)."
	(self ___grailModuleClassesIn___: self ___grailNamespace___ create: false) ifNotNil: [:d |
		d removeKey: (self
			___moduleClassKeyFor___: modName
			spelled: (self ___asSmalltalkModuleName___: modName)
			in: d) ifAbsent: []]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetCanonicalRedirectOf___: moduleName [
	"Drop moduleName's redirect, if it has one.  Asked before removing, so a
	module without one -- every module but a few -- writes nothing."

	self ___canonicalModuleRedirects___ ifNotNil: [:reg |
		(reg includesKey: moduleName asString)
			ifTrue: [reg removeKey: moduleName asString]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetDirectMetaclassesOf___: aModuleName [
	"Drop aModuleName's committed direct-metaclass records -- see
	___recordDirectMetaclass___:meta:.  A body that runs again supersedes them
	through ___beginBodyRecordsOf___: instead.  PEEKS the registry: a module
	that recorded none leaves nothing to write."

	| reg |
	reg := self ___grailNamespace___ at: #'GrailCanonicalDirectMetaclasses' otherwise: nil.
	reg isNil ifTrue: [^ self].
	(reg includesKey: aModuleName asString) ifTrue: [reg removeKey: aModuleName asString]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetFunctionHandlesOf___: aModuleName [
	"Drop aModuleName's committed record of the handles its functions answer
	(___recordFunctionHandlesOf___:name:).  For an un-deploy
	(___forgetCanonicalModule___:); a body that runs again supersedes it
	through ___beginBodyRecordsOf___: instead.  PEEKS the registry."

	| reg |
	reg := self ___grailNamespace___ at: #'GrailCanonicalFunctionHandles' otherwise: nil.
	reg isNil ifTrue: [^ self].
	(reg includesKey: aModuleName asString) ifTrue: [reg removeKey: aModuleName asString]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetFunctionMetaOf___: aModuleName [
	"Drop aModuleName's committed signature and annotation record (module >>
	___recordFunctionMeta___:name:value:).  A body that runs again supersedes
	it through ___beginBodyRecordsOf___: instead, which drops a function the
	new source no longer defines without rewriting the rest.  PEEKS the
	registry."

	| reg |
	reg := self ___grailNamespace___ at: #'GrailCanonicalFunctionMeta' otherwise: nil.
	reg isNil ifTrue: [^ self].
	(reg includesKey: aModuleName asString) ifTrue: [reg removeKey: aModuleName asString]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetFunctionSlotsOf___: aModuleName [
	"Drop aModuleName's committed record of its functions' def-time names
	(___recordFunctionSlotsOf___:name:).  For an un-deploy
	(___forgetCanonicalModule___:); a body that runs again supersedes it
	through ___beginBodyRecordsOf___: instead.  PEEKS the registry."

	| reg |
	reg := self ___grailNamespace___ at: #'GrailCanonicalFunctionSlots' otherwise: nil.
	reg isNil ifTrue: [^ self].
	(reg includesKey: aModuleName asString) ifTrue: [reg removeKey: aModuleName asString]

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___forgetHandlesInheritedBy___: aClass [
	"aClass has new bases.  ``C.__repr__'' of a method C has from a built-in type
	is that type's handle, kept under C (UnboundMethod class >>
	definingClass:selector:), and the type may not be where C, aClass or a class
	below it, has the method from now.  A handle on C's own is C's still."

	(SessionTemps current at: #'GrailUnboundMethodCache' otherwise: nil) ifNotNil: [:handles |
		handles keysAndValuesDo: [:each :byName | | others |
			others := byName keys select: [:name | (byName at: name) definingClass ~~ each].
			(others isEmpty not and: [(self ___mroOf___: each) includesIdentical: aClass])
				ifTrue: [others do: [:name | byName removeKey: name]]]]
]

{ #category : 'Grail-Module Registry' }
importlib class >> ___forgetHashStateFor___: aName [
	"Drop this session's per-module hash verdict for aName and every
	submodule aName.*  -- the companion of removeModule:, which sweeps the
	same subtree out of sys.modules.

	The verdict is what the deployed-module guard reads as ``this session
	already loaded it'' (loadModuleFromPath:), so an entry left behind for a
	module that is no longer in sys.modules turns the NEXT import of it into
	the D6 ImportError -- ``removed from sys.modules in this session, use
	reload()'' -- for a deletion the developer never made.  The subtree
	matters because a package unloaded for its own sake takes deployed
	children down with it.

	Returns the number of verdicts forgotten."

	| map prefix toRemove |
	map := self _stateMap.
	prefix := aName , '.'.
	toRemove := OrderedCollection new.
	map keysDo: [:k |
		| kStr |
		kStr := k asString.
		((kStr = aName) or: [kStr beginsWith: prefix]) ifTrue: [toRemove add: k]].
	toRemove do: [:k | map removeKey: k ifAbsent: []].
	^ toRemove size

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___forgetRecordedInstancesNamed___: aModuleName [
	"Drop the current namespace's record of the committed instance of module
	aModuleName (___recordModuleInstance___:named:), for an un-deploy
	(___forgetCanonicalModule___:).  Afterwards a method of one of its committed
	classes, reached from a session without the module, finds no instance and
	raises NameError for the module's own globals rather than running its body.
	Scans by name, as the record is keyed by class.  PEEKS the registry."

	| reg wanted victims |
	reg := self ___grailNamespace___ at: #'GrailCanonicalInstancesByClass' otherwise: nil.
	reg isNil ifTrue: [^ self].
	wanted := aModuleName asString.
	victims := OrderedCollection new.
	reg keysAndValuesDo: [:cls :entry | (entry at: 1) = wanted ifTrue: [victims add: cls]].
	victims do: [:cls | reg removeKey: cls ifAbsent: []]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___forgetSubclass___: aClass [
	"Take aClass out of every base's __subclasses__ -- for a class
	statement that failed after Grail had already made the class (object >>
	___grailDispatchMetaclass___).  The origin trail keeps its pair; the purge
	it drives removes by identity and finds nothing to remove."

	self ___subclassRegistry___ valuesDo: [:bucket |
		bucket removeAllSuchThat: [:c | c == aClass]].
	"...and out of the MI registry, which functools >>
	___pyDirectSubclassesOf___: also reads: a class with several bases reaches
	its secondary ones' __subclasses__ only through its record there."
	self ___miRegistry___ removeKey: aClass ifAbsent: [nil]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___forgetSubclassesFromModule___: aName [
	"Drop every subclass registration made by aName's PREVIOUS body execution.
	Called from ___pushInitializingModule___:, i.e. just before the body runs
	again.

	Without this the registry accumulates, and it does so INVISIBLY, because
	Grail re-imports a module by re-executing its body against CANONICALLY
	REUSED classes: ``class Base'' comes back as the same object across loads,
	while a class defined inside a function has no canonical name and is minted
	fresh every time.  So the reused base kept collecting new copies of the
	same local class -- five loads of one fixture answered
	``[K1, K2, Local, Local, Local, Local, Local]''.  CPython does not have this
	problem because tp_subclasses holds WEAK references and the superseded
	classes simply die; GemStone here has no weak collection to borrow, so the
	stale entries have to be dropped deliberately.

	Purging is safe only because the re-run re-registers everything it defines,
	the reused classes included -- ___canonicalSubclassOf: registers on the
	REUSE branch as well as the mint branch, which is exactly why it has to."

	| trail |
	trail := self ___subclassOriginRegistry___ removeKey: aName ifAbsent: [nil].
	trail isNil ifTrue: [^ self].
	trail do: [:pair |
		| bucket |
		bucket := self ___subclassRegistry___ at: (pair at: 1) otherwise: nil.
		bucket isNil ifFalse: [
			bucket removeAllSuchThat: [:c | c == (pair at: 2)]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___forwardCallsToValues___: names in: aClass [
	"A secondary base of aClass holds a value for each of names, where the
	primary chain has a method the value hides.  Have ``self.m()'', a plain send
	that would find the method, call the value, as it does when aClass's own body
	binds one: a forwarder leads to a function, and a dispatcher to a
	descriptor."

	names isEmpty ifTrue: [^ self].
	aClass @env1:___grailInstallAttrMethodShadows___: names asArray.
	names do: [:each | | value |
		value := self @env1:___mroStoredAttr___: each of: aClass from: aClass.
		((object ___grailIsBindingDescriptor___: value)
			and: [object ___grailClassBodyStoreShadows___: value name: each])
				ifTrue: [aClass @env1:___installDispatchersForStoreOf___: each]]

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___frameLimitCountOnlyKinds___ [
	"The kinds of method the frame-size guard only COUNTS over the limit, and
	never raises or warns for (___frameLimitExceeded___:kind:label:): a
	module-body statement and code compiled by exec/eval."

	^ #( 'moduleBody' 'doit' )

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___frameLimitExceeded___: anOver kind: aKind label: aLabel [
	"A method Grail built has a frame no traceback can place
	(___checkFrameLimitOf___:kind:label:).  anOver is { the GsNMethod over the
	limit -- the method or one of its blocks.  its words.  its last step's ip.
	whether it is a block }.  Count it; then raise in strict mode, or warn once
	per label without it.

	Two kinds are only COUNTED (___frameLimitCountOnlyKinds___), in rows of
	their own (___irStats___ #frameLimitCountOnly and #frameLimitCountOnlyLog;
	census rows ``fl:moduleBody'' and ``fl:doit'' as for every kind), and
	neither raise nor warn:

	  * a MODULE-BODY STATEMENT (``moduleBody'': an IR statement helper, the IR
	    or text ``initialize'', a text seam helper).  The one real crossing
	    found is a data display, _ssl_data's ERR_CODES (about 1,800 entries,
	    one accumulator block of 18k words on IR), and raising would make a
	    strict cold ``import ssl'' fail.  Its frame is ``<module>'' and its
	    only sends are the display's stores;
	  * code compiled by EXEC or EVAL (``doit'', the method and its blocks).
	    It is generated at run time, at whatever size its caller chose: Grail's
	    own fixtures exec a 5,000-field f-string, a display of thousands of
	    elements and a def of 600 parameters to show such code works.  A def
	    inside exec'd code is a block of the doit, so it is counted only too,
	    where the same def in a file keeps D9.

	Splitting large displays into bounded blocks is the follow-up that
	removes the module-body exemption.  Defs, class methods and class
	statement helpers keep D9."

	| temps log msg warned countOnly |
	temps := SessionTemps current.
	countOnly := self ___frameLimitCountOnlyKinds___ includes: aKind asString.
	msg := ((anOver at: 4) ifTrue: ['a block in '] ifFalse: ['']) , aLabel
		, ' is too large for GemStone''s debug info: its last step is at ip '
		, (anOver at: 3) printString , ' (' , (anOver at: 2) printString
		, ' words), and a frame past ip ' , (self ___frameLimitIp___ - 1) printString
		, ' has no line, so a traceback through it would lose that frame'.
	countOnly
		ifTrue: [
			temps at: #'___grailIRFrameLimitCountOnlyCount___'
				put: (temps at: #'___grailIRFrameLimitCountOnlyCount___' otherwise: 0) + 1.
			log := temps at: #'___grailIRFrameLimitCountOnlyLog___' otherwise: nil.
			log isNil ifTrue: [
				log := OrderedCollection new.
				temps at: #'___grailIRFrameLimitCountOnlyLog___' put: log]]
		ifFalse: [
			temps at: #'___grailIRFrameLimitCount___'
				put: (temps at: #'___grailIRFrameLimitCount___' otherwise: 0) + 1.
			log := temps at: #'___grailIRFrameLimitLog___' otherwise: nil.
			log isNil ifTrue: [
				log := OrderedCollection new.
				temps at: #'___grailIRFrameLimitLog___' put: log]].
	log size < 500 ifTrue: [log add: msg].
	self ___irCensusOn___ ifTrue: [
		self ___irCensusNote___: ('fl:' , aKind asString) asSymbol
			module: self ___irCensusModuleName___ def: aLabel count: 1].
	countOnly ifTrue: [^ self].
	self ___irStrict___ ifTrue: [
		^ SystemError @env1:___signal___:
			'Grail IR strict mode (GRAIL_IR_STRICT): ' , msg
				, '. Split it into smaller functions; without strict mode it compiles, with a RuntimeWarning, and only that frame is lost.'].
	warned := temps at: #'___grailIRFrameLimitWarned___' otherwise: nil.
	warned isNil ifTrue: [
		warned := Set new.
		temps at: #'___grailIRFrameLimitWarned___' put: warned].
	(warned includes: aLabel) ifTrue: [^ self].
	warned add: aLabel.
	"Not warned here when a module is being built: the warning is queued and
	given when the build ends (___frameLimitFlushWarnings___)."
	(temps at: #'___grailIRFrameLimitPending___' otherwise: nil)
		ifNil: [temps at: #'___grailIRFrameLimitPending___' put: (OrderedCollection with: msg)]
		ifNotNil: [:pending | pending add: msg].
	(temps at: #'___grailIRFrameLimitBuildDepth___' otherwise: 0) > 0
		ifFalse: [self ___frameLimitFlushWarnings___].
	^ self

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___frameLimitFlushWarnings___ [
	"Give the frame-size guard's queued RuntimeWarnings
	(___frameLimitExceeded___:kind:label:), in the order they were found.

	A warning is never given while a module is being BUILT
	(___buildModuleClass:name: counts the builds in progress): Python's
	warnings.warn runs Python code, and showing a warning imports linecache
	(and what it imports) on first use.  A module compiled in the middle of
	another's build leaves the outer build's compile state wrong: measured, a
	top-level def of 600 parameters, over the limit on the IR arm, then failed
	its module with ``undefined symbol many'' and two fallbacks, where the same
	build with the warning suppressed, or with linecache already imported,
	succeeded.  So the warning is queued and given here, when the build has
	ended and before the module body runs -- where an import is an ordinary
	one.  Outside a build (a class built at run time, a rebuild) it is given at
	once."

	| temps pending |
	temps := SessionTemps current.
	pending := temps at: #'___grailIRFrameLimitPending___' otherwise: nil.
	(pending isNil or: [pending isEmpty]) ifTrue: [^ self].
	temps removeKey: #'___grailIRFrameLimitPending___' ifAbsent: [].
	pending do: [:msg |
		[((Python at: #warnings) ___instance___)
			@env1:warn: 'Grail: ' , msg , '.'
			_: (Python at: #'RuntimeWarning')]
				on: Error do: [:e | e return: nil]].
	^ self

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___frameLimitIp___ [
	"The first ip at which a traceback cannot place a frame: the kernel's
	_previousStepPointForIp: answers up to 65,535 and raises error 2258 from
	here on (P4.6a swept both sides, in methods of 9k to 19k words)."

	^ 65536

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___frameLimitLabelForClass___: aClass method: aMethod [
	"How the frame-size guard names a class method compiled from TEXT at
	class-build time (Behavior >> ___compileMethod:category:scope:): ``def
	'C.m' (<file>, line <n>)''.  The Python name is the selector's
	(BaseException class >> ___pythonFrameNameFor___:), the file is that of the
	module whose body is building the class (else its ``__module__''), and the
	line is that of the first ``___curPos___'' stamp, the body's first
	statement, which is the first line a text method records.  Each part
	falls back rather than failing: this runs only to word an error."

	| pyName cls mod path line src p where |
	cls := [aClass isMeta ifTrue: [aClass thisClass] ifFalse: [aClass]]
		on: Error do: [:ex | ex return: aClass].
	pyName := ([BaseException ___pythonFrameNameFor___: aMethod selector]
		on: Error do: [:ex | ex return: nil]) ifNil: [aMethod selector].
	pyName := ([cls name asString] on: Error do: [:ex | ex return: '?']) , '.' , pyName asString.
	"At class-build time the module whose body is running is the one building
	the class, and the class may not have a ``__module__'' of its own yet: read
	then, it answers a base class's (measured: a unittest.TestCase subclass
	named ``unittest'').  Outside a body, the class's own answer."
	mod := self ___initializingModuleName___.
	mod isNil ifTrue: [
		mod := [(cls @env1:___pyAttrLoad___: #'__module__') asString]
			on: Error, BaseException do: [:ex | ex return: nil]].
	path := mod isNil ifTrue: [nil] ifFalse: [
		[self ___irPathOfModule___: ((self @env1:modules) at: mod asSymbol otherwise: nil) named: mod]
			on: Error, BaseException do: [:ex | ex return: nil]].
	src := [aMethod sourceString] on: Error do: [:ex | ex return: nil].
	src isNil ifFalse: [
		p := src indexOfSubCollection: '___curPos___ := #('.
		p > 0 ifTrue: [
			line := [(((src copyFrom: p + 18 to: (p + 30 min: src size)) subStrings: ' ') at: 1) asNumber]
				on: Error do: [:ex | ex return: nil]]].
	where := path ifNil: [mod isNil ifTrue: ['<unknown file>'] ifFalse: ['module ' , mod]].
	(line isKindOf: Integer) ifTrue: [where := where asString , ', line ' , line printString].
	^ 'def ''' , pyName , ''' (' , where asString , ')'

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___frameLimitLastIpOf___: aMethod [
	"The ip of aMethod's last step point: the largest ip a frame of it can be
	paused at, and so the one that decides whether a traceback can place every
	frame of it (P4.6a: equal to the largest entry of _ipSteps, and it does
	not raise).  0 for a method with no step points."

	| n |
	n := aMethod _numSourceOffsets.
	n < 1 ifTrue: [^ 0].
	^ [(aMethod _meth_ip_ForStepPoint: n) at: 2] on: Error do: [:ex | ex return: 0]

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___frameLimitOverOf___: aMethod [
	"nil when a traceback can place every frame of aMethod and of each of its
	block methods; else { the first GsNMethod that it cannot.  its words.  its
	last step's ip.  whether it is a block }.

	A block method is a GsNMethod of its own (blockLiterals, as ModuleBodySeam
	class >> budgetWithBlocksOf: walks them) with its own ips: P4.6a measured a
	``try'' body of 15,539 words lose its frame inside a 19-word home method.
	Only a method of ___frameLimitPrefilterWords___ words or more has its last
	ip read."

	| todo seen words limit |
	words := self ___frameLimitPrefilterWords___.
	limit := self ___frameLimitIp___.
	todo := OrderedCollection with: aMethod.
	seen := IdentitySet new.
	[todo isEmpty] whileFalse: [
		| m |
		m := todo removeFirst.
		(seen includes: m) ifFalse: [
			seen add: m.
			m basicSize >= words ifTrue: [
				| ip |
				ip := self ___frameLimitLastIpOf___: m.
				ip >= limit ifTrue: [^ { m. m basicSize. ip. m ~~ aMethod }]].
			m blockLiterals do: [:blk | todo add: blk method]]].
	^ nil

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___frameLimitPrefilterWords___ [
	"The size below which a method cannot reach ___frameLimitIp___, so its
	last ip need not be read.  An ip is a byte offset into the method object,
	which is 4 named slots and basicSize indexed ones: a method of 8,000 words
	is at most 64,032 bytes.  Measured (P4.6a, P4.6d): the last ip runs at
	about 73% of the method's bytes, and no method under 11k words reached
	the limit."

	^ 8000

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___fsPath___: aPath [
	"aPath as a GsFile primitive must be handed it to reach the file it names.

	The resolver builds its paths from sys.path entries and package __path__
	entries.  One of those is a PyStrSurrogate when its directory's name is
	not UTF-8: os.fsdecode spells each such byte as a surrogate escape (PEP
	383), and CPython searches the directory all the same (#3314).  A GsFile
	primitive sends its argument encodeAsUTF8, which a PyStrSurrogate answers
	as WTF-8, and that names a different file.  So it goes as a Utf8 holding
	the bytes the escapes came from, which the primitive passes through
	untouched, as os >> ___primPath___: does for os's own calls.  Any other
	path goes as it is."

	(aPath isKindOf: PyStrSurrogate) ifFalse: [^ aPath].
	^ Utf8 withBytes: (aPath ___surrogateEscapeBytes___: 'utf-8')

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___generationNowOf___: aName [
	"aName's build generation as the files on disk stand now: its recorded
	one when it is current, a value no record can hold when it is not, nil
	when it is not tracked.

	A source file that is GONE is no change.  The module is served as it was
	built -- an application deployed from a checkout that has since moved
	keeps working (___lazyBindIsStale___:) -- and only its runtime generation
	or a dependency can make it stale.  It used to answer 'changed:nil',
	which no record holds, so every module importing it read as stale in
	every session and was rebuilt each time, and a warm bind wrote them all
	(#2820: 2,466 objects for a Flask app importing a hashlib whose vendored
	source a branch switch had removed)."

	| now |
	(self ___grailNeedsNamespaceOf___: aName) ifTrue: [
		^ self ___grailInNamespaceOf___: aName do: [self ___generationNowOf___: aName]].
	(self ___isTrackedModule___: aName) ifFalse: [^ nil].
	now := self ___sourceHashNowOf___: aName.
	(now isNil or: [now = (self ___canonicalModuleHashes___ at: aName asString)]) ifFalse: [
		^ 'changed:' , now printString].
	(self ___isCurrentModule___: aName) ifFalse: [^ 'changed-dependency'].
	^ self ___recordedGenerationOf___: aName

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___genericClassBuilt___: aModuleName name: aClassName value: anObject [
	"The end of a module-level ``class C[T]'' that was built: anObject is what the
	statement binds, after the decorators.  Marks the build ended, registers it,
	and answers it ready for this session, as the code emitted around an ordinary
	class statement does (ClassDefAst).  See GenericClassAst."

	anObject @env1:___grailEndClassBuild___.
	self ___canonicalClassRegister___: aModuleName name: aClassName value: anObject.
	^ self ___genericClassForSession___: anObject

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___genericClassCurrent___: aModuleName name: aClassName [
	"What an earlier run of the same source bound for the module-level ``class
	C[T]'' named, ready for this session.  Only after
	___genericClassIsCurrent___:name: answered true."

	^ self ___genericClassForSession___:
		(self ___canonicalClassProbe___: aModuleName name: aClassName)

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___genericClassForSession___: anObject [
	"anObject, with none of the class attributes an earlier run of the module in
	this session stored, and with this session's copy of each transient one."

	self ___resetClassAttrOverlay___: anObject.
	(anObject isKindOf: Behavior) ifTrue: [anObject @env1:___grailSeedTransientClassAttrs___].
	^ anObject

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___genericClassIsCurrent___: aModuleName name: aClassName [
	"Can the module-level ``class C[T]'' named be bound without building it?  See
	___canonicalClassProbe___:name:."

	^ (self ___canonicalClassProbe___: aModuleName name: aClassName) ~~ nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___give___: aName of: aBase to: aClass [
	"Copy what aBase, a secondary base of aClass or an ancestor of one, has under
	aName onto aClass, as ___mergeSecondaryBases___:bases:resolved: would."

	| family value holder copied |
	family := self ___pythonNameFamilyOf___: aName.
	copied := { aBase -> aClass. aBase class -> aClass class } collect: [:sides | | found |
		found := family select: [:sel |
			(sides key includesSelector: sel environmentId: 1)
				and: [aClass @env1:___grailIsDefCategory___:
					(sides key categoryOfSelector: sel environmentId: 1)]].
		sides key == aBase ifTrue: [
			found := found , (aBase @env1:___grailPropertyAccessorsOf___: aName)].
		found do: [:sel |
			self ___copyMethod___: sel from: sides key to: sides value
				category: 'Grail-MI-Inherited'].
		found].
	(copied at: 1) do: [:sel | self ___copyDecoratorRebinding___: sel from: aBase to: aClass].
	self ___copyShadowsOf___: (copied at: 1) in: (aBase methodDictForEnv: 1)
		from: aBase to: aClass.
	self ___copyShadowsOf___: (copied at: 2) in: (aBase class methodDictForEnv: 1)
		from: aBase class to: aClass class.
	aClass @env1:___grailForwardMergedClassSide___: (copied at: 2).
	aClass @env1:___grailCoverInheritedSpellings___.
	((copied at: 1) isEmpty and: [(copied at: 2) isEmpty]) ifTrue: [
		value := (self @env1:___ownCommittedValue___: aName of: aBase)
			ifNil: [self @env1:___ownBodyAttr___: aName of: aBase].
		holder := aClass @env1:___dynInstVars___.
		holder == nil ifTrue: [
			holder := GrailClassAttrHolder new.
			aClass @env1:___dynInstVars___: holder].
		holder dynamicInstVarAt: aName put: value.
		holder ___noteInherited___: aName].
	aClass ___grailForwardMergedDataDescriptors___

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailAllNamespacesDo___: aBlock [
	"Evaluate aBlock with the default namespace (UserGlobals) and then every
	app's -- for what has to reach all of them, such as the generation reset
	an install triggers."

	aBlock value: UserGlobals.
	(self ___grailApps___ ifNil: [#()]) do: [:ns | aBlock value: ns]

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailAnchorName___: obj [
	"How a path's first object reads in Python."

	obj == (UserGlobals at: #GemDBRoot otherwise: nil) ifTrue: [^ 'gemdb.root'].
	(obj isKindOf: module) ifTrue: [
		^ ([obj @env1:__name__] on: Error do: [:e | e return: '?']) asString].
	(obj isKindOf: Behavior) ifTrue: [
		^ ([obj @env1:__name__] on: Error do: [:e | e return: obj name]) asString].
	(obj isKindOf: SymbolDictionary) ifTrue: [^ obj name asString].
	^ '<' , (self ___grailPyTypeName___: obj) , ' object>'

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailAppFromEnvironment___ [
	"The launcher's half of gemdb.use_namespace (docs/App_Namespaces_Design.md
	§4): when GEMDB_NAMESPACE names an app, make it current before the script
	runs, so a deployment chooses the app without editing the top file.
	``./grail --namespace NAME'' sets it.  Read by runPath: and runModule:, so any launcher that runs
	a script through them -- GemDB's fork of grail.tpz included -- honours it.
	Unset or empty: nothing changes."

	| appName |
	appName := System gemEnvironmentVariable: 'GEMDB_NAMESPACE'.
	(appName isNil or: [appName isEmpty]) ifTrue: [^ self].
	self ___grailSetApp___: appName

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailAppGlobals___ [
	"The current app's globals -- its ``__main__'' module instance -- or nil
	outside an app or before the app's top file has run
	(docs/App_Namespaces_Design.md §5.2).  gemdb.root in a named namespace
	is a view of these.  This session's own ``__main__'' when it is the app's (its class is
	filed in the app), else the committed instance, so a session that joins
	the app without running its top file -- a worker, a shell -- reads and
	writes the same globals."

	| app classes main reg |
	app := SessionTemps current at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifTrue: [^ nil].
	classes := app at: #'GrailModuleClasses' otherwise: nil.
	main := (self @env1:modules) at: #'__main__' otherwise: nil.
	(main notNil and: [classes notNil and: [(classes at: #'__main__' otherwise: nil) == main class]])
		ifTrue: [^ main].
	reg := app at: #'GrailCanonicalModules' otherwise: nil.
	^ reg isNil ifTrue: [nil] ifFalse: [reg at: '__main__' otherwise: nil]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailApplyRemovalsOf___: objects in: aBag [
	"Make aBag, an RcIdentityBag this session has removed objects from, let go
	of them.  It keeps an addition and a removal bag for each session id, and a
	removal of what another session added is only noted in the second, so aBag
	still refers to the object.

	cleanupBag applies the notes, but not for a session id now logged in, nor
	for the additions with no session.  Ids are used again, so on a busy stone
	the id that added a class is often logged in.  The install then found the
	class reachable, and refused the module that no longer defines it
	(importlib._bootstrap_external's _Posix, after #3916).

	So every pair of bags with a note of one of objects is applied here.  That
	writes another session's bags: a commit of that session which adds to them
	conflicts with this one, and the loser says so."

	| components |
	components := aBag instVarAt: (RcIdentityBag allInstVarNames indexOf: #'components').
	components == nil ifTrue: [^ self].
	1 to: components size - 1 by: 2 do: [:i | | removed |
		removed := components at: i + 1.
		(removed ~~ nil and: [objects anySatisfy: [:each | removed includes: each]])
			ifTrue: [aBag _processRemovalBagFor: i]]

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailAppNamed___: aName create: aBoolean [
	"The namespace of app aName, or nil.  With aBoolean, an app that does not
	exist is created in the CURRENT transaction -- it persists at the next
	commit, like a cold import.  Reduced-conflict, so two sessions creating
	DIFFERENT apps do not conflict."

	| apps ns |
	apps := self ___grailApps___.
	ns := apps isNil ifTrue: [nil] ifFalse: [apps at: aName asString otherwise: nil].
	(ns isNil and: [aBoolean]) ifTrue: [
		apps isNil ifTrue: [
			apps := RcKeyValueDictionary new.
			UserGlobals at: #'GrailApps' put: apps].
		ns := SymbolDictionary new.
		ns name: ('GrailApp_' , aName asString) asSymbol.
		apps at: aName asString put: ns].
	^ ns

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailAppNames___ [
	"The names of this user's apps, sorted.  gemdb.admin.namespaces()."

	^ (self ___grailApps___ ifNil: [#()] ifNotNil: [:apps | apps keys])
		asSortedCollection asArray

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailApps___ [
	"The user's apps, name -> namespace (a SymbolDictionary), or nil before
	the first one exists.  Reads never create, as for the registries."

	^ UserGlobals at: #'GrailApps' otherwise: nil

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailArticled___: aNoun [
	"'a generator', 'an int'."

	^ ((aNoun notEmpty and: ['aeiouAEIOU' includes: aNoun first]) ifTrue: ['an '] ifFalse: ['a ']) , aNoun

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailCaptureSubtreeOf___: aClass [
	"Every instance of aClass and of the classes below it, each as
	{ instance . its class . { name . value } pairs } read through the layout
	that class has RIGHT NOW.  Taken before a rebuild, because positions are
	about to be recomputed and a position is not a durable way to carry a value
	across one.  A hole contributes nothing."

	| tree byClass captured |
	tree := aClass @env1:___grailSlotSubtree___.
	byClass := aClass @env1:___grailInstancesOf___: tree inMemoryOnly: false.
	captured := OrderedCollection new.
	tree do: [:c | | lay |
		lay := (c class whichClassIncludesSelector: #'___pySlotLayout___' environmentId: 1) isNil
			ifTrue: [#()]
			ifFalse: [(c perform: #'___pySlotLayout___' env: 1) asArray].
		(byClass at: c otherwise: #()) do: [:inst | | vals |
			vals := OrderedCollection new.
			lay doWithIndex: [:n :p |
				((n asString first ~~ $~) and: [p <= inst _basicSize and: [(inst at: p) notNil]])
					ifTrue: [vals add: (Array with: n asSymbol with: (inst at: p))]].
			captured add: (Array with: inst with: c with: vals)]].
	^ captured

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailChainDownFrom___: anAnchor parents: downward [
	"The Array anAnchor, ..., the refused object, following the downward
	links ___grailRefusalPathTo___: recorded (referrer -> what it holds)."

	| chain node |
	chain := OrderedCollection with: anAnchor.
	node := anAnchor.
	[(node := downward at: node otherwise: nil) notNil] whileTrue: [chain add: node].
	^ chain asArray

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailChainTo___: obj parents: upward [
	"The Array root, ..., obj, from the forward walk's parent links."

	| chain node |
	chain := OrderedCollection with: obj.
	node := obj.
	[(node := upward at: node otherwise: nil) notNil] whileTrue: [chain addFirst: node].
	^ chain asArray

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailClassTreeOf___: aClass [
	"aClass and every class below it, as an Array: the registry's subtree
	(___grailSlotSubtree___, every namespace the session reads) and every
	Smalltalk subclass, so a method-local class is counted too.  What a stored
	instance of aClass can be an instance of."

	| tree |
	tree := IdentitySet new.
	tree addAll: (aClass @env1:___grailSlotSubtree___).
	[tree addAll: aClass allSubclasses] on: Error do: [:e | e return: nil].
	tree add: aClass.
	^ tree asArray

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___grailCompileSymbolList___ [
	"The Grail-owned SymbolList that generated Python code is COMPILED
	against.  It is composed of exactly three dictionaries:

	  * Python        -- every Python builtin, exception class, None, and
	                     Grail runtime class (PythonReturn, PythonBreak,
	                     PythonContinue, PyCode, PyDict, PythonClass, ...) that
	                     generated Smalltalk references by bare name.
	  * PythonModules -- the backing classes of imported modules, which
	                     generated code DOES reference by their (encoded) name
	                     (e.g. ``Re'', ``Jinja2_environment'').
	  * a curated kernel dict (below).

	It DELIBERATELY excludes Globals AND everything else in the GemStone user
	profile -- UserGlobals, PythonAst, GsCompilerClasses, ...  Python code must
	see only Python builtins and things it imported, as in CPython where a
	program cannot reach GemStone's kernel Globals; so no kernel name
	(WriteStream, Association, ...) bleeds into Python name resolution.  A
	module's backing class IS resolvable here (that is what lets generated code
	reference an imported module by name), so its name matches the Python module
	name and a same-spelled builtin / curated-kernel collision is guarded at the
	one call site (___moduleNameShadowsCompileScope___:).  Callers needing a
	module scope insert it at position 1.  Composed fresh each call (the profile
	is authoritative for the current dictionary object)."

	| prof sl ns |
	prof := System myUserProfile symbolList.
	sl := SymbolList new.
	"A rebuild from source (___irWithRebuildContextFor___:...) whose module
	class's NAME does not resolve to that class here -- a session-local
	``__main__'' of an earlier session, another file's ``__main__'', an app's
	module from outside the app -- names it first, so the code rebuilt reaches
	its own module (P4.6c).  Absent otherwise: one SessionTemps probe."
	(SessionTemps current at: #'___grailIRRebuildModuleScope___' otherwise: nil)
		ifNotNil: [:d | sl add: d].
	sl add: (prof objectNamed: #Python).
	"Session-local module classes (``__main__''), AHEAD of PythonModules so a
	stale persistent ``__main__'' from an older extent is shadowed.  Only when
	one exists: composing the list must not create it."
	(SessionTemps current at: #'GrailSessionModuleClasses' otherwise: nil)
		ifNotNil: [:d | sl add: d].
	"An app's module classes, ahead of the shared ones, while code that
	belongs to the app compiles -- so app code binds the app's ``models'' first
	(docs/App_Namespaces_Design.md §3.3).  Shared code compiles with no app
	dictionary in its list, so it can never bind one app's class: it is
	deployed once and run by every app."
	ns := self ___grailNamespace___.
	ns == UserGlobals ifFalse: [
		(self ___grailModuleClassesIn___: ns create: false) ifNotNil: [:d | sl add: d]].
	sl add: (prof objectNamed: #PythonModules).
	sl add: self ___grailKernelDict___.
	^ sl

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailCurrentAppName___ [
	"The current app's name, or nil in the default namespace."

	| ns apps |
	ns := SessionTemps current at: #'GrailCurrentApp' otherwise: nil.
	ns isNil ifTrue: [^ nil].
	apps := self ___grailApps___.
	apps isNil ifTrue: [^ nil].
	apps keysAndValuesDo: [:k :v | v == ns ifTrue: [^ k]].
	^ nil

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___grailDeployedModules___ [
	"What every namespace this user has holds, module by module, as Rowan recorded each load: one Array per module of { app name, or '' for the default namespace . module name . source path . fingerprint . source . dirty . ships with Grail . edits made in the database since (___changeRowsOf___:) }, by app then name. Modules loaded before the source registry existed are not in it until they are next built. gemdb.modules.deployed() wraps it (Repository >> modules_deployed)."

	| rows add |
	self ___sourceUnitsAvailable___
		ifFalse: [ ^ NotImplementedError @env1:___signal___: 'this database''s Rowan predates the source registry, so it records no deployed modules; a GemStone whose Rowan has Rowan class >> sourceUnits does' ].
	rows := OrderedCollection new.
	add := [ :appName :ns |
	(ns at: #'GrailSourceRegistry' otherwise: nil)
		ifNotNil: [ :registry |
			registry loadedModules
				do: [ :loaded |
					| module |
					module := loaded module.
					rows
						add:
							{appName.
							(module name).
							(module path).
							(module fingerprint).
							(module fullText).
							(loaded isDirty).
							(self ___grailSharedSource___: module path).
							(self
								___changeRowsOf___:
									((loaded respondsTo: #'edits')
										ifTrue: [ loaded edits ]
										ifFalse: [ #() ]))} ] ] ].
	add value: '' value: UserGlobals.
	self ___grailAppNames___
		do: [ :appName | (self ___grailAppNamed___: appName create: false) ifNotNil: [ :ns | add value: appName value: ns ] ].
	^ rows asArray
]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailDescribeChain___: aChain [
	"___grailPathOfChain___: with, when the chain ends INSIDE the last
	object it names (a generator's process, a socket's GsSocket), that
	object's Python type -- ``gemdb.root['jobs'][3].gen (a generator)'' --
	which is what the reader recognises."

	| pathAndLast |
	pathAndLast := self ___grailPathOfChain___: aChain.
	(pathAndLast at: 2) == aChain last ifTrue: [^ pathAndLast at: 1].
	^ (pathAndLast at: 1) , ' ('
		, (self ___grailArticled___: (self ___grailPyTypeName___: (pathAndLast at: 2))) , ')'

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailDropApp___: aName [
	"Remove app aName: its namespace, and with it every module, class and
	global deployed in it (docs/App_Namespaces_Design.md §4).  Answers the
	number of classes it held.  gemdb.admin.drop_namespace() wraps it, owning the
	clean-transaction check and the commit.

	REFUSES, as gemdb.modules.forget does, while the repository holds any
	instance of the app's classes or of their subclasses, and says how many:
	dropping the app would leave them on classes nothing can name.  That
	count includes objects the app's OWN globals hold, which go with it --
	so the order is: join the app, unbind what its globals keep, commit,
	gemdb.admin.garbage_collect(), then drop it from a session not in it.
	Refuses the app this session is in, since the session is running it."

	| appName ns classes tree byClass found reg |
	appName := aName asString.
	ns := self ___grailAppNamed___: appName create: false.
	ns isNil ifTrue: [^ ValueError @env1:___signal___: 'no namespace named ''' , appName , ''''].
	self ___grailCurrentAppName___ = appName ifTrue: [
		^ ValueError @env1:___signal___: 'this session is in namespace ''' , appName ,
			'''; drop it from a session that is not'].
	classes := IdentitySet new.
	reg := ns at: #'GrailCanonicalClasses' otherwise: nil.
	reg ifNotNil: [reg do: [:v | (v isKindOf: Behavior) ifTrue: [classes add: v]]].
	tree := IdentitySet new.
	classes do: [:c | tree addAll: (c @env1:___grailSlotSubtree___)].
	found := 0.
	tree isEmpty ifFalse: [ | treeArray |
		treeArray := tree asArray.
		byClass := treeArray first @env1:___grailInstancesOf___: treeArray inMemoryOnly: false.
		tree do: [:c | found := found + (byClass at: c otherwise: #()) size]].
	found > 0 ifTrue: [
		^ ValueError @env1:___signal___:
			'namespace ''' , appName , ''' still has ' , found printString ,
			' instance(s) of its classes in the repository, so it cannot be dropped: ' ,
			'in the namespace, unbind what its globals and gemdb.root keep, commit, then run ' ,
			'gemdb.admin.garbage_collect() -- this counts what the repository HOLDS, and ' ,
			'an unlinked object stays there until it is collected'].
	"The identity-keyed records outlive any one namespace: let the app's
	classes go from them too, or they pin the classes."
	(UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil) ifNotNil: [:bag |
		classes do: [:cls | [bag removeAll: (Array with: cls)] on: Error do: [:e | e return: nil]]].
	(UserGlobals at: #'GrailCommittedSelfSendOverrides' otherwise: nil) ifNotNil: [:d |
		classes do: [:cls | d removeKey: cls ifAbsent: []]].
	self ___grailApps___ removeKey: appName.
	^ classes size

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailDropCanonicalClass___: aKey [
	"Forget a class the source no longer defines -- but only once nothing is
	stored against it.  aKey is ``module.Class''.  Answers { classes removed .
	instances found }.  Runs in the caller's transaction; gemdb.schema.drop_class
	owns the clean-transaction check and the commit.

	REFUSES while any instance of the class or of its subtree exists, and says
	how many.  Grail cannot make an object unreachable -- an instance held in
	gemdb.root, or by another instance, is live data whatever the source says
	-- so a class with instances stays in the schema until the developer
	unlinks them.  That is the whole answer to ``references to objects the user
	does not have in their schema'': the class cannot leave while data still
	points at it.

	The count comes from a repository SCAN, so it is what the repository holds,
	not what is reachable: an instance unlinked in an earlier transaction is
	still there until a garbage collection reclaims it, and the refusal says so
	rather than looking like a bug.  Reachability is not a question GemStone
	can answer more cheaply than by collecting."

	| reg cls tree byClass found |
	(self ___grailNeedsNamespaceOfClassKey___: aKey) ifTrue: [
		^ self ___grailInNamespaceOfClassKey___: aKey do: [self ___grailDropCanonicalClass___: aKey]].
	reg := self ___canonicalClassRegistry___.
	cls := reg at: aKey asString otherwise: nil.
	(cls isKindOf: Behavior) ifFalse: [
		^ ValueError @env1:___signal___:
			'no canonical class named ' , aKey asString , ' (the name is module.Class)'].
	tree := cls @env1:___grailSlotSubtree___.
	byClass := cls @env1:___grailInstancesOf___: tree inMemoryOnly: false.
	found := 0.
	tree do: [:c | found := found + (byClass at: c otherwise: #()) size].
	found > 0 ifTrue: [
		^ ValueError @env1:___signal___:
			aKey asString , ' still has ' , found printString ,
			' instance(s) in the repository, so it cannot leave the schema: ' ,
			'unlink them (gemdb.root, and whatever else holds them), and if you already ' ,
			'have, run gemdb.admin.garbage_collect() -- this counts what the repository ' ,
			'HOLDS, and an unlinked object stays there until it is collected'].
	self ___grailForgetCanonicalClass___: cls key: aKey.
	self ___grailForgetSelfSendOverridesOf___: {cls}.
	^ Array with: 1 with: 0

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailDropUninhabitedVanishedClasses___ [
	"Drop the classes the last vanished-class refusal named
	(___grailRefuseVanishedClasses___:, which records them), when nothing is
	stored against any of them, and answer their keys; answer an empty Array and
	drop nothing otherwise.  Runs in the caller's transaction, which must be
	clean: an install's redeploy calls it after aborting a refused rebuild, and
	the rebuild that follows commits the drop with it, or aborts both.

	What ___grailUninhabitedClassKeys___: does for a base change, for a class
	the source stopped defining.  The refusal exists for stored instances; with
	none, drop_class would succeed at once, and the install does what it would.
	All or nothing, because a module that still stops defining one inhabited
	class is refused whatever else is dropped.

	Measured case: Grail's own http.server defined HTTPMessage and
	_HeaderLimitError, and CPython's, which replaced it, defines neither.  Every
	database that had imported http.server (werkzeug does, so every Flask app)
	was refused on its first import after the upgrade, though nothing stored
	either class.

	An instance the refused rebuild's OWN module holds, through a global that
	rebuild drops or re-binds, or through a class that vanishes too, is no reason to refuse: the rebuild that follows
	releases it.  But the abort before this call put those globals back, so
	the instance reads as reachable, and the install refused the module for
	good (measured: zipimport's _bootstrap = _FrozenNames(...), after a branch
	switch).  ___grailReleaseInstances___:heldBy:vanishing: does what the rebuild would
	have done to them, commits that, and scans again -- the one write this
	makes outside the rebuild's commit, and only when the scan says it is the
	module's globals, or a vanished class, that hold the instances."

	| keys notes uninhabited reg live vanishing |
	keys := SessionTemps current at: #'GrailVanishedClasses' otherwise: #().
	SessionTemps current removeKey: #'GrailVanishedClasses' ifAbsent: [].
	notes := SessionTemps current at: #'GrailRefusedRebuilds' otherwise: nil.
	SessionTemps current removeKey: #'GrailRefusedRebuilds' ifAbsent: [].
	keys isEmpty ifTrue: [^ #()].
	System needsCommit ifTrue: [^ #()].
	reg := self ___canonicalClassRegistry___.
	live := OrderedCollection new.
	vanishing := IdentityKeyValueDictionary new.
	keys do: [:k | | cls found |
		cls := reg at: k asString otherwise: nil.
		(cls isKindOf: Behavior) ifTrue: [
			vanishing at: cls put: k asString.
			found := self ___grailReachableInstancesOf___: (self ___grailClassTreeOf___: cls)
				key: k asString.
			found isNil ifTrue: [^ #()].
			live addAll: found]].
	uninhabited := live isEmpty or: [self ___grailReleaseInstances___: live heldBy: notes vanishing: vanishing].
	uninhabited ifFalse: [^ #()].
	keys do: [:k |
		(reg at: k asString otherwise: nil) ifNotNil: [:cls |
			self ___grailForgetCanonicalClass___: cls key: k]].
	"Together, once all have left: one may be another's base.  From vanishing,
	as the release above may have taken them out of the registry already."
	self ___grailForgetSelfSendOverridesOf___: vanishing keys.
	^ keys asArray

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailFiledModuleClass___: aClass under: aKey [
	"Is aClass the module class filed under aKey, in the current app's
	dictionary or in PythonModules?  Identity, so an app's ``json'' and the
	stdlib's are told apart."

	| app d |
	(PythonModules at: aKey otherwise: nil) == aClass ifTrue: [^ true].
	app := SessionTemps current at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifTrue: [^ false].
	d := app at: #'GrailModuleClasses' otherwise: nil.
	^ d notNil and: [(d at: aKey otherwise: nil) == aClass]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailForgetCanonicalClass___: aClass key: aKey [
	"Take aClass out of the schema under aKey, ``module.Class'': the canonical
	registry, the class set, and the transient class-attribute set.  No check:
	the caller has established that nothing is stored against it
	(___grailDropCanonicalClass___:, ___grailDropUninhabitedVanishedClasses___)."

	self ___canonicalClassRegistry___ removeKey: aKey asString ifAbsent: [].
	(UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil) ifNotNil: [:bag |
		[bag removeAll: (Array with: aClass)] on: Error do: [:e | e return: nil]].
	(self ___grailNamespace___ at: #'GrailTransientClassAttrClasses' otherwise: nil) ifNotNil: [:set |
		set remove: aClass ifAbsent: []]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailForgetModule___: aModuleName [
	"gemdb.modules.forget: un-deploy aModuleName and every submodule of it, so
	the next import of the name is a cold build from whatever file it finds.
	Answers { modules forgotten . classes forgotten }.  Runs in the caller's
	transaction; gemdb.modules.forget owns the clean-transaction check and the
	commit.

	REFUSES while any instance of the modules' classes, or of their subtrees,
	exists, and says how many -- the rule gemdb.schema.drop_class applies, for
	the same reason: forgetting the names leaves those instances on classes
	nothing can name, and a later build under the same name would be a
	different class.  The count is what the repository HOLDS, from a scan."

	| modName prefix names classes tree byClass found |
	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [self ___grailForgetModule___: aModuleName]].
	modName := aModuleName asString.
	prefix := modName , '.'.
	names := (self ___canonicalModules___ keys collect: [:k | k asString]) select: [:k |
		k = modName or: [k size > prefix size and: [(k copyFrom: 1 to: prefix size) = prefix]]].
	names isEmpty ifTrue: [
		^ ValueError @env1:___signal___:
			'no module named ' , modName , ' is deployed in this repository'].
	classes := IdentitySet new.
	self ___canonicalClassRegistry___ keysAndValuesDo: [:k :v | | ks |
		ks := k asString.
		((v isKindOf: Behavior)
			and: [ks size > prefix size and: [(ks copyFrom: 1 to: prefix size) = prefix]])
				ifTrue: [classes add: v]].
	tree := IdentitySet new.
	classes do: [:c | tree addAll: (c @env1:___grailSlotSubtree___)].
	found := 0.
	tree isEmpty ifFalse: [ | treeArray |
		treeArray := tree asArray.
		byClass := treeArray first @env1:___grailInstancesOf___: treeArray inMemoryOnly: false.
		tree do: [:c | found := found + (byClass at: c otherwise: #()) size]].
	found > 0 ifTrue: [
		^ ValueError @env1:___signal___:
			modName , ' still has ' , found printString ,
			' instance(s) of its classes in the repository, so it cannot be forgotten: ' ,
			'unlink them (gemdb.root, and whatever else holds them), and if you already ' ,
			'have, run gemdb.admin.garbage_collect() -- this counts what the repository ' ,
			'HOLDS, and an unlinked object stays there until it is collected'].
	names do: [:n |
		self ___forgetCanonicalModule___: n.
		(self @env1:modules) removeKey: n asSymbol ifAbsent: []].
	self ___grailForgetSelfSendOverridesOf___: classes.
	^ Array with: names size with: classes size

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailForgetSelfSendOverridesOf___: classes [
	"The classes have left the schema, by gemdb.schema.drop_class,
	gemdb.modules.forget or an install's drop of a vanished class, each of which
	had established that nothing is stored against them.  Take them out of the
	committed self-send override record too, or every later session still
	installs their dispatchers, and the record keeps them alive (#2454).

	NOT one that a class still in the schema inherits from.  The dispatchers sit
	on the recorded class, and a subclass of it in another module keeps working
	after the drop and reaches them by inheritance, so that entry stays.  Every
	namespace is asked, as an app's class may subclass a shared one."

	| record pending kept |
	record := UserGlobals at: #'GrailCommittedSelfSendOverrides' otherwise: nil.
	pending := SessionTemps current at: #'GrailPendingSelfSendOverrides' otherwise: nil.
	(record isNil and: [pending isNil]) ifTrue: [^ self].
	kept := IdentitySet new.
	(OrderedCollection with: UserGlobals)
		addAll: (self ___grailApps___ ifNil: [#()] ifNotNil: [:apps | apps values]);
		do: [:ns |
			(ns at: #'GrailCanonicalClasses' otherwise: nil) ifNotNil: [:reg |
				reg do: [:v | (v isKindOf: Behavior) ifTrue: [ | c |
					c := v.
					[c isNil or: [kept includes: c]] whileFalse: [
						kept add: c.
						c := c superclass]]]]].
	classes do: [:cls |
		(kept includes: cls) ifFalse: [
			record isNil ifFalse: [record removeKey: cls ifAbsent: []].
			pending isNil ifFalse: [pending removeKey: cls ifAbsent: []]]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailForgetVanishedClasses___: classes [
	"___grailForgetCanonicalClass___:key: for each class and registry key of
	classes.  Answers blocks that put them back.

	The class set is an RcIdentityBag, which only logs that this session removed
	what another one added, and holds it until that is applied
	(___grailApplyRemovalsOf___:in:)."

	| restores sets |
	restores := OrderedCollection new.
	sets := (Array with: (UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil)
		with: (self ___grailNamespace___ at: #'GrailTransientClassAttrClasses' otherwise: nil))
			reject: [:each | each isNil].
	classes keysAndValuesDo: [:cls :key | | holding |
		holding := sets select: [:each | each includes: cls].
		restores add: [
			self ___canonicalClassRegistry___ at: key put: cls.
			holding do: [:each | each add: cls]].
		self ___grailForgetCanonicalClass___: cls key: key].
	sets do: [:each | (each isKindOf: RcIdentityBag) ifTrue: [
		self ___grailApplyRemovalsOf___: classes keys in: each]].
	^ restores

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailGlobalsOf___: aModule holding: anObject [
	"The names of aModule's globals whose value is anObject, read from its
	storage (___storedGlobalPairs___, the spill included), never through a
	module's protocol."

	| pairs names |
	names := OrderedCollection new.
	pairs := aModule ___storedGlobalPairs___.
	1 to: pairs size by: 2 do: [:i |
		(pairs at: i + 1) == anObject ifTrue: [names add: (pairs at: i) asSymbol]].
	^ names asArray

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailHolderPathOf___: aResult [
	"Where a reference scan found an object held (aResult, a
	GsSingleRefPathResult from a root down to it), as Python names it from the
	last anchor on the way -- ``gemdb.root['jobs']'', ``zipimport._bootstrap''
	-- for an install's report.  Never signals."

	| path i |
	path := Array withAll: aResult.
	i := path size - 1.
	[i > 1 and: [(self ___grailIsPathAnchor___: (path at: i)) not]] whileTrue: [i := i - 1].
	i < 1 ifTrue: [^ '(no path)'].
	^ [self ___grailDescribeChain___: (path copyFrom: i to: path size)]
		on: Error do: [:e | e return: '(a path with no Python name)']

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailInNamespace___: aNamespace do: aBlock [
	"Evaluate aBlock with aNamespace as the one ___grailNamespace___ answers.
	A stack, because a load imports other modules and the innermost one is the
	answer; ensure:, so a load that raises still pops.  With no app set there
	is only one namespace, so nothing is pushed."

	| stack |
	(SessionTemps current at: #'GrailCurrentApp' otherwise: nil) isNil
		ifTrue: [^ aBlock value].
	stack := SessionTemps current at: #'GrailNamespaceStack' otherwise: nil.
	stack isNil ifTrue: [
		stack := OrderedCollection new.
		SessionTemps current at: #'GrailNamespaceStack' put: stack].
	stack addLast: aNamespace.
	^ aBlock ensure: [stack removeLast]

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailInNamespaceOf___: aModuleName do: aBlock [
	"Evaluate aBlock in the namespace module aModuleName belongs to this
	session (___grailNamespaceOf___:) -- for the entry points that are handed a
	module NAME and may run outside that module's load: dependency checks, class
	probes and registrations, forget, relocate, reload, the schema commands."

	(SessionTemps current at: #'GrailCurrentApp' otherwise: nil) isNil
		ifTrue: [^ aBlock value].
	^ self ___grailInNamespace___: (self ___grailNamespaceOf___: aModuleName) do: aBlock

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailInNamespaceOfClassKey___: aKey do: aBlock [
	"Evaluate aBlock in the namespace whose class registry holds aKey."

	(SessionTemps current at: #'GrailCurrentApp' otherwise: nil) isNil
		ifTrue: [^ aBlock value].
	^ self ___grailInNamespace___: (self ___grailNamespaceOfClassKey___: aKey) do: aBlock

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailInstanceScanLimit___ [
	"The most instances ___grailReachableInstancesOf___:key: lists and scans
	for; past it the class counts as inhabited unchecked.  A class with more
	stored instances than this is in use, and listing them all would cost
	temporary object memory for an answer that is all but certain."

	^ 1000

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailIsMutableContainer___: v [
	"A dict (not a module), a list, or a set (not a frozenset)."

	v isNil ifTrue: [^ false].
	v isSpecial ifTrue: [^ false].
	(v isKindOf: module) ifTrue: [^ false].
	(v isKindOf: AbstractDictionary) ifTrue: [^ true].
	(v isKindOf: list) ifTrue: [^ true].
	((v isKindOf: set) and: [(v isKindOf: frozenset) not]) ifTrue: [^ true].
	^ false

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailIsPathAnchor___: obj [
	"Can a path start at obj?  gemdb.root's dictionary, a module (a
	namespace's globals are its __main__), a class, or a dictionary in the
	symbol list.  Module first: every module is a SymbolDictionary."

	obj == (UserGlobals at: #GemDBRoot otherwise: nil) ifTrue: [^ true].
	(obj isKindOf: module) ifTrue: [^ true].
	(obj isKindOf: Behavior) ifTrue: [^ true].
	((obj isKindOf: SymbolDictionary)
		and: [System myUserProfile symbolList includesIdentical: obj]) ifTrue: [^ true].
	^ false

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___grailKernelDict___ [
	"The CURATED set of kernel classes that GENERATED Smalltalk references by
	bare name purely as an implementation detail (backing storage + base
	classes) -- e.g. ClassDefAst emits ``(Object @env0:new)'' for a dynamic-
	attribute holder.  These are NOT Python-visible names (a Python program uses
	lower-case ``object'' / ``list'' via the Python dict), so putting the six of
	them in the compile symbol list does not let kernel Globals bleed into Python
	name resolution -- it just satisfies Grail's own codegen.  This is the
	COMPLETE set per an empirical audit (compile every SUnit + CPython-suite
	module against Python + PythonModules and collect the undefined symbols):
	Object, OrderedCollection (list), Array (tuple), KeyValueDictionary (dict),
	Unicode32 (str backing), AbstractException (exception base).  Sole source of
	truth for both ___grailCompileSymbolList___ and the module-name shadow
	guard, so the two never drift.  Fresh dict each call."

	| kernel |
	kernel := SymbolDictionary new.
	kernel at: #Object put: Object.
	kernel at: #OrderedCollection put: OrderedCollection.
	kernel at: #Array put: Array.
	kernel at: #KeyValueDictionary put: KeyValueDictionary.
	kernel at: #Unicode32 put: Unicode32.
	kernel at: #AbstractException put: AbstractException.
	^ kernel

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailKeyRepr___: aKey [
	"A dict key as Python's repr would show it, for a str or an int; any
	other key by its type, without running its __repr__."

	(aKey isKindOf: CharacterCollection) ifTrue: [^ aKey asString printString].
	(aKey isKindOf: Integer) ifTrue: [^ aKey printString].
	^ '<' , (self ___grailPyTypeName___: aKey) , '>'

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailMemberLabelFrom___: holder to: member [
	"The Python spelling of ``holder holds member'' -- '.name', '[key]',
	'[index]' -- or nil when member is not one of holder's Python-visible
	members (it is storage).  Reads storage, never runs Python code; a key
	that is not a str or an int is shown by its type."

	| cls |
	(holder _instvarNamesAfter: holder namedSize) do: [:n |
		(holder dynamicInstVarAt: n) == member ifTrue: [^ '.' , n asString]].
	(holder isKindOf: module) ifTrue: [^ nil].
	(holder isKindOf: AbstractDictionary) ifTrue: [
		holder keysAndValuesDo: [:k :v |
			v == member ifTrue: [^ '[' , (self ___grailKeyRepr___: k) , ']']].
		^ nil].
	(holder isKindOf: SequenceableCollection) ifTrue: [
		1 to: holder size do: [:i |
			(holder at: i) == member ifTrue: [^ '[' , (i - 1) printString , ']']].
		^ nil].
	cls := holder class.
	cls isNsc ifTrue: [
		^ (holder includesIdentical: member) ifTrue: ['{...}'] ifFalse: [nil]].
	(holder isKindOf: PythonInstance) ifTrue: [ | layout |
		layout := [cls @env1:___pySlotLayout___] on: Error do: [:e | e return: #()].
		1 to: (holder _basicSize min: layout size) do: [:i |
			(holder _at: i) == member ifTrue: [^ '.' , (layout at: i) asString]]].
	"A declared slot on a kernel-rooted class is the named instVar ___slot_x___."
	1 to: cls instSize do: [:i | | n |
		n := (cls allInstVarNames at: i) asString.
		((n size > 11)
			and: [(n copyFrom: 1 to: 8) = '___slot_'
			and: [(holder instVarAt: i) == member]]) ifTrue: [
				^ '.' , (n copyFrom: 9 to: n size - 3)]].
	^ nil

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___grailModuleChanges___: aName app: appNameOrNil [
	"What importing module aName from its file now would change in the deployed module, definition by definition (___changeRowsOf___:), in the namespace of app appNameOrNil (nil or empty for the default one). Reads the file the module was built from; nil when the module is not deployed there. gemdb.modules.changes() wraps it."

	| registry loaded path |
	registry := self ___sourceRegistryOfApp___: appNameOrNil.
	registry isNil ifTrue: [ ^ nil ].
	loaded := registry loadedModuleNamed: aName asString ifAbsent: [ ^ nil ].
	path := loaded module path.
	^ self
		___changeRowsOf___:
			(registry
				changesToLoad:
					(GrailSourceModuleReader
						moduleFrom: (self astForPath: path)
						name: aName asString
						path: path
						fingerprint: ''))
]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailModuleClassAt___: aKey [
	"The module backing class filed under aKey in any dictionary this session
	reads -- the current app's, then PythonModules -- or nil."

	| app d |
	app := SessionTemps current at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifFalse: [
		d := app at: #'GrailModuleClasses' otherwise: nil.
		d isNil ifFalse: [(d at: aKey otherwise: nil) ifNotNil: [:c | ^ c]]].
	^ PythonModules at: aKey otherwise: nil

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailModuleClassesIn___: aNamespace create: aBoolean [
	"The dictionary module backing classes are filed in for aNamespace:
	PythonModules for the default namespace, as before apps, and the app's own
	SymbolDictionary for an app (§3.3).  Generated code binds a module class BY
	NAME, so this dictionary goes into the compile symbol list ahead of
	PythonModules while the app's code compiles.  Created only when aBoolean --
	a read must not write."

	| d |
	aNamespace == UserGlobals ifTrue: [^ PythonModules].
	d := aNamespace at: #'GrailModuleClasses' otherwise: nil.
	(d isNil and: [aBoolean]) ifTrue: [
		d := SymbolDictionary new.
		d name: #'GrailModuleClasses'.
		aNamespace at: #'GrailModuleClasses' put: d].
	^ d

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailModulePartOf___: aKey [
	"``module.Class'' -> ``module''.  String has no lastIndexOf: here."

	| dot |
	dot := 0.
	1 to: aKey size do: [:i | ((aKey at: i) == $.) ifTrue: [dot := i]].
	dot = 0 ifTrue: [
		^ ValueError @env1:___signal___:
			'this takes the dotted name, module.Class, not ' , aKey].
	^ aKey copyFrom: 1 to: dot - 1

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailNamespace___ [
	"The dictionary the NAME-KEYED canonical registries are read and written in
	right now (docs/App_Namespaces_Design.md §3.1).  With no app set that is
	UserGlobals, the DEFAULT namespace, exactly where every registry lived
	before apps existed -- so a session that sets no app reads and writes the
	same objects as before, and this is one SessionTemps probe.

	With an app set, it is the namespace of the module being LOADED, if a load
	is under way (___grailInNamespace___:do:, pushed by loadModuleFromPath:name:
	once the file's location has chosen shared or app), else the app's.  A
	stdlib module imported from app code therefore deploys into the shared base,
	and the app's own modules into the app.

	Every name-keyed registry accessor goes through here -- the module
	instances, source hashes, dependency records, canonical classes, metaclass,
	class-structure and body class-attribute records, and D4's
	__persistent__ state.  The IDENTITY-keyed records (GrailCanonicalClassSet,
	GrailCommittedSelfSendOverrides) and the runtime/deploy generations stay in
	UserGlobals: a class object is the same object whichever app named it."

	| temps app stack |
	temps := SessionTemps current.
	app := temps at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifTrue: [^ UserGlobals].
	stack := temps at: #'GrailNamespaceStack' otherwise: nil.
	(stack isNil or: [stack isEmpty]) ifTrue: [^ app].
	^ stack last

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailNamespaceForLoadOf___: aModuleName path: aPathOrNil [
	"Where a load of aModuleName from aPathOrNil belongs: the shared base for
	one of Grail's own sources -- the stdlib, Grail's runtime modules, gemdb and
	the frameworks vendored beside them, all under grailDir/src/python/ -- and
	the current app for anything else, a venv's site-packages included
	(§3.2, decision 1).  The FILE decides, not the name, so an app's own json.py
	and the stdlib json can each be deployed, one in each."

	| app |
	app := SessionTemps current at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifTrue: [^ UserGlobals].
	^ (self ___grailSharedSource___: aPathOrNil) ifTrue: [UserGlobals] ifFalse: [app]

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailNamespaceOf___: aModuleName [
	"The namespace module aModuleName's registries live in, for this session.

	Decided by the module's LOAD when this session loaded it: the load records
	what the file's location chose (___grailRecordNamespace___:of:).  A module
	this session has not loaded is the app's when the app's registries know it
	-- deployed there, or built there in this transaction -- and the shared
	base's when the base's registries know it.  That is the case a dependency
	check meets: an app module's record names the stdlib modules it imported,
	which this session may not have imported yet, and their hashes are in the
	base.  A name neither knows belongs to the namespace in effect."

	| temps app map ns modName hashes |
	temps := SessionTemps current.
	app := temps at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifTrue: [^ UserGlobals].
	modName := aModuleName asString.
	map := temps at: #'GrailModuleNamespaces' otherwise: nil.
	map isNil ifFalse: [
		ns := map at: modName otherwise: nil.
		ns isNil ifFalse: [^ ns]].
	hashes := app at: #'GrailCanonicalModuleHashes' otherwise: nil.
	(hashes notNil and: [hashes includesKey: modName]) ifTrue: [^ app].
	hashes := UserGlobals at: #'GrailCanonicalModuleHashes' otherwise: nil.
	(hashes notNil and: [hashes includesKey: modName]) ifTrue: [^ UserGlobals].
	"Known nowhere -- a name no load recorded, such as a class an exec in a
	module body builds: it belongs with whatever is running."
	^ self ___grailNamespace___

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailNamespaceOfClassKey___: aKey [
	"The namespace whose class registry holds aKey (``module.qualname''): the
	app's when it has the key, else the shared base.  The schema commands name a
	class this way, and a dotted module name makes the module part of the key
	ambiguous, so the registries are asked rather than the key parsed."

	| app reg |
	app := SessionTemps current at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifTrue: [^ UserGlobals].
	reg := app at: #'GrailCanonicalClasses' otherwise: nil.
	(reg notNil and: [reg includesKey: aKey asString]) ifTrue: [^ app].
	^ UserGlobals

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailNeedsNamespaceOf___: aModuleName [
	"Does an entry point handed module aModuleName have to re-run in that
	module's namespace?  Never with no app set -- one SessionTemps probe -- and
	not once it is running there, which is what stops the re-send recursing."

	(SessionTemps current at: #'GrailCurrentApp' otherwise: nil) isNil ifTrue: [^ false].
	^ self ___grailNamespace___ ~~ (self ___grailNamespaceOf___: aModuleName)

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailNeedsNamespaceOfClassKey___: aKey [
	"As ___grailNeedsNamespaceOf___:, for an entry point handed ``module.Class''."

	(SessionTemps current at: #'GrailCurrentApp' otherwise: nil) isNil ifTrue: [^ false].
	^ self ___grailNamespace___ ~~ (self ___grailNamespaceOfClassKey___: aKey)

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailNoteRebuildOf___: aModuleName instance: aModule dropped: droppedNames bound: boundNames [
	"Note what a rebuild in place of aModuleName does to its committed
	instance's globals -- the names it dropped
	(___dropGlobalsNotRebound___:name:ast:path:rebound:staleDefs:) and the ones
	its body stored -- until its vanished-class check passes
	(___loadModuleFromPath___:name: removes the note then).  A note that
	remains belongs to a refused rebuild: the install reads it, after its
	abort, to release what only those globals hold
	(___grailReleaseInstances___:heldBy:vanishing:)."

	| notes |
	notes := SessionTemps current at: #'GrailRefusedRebuilds' otherwise: nil.
	notes isNil ifTrue: [
		notes := Dictionary new.
		SessionTemps current at: #'GrailRefusedRebuilds' put: notes].
	notes at: aModuleName asString
		put: { aModule. IdentitySet withAll: (droppedNames collect: [:n | n asSymbol]). boundNames }

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailOwnedSourceFor___: aDeployedPath in: aGrailDir [
	"aGrailDir's own copy of the Grail source file aDeployedPath, when
	aDeployedPath is <some checkout>/src/python/<rel> of ANOTHER checkout and
	aGrailDir/src/python/<rel> exists; else nil.  The install's redeploy
	moves such a module to this checkout (___redeployPlanFor___:grailDir:).
	Each /src/python/ in the path is tried, outermost first, so a checkout
	that itself sits under some src/python/ directory still matches."

	| path marker gd from idx candidate |
	(aDeployedPath isNil or: [aGrailDir isNil]) ifTrue: [^ nil].
	path := aDeployedPath asString.
	gd := aGrailDir asString.
	marker := '/src/python/'.
	from := 1.
	[idx := path indexOfSubCollection: marker startingAt: from.
	 idx > 0] whileTrue: [
		candidate := gd , marker , (path copyFrom: idx + marker size to: path size).
		((GsFile existsOnServer: candidate) == true
			and: [(self ___sameSourcePath___: candidate as: path) not])
				ifTrue: [^ candidate].
		from := idx + 1].
	^ nil

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailPathOfChain___: aChain [
	"A chain of objects as Python sees it, and the last object it names:
	{ ``gemdb.root['jobs'][3].gen''. theGenerator }.  The anchor's name,
	then the member that holds each next Python-visible object.  Storage
	between two such objects (a dict's buckets, a collision bucket, a
	socket's GsSocket) has no Python name and is skipped."

	| out i last |
	out := WriteStream on: String new.
	out nextPutAll: (self ___grailAnchorName___: aChain first).
	i := 1.
	last := aChain first.
	[i < aChain size] whileTrue: [ | j label |
		j := i + 1.
		label := nil.
		[label isNil and: [j <= aChain size]] whileTrue: [
			label := self ___grailMemberLabelFrom___: (aChain at: i) to: (aChain at: j).
			label isNil ifTrue: [j := j + 1]].
		label isNil
			ifTrue: [i := aChain size]
			ifFalse: [
				out nextPutAll: label.
				last := aChain at: j.
				i := j]].
	^ { out contents. last }

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailPyTypeName___: obj [
	"obj's Python type name, type(obj).__name__ -- 'generator', not the
	Smalltalk 'PythonGenerator' -- falling back to the Smalltalk class name."

	^ ([(obj @env1:___pyMetaclass___) @env1:__name__]
		on: Error do: [:e | e return: obj class name]) asString

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailRawRefsOf___: obj do: aBlock [
	"Evaluate aBlock with each object obj references, read from its
	STORAGE rather than through its protocol: named instVars, the indexed
	part (or an NSC's members), and dynamic instVars.  Never keysAndValuesDo:
	-- on a module that runs code (sys.breakpoint is performed on read) --
	and dynamic instVar NAMES come from the primitive, so a class's own
	accessor overrides (__transient__, NativeModule's session slots) do not
	hide or invent any."

	| cls |
	cls := obj class.
	cls isBytes ifTrue: [^ self].
	1 to: cls instSize do: [:i | aBlock value: (obj instVarAt: i)].
	cls isNsc
		ifTrue: [obj do: [:each | aBlock value: each]]
		ifFalse: [
			cls isIndexable ifTrue: [
				1 to: obj _basicSize do: [:i | aBlock value: (obj _at: i)]]].
	(obj _instvarNamesAfter: obj namedSize) do: [:n |
		aBlock value: (obj dynamicInstVarAt: n)]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailReachableInstancesOf___: classes key: aKey [
	"The instances of classes (a class and everything below it,
	___grailClassTreeOf___:) that are still reachable in the repository, each
	as the GsSingleRefPathResult that shows how; an empty Array when none is;
	nil when that could not be settled -- too many to check, or the scan
	failed -- which a caller reads as inhabited.  aKey, the class's registry
	key, names it in the report.

	countInstances: alone answers how many instances are ON DISK, and an object
	nothing references any more stays on disk until a garbage collection
	reclaims it.  Measured on 4.0: an RcQueue removed from UserGlobals and
	committed still counted 1, and GsSingleRefPathFinder reported it dead.  So
	the instances are listed, and when there are any, that scan follows, which
	an install announces first (___grailScanReport___:): it can be the longest
	pause the install makes.  Each reads the whole repository.  The listing
	(fastListInstances:limit:, one aggressive pass) replaces the 2-thread
	countInstances: that every refusal used to make, so a refusal with nothing
	on disk costs what it did.  Measured on a 23 GB extent holding 7.5 GB (45M
	objects): countInstances: 5-7 s; the scan 2.3-4.4 s for dead objects and
	7-17 s for ones a deployed module's globals hold (___grailRefPathScan___:).

	Needs a clean transaction: the listing and the scan abort."

	| limit found total insts results live |
	limit := self ___grailInstanceScanLimit___.
	^ [ | ms |
		found := SystemRepository fastListInstances: classes limit: limit + 1.
		total := 0.
		insts := OrderedCollection new.
		1 to: found size by: 2 do: [:i |
			total := total + (found at: i).
			(found at: i + 1) do: [:o | o isCommitted ifTrue: [insts add: o]]].
		total > limit
			ifTrue: [
				self ___grailScanReport___: aKey , ': more than ' , limit printString
					, ' instances on disk, too many to check which are still reachable, so it counts as inhabited'.
				nil]
			ifFalse: [
				insts isEmpty
					ifTrue: [#()]
					ifFalse: [
						self ___grailScanReport___: aKey , ': ' , insts size printString
							, ' instance(s) on disk; scanning the repository for which are still reachable'.
						ms := Time millisecondsElapsedTime: [
							results := self ___grailRefPathScan___: insts asArray].
						live := (results reject: [:r | r isDead]) asArray.
						self ___grailScanReport___: aKey , ': ' , (results size - live size) printString
							, ' dead, ' , live size printString , ' reachable (scan ' , ms printString , ' ms)'.
						(live copyFrom: 1 to: (live size min: 3)) do: [:r |
							self ___grailScanReport___: aKey , ': one is held at '
								, (self ___grailHolderPathOf___: r)].
						live]]]
		on: Error do: [:e |
			self ___grailScanReport___: aKey , ': the instance check failed ('
				, (e messageText ifNil: [e class name]) asString , '), so it counts as inhabited'.
			e return: nil]

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailReadingNamespace___: aNamespace do: aBlock [
	"Evaluate aBlock with aNamespace as the one ___grailNamespace___ answers, from
	any session -- for reading the records of a module deployed in an app the
	session has not joined (___adoptRecordedInstanceOf___:).

	___grailInNamespace___:do: does that only when an app is set: with none,
	___grailNamespace___ answers UserGlobals whatever is pushed, which keeps the
	default namespace one SessionTemps probe.  So with no app set and another
	namespace wanted, aNamespace stands in as the current app for aBlock only,
	and the session is back outside every app after it, aBlock raising or not.
	aBlock must only read: it is not a join (___grailSetApp___:)."

	| temps |
	temps := SessionTemps current.
	(aNamespace == UserGlobals
		or: [(temps at: #'GrailCurrentApp' otherwise: nil) notNil])
			ifTrue: [^ self ___grailInNamespace___: aNamespace do: aBlock].
	temps at: #'GrailCurrentApp' put: aNamespace.
	^ [self ___grailInNamespace___: aNamespace do: aBlock]
		ensure: [temps removeKey: #'GrailCurrentApp' ifAbsent: []]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailRebaseClass___: aKey [
	"Perform the base change the import refuses (docs/Schema_Evolution_Design.md
	cut 4), moving the data across instead of stranding it.  aKey is
	``module.Class''.  Answers { classes rebased . instances moved . instances
	left behind }.  Runs in the CALLER's transaction and does not commit; the
	Python wrapper owns that, and needs a clean one because the instance
	enumeration is a repository scan.

	Order, and every step of it is load-bearing:

	  1. capture the instances of the old class AND of every class below it,
	     each as a NAME -> value map read through its old layout.  Positions
	     are about to be recomputed from a different parent, so a position is
	     not a durable way to carry a value across this operation;
	  2. reload the module with the refusal lifted for this key, which re-mints
	     the class against its new bases and rebuilds its subclasses;
	  3. changeClassTo: each captured instance -- the kernel operation Grail
	     already uses for ``obj.__class__ = C'' (object >> ___pyChangeClassOf:to:),
	     legal here because every PythonInstance-rooted class has the same
	     shape: indexable, no named instVars -- and write each captured value
	     at the position the NEW layout gives its name.

	An instance whose class the reload did NOT re-mint -- a subclass defined in
	another module, which this reload never reached -- is counted and left
	alone.  Importing that module is what rebuilds it, and it will be refused
	in its turn with its own key."

	| reg oldCls modName captured |
	(self ___grailNeedsNamespaceOfClassKey___: aKey) ifTrue: [
		^ self ___grailInNamespaceOfClassKey___: aKey do: [self ___grailRebaseClass___: aKey]].
	reg := self ___canonicalClassRegistry___.
	oldCls := reg at: aKey asString otherwise: nil.
	(oldCls isKindOf: Behavior) ifFalse: [
		^ ValueError @env1:___signal___:
			'no canonical class named ' , aKey asString , ' (the name is module.Class)'].
	modName := self ___grailModulePartOf___: aKey asString.
	captured := self ___grailCaptureSubtreeOf___: oldCls.
	self ___allowBaseChange___: aKey asString while: [
		self ___grailReloadModule___: modName].
	(reg at: aKey asString otherwise: nil) == oldCls ifTrue: [
		^ ValueError @env1:___signal___:
			'the rebuild left ' , aKey asString , ' on the same class: its bases did not change'].
	^ self ___grailRestoreCaptured___: captured module: modName mapping: nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailRebaseTargetFor___: anOldClass module: modName [
	"The class the reload re-minted in place of anOldClass, or nil when the
	reload did not reach it (a subclass from another module).  Matched by
	registry KEY: the old class is gone from the registry, so the key it held
	is the one whose class now has the same Python name and belongs to the
	rebuilt module."

	| reg nm prefix hit |
	reg := self ___canonicalClassRegistry___.
	nm := anOldClass name asString.
	prefix := modName asString , '.'.
	hit := nil.
	reg keysAndValuesDo: [:k :v | | ks |
		ks := k asString.
		((ks size > prefix size and: [(ks copyFrom: 1 to: prefix size) = prefix])
			and: [(ks copyFrom: prefix size + 1 to: ks size) = nm
			and: [(v isKindOf: Behavior) and: [v ~~ anOldClass]]]) ifTrue: [hit := v]].
	^ hit

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailRebuildsSessionState___: obj [
	"True for an object that holds a C pointer but rebuilds it in a later
	session: an SrePattern that kept its compileArgs recompiles on first use
	(the issue2-sre-ptr regression).  Every reachable committed CPointer on a
	development extent was one of these (measured 2026-10-04, 179 of 179)."

	| idx |
	obj class name == #SrePattern ifFalse: [^ false].
	idx := obj class allInstVarNames indexOf: #compileArgs.
	^ idx > 0 and: [(obj instVarAt: idx) notNil]

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailRecordNamespace___: aNamespace of: aModuleName [
	"Remember, for this session, which namespace module aModuleName was loaded
	into -- what ___grailNamespaceOf___: answers for it from now on."

	| map |
	(SessionTemps current at: #'GrailCurrentApp' otherwise: nil) isNil ifTrue: [^ self].
	map := SessionTemps current at: #'GrailModuleNamespaces' otherwise: nil.
	map isNil ifTrue: [
		map := KeyValueDictionary new.
		SessionTemps current at: #'GrailModuleNamespaces' put: map].
	map at: aModuleName asString put: aNamespace

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailRefPathScan___: objects [
	"One GsSingleRefPathFinder scan for objects (committed): an Array of
	GsSingleRefPathResult, each isDead or holding the path from a root down to
	its object, every object on the way named (the finder rebuilds the part it
	seeded from the roots' descendants).  Nothing goes to the log.

	Each pass reads the repository once.  A dead object takes one; a live one
	a pass per level above the roots' seeded descendants.  Measured on a 23 GB
	extent holding 7.5 GB (45M objects), under load 13: a deployed module's
	global (path length 7) took 4 passes and 12.1-12.6 s with the default
	seeding, 6 passes and 17.1-17.9 s with it off; a dead object 2.3-3.3 s."

	^ (GsSingleRefPathFinder
		newForSearchObjects: objects
		withMaxThreads: nil
		waitForLock: nil
		pageBufSize: nil
		percentCpuLimit: nil
		maxLimitSetDescendantObjs: nil
		maxLimitSetDescendantLevels: nil
		printToLog: false) runScan buildResultObjects

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailRefusalDetail___: aRefused [
	"For a commit GemStone refused because of aRefused: a tuple (path,
	sentence) -- ``gemdb.root['jobs'] (a generator) holds a Semaphore, which
	GemStone never commits'' -- or nil when no path is found.  Never
	signals: it runs inside the refusal's handler."

	^ [ | chain kind |
		chain := self ___grailRefusalPathTo___: aRefused.
		chain isNil
			ifTrue: [nil]
			ifFalse: [
				kind := (self ___grailSessionBoundKind___: aRefused)
					ifNil: ['a ' , aRefused class name].
				tuple
					with: (str withAll: ((self ___grailPathOfChain___: chain) at: 1))
					with: (str withAll: (self ___grailDescribeChain___: chain) , ' holds ' , kind)]]
		on: Error do: [:e | e return: nil]

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailRefusalPathTo___: aRefused [
	"After a commit refusal (TransactionError 2407), find where aRefused is
	held, as an Array from a nameable anchor (___grailIsPathAnchor___:) down
	to aRefused, or nil.  Runs only on the failing path, so a successful
	commit never pays for it.

	It climbs BACKWARD, one in-memory reference scan per level
	(SystemRepository listReferencesInMemory:), and keeps only referrers that
	answer isCommitted.  That is the mark the failed flush leaves: the objects
	the commit was writing read as committed until the abort (measured on
	4.0), while stack temporaries and session caches never do, so they drop
	out.  A forward walk from System _writtenObjects cannot be used here for
	the same reason -- every new object it would follow now reads as
	committed."

	"Each referrer it considers is also recorded, up to 200 lines, in
	SessionTemps #GrailRefusalTrace: the gemdb phase of run_tests.sh found
	no path in 2 of 5 full runs and always found it alone, and the record is
	what the next miss will be read from."
	| frontier parents seen dbg |
	dbg := OrderedCollection new.
	SessionTemps current at: #GrailRefusalTrace put: dbg.
	frontier := Array with: aRefused.
	parents := IdentityKeyValueDictionary new.
	seen := IdentitySet with: aRefused.
	1 to: 24 do: [:level | | refs nextFrontier |
		refs := SystemRepository listReferencesInMemory: frontier.
		nextFrontier := OrderedCollection new.
		1 to: frontier size do: [:i | | child |
			child := frontier at: i.
			(refs at: i) do: [:ref |
				dbg size < 200 ifTrue: [dbg add: (String new
					addAll: 'L'; addAll: level printString; addAll: ' ';
					addAll: child class name; addAll: '<-'; addAll: ref class name;
					addAll: ' committed='; addAll: ref isCommitted printString;
					addAll: ' seen='; addAll: (seen includes: ref) printString;
					yourself)].
				((seen includes: ref) not
					and: [ref isSpecial not
					and: [ref isCommitted]]) ifTrue: [
						seen add: ref.
						parents at: ref put: child.
						(self ___grailIsPathAnchor___: ref) ifTrue: [
							^ self ___grailChainDownFrom___: ref parents: parents].
						nextFrontier add: ref]]].
		nextFrontier isEmpty ifTrue: [^ nil].
		frontier := nextFrontier asArray].
	^ nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailRefuseVanishedClasses___: aModuleName [
	"A class the PREVIOUS deployment of this module defined, and the body that
	has just run does not, is refused (docs/Schema_Evolution_Design.md cut 4).
	Forgetting it silently leaves its instances in the repository -- reachable
	through whatever holds them, named by nothing in the source -- which is the
	``references to objects the user does not have in their schema'' this cut
	exists to prevent.

	Detection needs no scan.  The registry is keyed ``module.Class'' and
	___mintedThisLoad___: holds every key THIS body execution bound (the
	identity-reuse branch registers as well as the mint branch, which is why it
	can be read this way).  A key carrying this module's prefix that the run
	did not bind names a class the source no longer defines.

	The answer is gemdb.schema.drop_class, which succeeds at once when nothing
	is stored against the class and refuses with a count when something is --
	or a module-level __renamed__, when the class was renamed rather than
	removed.

	Skipped when the run bound NOTHING: that is indistinguishable from a
	registry that is not in play at all, and refusing there would fail an
	import over a question this method cannot answer."

	| prefix minted reg vanished names state |
	(self ___vanishedAllowed___: aModuleName) ifTrue: [^ self].
	"An UNCHANGED source cannot have stopped defining a class.  A run whose
	source hashed equal to the committed one (state #match: an app __main__
	re-run) binds a class its probe finds without minting it, and does not run
	a class statement in a branch it does not take this time; either way the
	class is still in the source.  Measured (P4.6b): a re-run that reused every
	class but one built afresh -- its module-level ``if'' newly taken --
	refused every reused class as vanished."
	state := SessionTemps current at: #'GrailModuleHashState' otherwise: nil.
	(state notNil and: [(state at: aModuleName asString asSymbol otherwise: nil) == #'match'])
		ifTrue: [^ self].
	minted := self ___mintedThisLoad___: aModuleName.
	minted isEmpty ifTrue: [^ self].
	prefix := aModuleName asString , '.'.
	reg := self ___canonicalClassRegistry___.
	vanished := OrderedCollection new.
	reg keysAndValuesDo: [:k :v | | ks tail |
		ks := k asString.
		(ks size > prefix size and: [(ks copyFrom: 1 to: prefix size) = prefix]) ifTrue: [
			"The tail must be a bare class name.  A registry key is
			``<module>.<Class>'', and a SUBMODULE's keys carry this module's
			name as their prefix too -- ``collections.abc.Awaitable'' begins
			with ``collections.'' -- so without this every class of every
			submodule looked as though the package had stopped defining it.
			Measured the hard way: 103 corpus regressions and 113 suite
			errors, all of them this one line."
			tail := ks copyFrom: prefix size + 1 to: ks size.
			"A class built by a CALL (``module.Name()'', ___builtSubclassOf:...)
			is not a class statement, and is not refused: ___dropUnbuiltClasses___:
			forgets one the body stopped building."
			(((tail includes: $.) not and: [(minted includes: ks) not])
				and: [(v isKindOf: Behavior) and: [(tail endsWith: '()') not]]) ifTrue: [vanished add: ks]]].
	vanished isEmpty ifTrue: [^ self].
	"Recorded, as a refused base change is, so the session that owns a clean
	transaction -- an install's redeploy -- can drop the classes no stored
	object depends on and rebuild (___grailDropUninhabitedVanishedClasses___)."
	SessionTemps current at: #'GrailVanishedClasses' put: vanished asArray.
	names := ''.
	vanished asSortedCollection do: [:n |
		names := names isEmpty ifTrue: [n] ifFalse: [names , ', ' , n]].
	^ ImportError @env1:___signal___:
		'module ' , aModuleName asString , ' no longer defines ' , names ,
		', and instances of it stay in the repository: run ' ,
		'gemdb.schema.drop_class for each (it refuses while any instance exists), ' ,
		'or gemdb.schema.rename_class when the class was renamed rather than removed'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailReleaseInstances___: live heldBy: notes vanishing: classes [
	"Can the instances in live -- GsSingleRefPathResults of reachable instances
	of classes a refused rebuild stopped defining -- be released by doing now
	what that rebuild does to its module's globals?  If so, do it, commit it,
	and answer true; otherwise leave the repository as it was and answer false.
	classes maps each vanished class to its registry key.

	notes (___grailNoteRebuildOf___:instance:dropped:bound:) has, per refused
	module, the globals its rebuild dropped and the ones its body stored.  An
	instance qualifies when the path that reaches it ends in such a module and
	leaves it by one of those globals: the rebuild drops that global or gives
	it a new value, and the instance goes with the old one.  A global the
	rebuild keeps -- one something else stored into the module, or
	__persistent__ -- would hold the instance after the rebuild too, and so
	does any path that does not end in the module (gemdb.root['x']).

	The scan finds ONE path per object, and another may remain.  So the
	globals go -- every one the rebuild dropped, and each re-bound one a path
	named -- the change is committed, and the instances are scanned again.
	One still reachable is taken through the same steps, for as long as its new
	path qualifies too: threading's main thread was held by threading._MainThread
	and, once that was gone, by the dict threading._active.  If any path does
	not qualify, the globals are put back and that is committed.
	Either way the rebuild itself still runs afterwards, from the source.

	An instance that a vanished class holds itself, as a class attribute, goes
	when the class does.  So the vanished classes are forgotten with the globals
	then, and put back with them.  Measured: importlib._bootstrap_external's
	_Posix held the one _PosixEnviron, and an install refused the module when
	both went."

	| saved left released forgotten |
	(notes isNil or: [notes isEmpty]) ifTrue: [^ false].
	saved := OrderedCollection new.
	forgotten := #().
	left := live.
	released := false.
	[ | clear count byClass |
	clear := self ___grailReplacedGlobalsHolding___: left notes: notes vanishing: classes.
	count := saved size.
	byClass := false.
	clear isNil ifFalse: [
		byClass := forgotten isEmpty and: [
			left anySatisfy: [:res | (Array withAll: res) anySatisfy: [:each | classes includesKey: each]]].
		module ___withPersistentGlobalStores___: [
			clear keysAndValuesDo: [:m :drop | | pairs |
				pairs := m ___storedGlobalPairs___.
				1 to: pairs size by: 2 do: [:j | | n |
					n := (pairs at: j) asSymbol.
					((drop includes: n) and: [
						(saved anySatisfy: [:each | (each at: 1) == m and: [(each at: 2) == n]]) not]) ifTrue: [
							saved add: { m. n. pairs at: j + 1 }.
							m dynamicInstVarAt: n put: _remoteNil]]]].
		byClass ifTrue: [forgotten := self ___grailForgetVanishedClasses___: classes]].
	"Nothing more to release, and something still holds an instance."
	(saved size = count and: [byClass not])
		ifTrue: [false]
		ifFalse: [
			System commitTransaction
				ifFalse: [
					System abortTransaction.
					"The abort has put the classes back."
					byClass ifTrue: [forgotten := #()].
					false]
				ifTrue: [ | names |
					names := ((count + 1 to: saved size) collect: [:k | | each |
						each := saved at: k.
						(notes keys detect: [:key | ((notes at: key) at: 1) == (each at: 1)] ifNone: ['?'])
							, '.' , (each at: 2)]) asArray.
					self ___grailScanReport___: 'released ' , names size printString
						, ' global(s) the refused rebuild drops or re-binds ('
						, (names inject: '' into: [:acc :n | acc isEmpty ifTrue: [n] ifFalse: [acc , ', ' , n]])
						, ')' , (byClass ifTrue: [', and the vanished classes'] ifFalse: ['']) , '; scanning again'.
					left := [self ___grailRefPathScan___: (left collect: [:r | r searchOop]) asArray]
						on: Error do: [:e | e return: nil].
					left notNil and: [
						left := left reject: [:r | r isDead].
						released := left isEmpty.
						released not]]]] whileTrue.
	released ifTrue: [
		self ___grailScanReport___: 'every instance is released'.
		^ true].
	(saved isEmpty and: [forgotten isEmpty]) ifTrue: [^ false].
	module ___withPersistentGlobalStores___: [
		saved do: [:each | (each at: 1) dynamicInstVarAt: (each at: 2) put: (each at: 3)]].
	forgotten do: [:restore | restore value].
	System commitTransaction ifFalse: [System abortTransaction].
	self ___grailScanReport___: 'an instance is still reachable another way'
		, ((left isNil or: [left isEmpty]) ifTrue: [''] ifFalse: [
			', at ' , (self ___grailHolderPathOf___: left first)])
		, ', so what was released is put back'.
	^ false

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailReloadModule___: modName [
	"Re-execute a deployed module's body from its source, for the schema
	commands.  The module instance comes from the canonical registry (it need
	not be in this session's sys.modules), and reload: is the supported
	re-execution path."

	| mod |
	(self ___grailNeedsNamespaceOf___: modName) ifTrue: [
		^ self ___grailInNamespaceOf___: modName do: [self ___grailReloadModule___: modName]].
	mod := self ___canonicalModules___ at: modName otherwise: nil.
	mod isNil ifTrue: [mod := (self @env1:modules) at: modName asSymbol otherwise: nil].
	mod isNil ifTrue: [
		^ ValueError @env1:___signal___:
			'module ' , modName , ' is not deployed in this repository, so there is nothing to rebuild it from'].
	^ (importlib @env1:instance) @env1:reload: mod

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailRelocateModule___: aModuleName [
	"gemdb.modules.relocate: the deployed module aModuleName now lives in a
	different file, and is the SAME module.  The NEXT import of that name from
	a new file rebuilds it in place -- its classes keep their identity and
	their instances -- and records the new location, whether its source
	changed (the source-path refusal is lifted) or not (it is rebuilt rather
	than warm-bound, ___relocatesUnchanged___:to:); the caller's commit
	publishes it.  A session-local flag,
	like the base-change allowance gemdb.schema.rebase uses, and writes
	nothing, so it needs no clean transaction.  Refuses a name with nothing
	deployed, which is almost certainly a typo."

	| st allowed |
	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [self ___grailRelocateModule___: aModuleName]].
	(self ___deployedSourcePathOf___: aModuleName) isNil ifTrue: [
		^ ValueError @env1:___signal___:
			'no module named ' , aModuleName asString , ' is deployed from a file in this repository, so there is nothing to relocate'].
	st := SessionTemps current.
	allowed := st at: #'GrailModulePathChangeAllowed' otherwise: nil.
	allowed isNil ifTrue: [allowed := Set new. st at: #'GrailModulePathChangeAllowed' put: allowed].
	allowed add: aModuleName asString.
	^ true

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailRemovedStdlibSource___: aDeployedPath in: aGrailDir [
	"Whether aDeployedPath is a file of Grail's stdlib, <some checkout>/
	src/python/stdlib/<rel>, that aGrailDir does not have: no aGrailDir/
	src/python/stdlib/<rel>, for any src/python/stdlib/ in the path.  Whether
	aDeployedPath itself still exists does not matter: it may be another
	checkout's, and this Grail is the one being installed.  The install's
	redeploy forgets such a module (___redeployPlanFor___:grailDir:, #2820)."

	| path marker gd from idx found |
	(aDeployedPath isNil or: [aGrailDir isNil]) ifTrue: [^ false].
	path := aDeployedPath asString.
	gd := aGrailDir asString.
	marker := '/src/python/stdlib/'.
	from := 1.
	found := false.
	[idx := path indexOfSubCollection: marker startingAt: from.
	 idx > 0] whileTrue: [
		found := true.
		(GsFile existsOnServer: gd , marker , (path copyFrom: idx + marker size to: path size)) == true
			ifTrue: [^ false].
		from := idx + 1].
	^ found

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailRenameCanonicalClass___: aKey to: newName [
	"Rename a persistent class, moving its instances onto the class the new
	source defines.  aKey is ``module.OldName'', newName the bare new name.
	Answers { classes moved . instances moved . instances left behind }.

	Why this is a COMMAND and not a declaration, unlike the attribute rename of
	cut 3: GemStone 4.0 refuses to rename a class at all -- measured,
	``illegal attempt to change name of a Module'' from Behavior >> name: with
	either a String or a Symbol -- so the class object cannot simply be re-keyed
	and reused under the new name the way a slot position is relabelled.  The
	new class has to be MINTED by the new source and every instance moved onto
	it, which is a repository scan that must own its transaction.  That is the
	same line the rest of this design draws: a declaration does what is free, a
	command does what writes instances.

	The module is reloaded with the vanished-class refusal lifted -- the old
	name really has gone from the source, and this is the operation that says
	what becomes of its data."

	| reg oldCls modName newKey captured result |
	(self ___grailNeedsNamespaceOfClassKey___: aKey) ifTrue: [
		^ self ___grailInNamespaceOfClassKey___: aKey do: [self ___grailRenameCanonicalClass___: aKey to: newName]].
	reg := self ___canonicalClassRegistry___.
	oldCls := reg at: aKey asString otherwise: nil.
	(oldCls isKindOf: Behavior) ifFalse: [
		^ ValueError @env1:___signal___:
			'no canonical class named ' , aKey asString , ' (the name is module.Class)'].
	(newName asString includes: $.) ifTrue: [
		^ ValueError @env1:___signal___:
			'the new name is a bare class name, not a dotted one: ' , newName asString].
	modName := self ___grailModulePartOf___: aKey asString.
	newKey := modName , '.' , newName asString.
	captured := self ___grailCaptureSubtreeOf___: oldCls.
	self ___allowVanished___: modName while: [
		self ___grailReloadModule___: modName].
	((reg at: newKey otherwise: nil) isKindOf: Behavior) ifFalse: [
		^ ValueError @env1:___signal___:
			'the reloaded source does not define ' , newKey ,
			': add the renamed class to the module first, then run this'].
	result := self ___grailRestoreCaptured___: captured module: modName
		mapping: (Array with: (Array with: oldCls with: (reg at: newKey))).
	"The old name leaves the schema, or the very next import of this source is
	refused again for a class whose data has already moved."
	reg removeKey: aKey asString ifAbsent: [].
	(UserGlobals at: #'GrailCanonicalClassSet' otherwise: nil) ifNotNil: [:bag |
		[bag removeAll: (Array with: oldCls)] on: Error do: [:e | e return: nil]].
	^ result

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailReplacedGlobalsHolding___: live notes: notes vanishing: classes [
	"The globals to release so that nothing holds the instances in live, by
	module, or nil when the path to one of them does not qualify (see
	___grailReleaseInstances___:heldBy:vanishing:, the only caller).  For an
	instance that a vanished class holds, they are the globals the rebuild of
	the class's module dropped."

	| clear |
	clear := IdentityKeyValueDictionary new.
	live do: [:res | | path i m note held |
		path := Array withAll: res.
		held := path detect: [:each | classes includesKey: each] ifNone: [nil].
		held isNil ifFalse: [ | key |
			key := classes at: held.
			note := notes at: (key copyFrom: 1 to: (key findLast: [:ch | ch == $.]) - 1) ifAbsent: [nil].
			note isNil ifTrue: [^ nil].
			clear at: (note at: 1) ifAbsent: [clear at: (note at: 1) put: (IdentitySet withAll: (note at: 2))]]
		ifTrue: [
		i := path size - 1.
		[i >= 1 and: [((path at: i) isKindOf: module) not]] whileTrue: [i := i - 1].
		i < 1 ifTrue: [^ nil].
		m := path at: i.
		note := notes detect: [:each | (each at: 1) == m] ifNone: [nil].
		note isNil ifTrue: [^ nil].
		"The module's next step is a global's value -- or, past 255 globals,
		the spill holder that keeps the rest (module >> ___storeNewGlobal___:put:)."
		held := self ___grailGlobalsOf___: m holding: (path at: i + 1).
		(held isEmpty and: [i + 2 <= path size])
			ifTrue: [held := self ___grailGlobalsOf___: m holding: (path at: i + 2)].
		held isEmpty ifTrue: [^ nil].
		(held allSatisfy: [:n | ((note at: 2) includes: n) or: [(note at: 3) includes: n]])
			ifFalse: [^ nil].
		(clear at: m ifAbsent: [clear at: m put: (IdentitySet withAll: (note at: 2))]) addAll: held]].
	^ clear

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailRestoreCaptured___: captured module: modName mapping: explicitOrNil [
	"Put each captured instance on the class that replaced its own and write
	its values back BY NAME, at whatever position the new layout gives them.
	explicitOrNil is a list of { oldClass . newClass } pairs for a class whose
	NAME changed, which cannot be matched by name; everything else is matched
	by ___grailRebaseTargetFor___:module:.

	A name the new layout has no position for becomes a per-object attribute
	rather than being dropped -- the same rule a name the class stops assigning
	follows (cut 1), so a rebuild that also removes an attribute loses nothing
	silently.  Answers { classes . instances moved . instances left behind }."

	| moved leftBehind classesTouched |
	moved := 0. leftBehind := 0.
	classesTouched := IdentitySet new.
	captured do: [:triple | | inst oldC target lay |
		inst := triple at: 1.
		oldC := triple at: 2.
		target := nil.
		explicitOrNil isNil ifFalse: [
			explicitOrNil do: [:pair | (pair at: 1) == oldC ifTrue: [target := pair at: 2]]].
		target isNil ifTrue: [
			target := self ___grailRebaseTargetFor___: oldC module: modName].
		target isNil
			ifTrue: [leftBehind := leftBehind + 1]
			ifFalse: [
				classesTouched add: oldC.
				inst changeClassTo: target.
				inst size: 0.
				lay := (target class whichClassIncludesSelector: #'___pySlotLayout___' environmentId: 1) isNil
					ifTrue: [#()]
					ifFalse: [(target perform: #'___pySlotLayout___' env: 1) asArray].
				(triple at: 3) do: [:pair | | n v pos |
					n := pair at: 1. v := pair at: 2.
					pos := lay indexOf: n.
					pos > 0
						ifTrue: [
							pos > inst _basicSize ifTrue: [inst size: pos].
							inst at: pos put: v]
						ifFalse: [inst dynamicInstVarAt: n put: v]].
				moved := moved + 1]].
	^ Array with: classesTouched size with: moved with: leftBehind

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailScanReport___: aString [
	"Report a step of an instance check (___grailReachableInstancesOf___:key:,
	___grailReleaseInstances___:heldBy:vanishing:) to whoever asked for it -- an install's
	redeploy sets SessionTemps #GrailInstanceScanReport to a one-argument block
	-- and to no one otherwise."

	(SessionTemps current at: #'GrailInstanceScanReport' otherwise: nil)
		ifNotNil: [:block | block value: aString]

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailSessionBoundFrom___: aRoot written: writtenSet limit: maxObjects [
	"Breadth-first from aRoot over what a commit would make persistent:
	every reference to an object not yet committed, or to a committed
	object in writtenSet.  An unwritten committed object cannot reference
	anything new, so stopping there bounds the walk to this transaction's
	new closure (about 0.75 us per object, docs/App_Namespaces_Design.md
	§6.2).  Answers an OrderedCollection of finding strings, one per
	session-bound object, which is not descended into.

	The queue is INDEXED, never removeFirst: an OrderedCollection's
	removeFirst made the old walk quadratic (1.25M objects: 74 s, against
	0.92 s indexed)."

	| queue next visited parents findings |
	queue := OrderedCollection with: aRoot.
	visited := IdentitySet with: aRoot.
	parents := IdentityKeyValueDictionary new.
	findings := OrderedCollection new.
	next := 1.
	[next <= queue size] whileTrue: [ | obj |
		next > maxObjects ifTrue: [
			findings add: '... deploy_check truncated at ' , maxObjects printString , ' objects'.
			^ findings].
		obj := queue at: next.
		next := next + 1.
		((obj ~~ aRoot) and: [self ___deploySessionBound___: obj])
			ifTrue: [ | finding |
				"One line per path: a generator holds two Semaphores."
				finding := (self ___grailDescribeChain___: (self ___grailChainTo___: obj parents: parents))
					, ' -> ' , (self ___deployDescribe___: obj).
				(findings includes: finding) ifFalse: [findings add: finding]]
			ifFalse: [
				(self ___grailWalkStopsAt___: obj) ifFalse: [
					self ___grailRawRefsOf___: obj do: [:ref |
						((self ___grailWalkFollows___: ref written: writtenSet)
							and: [(visited includes: ref) not]) ifTrue: [
								visited add: ref.
								parents at: ref put: obj.
								queue add: ref]]]]].
	^ findings

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailSessionBoundKind___: obj [
	"What makes obj session-bound, as a phrase for an error message, or nil
	(docs/App_Namespaces_Design.md §6.1): an instance of an
	instancesNonPersistent class, which the kernel refuses at commit
	(TransactionError 2407); an open socket or file, or a C pointer, which
	commit and are dead in a later session."

	obj class instancesNonPersistent ifTrue: [
		^ 'a ' , obj class name , ', which GemStone never commits'].
	(obj isKindOf: GsSocket) ifTrue: [
		^ 'an open socket (' , obj class name , '), dead in a later session'].
	(obj isKindOf: GsFile) ifTrue: [
		^ 'an open file (GsFile), dead in a later session'].
	((obj isKindOf: CPointer) or: [obj isKindOf: CByteArray]) ifTrue: [
		^ 'a C pointer (' , obj class name , '), NULL in a later session'].
	^ nil

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailSessionNamespacesDo___: aBlock [
	"Evaluate aBlock with each namespace this session reads from -- the shared
	base (UserGlobals), then the current app's if one is set -- each bound as
	the current namespace.  For the walks over EVERY deployed class or module
	(restoring metaclass and MI records, the class census, the schema report,
	the subclass walk), which have to see the stdlib's classes as well as the
	app's.  With no app set this is one evaluation, in UserGlobals."

	| app |
	app := SessionTemps current at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifTrue: [^ aBlock value: UserGlobals].
	self ___grailInNamespace___: UserGlobals do: [aBlock value: UserGlobals].
	self ___grailInNamespace___: app do: [aBlock value: app]

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailSetApp___: aName [
	"gemdb.use_namespace(name), and the launcher's --namespace /
	GEMDB_NAMESPACE: make app aName current for the rest of the session
	(docs/App_Namespaces_Design.md §4).

	Refused once it can no longer hold for the whole session: when a DIFFERENT
	app is already set, or when a module that would belong to an app -- one not
	shipped with Grail -- is already in sys.modules.  That module was loaded
	into the default namespace, so its classes would sit outside the app the
	rest of the program runs in.  Grail's own modules (gemdb among them) are
	shared and do not count, and neither does __main__, whose own first
	statements are what call this.  Setting the current app again is a no-op.

	Called from a top file run by runPath: or runModule:, it gives the file's
	globals to the namespace (___mainToRestartIn___:)."

	| appName current offenders main |
	appName := aName asString.
	appName isEmpty ifTrue: [^ ValueError @env1:___signal___: 'a namespace name must not be empty'].
	current := self ___grailCurrentAppName___.
	current = appName ifTrue: [^ self ___grailNamespace___].
	current isNil ifFalse: [
		^ RuntimeError @env1:___signal___: 'this session is already in namespace ''' , current ,
			'''; a namespace is chosen once per session, before its modules are imported'].
	offenders := SortedCollection new.
	(self @env1:modules) keysAndValuesDo: [:k :m |
		| file |
		file := [m @env0:dynamicInstVarAt: #'__file__'] on: Error do: [:e | nil].
		(k asString ~= '__main__'
			and: [(file isKindOf: CharacterCollection)
			and: [(self ___grailSharedSource___: file) not]])
				ifTrue: [offenders add: k asString]].
	offenders isEmpty ifFalse: [
		^ RuntimeError @env1:___signal___: 'use_namespace(''' , appName ,
			''') must come before the program''s modules are imported; already imported: ' ,
			(offenders asArray inject: '' into: [:acc :each |
				acc isEmpty ifTrue: [each] ifFalse: [acc , ', ' , each]])].
	main := self ___mainToRestartIn___: appName.
	main isNil ifFalse: [
		^ GrailMainRestart new appName: appName; moduleClass: main class; signal].
	^ self ___grailUseApp___: appName

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailSharedSource___: aPathOrNil [
	"Is aPathOrNil one of the sources that ship with Grail -- under
	grailDir/src/python/ -- and so belongs to the shared base?  Unlike
	___bundledRuntimeSource___:, the vendored CPython test corpus counts: it
	ships with Grail too.  nil (an in-memory module) and an unknown grailDir
	answer false."

	| gd |
	aPathOrNil isNil ifTrue: [^ false].
	gd := self grailDir.
	gd isNil ifTrue: [^ false].
	^ aPathOrNil asString beginsWith: gd asString , '/src/python/'

]

{ #category : 'Grail-Configuration' }
importlib class >> ___grailTmpIndex___ [
	"The N in /tmp/Grail<N>.  Taken from the trailing digits of the GemStone
	USER (Claude0..Claude3), because the concurrently-running gems are what
	must not collide and they differ by user -- one stone, one netldi, four
	users.  Falls back to the trailing digits of the checkout directory
	(Grail-1 -> 1), then to 0.

	CI logs in as DataCurator from a single checkout, so it lands on 0 and
	has nothing to collide with."

	| n |
	n := self ___trailingDigitsOf___:
		([System myUserProfile userId asString]
			on: Error do: [:ex | ex return: '']).
	n isEmpty ifFalse: [^ n].
	n := self ___trailingDigitsOf___: (self ___lastPathComponentOf___: self grailDir).
	n isEmpty ifFalse: [^ n].
	^ '0'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___grailUninhabitedClassKeys___: keys [
	"The keys, of those in keys, whose class no stored object depends on: no
	instance of the registered class, nor of any class below it -- the
	registry's subtree (___grailSlotSubtree___, every namespace the session
	reads) and every Smalltalk subclass, so a method-local class is counted
	too.  The base-change refusal protects stored instances; with none, the
	rebuild against the new bases strands nothing, and an install rebuilds it
	rather than leaving every application session to be refused.  The
	vanished-class refusal is the same, and so is its answer
	(___grailDropUninhabitedVanishedClasses___).

	Measured case: Grail c8cbc92 shipped its own email.message, with
	EmailMessage(Message); later releases ship CPython's, with Message <-
	MIMEPart <- EmailMessage. A database that imported email under c8cbc92
	(GemDB's web app does, through flask) was refused on its first import
	after the upgrade, though nothing stored an EmailMessage.

	Repository scans (___grailReachableInstancesOf___:key:), so it needs a
	clean transaction, and answers nothing without one: the refusal then
	stands.  It runs only on a refusal, once per changed class.  An instance
	nothing references any more counts as none: the count alone read it as
	inhabited until a garbage collection reclaimed it."

	| reg result |
	System needsCommit ifTrue: [^ #()].
	reg := self ___canonicalClassRegistry___.
	result := OrderedCollection new.
	keys do: [:k | | cls live |
		cls := reg at: k asString otherwise: nil.
		(cls isKindOf: Behavior) ifTrue: [
			live := self ___grailReachableInstancesOf___: (self ___grailClassTreeOf___: cls)
				key: k asString.
			(live notNil and: [live isEmpty]) ifTrue: [result add: k asString]]].
	^ result

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___grailUseApp___: aNameOrNil [
	"Make app aNameOrNil's namespace current for this session -- nil returns to
	the default, UserGlobals -- creating the app if it does not exist.  Answers
	the namespace.

	The UNCHECKED switch: tests use it to move between namespaces in one
	session.  gemdb.use_namespace goes through ___grailSetApp___:, which refuses a
	switch the session can no longer make coherently.  Either way the
	session's record of which namespace each loaded module went to is
	dropped, since it described the previous app."

	| ns temps |
	temps := SessionTemps current.
	temps removeKey: #'GrailModuleNamespaces' ifAbsent: [].
	temps removeKey: #'GrailNamespaceStack' ifAbsent: [].
	aNameOrNil isNil ifTrue: [
		temps removeKey: #'GrailCurrentApp' ifAbsent: [].
		^ UserGlobals].
	ns := self ___grailAppNamed___: aNameOrNil create: true.
	temps at: #'GrailCurrentApp' put: ns.
	^ ns

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailWalkFollows___: ref written: writtenSet [
	"Would a commit write ref?  Yes when it is new, or committed and
	written in this transaction."

	ref isNil ifTrue: [^ false].
	ref isSpecial ifTrue: [^ false].
	^ ref isCommitted not or: [writtenSet includes: ref]

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailWalkStopsAt___: obj [
	"Objects whose references the walk does not follow: code (classes and
	methods are committed by the deploy itself), bytes (no references),
	DbTransient instances (their slots are never committed), a compiled
	pattern that rebuilds its C pointer (___grailRebuildsSessionState___:),
	and a continuation, which durable execution commits on purpose."

	| cls |
	(obj isKindOf: Behavior) ifTrue: [^ true].
	(obj isKindOf: GsNMethod) ifTrue: [^ true].
	cls := obj class.
	cls isBytes ifTrue: [^ true].
	cls instancesDbTransient ifTrue: [^ true].
	(self ___grailRebuildsSessionState___: obj) ifTrue: [^ true].
	((obj isKindOf: GsProcess) and: [obj isContinuation]) ifTrue: [^ true].
	^ false

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailWritten___: v in: writtenSet [
	"Has this transaction written v, or storage directly under it (a dict's
	collision buckets, a collection's backing array)?"

	(writtenSet includes: v) ifTrue: [^ true].
	self ___grailRawRefsOf___: v do: [:ref |
		(ref notNil and: [ref isSpecial not and: [writtenSet includes: ref]]) ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailWrittenClassContainersOf___: aModuleName written: writtenSet [
	"The other half of the audit (docs/Persistent_Modules_and_Classes.md
	§8.2): a COMMITTED class-body container -- a dict, list or set a class of
	aModuleName binds in its body -- that this transaction has written.
	``Cls._cache[k] = v'' mutates the committed object in place, so it dirties
	the transaction and, once committed, every other session sees it and can
	conflict on it.  Reported as it happens, not for every container a body
	binds: frameworks fill class-level dicts deliberately at class creation.
	Written means the container itself or one of its buckets.  A name in the
	class's __transient__ is a per-session copy and never reported."

	| out |
	out := OrderedCollection new.
	self ___grailSessionNamespacesDo___: [:ns | | reg |
		reg := ns at: #'GrailCanonicalClasses' otherwise: nil.
		reg isNil ifFalse: [
			reg do: [:cls |
				((cls isKindOf: Behavior)
					and: [([cls @env1:__module__] on: Error do: [:e | e return: nil]) = aModuleName asString])
						ifTrue: [self ___grailWrittenContainersOfClass___: cls written: writtenSet into: out]]]].
	^ out

]

{ #category : 'Grail-Deploy Audit' }
importlib class >> ___grailWrittenContainersOfClass___: aClass written: writtenSet into: findings [
	"___grailWrittenClassContainersOf___:written: for one class: its OWN
	class-body attributes, from both homes (the 'Grail-Class Attrs'
	accessors and the ___dynInstVars___ holder)."

	| names meta holder transient qual |
	names := Set new.
	meta := aClass class.
	(meta selectorsForEnvironment: 1) do: [:sel |
		((meta categoryOfSelector: sel environmentId: 1) = #'Grail-Class Attrs'
			and: [sel numArgs = 0]) ifTrue: [names add: sel]].
	holder := [aClass @env1:___dynInstVars___] on: Error do: [:e | e return: nil].
	holder isNil ifFalse: [names addAll: (holder _instvarNamesAfter: holder namedSize)].
	transient := (meta includesSelector: #'___pyTransientClassAttrs___' environmentId: 1)
		ifTrue: [aClass @env1:___pyTransientClassAttrs___]
		ifFalse: [#()].
	qual := ([aClass @env1:__qualname__] on: Error do: [:e | e return: aClass name]) asString.
	(names asSortedCollection: [:a :b | a asString <= b asString]) do: [:sym | | v |
		(transient includes: sym) ifFalse: [
			v := aClass @env1:___grailOwnClassAttr___: sym asString.
			((self ___grailIsMutableContainer___: v)
				and: [v isCommitted
				and: [self ___grailWritten___: v in: writtenSet]]) ifTrue: [
					findings add: ([aClass @env1:__module__] on: Error do: [:e | e return: '?']) asString
						, '.' , qual , '.' , sym asString
						, ' (' , (self ___grailArticled___: (self ___grailPyTypeName___: v)) , ')'
						, ' -> committed class-body container written by this transaction;'
						, ' name it in __transient__ to keep it per session']]].
	^ findings

]

{ #category : 'Grail-MI Merge' }
importlib class >> ___has___: aName of: aBase givenTo: aClass [
	"Whether aClass holds for aName just what aBase, the first class of its MRO to
	have the name, or nil, would give it (___give___:of:to:), and nothing of
	another's.  aClass holds nothing when its superclass chain leads to aBase.

	Of the methods compiled on either, not the dispatchers over them.  A class
	type() made may have no dictionary of those.  Two classes one function made
	hold methods of one text, so a copy of the right one's is told by the class
	it names too (___definingClassNamedIn___:)."

	| holder value compiled copies given methods |
	holder := aClass @env1:___dynInstVars___.
	value := holder == nil ifFalse: [holder dynamicInstVarAt: aName].
	compiled := [:side | (side persistentMethodDictForEnv: 1) ifNil: [IdentityKeyValueDictionary new]].
	copies := [:side | (compiled value: side) keys select: [:sel |
		(aClass ___grailSelectorMatchesPythonName___: sel name: aName asString)
			and: [#(#'Grail-MI-Inherited' #'Grail-Attr Method Shadows'
				#'Grail-Class Side Forwarders' #'Grail-Fixed Arity Forwarders')
					includes: (side categoryOfSelector: sel environmentId: 1)]]].
	(aBase == nil or: [aClass inheritsFrom: aBase]) ifTrue: [
		^ value == nil and: [(copies value: aClass) isEmpty and: [(copies value: aClass class) isEmpty]]].
	given := (self @env1:___ownCommittedValue___: aName of: aBase)
		ifNil: [self @env1:___ownBodyAttr___: aName of: aBase].
	value == given ifFalse: [^ false].
	methods := 0.
	^ ({ aBase -> aClass. aBase class -> aClass class } allSatisfy: [:sides | | theirs ours |
		theirs := (self ___pythonNameFamilyOf___: aName) select: [:sel |
			(sides key includesSelector: sel environmentId: 1)
				and: [aClass @env1:___grailIsDefCategory___:
					(sides key categoryOfSelector: sel environmentId: 1)]].
		sides key == aBase ifTrue: [
			theirs := theirs , (aBase @env1:___grailPropertyAccessorsOf___: aName)].
		ours := (copies value: sides value) select: [:sel |
			(sides value categoryOfSelector: sel environmentId: 1) == #'Grail-MI-Inherited'].
		methods := methods + ours size.
		ours size = theirs size and: [theirs allSatisfy: [:sel | | mine his |
			mine := (compiled value: sides value) at: sel otherwise: nil.
			his := (compiled value: sides key) at: sel.
			mine ~~ nil and: [mine sourceString = his sourceString
				and: [(self ___definingClassNamedIn___: mine) == (self ___definingClassNamedIn___: his)]]]]])
					and: [given ~~ nil or: [methods > 0]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___hasBuiltinStorage___: b [
	"Does base b carry BUILT-IN storage, as opposed to being a
	behaviour-only mixin?  ___selectStorageBase___: asks this first,
	because a base that carries storage must become the Smalltalk
	superclass or the new class loses that storage entirely.

	Three roots, and the last two are the point of this being its own
	method rather than one inlined ``inheritsFrom: Collection'':

	  * Collection -- Grail's dict / list / set (Dictionary /
	    SequenceableCollection / Set are all Collection subclasses).

	  * Number -- int and float storage.  AbstractPyInt and Float both
	    reach it.

	  * AbstractPyStr -- Grail's BOXED str root, which sits DIRECTLY
	    under Object.  That is what made this a bug rather than a
	    tidy-up: the fallback below picks the base with the deepest
	    superclass chain as a proxy for ``substantial base'', and
	    AbstractPyStr's chain is three long -- exactly tying a plain
	    ``class M: ...'' mixin (M < PythonInstance < Object), which then
	    won on left-to-right preference.  So ``class B(M, StrEnum)''
	    got M as its Smalltalk superclass, the enum metaclass protocol
	    never reached it (that copy is gated on the SUPERCLASS chain),
	    and its members were never built: ``B.seven'' answered the bare
	    string '7' rather than a member, silently.  ``class C(M,
	    IntEnum)'' was fine only by luck -- AbstractPyInt sits under
	    Number, so its chain is five long and beat the mixin's three.

	    test_enum test_strenum / test_custom_strenum reach this through
	    ``class DumbStrEnum(DumbMixin, StrEnum)''.

	  * PyMersenneTwister -- ``_random.Random'', whose generator state (mt,
	    mti) is CPython's solid base for random.Random and every subclass.
	    Its chain ties a mixin's for the same reason, so ``class S(Mixin,
	    random.Random)'' was rooted at the mixin and random.Random's own
	    methods then sent ___genrandUint32 to an object without it
	    (test_random test_subclasses_overriding_methods).

	  * StringIO and BytesIO -- ``io.StringIO'' and ``io.BytesIO'', whose
	    buffer and position are their solid base's layout.  Both sit directly
	    under Object, a chain SHORTER than a mixin's, so ``class
	    CMockFileIO(MockFileIO, io.BytesIO)'' was rooted at the mixin and
	    its instances were no BytesIO: BytesIO's read sent ___startOver to
	    an object without it, and ``CMockUnseekableIO(b'x')'' refused its
	    argument (test_io's CMockFileIO, CMockUnseekableIO and
	    CMockCharPseudoDevFileIO).

	  * complex -- its real and imaginary parts, written by its own __new__.
	    It sits directly under Object as well, so ``class C(Mixin, complex)''
	    was rooted at the mixin and was no complex: C(1j) was refused with
	    ``C() takes no arguments'' (#3671)."

	(b isKindOf: Behavior) ifFalse: [^ false].
	(b inheritsFrom: Collection) ifTrue: [^ true].
	(b inheritsFrom: Number) ifTrue: [^ true].
	^ #(#'AbstractPyStr' #'PyMersenneTwister' #'StringIO' #'BytesIO' #'complex') anySatisfy: [:rootName | | root |
		root := Python at: rootName otherwise: nil.
		root ~~ nil and: [(b == root) or: [b inheritsFrom: root]]]

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___hasMroHook___: aClass [
	"Does aClass's metaclass define an mro() of its own, written in Python?"

	| meta |
	(aClass isKindOf: Behavior) ifFalse: [^ false].
	meta := aClass @env1:___grailMetaclass___.
	meta isNil ifTrue: [^ false].
	^ aClass @env1:___grailMetaclassOverridesMro___: meta
]

{ #category : 'Grail-Class Construction' }
importlib class >> ___implicitMetaclassOf___: bases [
	"The metaclass a class statement with no ``metaclass='' takes from bases
	whose FIRST is no class, when that is a Python class that is only called;
	otherwise nil, and the statement goes on as before.

	CPython's __build_class__ takes ``type(bases[0])'' as the metaclass and,
	when that is a class, lifts it to the most derived metaclass of every base
	(_PyType_CalculateMetaclass), refusing a conflict.  So ``class C(a)'' over
	an instance a of a plain class NotMeta is ``NotMeta('C', (a,), ns)'', and
	``class F(object(), c)'' starts at object and is lifted to type(c).  Grail
	refused every such statement: ``cannot subclass a non-class base (NotMeta)''
	(test_descr test_metaclass).

	A first base that is a class is the ordinary statement, decided elsewhere,
	and one that names a class through __mro_entries__ is substituted before
	any metaclass is asked.

	A BUILT-IN WINNER is not answered.  ``class X(some_function)'' or
	``class X(0)'' calls ``function(...)'' or ``int(...)'' in CPython, which
	refuse the arguments; Grail keeps its own refusal for those, ``cannot
	subclass a non-class base'', rather than call a built-in type with a class
	statement's arguments.  A conflict is refused whatever the winner, as
	CPython refuses it before calling anything."

	| first meta winner |
	(bases isKindOf: SequenceableCollection) ifFalse: [^ nil].
	bases isEmpty ifTrue: [^ nil].
	first := bases at: 1.
	(first isKindOf: Behavior) ifTrue: [^ nil].
	(first @env1:___grailMroEntriesHook___) == nil ifFalse: [^ nil].
	meta := (builtins @env1:instance) @env1:type: first.
	(meta isKindOf: Behavior) ifFalse: [^ nil].
	winner := self ___calledMetaclass: meta winnerOver: bases.
	((winner isKindOf: Behavior) and: [(winner @env1:___grailIsPythonClass___) == true]) ifFalse: [^ nil].
	(self ___isCallableMetaclass___: winner) ifFalse: [^ nil].
	^ winner

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___importCodecsForLookup___ [
	"Import the codecs module so a SHIPPED codec is reachable from
	str.encode / bytes.decode without the caller having imported anything.

	Two guards, and both are needed.

	RE-ENTRANCY: importing codecs reads files, and reading a file decodes
	it, so the import can arrive back here.  The flag makes the inner call
	answer nil, which sends the inner decode to its built-in table -- where
	utf-8 lives, so the import completes.

	MEMOISED FAILURE: this is called on every miss of the built-in table.
	Without remembering that the import did not work, an unknown encoding
	would pay a full failed import per call, and ``unknown encoding'' is
	something programs raise in loops (codecs.lookup in a try, a charset
	guess over a list).  Recorded per SESSION, because that is the scope
	sys.modules has.

	Answers the module, or nil -- and nil is not an error here: it means
	the registry cannot be consulted, so the caller falls through to its
	own unknown-encoding, which is exactly what it did before."

	| temps |
	temps := SessionTemps @env0:current.
	(temps @env0:at: #GrailCodecsImportFailed ifAbsent: [false]) ifTrue: [^ nil].
	(temps @env0:at: #GrailCodecsImporting ifAbsent: [false]) ifTrue: [^ nil].
	temps @env0:at: #GrailCodecsImporting put: true.
	^ [[((Python @env0:at: #builtins) @env1:instance)
			@env1:___import__: { 'codecs' } kw: nil]
		@env0:on: AbstractException
		do: [:ex |
			temps @env0:at: #GrailCodecsImportFailed put: true.
			ex @env0:return: nil]]
		@env0:ensure: [temps @env0:at: #GrailCodecsImporting put: false]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___importWaitFrom___: me on: owner wouldDeadlock: waits owners: owners [
	"Follow owner -> the module it waits on -> that module's owner ...; a chain
	that reaches me is a cycle of imports each thread holds the next of."

	| p seen n |
	p := owner.
	seen := IdentitySet new.
	[p ~~ nil and: [(seen includes: p) not]] whileTrue: [
		seen add: p.
		n := waits at: p otherwise: nil.
		n == nil ifTrue: [^ false].
		p := owners at: n otherwise: nil.
		p == me ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___inferredSlotsEnabled___ [
	"Whether inferred instance slots are on: ClassDefAst then gives every
	attribute a user class's own instance methods assign through ``self'' a
	POSITION in the instance's indexed part, and compiles ``self.x'' /
	``self.x = v'' in those methods to the accessor SENDS ``self ___pyattr_x___''
	/ ``self ___pyattr_x___: v'' (docs/Instance_Attribute_Indexed_Slots.md;
	object class>>___grailInstallInferredSlots___:declared:properties:indexed:).
	Read from the env var once per session and cached in SessionTemps, the same
	shape as ___irCodegenFlag___.

	ON by default since 2026-09-16 (the decision recorded in the design note's
	par.4 item 6, on the measurements in PR #1027): a class's attributes are
	positions unless GRAIL_INFERRED_SLOTS is set to ``0'' / ``false'' / ``no''
	/ ``off'', which restores the dynamic-instVar storage for every class.
	Any other value, or none, is on.  ___inferredSlotsForce___: seeds it for
	tests; ___inferredSlotsInvalidate___ resets the cache.

	Not a per-class choice: the source gate is ___inferredSlotsEnabledForSource___:
	(a bundled stdlib source stays dynamic whatever this answers)."

	| temps raw on |
	temps := SessionTemps current.
	(temps includesKey: #'___grailInferredSlotsChecked___')
		ifTrue: [^ temps at: #'___grailInferredSlotsEnabled___' ifAbsent: [true]].
	raw := System gemEnvironmentVariable: 'GRAIL_INFERRED_SLOTS'.
	on := raw isNil
		or: [raw isEmpty
		or: [(#('0' 'false' 'FALSE' 'False' 'no' 'NO' 'off' 'OFF') includes: raw) not]].
	temps at: #'___grailInferredSlotsEnabled___' put: on.
	temps at: #'___grailInferredSlotsChecked___' put: true.
	^ on

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___inferredSlotsEnabledForSource___: aPathOrNil [
	"Whether the class statements of the source at aPathOrNil get inferred
	slots: the flag is on AND the file is not one of Grail's bundled Python
	sources (grailDir/src/python/...).  Those are excluded for now because
	the Smalltalk runtime reads a number of THEIR instance attributes
	straight out of dynamic-instVar storage (``___valueField___: #'___year___'''
	in the datetime helpers, ``#_value_'' for Enum members, ``#_buffer'' in io,
	``#func'' / ``#args'' on partial, ...); a slot would hide the value from
	every such read.  Making those reads slot-aware (or dropping them) is the
	stage-2 sweep; until then inference is a user-code feature.  nil (an
	exec/eval doit, an in-memory module) counts as user code, and so does the
	CPython test corpus under grailDir/src/python/stdlib/test/ -- see
	___bundledRuntimeSource___:."

	self ___inferredSlotsEnabled___ ifFalse: [^ false].
	^ (self ___bundledRuntimeSource___: aPathOrNil) not

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___inferredSlotsForce___: aBoolean [
	"Seed the cached GRAIL_INFERRED_SLOTS flag directly, bypassing the env-var
	read, so an SUnit test can drive inferred slots without touching the OS
	environment.  Paired with ___inferredSlotsInvalidate___ (call it in tearDown)."

	| temps |
	temps := SessionTemps current.
	temps at: #'___grailInferredSlotsEnabled___' put: aBoolean.
	temps at: #'___grailInferredSlotsChecked___' put: true.

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___inferredSlotsInvalidate___ [
	"Forget the cached GRAIL_INFERRED_SLOTS flag so the next
	___inferredSlotsEnabled___ re-reads the environment."

	| temps |
	temps := SessionTemps current.
	temps removeKey: #'___grailInferredSlotsEnabled___' ifAbsent: [].
	temps removeKey: #'___grailInferredSlotsChecked___' ifAbsent: [].

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___initCommandAttrsOf___: aModule [
	"The attributes CPython gives the ``__main__'' of -c: no __file__ or
	__cached__, None for __spec__ and __package__, and BuiltinImporter for
	__loader__."

	aModule dynamicInstVarAt: #'__spec__' put: None.
	aModule @env1:__name__: '__main__'.
	aModule @env1:__package__: None.
	aModule dynamicInstVarAt: #'__loader__' put: (self ___builtinImporter___ ifNil: [None]).
	SessionTemps current at: #'GrailCommandModule' put: aModule

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___initializingModuleName___ [
	"The module whose body is running right now, or nil outside any import."

	| stack |
	stack := self ___initializingModuleStack___.
	stack @env0:isEmpty ifTrue: [^ nil].
	^ stack @env0:last

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___initializingModuleStack___ [
	"Session-local stack of the module names whose BODIES are currently
	executing, innermost last.  Session-local like every other Grail handle
	cache: an import is not a committed fact."

	^ SessionTemps @env0:current
		@env0:at: #'GrailInitializingModules'
		ifAbsentPut: [OrderedCollection @env0:new]

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___initialMroOf___: aClass [
	"type_ready's mro_internal, for a class whose metaclass defines mro(): run
	the hook while the class's __mro__ still reads None, as CPython runs it
	before tp_mro is set, and keep what it answers -- unless the hook assigned
	the class's __bases__, whose own recomputation then stands (MroTest
	test_incomplete_set_bases_on_self).

	An answer that does not contain the class is refused, with the TypeError
	CPython raises for it: not from the MRO check, which allows it, but from the
	``super(type, type)'' its __init_subclass__ call makes next, which asks
	issubclass(cls, cls) of that very MRO (MroTest
	test_disappearing_custom_mro).  An answer that merely does not START with
	the class -- test_altmro's reversed list -- stands, and dispatch follows it
	(___applyMroOverrideDispatch___:)."

	| pending mro pyName |
	pending := self ___mroPendingSet___.
	pending add: aClass.
	[self ___mroInternal___: aClass]
		ensure: [pending remove: aClass ifAbsent: [nil]].
	mro := self ___storedMroOf___: aClass.
	(mro isNil or: [mro includesIdentical: aClass]) ifFalse: [
		pyName := (aClass @env1:___pyAttrLoad___: #'__name__') asString.
		^ TypeError @env1:___signal___: 'super(type, obj): obj (type ' , pyName
			, ') is not an instance or subtype of type (' , pyName , ').'].
	self ___applyMroOverrideDispatch___: aClass
]

{ #category : 'Grail-Module Registry' }
importlib class >> ___initModuleAttrsFrom___: aSpec on: aModule [
	"CPython's importlib._bootstrap._init_module_attrs: set ``__spec__'' and
	DERIVE the legacy mirrors from it.

	THE SPEC IS THE SOURCE.  CPython assigns ``module.__file__ = spec.origin'',
	``__loader__ = spec.loader'', ``__package__ = spec.parent'' and
	``__path__ = spec.submodule_search_locations'', and warns when a mirror
	disagrees with the spec (``__package__ != __spec__.parent'' is a
	DeprecationWarning there).  Routing every creation path through here is what
	makes the two incapable of drifting in Grail.

	__file__ IS KEYED ON has_location, exactly as CPython keys it: a namespace
	package and a built-in have no location, and must NOT get a __file__ naming
	one.  A namespace package is the case that makes this non-obvious -- it gets
	``__file__ = None'' rather than no __file__ at all, which is what
	___loadNamespacePackage___: already did by hand.

	A NAMESPACE PACKAGE GETS A LOADER HERE, as CPython's _init_module_attrs
	gives it one: a spec with submodule_search_locations and no loader gets an
	importlib.machinery.NamespaceLoader, stored as both the spec's loader and
	``__loader__'' (___namespaceLoaderFor___:path:).  Its ``_path'' is the
	object that becomes ``__path__'', as in CPython: a _NamespacePath when the
	import machinery found the portions (#2992).  The module's repr is built
	from it (module >> __repr__).

	__cached__ IS spec.cached, set beside __file__ and only when the spec has a
	location and ``cached'' is not None, as CPython's _init_module_attrs sets
	it.  The path is where CPython would keep the bytecode; Grail writes none
	(___cachedPathFor___:).  A built-in, an extension module and a namespace
	package get no __cached__, as in CPython.

	A ModuleSpec's path is READ, not asked for: its ``cached'' accessor computes
	a missing one by importing importlib._bootstrap_external, and here that ran
	in the middle of the module's own build.  _typing's import chain reached
	_typing again, and the outer build then found its classes already carrying
	their metaclass, whose __setattr__ refused the class's own cell.  So the
	stored path is used, or computed here as the accessor would compute it, and
	stored as the accessor stores it.  Only a spec of another class is asked."

	| none origin locs path loader cached |
	none := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #'None'.
	aModule @env0:dynamicInstVarAt: #'__spec__' put: aSpec.
	aModule @env1:__name__: (self @env1:___specAttr___: aSpec named: #'name').
	aModule @env1:__package__: (self @env1:___specAttr___: aSpec named: #'parent').
	locs := self @env1:___specAttr___: aSpec named: #'submodule_search_locations'.
	"A Python list, as CPython's is: a package's __init__.py may append to its
	own __path__ (pkgutil.extend_path's idiom), and an Array has no append.
	The spec's own list when it holds one -- ModuleSpec makes every list it is
	given one -- or its _NamespacePath, since CPython's ``module.__path__ =
	spec.submodule_search_locations'' is one object, not a copy."
	(locs notNil and: [locs ~~ none]) ifTrue: [
		path := ((locs isKindOf: list) or: [locs isKindOf: _NamespacePath])
			ifTrue: [locs]
			ifFalse: [list withAll: (self @env1:___stringListFrom___: locs)]].
	loader := self @env1:___specAttr___: aSpec named: #'loader'.
	((loader isNil or: [loader == none]) and: [path notNil]) ifTrue: [
		loader := (self ___namespaceLoaderFor___: aSpec path: path) ifNil: [loader]].
	aModule @env0:dynamicInstVarAt: #'__loader__' put: loader.
	origin := self @env1:___specAttr___: aSpec named: #'origin'.
	(self @env1:___specAttr___: aSpec named: #'has_location') == true
		ifTrue: [
			aModule @env0:dynamicInstVarAt: #'__file__' put: origin.
			"A finder's spec need not answer ``cached'' at all; then there is
			nothing to set."
			cached := (aSpec @env0:isKindOf: self ___moduleSpecClass___)
				ifTrue: [self ___storedCachedPathOf___: aSpec]
				ifFalse: [
					[self @env1:___specAttr___: aSpec named: #'cached']
						@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
			(cached notNil and: [cached ~~ none])
				ifTrue: [aModule @env0:dynamicInstVarAt: #'__cached__' put: cached]]
		ifFalse: [aModule @env0:dynamicInstVarAt: #'__file__' put: none].
	path notNil ifTrue: [aModule @env1:__path__: path].
	^ aModule

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___installMergedArityForwarders___: copiedSelectors on: aClass from: aSource [
	"The fixed-arity entry points of a VARARGS method the merge just copied onto
	aClass from aSource, where aClass's own chain answers that arity and aSource
	comes first in the MRO.

	A def with defaults or *args compiles to ``_m:kw:'' alone, so a fixed-arity
	send -- ``d.pop(k)'' is ``pop:'' -- finds whatever the chain has under
	``pop:''.  In a class body, ClassDefAst gives the def ``m:'', ``m:_:'' ...
	forwarders into the varargs body wherever the superclass implements them
	(Behavior >> ___grailSuperImplements___:, §9.36).  A MIXIN's def never got
	them: its own superclass is PythonInstance, which implements nothing of the
	name, so there was nothing to copy here, and ``class
	ImmutableDict(ImmutableDictMixin, dict)'' ran dict's pop and setdefault
	instead of the mixin's refusals.  So the merge asks the same question of
	aClass, and compiles the same forwarders, filed in the same category.

	Every arity the chain answers is forwarded, not only those the def accepts:
	the varargs body raises CPython's TypeError for an argument count it does
	not take, where falling through to the chain would run the base method.
	Only where aSource precedes the chain's definer (___primaryChainProvides___:
	answering false is what says so), and never over a selector aClass or
	aSource already has, or one an earlier class of the MRO binds.

	Every arity is decided before any forwarder is compiled: a forwarder is
	itself a binding of the name on aClass, which ___mroBinds___: would then
	report for the next arity, so compiling ``pop:'' first refused ``pop:_:''."

	copiedSelectors do: [:sel | | s stem arities |
		s := sel asString.
		((s size > 4) and: [(s at: 1) == $_ and: [s endsWith: ':kw:']]) ifTrue: [
			stem := s copyFrom: 2 to: s size - 4.
			arities := OrderedCollection new.
			(self ___pythonNameFamilyOf___: sel) doWithIndex: [:fixed :i |
				(fixed ~~ sel
					and: [(aClass includesSelector: fixed environmentId: 1) not
					and: [(aSource includesSelector: fixed environmentId: 1) not
					and: [(aClass @env1:___grailSuperImplements___: fixed)
					and: [(self ___primaryChainProvides___: fixed forClass: aClass mergingFrom: aSource) not
					and: [(self ___mroBinds___: fixed forClass: aClass precedes: aSource) not]]]]])
					ifTrue: [arities add: i - 1]].
			arities do: [:n |
				aClass @env1:___compileMethod: (self ___mergedArityForwarderSource___: stem arity: n)
					category: 'Grail-Fixed Arity Forwarders']]].
	^ aClass

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___installMethod___: aMethod in: aClass as: aSelector category: aCategory [
	"Put aMethod in aClass's env-1 dictionary under aSelector -- which need not
	be its own selector: measured, a method answers under any key and still
	reports its original selector -- and file it under aCategory.  For a
	copy that is the method itself, so only correct where aMethod's inClass
	is aClass or nothing checks it: whichClassIncludesSelector: answers a
	method's inClass, not the class whose dictionary holds it.  Errors are
	swallowed, as every copier's are."

	| md old |
	[md := aClass persistentMethodDictForEnv: 1.
	 md isNil ifTrue: [^ self].
	 old := md at: aSelector otherwise: nil.
	 md at: aSelector put: aMethod.
	 "This selector's lookup caches, of aClass and the classes below it, as a
	 source compile refreshes them; not every cache in the VM, which made
	 every send that ran next look its method up again (#2587,
	 PyMethodIRBuilder >> install).  Env 1 only: the dictionary is env 1's."
	 aClass _refreshLookupCache: aSelector oldMethod: old env: 1.
	 [aClass addCategory: aCategory environmentId: 1] on: Error do: [:e | e return: nil].
	 aClass moveMethod: aSelector toCategory: aCategory environmentId: 1]
		on: Error do: [:e | e return: nil]

]

{ #category : 'Grail-Transient Globals' }
importlib class >> ___installTransientGlobals___: aNames on: aModuleClass [
	"Keep the globals aNames names in SESSION storage for aModuleClass's
	instance (docs/App_Namespaces_Design.md §5.3): never committed, untouched
	by an abort, and unbound in each new session, so the module's own
	assignment rebinds them -- the socket reopened, the loop variable reset.
	In an app, where ``__main__'''s globals are the persistent database, this
	is how a top file says which of them are not.

	Done by overriding the three dynamic-instVar accessors every module-global
	read, store, delete and listing goes through, ON THIS CLASS ONLY, with the
	names inlined: a module that declares nothing pays nothing.  A rebuild that
	no longer declares any removes them.  The readers also look in the spill
	past the 255-global ceiling (module >> ___storeNewGlobal___:put:), whose
	own readers they replace."

	| lit |
	"The PERSISTENT dictionary, not includesSelector:, which also sees this
	session's readers for a module it patched (module class >>
	___installSessionGlobalReaders___) -- and once a class has session
	methods, the kernel's removeSelector: fails for every selector."
	#(#'dynamicInstVarAt:' #'dynamicInstVarAt:put:' #'dynamicInstanceVariables') do: [:sel |
		(((aModuleClass persistentMethodDictForEnv: 0) ifNil: [#()] ifNotNil: [:d | d keys])
			includes: sel)
			ifTrue: [aModuleClass removeSelector: sel environmentId: 0]].
	aNames isEmpty ifTrue: [^ self].
	lit := String new.
	aNames do: [:n | lit := lit , ' #''' , n asString , ''''].
	lit := '#(' , lit , ' )'.
	self ___compileUnstamped___: 'dynamicInstVarAt: aSymbol
	| v |
	(' , lit , ' includesIdentical: aSymbol) ifTrue: [^ self ___transientGlobals___ at: aSymbol otherwise: nil].
	v := super dynamicInstVarAt: aSymbol.
	v == nil ifFalse: [^ v].
	^ self ___spilledGlobalAt___: aSymbol'
		on: aModuleClass
		category: 'Grail-Transient Globals'.
	self ___compileUnstamped___: 'dynamicInstVarAt: aSymbol put: aValue
	(' , lit , ' includesIdentical: aSymbol) ifTrue: [
		(aValue == nil or: [aValue == _remoteNil])
			ifTrue: [self ___transientGlobals___ removeKey: aSymbol ifAbsent: []]
			ifFalse: [self ___transientGlobals___ at: aSymbol put: aValue].
		^ aValue].
	^ super dynamicInstVarAt: aSymbol put: aValue'
		on: aModuleClass
		category: 'Grail-Transient Globals'.
	self ___compileUnstamped___: 'dynamicInstanceVariables
	^ self ___storedGlobalNames___ , self ___transientGlobals___ keys asArray'
		on: aModuleClass
		category: 'Grail-Transient Globals'

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irAdmits___: aDef [
	"Is aDef -- a top-level def or a class-body method a seam is judging --
	admitted to the IR path?  ___irEligible___, with the two things every seam
	needs around it in one place (P1.4):

	  * a predicate that RAISES is a refusal labelled
	    ``invariant:reasonProbeRaised'', not an escape -- the class-method seam
	    always guarded it so, and the module seam now does too;
	  * a refusal under the ``invariant:'' prefix (AbstractNode class >>
	    ___irIsInvariantReason___:) is a Grail bug, not a shape the IR path
	    does not emit yet.  It is counted for the session
	    (___irStats___ #sessionInvariants) and, in strict mode
	    (___irStrict___), raised as a SystemError naming the def.

	Without strict mode an invariant refusal still answers false, and the def
	compiles through the text path exactly as before."

	| reason |
	reason := [aDef ___irIneligibilityReason___]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: #'invariant:reasonProbeRaised'].
	reason isNil ifTrue: [^ true].
	(AbstractNode ___irIsInvariantReason___: reason) ifTrue: [
		self ___irSessionCount___: #'___grailIRInvariantTotal___'.
		self ___irStrict___ ifTrue: [
			^ self ___irStrictFail___: 'was refused by a broken internal invariant ('
				, reason asString , ')'
				def: aDef file: CallAst sourcePath]].
	^ false

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderCache___ [
	"The session cache of IR builders, keyed by the GsNMethod each one
	generated (P2.1): GsNMethod -> PyMethodIRBuilder.  What lets a consumer
	that copies a method onto another class REGENERATE it there instead of
	recompiling a text twin.  One builder is usually the value of several
	keys: the method it built and every copy regenerated from it (P2.2).

	BOUNDED TWO WAYS.  The values are SOFT (IdentityKeySoftValueDictionary): a
	builder holds a whole node tree, nothing else holds it once its method is
	installed, and the in-memory GC clears least-recently-used soft references
	when temporary object memory runs high, so the cache can never be what runs
	a session out of memory.  And it holds at most ___irBuilderCacheLimit___
	BUILDERS, the least recently used dropped first, with every key that names
	them (___irCacheBuilder___:forMethod:).  A builder that is gone is not an
	error: the miss rebuilds it from the method's Python source
	(___irRebuildBuilderFor___:).

	RELEASED WITH THE CLASS.  A module's rebuild drops its entries
	(___irBuilderCacheForgetModule___:), since its classes are made anew;
	resetSessionForReinstall drops them all.  Session-only, like everything
	that holds node trees: soft references cannot be committed at all."

	^ SessionTemps current at: #'___grailIRBuilderCache___' ifAbsent: [
		SessionTemps current at: #'___grailIRBuilderCache___'
			put: IdentityKeySoftValueDictionary new]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderCacheBuilderCount___ [
	"How many distinct builders the cache holds now -- what its limit counts."

	| live |
	live := IdentitySet new.
	self ___irBuilderCache___ keysAndValuesDo: [:meth :builder |
		builder isNil ifFalse: [live add: builder]].
	^ live size

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderCacheDrop___: someBuilders [
	"Remove someBuilders from the cache, under every key that names them, and
	mark them as no longer cached (cacheTick nil)."

	| cache doomed |
	someBuilders isEmpty ifTrue: [^ self].
	cache := self ___irBuilderCache___.
	doomed := OrderedCollection new.
	cache keysAndValuesDo: [:meth :builder |
		(builder isNil or: [someBuilders includes: builder]) ifTrue: [doomed add: meth]].
	doomed do: [:meth | cache removeKey: meth ifAbsent: []].
	"The id keys (P4.6) name the same builders: they go with them."
	(SessionTemps current at: #'___grailIRIdCache___' otherwise: nil) ifNotNil: [:ids |
		doomed := OrderedCollection new.
		ids keysAndValuesDo: [:k :builder |
			(builder isNil or: [someBuilders includes: builder]) ifTrue: [doomed add: k]].
		doomed do: [:k | ids removeKey: k ifAbsent: []]].
	someBuilders do: [:b | b cacheTick: nil].
	SessionTemps current at: #'___grailIRBuilderCacheCount___'
		put: (((SessionTemps current at: #'___grailIRBuilderCacheCount___' otherwise: 0)
			- someBuilders size) max: 0).
	^ self

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderCacheForgetModule___: aModuleName [
	"Drop every cached builder made for a def of aModuleName -- its module is
	being rebuilt, so the classes those builders generated for are about to be
	replaced, and an entry keyed by one of their methods could only ever keep
	the old class alive."

	| cache prefix victims refusals |
	prefix := aModuleName asString , '|'.
	refusals := SessionTemps current at: #'___grailIRRebuildRefusals___' otherwise: nil.
	refusals isNil ifFalse: [
		(refusals select: [:k | k size > prefix size and: [(k copyFrom: 1 to: prefix size) = prefix]])
			do: [:k | refusals remove: k ifAbsent: []]].
	"The id-keyed memos of P4.6 go the same way: the id cache, the by-id
	refusals and the top-level statement ranges, all keyed by module first."
	#(#'___grailIRRebuiltClasses___' #'___grailIRIdCache___' #'___grailIRRebuildByIdRefusals___'
	  #'___grailIRRebuildRanges___') do: [:tempKey |
		refusals := SessionTemps current at: tempKey otherwise: nil.
		refusals isNil ifFalse: [
			(refusals keys select: [:k | k size > prefix size and: [(k copyFrom: 1 to: prefix size) = prefix]])
				do: [:k | refusals removeKey: k ifAbsent: []]]].
	cache := SessionTemps current at: #'___grailIRBuilderCache___' otherwise: nil.
	cache isNil ifTrue: [^ self].
	victims := IdentitySet new.
	cache keysAndValuesDo: [:meth :builder |
		| id |
		id := builder isNil ifTrue: [nil] ifFalse: [builder defId].
		(builder notNil
			and: [id isNil
				or: [id size > prefix size
					and: [(id copyFrom: 1 to: prefix size) = prefix]]])
			ifTrue: [victims add: builder]].
	^ self ___irBuilderCacheDrop___: victims

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderCacheLimit___ [
	"How many builders ___irBuilderCache___ keeps: GRAIL_IR_BUILDER_CACHE when
	it is set to a number, else 1024.  0 turns caching off, which makes every
	regeneration a rebuild from source -- the setting the rebuild tests use to
	prove a miss works.  Read once per session.

	WHY 1024.  A builder is a whole node tree: _pydecimal's 214 class methods
	held 6.97 MB of temporary object memory, 32.6 KB each, so the default caps
	the cache near 33 MB -- the last several modules a session built, which is
	where a merge's providers usually are.  A miss is not an error, it costs a
	rebuild: about one class emit (2.2 s for _pydecimal's Decimal, all 118 of
	its methods; a few ms for a small class)."

	^ SessionTemps current at: #'___grailIRBuilderCacheLimit___' ifAbsent: [
		| raw n |
		raw := System gemEnvironmentVariable: 'GRAIL_IR_BUILDER_CACHE'.
		n := [raw isNil ifTrue: [nil] ifFalse: [Integer fromString: raw]]
			on: Error do: [:ex | ex return: nil].
		(n isNil or: [n < 0]) ifTrue: [n := 1024].
		SessionTemps current at: #'___grailIRBuilderCacheLimit___' put: n.
		n]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderCacheLimit: anInteger [
	"Set this session's cache limit (tests); nil re-reads the environment."

	anInteger isNil
		ifTrue: [SessionTemps current removeKey: #'___grailIRBuilderCacheLimit___' ifAbsent: []]
		ifFalse: [SessionTemps current at: #'___grailIRBuilderCacheLimit___' put: anInteger].
	^ self

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderCacheReset___ [
	"Empty the builder cache.  Every later regeneration rebuilds from source
	until the cache fills again."

	| cache |
	cache := SessionTemps current at: #'___grailIRBuilderCache___' otherwise: nil.
	cache isNil ifFalse: [
		cache keysAndValuesDo: [:meth :builder | builder isNil ifFalse: [builder cacheTick: nil]]].
	SessionTemps current removeKey: #'___grailIRBuilderCache___' ifAbsent: [].
	SessionTemps current removeKey: #'___grailIRBuilderCacheCount___' ifAbsent: [].
	SessionTemps current removeKey: #'___grailIRRebuildRefusals___' ifAbsent: [].
	SessionTemps current removeKey: #'___grailIRRebuiltClasses___' ifAbsent: [].
	SessionTemps current removeKey: #'___grailIRIdCache___' ifAbsent: [].
	SessionTemps current removeKey: #'___grailIRRebuildByIdRefusals___' ifAbsent: [].
	SessionTemps current removeKey: #'___grailIRRebuildRanges___' ifAbsent: [].
	SessionTemps current removeKey: #'___grailIRRebuildAst___' ifAbsent: [].
	^ self

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderCacheTick___ [
	"The next value of the cache's use counter (___irCacheBuilder___:forMethod:)."

	| t |
	t := (SessionTemps current at: #'___grailIRBuilderCacheTick___' otherwise: 0) + 1.
	SessionTemps current at: #'___grailIRBuilderCacheTick___' put: t.
	^ t

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderForId___: anId [
	"___irBuilderForId___:check:ifRefused: with no per-def check, answering nil
	on a refusal."

	^ self ___irBuilderForId___: anId check: nil ifRefused: [:why | nil]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderForId___: anId check: aCheckOrNil ifRefused: aBlock [
	"___irBuilderForId___:check:module:ifRefused: with the module found by the
	id's name: a module-scope class's statement, which runs only in its own
	module's body (P4.6b), and the callers that have only an id."

	^ self ___irBuilderForId___: anId check: aCheckOrNil module: nil ifRefused: aBlock

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderForId___: anId check: aCheckOrNil module: aModuleOrNil ifRefused: aBlock [
	"A builder for the class-body def anId names, made afresh from its module's
	Python source with NO method to compare against -- or, when it cannot be
	made, the value of aBlock for a short reason String.  What an install
	statement needs when its id is unknown in this session (P4.6): a module-
	level class statement run again in a later session (an app __main__ re-run
	whose class probe missed) has no deferred registration to build from.

	The steps are ___irRebuildBuilderFor___:'s, from the id alone:

	  * the module and its file (___irModuleLocationFor___:module:):
	    by name -- canonical, else sys.modules, else this session's own
	    singleton of it -- or, for a memo id's statement, which passes
	    aModuleOrNil = { module class. file }, by that class (P4.6c); refused
	    as ``no-module'', ``no-file'' or ``file-gone'';
	  * a TRACKED module's source must hash to the recorded one
	    (``hash-mismatch''); an UNTRACKED module's cannot be judged, so the
	    rebuild needs aCheckOrNil, the def's ___irDefCheck___ (P4.6 decision
	    D8), and without one refuses as ``untracked'';
	  * the class statement is parsed and re-emitted once per session and file
	    (___irRebuildClassFor___:parts:module:path:moduleClass:), memoized with
	    ___irRebuildBuilderFor___:'s own rebuilds;
	  * the builder for anId.  A def the class does not register in the
	    module's own emit -- a method-local class, a class nested in a class
	    body or a PEP 695 class, whose ids the build of the ENCLOSING statement
	    registers in the memo -- is found by rebuilding that statement
	    (___irRebuildMemoIdsFor___:parts:module:path:moduleClass:, P4.6c), and
	    the memo it makes answers; refused as ``memo-id'' when that build does
	    not register it either and the class statement registers nothing, and
	    ``not-found'' when the class has no such def;
	  * with aCheckOrNil, the def found must have that check (``check-mismatch'').

	A ``<doit>|n'' id names nothing a later session can find (``doit'').
	Refusals after the parse are memoized per id, file and check
	(___irRebuildByIdRefusals___), so a method-local class's install statement,
	run on every call of its def, pays for the parse once.  Nothing persistent
	is written."

	| parts modName loc modClass path key refusals built pair why |
	parts := anId asString subStrings: '|'.
	parts size = 5 ifFalse: [
		^ aBlock value: ((anId asString indexOfSubCollection: '<doit>') = 1
			ifTrue: ['doit'] ifFalse: ['bad-id'])].
	modName := parts at: 1.
	^ [
		loc := self ___irModuleLocationFor___: modName module: aModuleOrNil.
		loc isString ifTrue: [^ aBlock value: loc].
		modClass := loc at: 1.
		path := loc at: 2.
		((loc at: 3) not and: [aCheckOrNil isNil]) ifTrue: [^ aBlock value: 'untracked'].
		key := anId asString , '|' , path , '|' , aCheckOrNil printString.
		refusals := self ___irRebuildByIdRefusals___.
		why := refusals at: key otherwise: nil.
		why notNil ifTrue: [^ aBlock value: why].
		built := self ___irRebuildClassFor___: anId asString parts: parts module: modName
			path: path moduleClass: modClass.
		built isNil ifTrue: [^ aBlock value: 'not-harvested'].
		pair := built at: anId asString otherwise: nil.
		"Not a def the class statement registers in the module's own emit: a
		memo id (P4.6c) -- a method-local class, a class nested in a class
		body, a PEP 695 class -- which the build of its ENCLOSING statement
		registers.  Rebuild that statement: it makes the memo again, for this
		id and every other one below it -- unless an earlier rebuild of it
		already did, and the memo holds this def."
		pair isNil ifTrue: [ | memo |
			memo := self ___irSharedMethodTable___ at: anId asSymbol otherwise: nil.
			(memo notNil and: [(self ___irMemo___: memo fits: aCheckOrNil module: { modClass }) not])
				ifTrue: [memo := nil].
			memo isNil ifTrue: [
				(self ___irRebuildMemoIdsFor___: anId parts: parts module: modName path: path
					moduleClass: modClass)
						ifTrue: [memo := self ___irSharedMethodTable___ at: anId asSymbol otherwise: nil]].
			memo notNil ifTrue: [pair := { memo at: 2. memo size >= 3 ifTrue: [memo at: 3] ifFalse: [nil] }]].
		why := pair isNil
			ifTrue: [built isEmpty ifTrue: ['memo-id'] ifFalse: ['not-found']]
			ifFalse: [
				(aCheckOrNil notNil and: [(pair at: 2) ~= aCheckOrNil])
					ifTrue: ['check-mismatch'] ifFalse: [nil]].
		why notNil ifTrue: [
			refusals at: key put: why.
			^ aBlock value: why].
		pair at: 1]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: (aBlock value: 'error')]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irBuilderForMethod___: aMethod [
	"A builder that can generate aMethod's IR for any class, or nil: the cached
	one, else one rebuilt from the method's Python source.  nil for a text-
	compiled method and for an IR method with no def id to rebuild from (a
	module-level def, a doit, or a class method of a class built before ids
	were recorded) -- the consumer then shares the method on its own class,
	or refuses with a TypeError (___irCopyRefused___:site:onto:, P2.3b)."

	| builder t0 |
	aMethod isNil ifTrue: [^ nil].
	(BaseException ___isIRPythonMethod___: aMethod) ifFalse: [^ nil].
	builder := self ___irBuilderCache___ at: aMethod otherwise: nil.
	builder notNil ifTrue: [
		builder cacheTick notNil ifTrue: [builder cacheTick: self ___irBuilderCacheTick___].
		^ builder].
	t0 := Time millisecondClockValue.
	builder := self ___irRebuildBuilderFor___: aMethod.
	"The census's cost row for a miss: how many rebuilds, and their time
	(cpms:, milliseconds).  A refusal for want of a def id is its own row,
	``cp:rebuild:no-id'' (P2.3a): an IR method with no id is a module-level
	def, a doit's, or a class method built before #2173 recorded ids and
	never rebuilt since -- the last is what the next install's redeploy
	removes."
	self ___irCensusOn___ ifTrue: [
		self ___irCensusCopy___: 'rebuild'
			route: (builder notNil
				ifTrue: ['ok']
				ifFalse: [(self ___irDefIdOf___: aMethod) isNil
					ifTrue: ['no-id'] ifFalse: ['refused']])
			source: nil of: aMethod.
		self ___irCensusNote___: #'cpms:rebuild' module: self ___irCensusModuleName___
			def: ((self ___irDefIdOf___: aMethod) ifNil: ['?']) count: Time millisecondClockValue - t0].
	^ builder

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irCacheBuilder___: aBuilder forIdKey: aKey [
	"Remember aBuilder under aKey, a def id qualified by its module's file
	(___irIdCacheKeyFor___:), so an install statement whose id is no longer
	registered -- the class statement ran before in this session -- regenerates
	from it (P4.6).  The caller has just cached aBuilder under the method it
	generated (___irCacheBuilder___:forMethod:), which is what the limit counts
	and the eviction walks: dropping a builder drops its id keys too
	(___irBuilderCacheDrop___:).  Off with the cache (limit 0)."

	(aBuilder isNil or: [aKey isNil]) ifTrue: [^ self].
	self ___irBuilderCacheLimit___ = 0 ifTrue: [^ self].
	self ___irIdCache___ at: aKey put: aBuilder.
	^ self

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irCacheBuilder___: aBuilder forMethod: aMethod [
	"Remember that aBuilder generated aMethod.  When the cache holds more than
	___irBuilderCacheLimit___ BUILDERS, the least recently used quarter goes,
	under every key that names them.

	WHY BUILDERS, AND WHY RECENCY (P2.2).  The limit used to count keys, oldest
	inserted dropped first.  Once the MI merge regenerates its copies, every
	copy is a key of the builder it came from -- a class that takes
	unittest.TestCase as a SECONDARY base adds some 65 -- so a few such
	classes pushed TestCase's own builders out, and the next one rebuilt the
	whole class from source: measured, TestCase was rebuilt 22 times
	importing eight test modules, 22 of their 29.6 s of rebuilds.  Counting
	builders makes copies free, and a hit refreshing a builder's use keeps a
	popular base cached."

	| cache limit count |
	(aBuilder isNil or: [aMethod isNil]) ifTrue: [^ self].
	limit := self ___irBuilderCacheLimit___.
	limit = 0 ifTrue: [^ self].
	cache := self ___irBuilderCache___.
	count := SessionTemps current at: #'___grailIRBuilderCacheCount___' otherwise: 0.
	aBuilder cacheTick isNil ifTrue: [count := count + 1].
	aBuilder cacheTick: self ___irBuilderCacheTick___.
	cache at: aMethod put: aBuilder.
	SessionTemps current at: #'___grailIRBuilderCacheCount___' put: count.
	count > limit ifTrue: [
		| live keep |
		"Recount: a soft value the GC cleared took its builder with it."
		live := IdentitySet new.
		cache keysAndValuesDo: [:meth :builder | builder isNil ifFalse: [live add: builder]].
		SessionTemps current at: #'___grailIRBuilderCacheCount___' put: live size.
		live size > limit ifTrue: [
			keep := limit - ((limit // 4) max: 1).
			self ___irBuilderCacheDrop___: (IdentitySet withAll:
				((live asSortedCollection: [:a :b | a cacheTick <= b cacheTick]) asArray
					copyFrom: 1 to: live size - keep))]].
	^ self

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensus___ [
	"The census so far: #counts (reason Symbol -> def count), #examples
	(reason -> up to five 'module.def' names) and #byModule (module name ->
	reason -> count).  Reasons are
	FunctionDefAst>>___irIneligibilityReason___'s, plus #compiled, #fallback (an
	eligible def whose IR build raised), #classMethod (a def in a class body --
	not routed through the seam at all) and #nestedDef (a def or lambda inside a
	top-level def).  Meaningful only with the flag FORCED on
	(___irCodegenForce___:), so that #compiled means what it says.

	What is still TEXT is recorded beside them under prefixed keys, so the
	plan's text-retiring phases have rows to drive to zero:
	  ms:<Kind>  a module-body statement (all text: the body is one
	             ``initialize'')
	  cs:<Kind>  a class-body statement (all text)
	  th:irHelper / th:irNestedHelper  a method-local class (or a class
	             nested in one) whose helper is built through IR; the
	             compiled-text helper (th:helper, th:text:<reason>) went
	             with plan P3.7c, and a class the IR helper cannot build
	             refuses its def (classDef:irHelper:<reason>)
	  in:IR+literal / in:<category>  a class-build install statement: an IR
	             build carrying its text twin as a literal, or a text compile
	  lit:IR / lit:text  the characters of those literals
	  it:<kind>:<why>  which of those text compiles is a def's own source,
	             translated Python rather than templated support code
	             (ClassDefAst >> ___irNoteTextInstallOf___:key:classSide:)
	  tx:<kind> / by:<kind>  compiles of generated Smalltalk and their size
	             (___irCensusText:kind:)"

	^ SessionTemps current at: #'___grailIRCensus___' ifAbsent: [
		| d |
		d := KeyValueDictionary new.
		d at: #counts put: KeyValueDictionary new.
		d at: #examples put: KeyValueDictionary new.
		d at: #byModule put: KeyValueDictionary new.
		SessionTemps current at: #'___grailIRCensus___' put: d.
		d]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusClassMethodsOf___: moduleAst name: aModuleName [
	"Every def directly in a class body: a method the seam never sees."

	moduleAst body body do: [:stmt |
		(stmt isKindOf: ClassDefAst) ifTrue: [
			| stmts |
			stmts := stmt body.
			(stmts respondsTo: #body) ifTrue: [stmts := stmts body].
			(stmts isKindOf: SequenceableCollection) ifTrue: [
				stmts do: [:inner |
					(inner isKindOf: FunctionDefAst) ifTrue: [
						self ___irCensusNote___: #classMethod module: aModuleName
							def: stmt name asString , '.' , inner name asString count: 1]]]]]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusCopy___: aSite route: aRoute source: aSourceOrNil [
	"One row for a method COPIED onto another class or selector (plan P2.2):
	``cp:<site>:<route>'' counts the copies and ``cpb:<site>:<route>'' adds the
	characters of Smalltalk source recompiled for them.  The site says which
	consumer made the copy (mi, mi-class, enum, del-shadow, dispatch-shadow,
	direct, special, st-class); the route says how:
	  regen   regenerated from the method's IR builder (no text)
	  shared  the same GsNMethod installed under the new key (no text): an
	          IR method with no builder, on its own class (P2.3b), or one a
	          ``del'' or a re-merge sets aside
	  refused an IR method with no builder, onto another class or a special
	          receiver: the copy raised a TypeError (P2.3b)
	  text    a text-compiled method recompiled from its own source
	  none    nothing copied (no source, nothing to share)
	  helper  a method-local class's helper, not copied: it arrives with its def
	(``twin'', an IR method recompiled from its ___irTextSources___ text twin,
	went with the table in P2.3b.)
	The ``rebuild'' site is a builder rebuilt from source for a copy: ok,
	refused, or no-id (an IR method with no def id to rebuild from).  The
	``cp:helper:performed'' row (PyMethodIRBuilder >> ___irGenerateHelper___:for:)
	counts the class-statement helpers generated for a copy's class that has
	none of its own; ``cp:helper:class-performed'' those of a def that runs
	with the class as its receiver (__new__ and the implicit classmethods,
	P2.3b).
	A no-op unless the census is on."

	^ self ___irCensusCopy___: aSite route: aRoute source: aSourceOrNil of: nil

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusCopy___: aSite route: aRoute source: aSourceOrNil of: aMethodOrNil [
	"___irCensusCopy___:route:source:, naming the copied method (``Class>>sel'')
	in the row's examples, so a route can be traced to the methods taking it."

	| m what |
	self ___irCensusOn___ ifFalse: [^ self].
	m := self ___irCensusModuleName___.
	what := aMethodOrNil isNil
		ifTrue: [aSite]
		ifFalse: [[aMethodOrNil inClass name asString , '>>' , aMethodOrNil selector asString]
			on: Error do: [:ex | ex return: aSite]].
	self ___irCensusNote___: ('cp:' , aSite , ':' , aRoute) asSymbol
		module: m def: what count: 1.
	aSourceOrNil isNil ifFalse: [
		self ___irCensusNote___: ('cpb:' , aSite , ':' , aRoute) asSymbol
			module: m def: what count: aSourceOrNil size]

]

{ #category : 'Grail-IR Frame Limit' }
importlib class >> ___irCensusFrameSizeOf___: aMethod kind: aKind label: aLabelBlock [
	"With the census on, record how close aMethod and its blocks come to the
	frame limit: per kind, the largest last-step ip of a HOME method and of a
	BLOCK method, with its words and label, in the census's #frameMax, which
	___irStats___ shows.  Every method's last ip is read here, without the
	pre-filter, which is why only the census does it."

	| census table todo seen |
	census := self ___irCensus___.
	table := census at: #frameMax ifAbsent: [census at: #frameMax put: KeyValueDictionary new].
	todo := OrderedCollection with: aMethod.
	seen := IdentitySet new.
	[todo isEmpty] whileFalse: [
		| m key ip prev |
		m := todo removeFirst.
		(seen includes: m) ifFalse: [
			seen add: m.
			key := aKind asString , ((m == aMethod) ifTrue: [':home'] ifFalse: [':block']).
			ip := self ___frameLimitLastIpOf___: m.
			prev := table at: key otherwise: nil.
			(prev isNil or: [ip > (prev at: 1)]) ifTrue: [
				table at: key put: { ip. m basicSize.
					[aLabelBlock value] on: Error, BaseException do: [:ex | ex return: '?'] }].
			m blockLiterals do: [:blk | todo add: blk method]]].
	^ aMethod

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusKindOf___: aNode [
	"A statement's census kind: its AST class name without the ``Ast''
	suffix (``Assign'', ``ClassDef'', ``Expr'')."

	| n |
	n := aNode class name asString.
	^ (n size > 3 and: [(n copyFrom: n size - 2 to: n size) = 'Ast'])
		ifTrue: [n copyFrom: 1 to: n size - 3]
		ifFalse: [n]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusModuleClass___: aClassDef place: aKind note: aBlock [
	"The ``mc:'' rows of one module-level class statement
	(___irCensusModuleClasses___:)."

	| stmts readsCell scan |
	aBlock value: 'class' value: aClassDef.
	aBlock value: 'place:' , aKind value: aClassDef.
	(aClassDef decorator_list ifNil: [#()]) isEmpty ifFalse: [aBlock value: 'decorated' value: aClassDef].
	(aClassDef keywords ifNil: [#()]) do: [:kw |
		aBlock
			value: ((kw name notNil and: [kw name asString = 'metaclass']) ifTrue: ['metaclass'] ifFalse: ['keywords'])
			value: aClassDef].
	(aClassDef bases ifNil: [#()]) size = 0 ifTrue: [aBlock value: 'bases:none' value: aClassDef].
	(aClassDef bases ifNil: [#()]) size > 1 ifTrue: [aBlock value: 'bases:multiple' value: aClassDef].
	stmts := aClassDef body isNil ifTrue: [#()] ifFalse: [aClassDef body body ifNil: [#()]].
	(stmts anySatisfy: [:s | (s isKindOf: AssignAst)
		and: [(s targets ifNil: [#()]) anySatisfy: [:t |
			(t isKindOf: NameAst) and: [t id asString = '__slots__']]]])
			ifTrue: [aBlock value: 'body:slots' value: aClassDef].
	(stmts anySatisfy: [:s | s isKindOf: AnnAssignAst])
		ifTrue: [aBlock value: 'body:annotation' value: aClassDef].
	(stmts anySatisfy: [:s | (s isKindOf: FunctionDefAst)
		and: [(s decorator_list ifNil: [#()]) notEmpty]])
			ifTrue: [aBlock value: 'body:methodDecorator' value: aClassDef].
	(stmts anySatisfy: [:s | s isKindOf: ClassDefAst])
		ifTrue: [aBlock value: 'body:nestedClass' value: aClassDef].
	(stmts anySatisfy: [:s | { IfAst. ForAst. AsyncForAst. WhileAst. TryAst. WithAst. AsyncWithAst. MatchAst }
		anySatisfy: [:k | s isKindOf: k]])
			ifTrue: [aBlock value: 'body:controlFlow' value: aClassDef].
	([aClassDef ___classBodyWalrusNames___ notEmpty] on: Error do: [:ex | ex return: false])
		ifTrue: [aBlock value: 'body:walrus' value: aClassDef].
	#('__init_subclass__' '__new__') do: [:dn |
		(stmts anySatisfy: [:s | (s isKindOf: FunctionDefAst) and: [s name asString = dn]])
			ifTrue: [aBlock value: 'def:' , dn value: aClassDef]].
	"A zero-argument super() or a bare __class__ anywhere in the class's own
	defs (and lambdas), not in a nested class, which has its own cell."
	readsCell := false.
	scan := nil.
	scan := [:value |
		readsCell ifFalse: [
			(value isKindOf: SequenceableCollection)
				ifTrue: [value isString ifFalse: [value do: [:each | scan value: each]]]
				ifFalse: [
					((value isKindOf: AbstractNode) and: [(value isKindOf: ClassDefAst) not]) ifTrue: [
						((value isKindOf: NameAst) and: [value id asString = '__class__'])
							ifTrue: [readsCell := true].
						((value isKindOf: CallAst)
							and: [(value function isKindOf: NameAst)
							and: [value function id asString = 'super'
							and: [(value arguments ifNil: [#()]) isEmpty]]])
								ifTrue: [readsCell := true].
						value class allInstVarNames doWithIndex: [:nm :i |
							nm == #parent ifFalse: [scan value: (value instVarAt: i)]]]]]].
	stmts do: [:s |
		(s isKindOf: FunctionDefAst) ifTrue: [scan value: s body]].
	readsCell ifTrue: [aBlock value: 'classCell' value: aClassDef].
	^ self

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusModuleClasses___: aModuleAst [
	"One set of ``mc:'' rows per MODULE-LEVEL class statement of aModuleAst:
	a class that is a statement of the module body, or one nested in a
	module-level if, loop, try, with or match -- not one in a def, a lambda or
	another class.  These are the statements plan step P4.4 moves from text
	helpers to the class-build emitter's IR helper, and their shapes are what
	it has to get right, so the board shows its denominator before the move.

	  * ``mc:class'': every such statement;
	  * ``mc:place:<Kind>'': the module statement it is in (``ClassDef'' for
	    one at the top);
	  * header: ``mc:decorated'', ``mc:metaclass'' (a ``metaclass='' keyword),
	    ``mc:keywords'' (any other class keyword), ``mc:bases:none'',
	    ``mc:bases:multiple'';
	  * body: ``mc:body:slots'', ``mc:body:annotation'', ``mc:body:methodDecorator'',
	    ``mc:body:nestedClass'', ``mc:body:controlFlow'', ``mc:body:walrus''
	    (plan row H, classDef:walrus), ``mc:def:__init_subclass__'',
	    ``mc:def:__new__'';
	  * ``mc:classCell'': a method reads the defining class through a
	    zero-argument ``super()'' or ``__class__'' -- which a module-level
	    class reads by NAME today (#2388).

	A PEP 695 ``class C[T]'' is not among them: the parser makes it a class
	inside a scope function, and its module statements are a def, an
	assignment and a del (P4.4e)."

	| m note walk |
	m := self ___irCensusModuleName___.
	note := [:row :cls |
		self ___irCensusNote___: ('mc:' , row) asSymbol module: m def: cls name asString count: 1].
	walk := nil.
	walk := [:value :place |
		(value isKindOf: SequenceableCollection)
			ifTrue: [value isString ifFalse: [value do: [:each | walk value: each value: place]]]
			ifFalse: [
				(value isKindOf: ClassDefAst)
					ifTrue: [self ___irCensusModuleClass___: value place: place note: note]
					ifFalse: [
						((value isKindOf: AbstractNode)
							and: [((value isKindOf: FunctionDefAst) or: [value isKindOf: LambdaAst]) not])
								ifTrue: [
									value class allInstVarNames doWithIndex: [:nm :i |
										nm == #parent ifFalse: [walk value: (value instVarAt: i) value: place]]]]]].
	(aModuleAst body body ifNil: [#()]) do: [:stmt |
		walk value: stmt value: (self ___irCensusKindOf___: stmt)].
	^ self

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusModuleName___ [
	"The module a census row belongs to: the one being compiled, else the one
	whose body is running -- a class build, a runtime compile or a doit happens
	while its importer's initialize runs, after the compile context has been
	cleared -- else '?'."

	^ CallAst moduleNameBeingCompiled
		ifNil: [self ___initializingModuleName___ ifNil: ['?']]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusModuleStatements___: aSeam [
	"The statement seam's IR rows for one module body (P4.2).  ``ms:<kind>''
	counts every statement (___irCensusStatements:prefix:def:); beside it
	``msi:<kind>'' counts those BUILT THROUGH IR, so ms - msi is what is still
	text, and ``msr:<reason>'' says why a statement of a kind P4.2 builds is not
	(ModuleBodySeam class >> irRefusalOf:).  ``mh:irHelper'' counts the IR
	helpers among ``mh:helper'', ``mh:irSourceChars'' the characters of Python
	source they carry (P4.3a: a def statement's helper attaches the def's body
	too), and ``mh:irFallback'' the IR groups that failed to build and compiled
	as text."

	| m stmts ir |
	m := self ___irCensusModuleName___.
	ir := IdentitySet new.
	aSeam helpers do: [:h |
		"The annotate store's own helper, { 0. 0 }: ``mh:annotate:ir'' or
		``mh:annotate:text'', so a store compiled from text is a row of its own
		rather than only the gap between mh:helper and mh:irHelper."
		(h at: 4) = 0 ifTrue: [
			self ___irCensusNote___: ('mh:annotate:' , (h at: 6)) asSymbol
				module: m def: '<module>' count: 1].
		(h at: 6) == #ir ifTrue: [
			self ___irCensusNote___: #'mh:irHelper' module: m def: '<module>' count: 1.
			self ___irCensusNote___: #'mh:irSourceChars' module: m def: '<module>'
				count: (h at: 3) sourceString size.
			(h at: 4) to: (h at: 5) do: [:k | k > 0 ifTrue: [ir add: k]]]].
	aSeam annotateRefusal ifNotNil: [:r |
		self ___irCensusNote___: ('mh:annotate:refused:' , r asString) asSymbol
			module: m def: '<module>' count: 1].
	aSeam irFallbacks > 0 ifTrue: [
		self ___irCensusNote___: #'mh:irFallback' module: m def: '<module>' count: aSeam irFallbacks].
	stmts := aSeam moduleStatements.
	stmts doWithIndex: [:stmt :k |
		| r |
		(ir includes: k)
			ifTrue: [
				self ___irCensusNote___: ('msi:' , (self ___irCensusKindOf___: stmt)) asSymbol
					module: m def: '<module>' count: 1]
			ifFalse: [
				r := aSeam refusals isNil ifTrue: [nil] ifFalse: [aSeam refusals at: k].
				(r notNil and: [r ~~ #text]) ifTrue: [
					self ___irCensusNote___: ('msr:' , r asString) asSymbol
						module: m def: '<module>' count: 1]]]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusNote___: aReason module: aModuleName def: aDefName count: n [
	| census counts examples list byModule perModule |
	census := self ___irCensus___.
	counts := census at: #counts.
	counts at: aReason put: (counts at: aReason otherwise: 0) + n.
	examples := census at: #examples.
	list := examples at: aReason ifAbsent: [examples at: aReason put: OrderedCollection new].
	list size < 5 ifTrue: [list add: aModuleName asString , '.' , aDefName asString].
	"#byModule: module name -> (reason -> count), so a report can split the
	corpus (test.* against the stdlib it imports) and rank modules."
	byModule := census at: #byModule ifAbsent: [census at: #byModule put: KeyValueDictionary new].
	perModule := byModule at: aModuleName asString
		ifAbsent: [byModule at: aModuleName asString put: KeyValueDictionary new].
	perModule at: aReason put: (perModule at: aReason otherwise: 0) + n

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusOn___ [
	"True while the eligibility census is collecting (___irCensusOn:).  Off by
	default: the census re-runs the eligibility walk per def to name the
	refusing shape, which is not free.

	Also off while a method-local class's emit is being generated for cut 76's
	compiled-text transport OF A CLASS-BODY METHOD -- see
	ClassDefAst>>___irEmitClassBodyAsTextDo___:, which says why that emit is a
	duplicate and a module-level def's is not."

	^ ((SessionTemps current at: #'___grailIRCensusOn___' otherwise: false) == true)
		and: [(SessionTemps current at: #'___grailIRCensusSuppressed___' otherwise: false) not]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusOn: aBoolean [
	SessionTemps current at: #'___grailIRCensusOn___' put: aBoolean

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusReset___ [
	SessionTemps current removeKey: #'___grailIRCensus___' ifAbsent: [].
	SessionTemps current removeKey: #'___grailIRCensusUnregistered___' ifAbsent: []

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusStatements: aCollection prefix: aPrefix def: aName [
	"One row per statement of aCollection, keyed aPrefix , its kind: ``ms:''
	for a module body's statements, ``cs:'' for a class body's.  Every one of
	them is emitted as Smalltalk text today -- a module body is one text
	``initialize'', a class body is text inside it or inside a method-local
	class helper -- so these rows are what P4 and P3 move to IR."

	| m |
	m := self ___irCensusModuleName___.
	aCollection do: [:stmt |
		self ___irCensusNote___: (aPrefix , (self ___irCensusKindOf___: stmt)) asSymbol
			module: m def: aName count: 1]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusText: aSource kind: aKind [
	"Tally one compile of GENERATED SMALLTALK: ``tx:<kind>'' counts the
	compiles and ``by:<kind>'' adds the characters of source handed to the
	compiler (bytes, for the ASCII this codegen writes; a non-ASCII literal
	counts one per character).  The by: rows are the headline metric of what
	is still text: census_report.py splits the kinds into translated Python,
	which the IR migration retires, and templated support code, which stays.

	Called only under ___irCensusOn___, at the few places that hand source to
	the compiler (see the senders), so a census that is off costs one
	SessionTemps read per compile there and nothing else."

	| m |
	aSource isNil ifTrue: [^ self].
	m := self ___irCensusModuleName___.
	self ___irCensusNote___: ('tx:' , aKind) asSymbol module: m def: aKind count: 1.
	self ___irCensusNote___: ('by:' , aKind) asSymbol module: m def: aKind count: aSource size

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCensusTopLevelDef___: aDef module: aModuleName usedIR: usedIR [
	"One census row per top-level def, plus its nested defs / lambdas."

	| reason nested |
	reason := usedIR
		ifTrue: [#compiled]
		ifFalse: [[aDef ___irIneligibilityReason___ ifNil: [#fallback]]
			on: Error do: [:ex | #'invariant:reasonProbeRaised']].
	self ___irCensusNote___: reason module: aModuleName def: aDef name count: 1.
	nested := [aDef ___irNestedDefCount___] on: Error do: [:ex | 0].
	nested > 0 ifTrue: [
		self ___irCensusNote___: #nestedDef module: aModuleName def: aDef name count: nested]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irClassDefIdConsumed___: aClassDefAst name: aName [
	"The emission loop wrote the install statement for aName: its registration
	now belongs to the run-time half and must survive ___irForgetClassDefIds___:."

	(self ___irClassDefIdsFor___: aClassDefAst) removeKey: aName asString ifAbsent: []

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irClassDefIdsFor___: aClassDefAst [
	"name -> registered id for the class body being emitted (identity-keyed on
	the ClassDefAst node); ___irForgetClassDefIds___: drops it after emission."

	| all |
	all := SessionTemps current at: #'___grailIRClassDefIds___' ifAbsent: [
		SessionTemps current at: #'___grailIRClassDefIds___' put: IdentityKeyValueDictionary new].
	^ all at: aClassDefAst ifAbsent: [all at: aClassDefAst put: KeyValueDictionary new]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irClassEmitIsForTransport___ [
	"True while a method-local class statement's emit is being generated as the
	helper of cut 76 rather than as the module's own output.  It
	turns the class-method seam off (___irClassSeamEnabled___).  The CENSUS has
	a flag of its own (___grailIRCensusSuppressed___), set only in METHOD mode:
	see ClassDefAst>>___irEmitClassBodyAsTextDo___: for why that emit is a
	duplicate -- 326 phantom rows over fourteen test modules -- and a
	module-level def's is the only emit there is."

	^ SessionTemps current at: #'___grailIRSeamSuppressed___' otherwise: false

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irClassSeamEnabled___ [
	"Whether ClassDefAst's class-method seam (cut 36) may register a class-body
	def for a deferred IR build.  The flag itself, EXCEPT while a method-local
	class statement is being emitted for its helper (cut 76,
	ClassDefAst>>___irEmitClassBodyAsTextDo___:).  There the body's defs must
	come out as the plain ___compileMethod: statements the flag-off path emits:
	registering them would register a class-body method's defs twice (its text
	twin is generated as its own install statement's fallback literal anyway)
	and would leave table entries whose install statement runs, if ever, long
	after ___irPurgeDefTableForModule___: has dropped them.

	SINCE CUT 79 that is only half the rule, because a method-local class's
	methods ARE registered -- through the shared build, which needs no surviving
	table entry.  The two kinds of class register in exactly OPPOSITE emits, and
	the test is the one line below:

	  * a MODULE-SCOPE class registers while its emit is the module's own output
	    and NOT while it is a transport helper's (a helper only ever emits
	    classes that are method-local, so this half is unchanged);
	  * a METHOD-LOCAL class registers ONLY while its emit is the TRANSPORT one.
	    Its other emit is the one inside an enclosing class-body method's text
	    twin, which is generated whatever path builds that method (it is the
	    fallback literal of its own install statement) -- registering there would
	    register every such def TWICE, once for a statement that runs and once
	    for one that runs only if the enclosing method fell back."

	self ___irCodegenEnabled___ ifFalse: [^ false].
	^ (CallAst classDefIsModuleScope == false) == self ___irClassEmitIsForTransport___

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCodegenEnabled___ [
	"True when direct-to-IR method codegen is BOTH requested (the GRAIL_IR_CODEGEN
	flag) AND supported by this platform (___irCodegenSupported___).  When true,
	___buildModuleClassBody:name: routes every top-level def that ___irEligible___
	answers true for through GsNMethod's generateFromIR: (primitive 679) instead of
	source compilation; every other def, and the whole path when this is false, is
	unchanged.

	The platform gate is a VERSION COMPARISON, not a capability probe -- see
	___irCodegenSupported___, and do not rely on it to keep an under-equipped
	kernel off the IR path.  A 4.0 build older than the server commit the builder
	needs answers TRUE here and then FAILS, loudly, on the first def it tries to
	build.  That is deliberate (e647f739: ``errors during IR generation will be
	signalled normally so they can be debugged''), and the remedy is a newer
	product, not a fallback.  The gate was load-bearing while 3.7.x was supported,
	where the whole GsCom* API is absent, which is why the tests still exercise
	both branches."

	"ON BY DEFAULT since cut 131 -- the flag now DISABLES the path (see
	 ___irCodegenFlag___), and the platform gate below is what makes the
	 default safe on a kernel without the builder API."
	^ self ___irCodegenFlag___ and: [self ___irCodegenSupported___]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCodegenEnabledInvalidate___ [
	"Clear the cached GRAIL_IR_CODEGEN flag so the next
	``___irCodegenEnabled___'' re-reads the env variable.  Paired with the
	reader for tests that toggle the flag mid-session."

	| temps |
	temps := SessionTemps current.
	temps removeKey: #'___grailIRCodegenEnabled___' ifAbsent: [].
	temps removeKey: #'___grailIRCodegenChecked___' ifAbsent: [].
	temps removeKey: #'___grailIRModuleStatementsEnabled___' ifAbsent: [].
	temps removeKey: #'___grailIRModuleStatementsChecked___' ifAbsent: [].

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCodegenFlag___ [
	"Whether the GRAIL_IR_CODEGEN flag REQUESTS the IR path (independent of whether
	the platform can honour it -- see ___irCodegenEnabled___).  Reads the env var
	the first time it's asked per session and caches the boolean in SessionTemps
	(same shape as ``___codegenTraceDir___'': each gem reads its own env var, no
	committed slot).

	ON BY DEFAULT since cut 131.  The env var now turns the IR path OFF rather
	than on: unset, empty, or any value other than ``0'' / ``false'' / ``no'' /
	``off'' answers true, and those four (any case) answer false.

	An EMPTY value reads as ON, which is the one judgement call here.  It used
	to read as off, but that was the default anyway; now it would be the only
	way to disable the path by accident -- ``GRAIL_IR_CODEGEN=$SOMETHING'' with
	SOMETHING unset would silently take a suite off the path it is meant to be
	gating.  Disabling is explicit, and says so.

	``GRAIL_IR_CODEGEN=1'' therefore still means what it always meant and every
	script that sets it keeps working; the flag-off arm of a comparison now
	needs ``GRAIL_IR_CODEGEN=0''.

	___irCodegenForce___: seeds it for tests (both ways -- a test wanting the
	text path asks for ``false'' rather than relying on the ambient default);
	``importlib ___irCodegenEnabledInvalidate___'' resets the cache."

	| temps raw on |
	temps := SessionTemps current.
	(temps includesKey: #'___grailIRCodegenChecked___')
		ifTrue: [^ temps at: #'___grailIRCodegenEnabled___' ifAbsent: [true]].
	raw := System gemEnvironmentVariable: 'GRAIL_IR_CODEGEN'.
	on := self ___irCodegenFlagFor___: raw.
	temps at: #'___grailIRCodegenEnabled___' put: on.
	temps at: #'___grailIRCodegenChecked___' put: true.
	^ on

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCodegenFlagFor___: rawOrNil [
	"Does this raw GRAIL_IR_CODEGEN value ask for the IR path?  Split out from
	___irCodegenFlag___ so the answer can be TESTED for each spelling without
	an SUnit case having to alter the OS environment of a running gem.  It is
	also the rule for the other on-by-default flags, GRAIL_IR_MODULE_STATEMENTS
	and GRAIL_DIRECT_CALLS.

	Unset or empty is ON; only an explicit off-word disables.  ``asLowercase''
	rather than a list of spellings: the list this replaced held ``false'' and
	``FALSE'' but not ``False'', and ``no''/``NO'' but not ``No'', so a
	perfectly reasonable spelling of OFF quietly meant ON -- which after the
	default flipped would be a suite measuring the IR path while reporting
	itself as the text arm."

	rawOrNil isNil ifTrue: [^ true].
	rawOrNil isEmpty ifTrue: [^ true].
	^ (#('0' 'false' 'no' 'off') includes: rawOrNil asLowercase) not

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCodegenForce___: aBoolean [
	"Seed the cached GRAIL_IR_CODEGEN flag directly, bypassing the env-var read,
	so an SUnit test can drive the IR path without touching the OS environment.
	Paired with ___irCodegenEnabledInvalidate___ (call it in tearDown)."

	| temps |
	temps := SessionTemps current.
	temps at: #'___grailIRCodegenEnabled___' put: aBoolean.
	temps at: #'___grailIRCodegenChecked___' put: true.

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irCodegenSupported___ [
	"Whether this GemStone can actually run the direct-to-IR path -- true on 4.0+
	(the kernel GsCom* builder API + GsNMethod>>generateFromIR:, primitive 679),
	false on 3.7.x where the GsCom* node ivar layout differs and the builder
	raises.  Computed once per session and cached in SessionTemps.  This is the
	platform gate that lets the two versions share one code base: the IR-specific
	tests and the seam both consult it, so 3.7.x skips the 4.0-only path instead of
	failing on it.

	IT IS A VERSION COMPARISON, NOT A CAPABILITY PROBE.  PyMethodIRBuilder class >>
	supportedOnThisPlatform answers ``System _gemVersionNum >= 40000'' and builds
	nothing, so a 4.0 build OLDER than the server commit the builder needs
	(e647f739: aee5f5d51 or later) reads TRUE here and then fails on the first def
	it tries to build -- on a 2026-08-05 4.0.0 the failure is
	``a GsComMethNode does not understand #envId'', which takes install.sh's gemdb
	deploy down with it.  That loudness is deliberate, not an oversight: the same
	commit removed the ___irNoteFallback___:error: sends so ``errors during IR
	generation will be signalled normally so they can be debugged''.  The remedy is
	a newer product build; GRAIL_IR_CODEGEN=0 is the local workaround.

	This comment used to claim the opposite -- a generative probe that builds a
	throwaway ``^ 42'' and so reads false on an under-equipped 4.0 -- and that
	claim cost a reader a wrong diagnosis.  If someone does make it generative, the
	IR arm's ``testTheIRArmActuallyCompiledTheFixture'' tests are the guard that a
	silent fallback does not turn the arm vacuous."

	| temps |
	temps := SessionTemps current.
	(temps includesKey: #'___grailIRSupportedChecked___')
		ifTrue: [^ temps at: #'___grailIRSupported___' ifAbsent: [false]].
	^ [| ok |
		ok := (PythonAst at: #PyMethodIRBuilder) supportedOnThisPlatform.
		temps at: #'___grailIRSupported___' put: ok.
		temps at: #'___grailIRSupportedChecked___' put: true.
		ok]
			on: Error do: [:e |
				temps at: #'___grailIRSupported___' put: false.
				temps at: #'___grailIRSupportedChecked___' put: true.
				false]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irCopyRefusal___: aMethod site: aSite onto: aClass [
	"The text of the TypeError or warning for a refused copy
	(___irCopyRefused___:site:onto:, ___irShadowRefused___:onto:)."

	| cause what modName |
	cause := [self ___irNoBuilderCauseOf___: aMethod for: aClass]
		on: Error do: [:ex | ex return: 'Grail could not rebuild it from its Python source'].
	modName := [self ___irModuleNameOf___: aMethod] on: Error do: [:ex | ex return: nil].
	what := [aMethod inClass isMeta
			ifTrue: [aMethod inClass thisClass name asString]
			ifFalse: [aMethod inClass name asString]]
		on: Error do: [:ex | ex return: '?'].
	what := what , '.' , (self ___irPythonNameOf___: aMethod).
	^ 'Grail cannot copy ' , what
		, (modName isNil ifTrue: [''] ifFalse: [' (module ''' , modName , ''')'])
		, ' for ' , (self ___irCopySiteDescription___: aSite onto: aClass)
		, ': it was compiled through IR, and an IR method is copied by '
		, 'regenerating it from its Python source, which failed because '
		, cause , '.  Re-import the module so its classes are built again.'

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irCopyRefused___: aMethod site: aSite onto: aClass [
	"Raise the TypeError for a copy of aMethod, an IR-built method, that can
	be neither generated for aClass nor shared there (P2.3b): the copy needs
	a builder, ___irBuilderForMethod___: found none or the one it found would
	not generate for aClass, and a method shared onto another class (or run
	with a special receiver) is wrong.  Counted as ``cp:<site>:refused''.

	Until P2.3b such a copy recompiled the method's Smalltalk text twin from
	the class-side ___irTextSources___ table.  Every case that reaches here
	was already stale with it -- the twin of a module whose source changed is
	the old text too -- so the error says what to do instead: re-import the
	module, which builds the class again from its source."

	self ___irCensusCopy___: aSite route: 'refused' source: nil of: aMethod.
	^ TypeError @env1:___signal___: (self ___irCopyRefusal___: aMethod site: aSite onto: aClass)

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irCopySiteDescription___: aSite onto: aClass [
	"What a copy at aSite (a census site) is for, as ___irCopyRefused___:site:onto:'s
	TypeError says it."

	| target |
	target := '''' , aClass name asString , ''''.
	aSite = 'mi' ifTrue: [^ 'class ' , target , ', which inherits it from a secondary base'].
	aSite = 'mi-class' ifTrue: [^ target , ', which inherits it from a secondary base'].
	aSite = 'enum' ifTrue: [^ 'the Enum class ' , target].
	aSite = 'dispatch-shadow' ifTrue: [
		^ 'a patch of a method ' , target , ' sends to self'].
	aSite = 'direct' ifTrue: [
		^ 'a call with five or more arguments on a ' , target , ' receiver'].
	aSite = 'special' ifTrue: [^ 'a call with a ' , target , ' receiver'].
	aSite = 'st-class' ifTrue: [^ '@smalltalk_class onto ' , target].
	^ aSite , ' onto ' , target

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irDefEntryForId___: anId check: aCheckOrNil [
	"___irDefEntryForId___:check:module: with the module found by the id's
	name."

	^ self ___irDefEntryForId___: anId check: aCheckOrNil module: nil

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irDefEntryForId___: anId check: aCheckOrNil module: aModuleOrNil [
	"{ the FunctionDefAst. its compile-context snapshot } for the class-body
	def anId names, harvested afresh from its module's source -- what a direct
	install needs to generate the def's text (___irTextOfDef___:) when an IR
	generation from a cached or rebuilt builder raised and there is no deferred
	registration to take it from.  nil when the module, its file or the def
	cannot be found, or when the source is not the one compiled: a tracked
	module's hash must match, and with aCheckOrNil the def's check must too.
	Only the failure path asks, so it parses each time.  Nothing persistent is
	written.  The module and file are found as a rebuild by id finds them
	(___irModuleLocationFor___:module:)."

	| parts modName loc modClass path ast harvested entry |
	parts := anId asString subStrings: '|'.
	parts size = 5 ifFalse: [^ nil].
	modName := parts at: 1.
	^ [
		loc := self ___irModuleLocationFor___: modName module: aModuleOrNil.
		loc isString ifTrue: [^ nil].
		modClass := loc at: 1.
		path := loc at: 2.
		ast := (self ___compilingFile___: path do: [
				ModuleAst parseSource: (self ___sourceStringForPath___: path)])
			path: path;
			yourself.
		ast name: modName.
		ast useTempsForBlock: false.
		ast setParent: nil.
		self expandStarImports: ast.
		harvested := self ___irHarvestDefsFor___: anId asString from: ast name: modName
			moduleClass: modClass.
		entry := harvested isNil ifTrue: [nil] ifFalse: [harvested at: anId asSymbol otherwise: nil].
		"A memo id (P4.6c) is registered by its enclosing statement's build,
		not by the class emit the harvest runs: rebuild that statement and
		take the def and its context as it registers (___irRegisterDef:...)."
		entry isNil ifTrue: [ | cap temps |
			cap := Array with: anId asSymbol with: nil.
			temps := SessionTemps current.
			temps at: #'___grailIRMemoCapture___' put: cap.
			[self ___irRebuildMemoIdsFor___: anId asString parts: parts module: modName
				path: path moduleClass: modClass]
				ensure: [temps removeKey: #'___grailIRMemoCapture___' ifAbsent: []].
			entry := cap at: 2].
		(entry notNil and: [aCheckOrNil notNil
			and: [(entry at: 1) ___irDefCheck___ ~= aCheckOrNil]]) ifTrue: [entry := nil].
		entry]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irDefIdFor___: aDef inClass: aClassDefAst name: aName classSide: classSideBool [
	"The registration id for a class-body def: DETERMINISTIC and
	SELF-IDENTIFYING -- ``<module>|<classOffset>|<defOffset>|<name>|<side>''.

	THIS USED TO BE A PER-SESSION COUNTER, and that is a silent corruption
	rather than a stale-lookup problem.  The id is compiled as a LITERAL into
	the class-build statement (ClassDefAst>>emitIRInstallOn:id:...), and that
	statement lives in a method which is COMMITTED -- a deployed framework, a
	canonical module -- and re-run in later sessions, and on every CALL of the
	enclosing def for a method-local class.  A later session's counter restarts
	at 1, so the embedded id names whatever that session happened to register
	in that position.

	___irInstallDef:on:or:category: guards the id being UNKNOWN (it falls back
	to the text source, which is safe and documented).  It cannot guard the id
	being KNOWN AND WRONG, and a selector check would not catch it either:
	measured on shard 5, `chain' took `SeqIter''s ___init__:kw: because both
	defs are named __init__.  The trace read

	    id=939 class=chain shared=__bool__       src=___init__:...
	    id=940 class=chain shared=___init__:kw:  src=__iter__

	-- the whole sequence shifted by one against the deployed code's ids.

	A deterministic key removes the failure mode rather than detecting it: an
	id from another session names the SAME logical def, so it either finds that
	def (correct) or finds nothing (the safe text fallback).

	A DOIT KEEPS THE COUNTER.  With no module name there is nothing to make the
	key unique -- two exec'd strings can both hold a class at offset 10 with an
	__init__ at offset 30 -- and a doit's method is not committed, so the
	cross-session recycling this fixes cannot reach it."

	| mod ws temps n |
	mod := [CallAst moduleNameBeingCompiled] on: Error do: [:ex | ex return: nil].
	(mod isNil or: [mod asString isEmpty]) ifTrue: [
		temps := SessionTemps current.
		n := (temps at: #'___grailIRDefCounter___' otherwise: 0) + 1.
		temps at: #'___grailIRDefCounter___' put: n.
		^ ('<doit>|' , n printString) asSymbol].
	ws := WriteStream on: String new.
	ws nextPutAll: mod asString;
		nextPut: $|; nextPutAll: (aClassDefAst beginPosition ifNil: [0]) printString;
		nextPut: $|; nextPutAll: (aDef beginPosition ifNil: [0]) printString;
		nextPut: $|; nextPutAll: aName asString;
		nextPut: $|; nextPutAll: (classSideBool ifTrue: ['c'] ifFalse: ['i']).
	^ ws contents asSymbol

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irDefIdOf___: aMethod [
	"The class-method registration id an IR method carries in its identity
	marker (PyMethodIRBuilder >> defId:) -- ``<module>|<classOffset>|
	<defOffset>|<name>|<side>'' -- or nil when it carries none."

	| prefix found |
	aMethod isNil ifTrue: [^ nil].
	prefix := (PythonAst at: #PyMethodIRBuilder) defIdLiteralPrefix.
	found := [aMethod literals
		detect: [:lit |
			(lit isKindOf: String)
				and: [(lit isKindOf: Symbol) not
				and: [lit size > prefix size
				and: [(lit at: 1) == $_
				and: [(lit copyFrom: 1 to: prefix size) = prefix]]]]]
		ifNone: [nil]]
			on: Error do: [:ex | ex return: nil].
	found isNil ifTrue: [^ nil].
	^ found copyFrom: prefix size + 1 to: found size

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irDefLabel___: aDef file: aPathOrNil [
	"How a strict-mode error names aDef: its qualified name, then the file and
	line it was written at -- ``'Outer.m.<locals>.inner' (/x/y.py, line 12)''.
	The qualified name is walked off the AST's parent chain, so it needs no
	compile context: the class-method seam's runtime half calls this after its
	snapshot has been put away."

	| parts node line where |
	parts := OrderedCollection with: ([aDef name asString] on: Error do: [:e | e return: '?']).
	node := aDef parent.
	[node notNil] whileTrue: [
		(node isKindOf: FunctionDefAst) ifTrue: [
			parts addFirst: '<locals>'; addFirst: node name asString].
		(node isKindOf: LambdaAst) ifTrue: [
			parts addFirst: '<locals>'; addFirst: '<lambda>'].
		(node isKindOf: ClassDefAst) ifTrue: [parts addFirst: node name asString].
		node := node parent].
	line := [aDef beginLine] on: Error do: [:e | e return: nil].
	where := (aPathOrNil ifNil: ['<unknown file>']) asString.
	line isNil ifFalse: [where := where , ', line ' , line printString].
	^ '''' , (parts inject: '' into: [:acc :p |
			acc isEmpty ifTrue: [p] ifFalse: [acc , '.' , p]]) , ''' (' , where , ')'

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irDefTable___ [
	"Session-side registry of class-body defs awaiting an IR build: id ->
	{ the FunctionDefAst. a compile-context snapshot }.  Filled by
	___irRegisterDef:forClass:name: while ClassDefAst emits a class body,
	consumed by ___irInstallDef:on:or:category: when the emitted class-build
	code runs.  Session-local like the compile context itself: a module builds
	and runs in one session, and a canonical (deployed) class keeps its methods
	in the repository, so nothing here needs to outlive the session."

	^ SessionTemps current at: #'___grailIRDefTable___' ifAbsent: [
		SessionTemps current at: #'___grailIRDefTable___' put: IdentityKeyValueDictionary new]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irErrorText___: anException [
	"anException's message text, or its class name when it has none (or
	answering it raises)."

	^ [anException messageText asString]
		on: Error do: [:e | e return: anException class name asString]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irFailInstallBuildHook___: aDef [
	"TEST HOOK (DirectClassInstallTestCase): raise, as a failed IR build would,
	when a deferred install builds a def whose name ___irFailInstallBuildsOf___:
	listed.  One SessionTemps probe when no test set it."

	| names |
	names := SessionTemps current at: #'___grailIRFailInstallBuilds___' otherwise: nil.
	names isNil ifTrue: [^ self].
	(names includes: aDef name asString) ifTrue: [
		^ self error: 'test hook: the IR build of ' , aDef name asString , ' was made to fail']

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irFailInstallBuildsOf___: aCollectionOrNil [
	"TEST HOOK: make every deferred install of a def named in aCollectionOrNil
	(Strings) fail its IR build, so a test can reach the build-failure path of
	a direct install (P4.6 D4b) without a def the IR backend really refuses.
	nil turns it off; pair a seed with ``___irFailInstallBuildsOf___: nil'' in
	tearDown."

	aCollectionOrNil isNil
		ifTrue: [SessionTemps current removeKey: #'___grailIRFailInstallBuilds___' ifAbsent: []]
		ifFalse: [SessionTemps current at: #'___grailIRFailInstallBuilds___'
			put: (aCollectionOrNil collect: [:n | n asString]) asSet]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irFailInstallGenerationHook___: aBuilder [
	"TEST HOOK (MethodLocalClassRebuildTestCase): raise, as a failed IR
	generation would, when an install generates a method from a builder -- the
	memo, the id cache, a rebuild -- whose def id's name ___irFailInstall
	GenerationsOf___: listed.  One SessionTemps probe when no test set it."

	| names parts |
	names := SessionTemps current at: #'___grailIRFailInstallGenerations___' otherwise: nil.
	names isNil ifTrue: [^ self].
	aBuilder defId isNil ifTrue: [^ self].
	parts := aBuilder defId subStrings: '|'.
	(parts size = 5 and: [names includes: (parts at: 4)]) ifTrue: [
		^ self error: 'test hook: the IR generation of ' , (parts at: 4) , ' was made to fail']

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irFailInstallGenerationsOf___: aCollectionOrNil [
	"TEST HOOK: make every install that generates from a builder (the memo, the
	id cache, a rebuild by id) of a def whose id names it in aCollectionOrNil
	(Strings: the id's name part, ``get'' or ``class>>name'') fail, so a test
	can reach a direct install's failure path for a method-local class (P4.6
	D4b) without a def the IR backend really refuses.  nil turns it off."

	aCollectionOrNil isNil
		ifTrue: [SessionTemps current removeKey: #'___grailIRFailInstallGenerations___' ifAbsent: []]
		ifFalse: [SessionTemps current at: #'___grailIRFailInstallGenerations___'
			put: (aCollectionOrNil collect: [:n | n asString]) asSet]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irFileOf___: aModuleOrNil else: aPathOrNil [
	"The source file a rebuild reads for aModuleOrNil: its ``__file__'', else
	aPathOrNil -- the file a memo id's statement was compiled from (P4.6c),
	for a module of which no instance is loaded or one minted with no
	``__file__''.  A String, or nil."

	| path |
	path := aModuleOrNil isNil
		ifTrue: [nil]
		ifFalse: [[self ___moduleCodeFilename___: aModuleOrNil] on: Error do: [:ex | ex return: nil]].
	(path isNil or: [path == None]) ifTrue: [path := aPathOrNil].
	(path isNil or: [path == None]) ifTrue: [^ nil].
	^ (self ___codeFilenameOf___: path) asString

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irForgetClassDefIds___: aClassDefAst [
	"Drop the per-class map, AND every registration in it the emission loop did
	not consume (___irClassDefIdConsumed___:name:): a def registered by a class
	emit whose install statement is never written -- ClassDefAst generates some
	class bodies more than once, and only the last pass's statements are what
	runs -- would otherwise hold its AST (and through the parent chain the
	whole module's) in the table for the session.  640 such entries after
	twenty stdlib imports; the cold flag-on shards died of it."

	| all ids table shared |
	all := SessionTemps current at: #'___grailIRClassDefIds___' otherwise: nil.
	all isNil ifTrue: [^ self].
	ids := all at: aClassDefAst otherwise: nil.
	ids isNil ifTrue: [^ self].
	table := self ___irDefTable___.
	shared := SessionTemps current at: #'___grailIRSharedMethods___' otherwise: nil.
	ids do: [:entry |
		table removeKey: (entry at: 1) ifAbsent: [].
		"A cut-79 memo needs the same release, for the same reason: a class emit
		ClassDefAst generates more than once registers its defs each time, and
		only the last pass's install statements are what runs.  A GsNMethod is
		smaller than an AST but there is no reason to keep one nothing can name."
		shared ifNotNil: [:t | t removeKey: (entry at: 1) ifAbsent: []]].
	all removeKey: aClassDefAst ifAbsent: []

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irHarvestDefsFor___: anId from: aModuleAst name: aModuleName moduleClass: aModuleClass [
	"Re-run the class-body emit that registered anId -- the module-level
	statement holding its class, under the compile context a module build sets
	up -- and answer what it registered: id -> { the FunctionDefAst. the
	compile-context snapshot }, for every IR-eligible def of every class in
	that statement.  The generated TEXT is thrown away.

	This is the context a rebuild needs and a small per-class record could
	not give: a class-body def is emitted under some fifty compile-context
	keys (the class's function, property, slot and captured-name sets, the
	module's variable, function, class and import names, the class-cell
	flags, ...), and the text twin's generation sets some of them as it goes.
	Re-running the emit that set them the first time reproduces them exactly,
	and the deterministic id finds the def again.

	Nothing persistent is written.  The emit's own registries are session
	temps (the def table and the per-class id map) and it
	releases what it does not hand on; this takes the def-table entries it
	added and puts back any entry that was there before under the same id (a
	load of that very module may be in flight)."

	| table stmt classOff |
	classOff := Integer fromString: ((anId subStrings: '|') at: 2).
	stmt := aModuleAst body body
		detect: [:s |
			(s beginPosition ifNil: [0]) <= classOff
				and: [classOff <= (s endPosition ifNil: [0])]]
		ifNone: [nil].
	stmt isNil ifTrue: [^ nil].
	table := self ___irDefTable___.
	^ self ___irWithRebuildContextFor___: aModuleAst name: aModuleName moduleClass: aModuleClass
		do: [:before |
			| harvested |
			CallAst moduleBodyBeingCompiled: true.
			[| ws |
			ws := PrettyWriteStream on: Unicode7 new.
			ws markStartOfMethod.
			stmt printSmalltalkOn: ws]
				on: CompileWarning do: [:ex | ex resume].
			harvested := IdentityKeyValueDictionary new.
			table keysAndValuesDo: [:k :v |
				((before includesKey: k) not or: [(before at: k) ~~ v])
					ifTrue: [harvested at: k put: v]].
			harvested]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irIdCache___ [
	"The builder cache's id keys (P4.6): ``<def id>|<module file>'' -> the
	builder the def's last build in this session made.  Keyed by the FILE as
	well as the id because one module can be deployed into several app
	namespaces from different files, and the id names only the module.  Soft
	values, like the cache itself; dropped with it per module and in full
	(___irBuilderCacheForgetModule___:, ___irBuilderCacheReset___)."

	^ SessionTemps current at: #'___grailIRIdCache___' ifAbsent: [
		SessionTemps current at: #'___grailIRIdCache___' put: KeySoftValueDictionary new]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irIdCacheKeyFor___: anId [
	"anId's key in ___irIdCache___, ``<id>|<file of its module>'', or nil when
	the id names no module this session can see (a doit's), or the module has
	no file."

	| parts inst path |
	parts := anId asString subStrings: '|'.
	parts size = 5 ifFalse: [^ nil].
	^ [
		inst := self ___irModuleNamed___: (parts at: 1).
		inst isNil ifTrue: [^ nil].
		path := self ___irPathOfModule___: inst named: (parts at: 1).
		path isNil ifTrue: [nil] ifFalse: [anId asString , '|' , path]]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irIdCacheKeyFor___: anId module: aModuleOrNil [
	"___irIdCacheKeyFor___: for an install statement: with aModuleOrNil, a memo
	id's statement's { module class. file } (P4.6c), the module is the one of
	that class wherever it is loaded, else the file the statement names, and
	the key also names the class -- a builder made for one module class is not
	another's, even from the same file.  nil when there is no file."

	| parts found inst path |
	aModuleOrNil isNil ifTrue: [^ self ___irIdCacheKeyFor___: anId].
	parts := anId asString subStrings: '|'.
	parts size = 5 ifFalse: [^ nil].
	^ [
		found := self ___irModuleInstanceOf___: (aModuleOrNil at: 1) named: (parts at: 1).
		inst := found isNil ifTrue: [nil] ifFalse: [found at: 1].
		path := self ___irFileOf___: inst else: (aModuleOrNil at: 2).
		path isNil
			ifTrue: [nil]
			ifFalse: [anId asString , '|' , path , '|' , (aModuleOrNil at: 1) asOop printString]]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irInstall___: aBuilder selector: aSelector on: aClass category: aCategory outcome: anOutcome id: anId text: aTextBlock [
	"Generate aBuilder's method for aClass and install it under aCategory,
	counting the install as anOutcome; if the generation raises (counted as a
	fallback, raised in strict mode: ___irRegenerateMethod___:selector:on:
	category:), compile the text ``aTextBlock value: nil'' answers instead and
	count ``fallback-text'' -- the statement's literal for the old statement,
	text generated now for a direct one (___irInstallDef:on:check:category:)."

	(self ___irRegenerateMethod___: aBuilder selector: aSelector on: aClass category: aCategory)
		ifTrue: [
			"Cached under this class's method as well, so a copy of the method
			can be regenerated too (___irRegenerate___:onto:category:)."
			self ___irCacheBuilder___: aBuilder
				forMethod: (aClass compiledMethodAt: aSelector environmentId: 1 otherwise: nil).
			self ___irNoteInstall___: anOutcome id: anId.
			^ aClass].
	self ___irNoteInstall___: 'fallback-text' id: anId.
	^ aClass @env1:___compileMethod: (aTextBlock value: nil) category: aCategory

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irInstallDef: anId on: aClass check: aCheckOrNil category: aCategory [
	"The DIRECT class-method install (P4.6b), what a module-scope class's build
	runs for each IR def: ``importlib @env0:___irInstallDef: #'<id>' on: <cls>
	check: <n> category: '<cat>''' (ClassDefAst >> emitIRDirectInstallOn:...).
	There is NO source literal: the committed class build holds the def's id
	and its check value (P4.6 D8, FunctionDefAst >> ___irDefCheck___), not its
	text.

	Resolved as ___irResolveInstall___:... resolves every install -- this
	session's deferred registration, the memo, the id cache, a rebuild by id
	from the module's source (with aCheckOrNil) -- and:

	  * IR whatever this session's GRAIL_IR_CODEGEN says (P4.6 D6): the code
	    running is IR-arm code, and the flag decides how NEW code is generated;
	  * a build or generation that raises is counted as a fallback (strict mode
	    raises there) and then compiles TEXT GENERATED NOW from the def and its
	    compile context (D4b, ___irTextOfDef___:) -- the text the text arm
	    compiles for the def;
	  * an id that cannot be rebuilt raises ImportError naming the method, its
	    class and module, why, and the remedy (D4), counted as
	    ``rebuild-refused:<reason>''."

	^ self ___irResolveInstall___: anId on: aClass check: aCheckOrNil category: aCategory
		text: [:entryOrNil |
			| entry |
			entry := entryOrNil ifNil: [self ___irDefEntryForId___: anId check: aCheckOrNil].
			entry isNil ifTrue: [^ self ___irInstallRefused___: anId on: aClass reason: 'no-text'].
			self ___irTextOfDef___: entry]
		refused: [:why | self ___irInstallRefused___: anId on: aClass reason: why]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irInstallDef: anId on: aClass check: aCheckOrNil module: aModuleClass file: aPath category: aCategory [
	"The DIRECT install of a MEMO id's def (P4.6c): a method-local class's, a
	class's nested in a class body, a PEP 695 class's.  ``importlib
	@env0:___irInstallDef: #'<id>' on: <cls> check: <n> module: <the module
	class> file: '<the file it was compiled from>' category: '<cat>'''
	(ClassDefAst >> emitIRDirectInstallOn:...).

	___irInstallDef:on:check:category: in every respect but one: the module.
	This statement runs on every call of its enclosing def, in any later
	session and wherever the code is reached from -- a session that never ran
	or joined the module's namespace, one whose ``__main__'' is another file
	-- so the module is never looked up by NAME, which would find another
	module or none.  It is the one whose class is aModuleClass, wherever this
	session has it loaded (___irModuleInstanceOf___:named:); the file is that
	instance's, else aPath.  A module with no instance loaded, or one not
	registered where its hash is recorded, is untracked: the rebuild then
	needs aCheckOrNil (P4.6 D8), which this statement always carries for a
	def with a source slice."

	| ctx |
	ctx := { aModuleClass. aPath }.
	^ self ___irResolveInstall___: anId on: aClass check: aCheckOrNil module: ctx category: aCategory
		text: [:entryOrNil |
			| entry |
			entry := entryOrNil ifNil: [self ___irDefEntryForId___: anId check: aCheckOrNil module: ctx].
			entry isNil ifTrue: [^ self ___irInstallRefused___: anId on: aClass reason: 'no-text'].
			self ___irTextOfDef___: entry]
		refused: [:why | self ___irInstallRefused___: anId on: aClass reason: why]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irInstallDef: anId on: aClass or: aSource category: aCategory [
	"The class-method seam's RUNTIME half with a LITERAL: ``importlib
	@env0:___irInstallDef: <id> on: <cls> or: '<source>' category: '<cat>'''.
	Since P4.6c only a doit's id (``<doit>|n'', which names no module to
	rebuild from) is emitted this way (ClassDefAst >> emitIRInstallOn:...),
	and class builds committed before P4.6 still send it (P4.6 D7).

	The id is resolved first (___irResolveInstall___:..., ``memo'',
	``deferred'', ``id-cache'', ``rebuilt''), exactly as a direct install's;
	aSource is compiled only when that fails -- a build that raised
	(``fallback-text'', counted as a fallback and raised in strict mode) or an
	id it could not rebuild (``rebuild-refused:<reason>'') -- or with IR
	codegen off in this session (``literal:flag-off'').  Since P4.6c a memo id
	that names its module installs directly too, so the flag-off rule is left
	to the statements this one is still emitted for: a doit's, and code
	committed before P4.6."

	self ___irCodegenEnabled___ ifFalse: [
		"Release a deferred registration all the same."
		self ___irDefTable___ removeKey: anId ifAbsent: [].
		self ___irNoteInstall___: 'literal:flag-off' id: anId.
		^ aClass @env1:___compileMethod: aSource category: aCategory].
	^ self ___irResolveInstall___: anId on: aClass check: nil category: aCategory
		text: [:entryOrNil | aSource]
		refused: [:why | aClass @env1:___compileMethod: aSource category: aCategory]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irInstallRefused___: anId on: aClass reason: aReason [
	"A direct install (___irInstallDef:on:check:category:) whose def cannot be
	built from anything this session has: raise ImportError naming the method,
	its class, its module, why, and what to do (P4.6 D4).  The outcome was
	counted by the caller."

	| parts what why |
	parts := anId asString subStrings: '|'.
	what := parts size = 5
		ifTrue: ['method ''' , (parts at: 4) , ''' of class ''' , aClass name asString
			, ''' from module ''' , (parts at: 1) , '''']
		ifFalse: ['a method of class ''' , aClass name asString , ''''].
	why := aReason = 'no-module' ifTrue: ['its module is not loaded in this session']
		ifFalse: [aReason = 'no-file' ifTrue: ['its module has no source file']
		ifFalse: [aReason = 'file-gone' ifTrue: ['its source file is gone']
		ifFalse: [aReason = 'hash-mismatch' ifTrue: ['its source file has changed since the class statement was compiled']
		ifFalse: [aReason = 'check-mismatch' ifTrue: ['the def at its position in the source is not the one compiled']
		ifFalse: [aReason = 'not-found' ifTrue: ['the def is no longer in its source']
		ifFalse: [aReason = 'untracked' ifTrue: ['its module''s source is not tracked and the statement carries no check']
		ifFalse: [aReason = 'no-text' ifTrue: ['its IR build failed and its text could not be generated']
		ifFalse: ['it could not be rebuilt from its source']]]]]]]].
	^ ImportError @env1:___signal___:
		'cannot install ' , what , ' (def id ' , anId asString , '): ' , why , ' ('
			, aReason asString , '). Re-import the module (importlib.reload) or reinstall Grail.'

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irInstallsDirect___: anId [
	"Whether ClassDefAst emits the DIRECT install statement for anId
	(emitIRDirectInstallOn:..., P4.6b): a registration whose id names a
	module -- DEFERRED, a module-scope class's def, built when its statement
	runs, or a MEMO (P4.6c), a method-local, nested or PEP 695 class's def,
	built when its enclosing def was, which a later session without the memo
	makes again by rebuilding that def (___irRebuildMemoIdsFor___:...).  A
	doit's ``<doit>|n'' names no module, so nothing can rebuild it: it keeps
	the literal (P5)."

	anId isNil ifTrue: [^ false].
	((self ___irDefTable___ includesKey: anId)
		or: [self ___irSharedMethodTable___ includesKey: anId]) ifFalse: [^ false].
	^ (anId asString subStrings: '|') size = 5

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irIsMemoId___: anId [
	"Whether anId is a MEMO registration's (P4.6c) -- a method-local, nested
	or PEP 695 class's def, registered by the build of its enclosing def --
	and not a module-scope class's deferred one."

	anId isNil ifTrue: [^ false].
	^ (self ___irDefTable___ includesKey: anId) not
		and: [self ___irSharedMethodTable___ includesKey: anId]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irMemo___: aMemoEntry fits: aCheckOrNil module: aModuleOrNil [
	"Whether the memo's entry for an id (___irSharedMethodTable___) is the
	statement's: built from the def whose check the statement carries, and for
	the module class it names (P4.6c).  A missing part of either side does not
	count against it."

	(aCheckOrNil notNil and: [aMemoEntry size >= 3
		and: [(aMemoEntry at: 3) notNil and: [(aMemoEntry at: 3) ~= aCheckOrNil]]])
			ifTrue: [^ false].
	(aModuleOrNil notNil and: [aMemoEntry size >= 4
		and: [(aMemoEntry at: 4) notNil and: [(aMemoEntry at: 4) ~~ (aModuleOrNil at: 1)]]])
			ifTrue: [^ false].
	^ true

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irMethodFor___: aMethod on: aClass [
	"aMethod -- an IR-built Python method -- generated for aClass and NOT
	installed anywhere, or nil.  For the consumers that install the method
	themselves (a session method under a ``___grailDirect'' selector) or only
	run it (UnboundMethod's special-receiver form, which needs a method
	compiled against SmallInteger, Character, ... and must leave that class's
	dictionary alone).  nil when the method is not IR, cannot be rebuilt, or
	does not fit aClass (an instVar it reads that aClass lacks, a
	class-statement helper whose send was not recorded): the consumer then
	shares the method or refuses the copy (P2.3b).  A class statement in the
	def is no reason: the method performs a helper generated for aClass
	(PyMethodIRBuilder >> ___irPerformingHelpers___:do:, P2.3a)."

	| builder |
	builder := self ___irBuilderForMethod___: aMethod.
	builder isNil ifTrue: [^ nil].
	^ [builder ___irGenerateFor___: aClass definer: (self ___definingClassOf___: aMethod)]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irMethodFor___: aMethod on: aClass as: aSelector [
	"___irMethodFor___:on:, generated under aSelector -- the prefixed key a
	shadow or direct copy is installed under, which it must also answer as
	its own selector (PyMethodIRBuilder >> ___irGenerateFor___:as:definer:).  nil
	when it cannot be generated."

	| builder |
	builder := self ___irBuilderForMethod___: aMethod.
	builder isNil ifTrue: [^ nil].
	^ [builder ___irGenerateFor___: aClass as: aSelector
			definer: (self ___definingClassOf___: aMethod)]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irModuleInstanceOf___: aModuleClass named: aModuleName [
	"{ the loaded instance of aModuleClass. the namespace whose canonical
	registry holds it under aModuleName, or nil }, or nil when this session
	has none loaded.  Found by IDENTITY, never by name alone (P4.6c): every
	app's top file is ``__main__'', and so is whatever file this session ran
	last.  Looked for in sys.modules; in the canonical modules of the current
	namespace, the default one and every app's, whether or not this session
	joined it; and in the session's own singletons (module
	___sessionInstances___)."

	| namespaces apps nsOf inst |
	self ___canonicalModules___.
	namespaces := OrderedCollection new.
	namespaces add: self ___grailNamespace___.
	(namespaces includesIdentical: UserGlobals) ifFalse: [namespaces add: UserGlobals].
	apps := self ___grailApps___.
	apps isNil ifFalse: [
		apps do: [:ns | (namespaces includesIdentical: ns) ifFalse: [namespaces add: ns]]].
	nsOf := [:m |
		namespaces
			detect: [:ns | | reg |
				reg := ns at: #'GrailCanonicalModules' otherwise: nil.
				reg notNil and: [(reg at: aModuleName otherwise: nil) == m]]
			ifNone: [nil]].
	inst := [(self @env1:modules) at: aModuleName ifAbsent: [nil]]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil].
	(inst notNil and: [inst class == aModuleClass]) ifTrue: [^ { inst. nsOf value: inst }].
	namespaces do: [:ns | | reg m |
		reg := ns at: #'GrailCanonicalModules' otherwise: nil.
		m := reg isNil ifTrue: [nil] ifFalse: [reg at: aModuleName otherwise: nil].
		(m notNil and: [m class == aModuleClass]) ifTrue: [^ { m. ns }]].
	inst := module ___sessionInstances___ at: aModuleClass otherwise: nil.
	inst isNil ifFalse: [^ { inst. nsOf value: inst }].
	^ nil

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irModuleLocationFor___: aModuleName module: aModuleOrNil [
	"Where a rebuild by id reads a def's source: { the module class. the file.
	whether the file can be judged against a recorded hash }, or a refusal --
	``no-module'', ``no-file'', ``file-gone'', ``hash-mismatch''.

	With aModuleOrNil nil, the module is found by NAME (___irModuleNamed___:),
	as a module-scope class's statement finds it: it runs only in its own
	module's body (P4.6b).  With a memo id's statement's { module class.
	file } (P4.6c), the module is the instance of that class, wherever this
	session has one (___irModuleInstanceOf___:named:), and its file is that
	instance's, else the statement's -- with no instance loaded the code
	still runs (committed code holds its own module), and main compiled the
	literal there.  Its hash is judged in the namespace that registers that
	instance under its name; anywhere else it is untracked, and the caller
	decides what an untracked module needs."

	| inst path tracked found ns hashes |
	aModuleOrNil isNil ifTrue: [
		inst := self ___irModuleNamed___: aModuleName.
		inst isNil ifTrue: [^ 'no-module'].
		path := self ___irPathOfModule___: inst named: aModuleName.
		path isNil ifTrue: [^ 'no-file'].
		(GsFile existsOnServer: path) == true ifFalse: [^ 'file-gone'].
		tracked := self ___isTrackedModule___: aModuleName.
		(tracked and: [(self ___sourceIsAsBuiltOf___: aModuleName) not])
			ifTrue: [^ 'hash-mismatch'].
		^ { inst class. path. tracked }].
	found := self ___irModuleInstanceOf___: (aModuleOrNil at: 1) named: aModuleName.
	inst := found isNil ifTrue: [nil] ifFalse: [found at: 1].
	ns := found isNil ifTrue: [nil] ifFalse: [found at: 2].
	path := self ___irFileOf___: inst else: (aModuleOrNil at: 2).
	path isNil ifTrue: [^ 'no-file'].
	(GsFile existsOnServer: path) == true ifFalse: [^ 'file-gone'].
	hashes := ns isNil ifTrue: [nil] ifFalse: [ns at: #'GrailCanonicalModuleHashes' otherwise: nil].
	tracked := hashes notNil and: [hashes includesKey: aModuleName].
	(tracked and: [(self ___sourceHashNowOfPath___: path) ~= (hashes at: aModuleName)])
		ifTrue: [^ 'hash-mismatch'].
	^ { aModuleOrNil at: 1. path. tracked }

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irModuleNamed___: aModuleName [
	"The module instance a rebuild from a def id reads aModuleName's source
	through, or nil: the canonical one, else sys.modules', else this session's
	own singleton of it (module ___sessionInstances___).

	THE LAST IS NOT IN EITHER OF THE OTHERS.  Committed code that reaches a
	dependency module's global with no import of it in this session goes
	through ``module class >> instance'', which adopts the module's committed
	instance (registered, or recorded under its class), and otherwise mints a
	singleton -- running the module body on it only when the class is not
	committed.  That singleton is registered only as the session's instance of
	its class.  Its
	body's class statements find no deferred registration and install by id
	(P4.6b), so the rebuild has to find the module there: looking only in the
	canonical modules and sys.modules refused every such install as
	``no-module'' (itertools' chain under AnIdIsUniqueAmongLiveObjectsTestCase).

	A session instance is matched by its __name__ entry, else by the module
	its class records (___moduleClassKeyFor___:spelled:in:): a minted instance
	has no __name__, as the body does not set one.  A class built before
	classes recorded that is matched by its name, which
	___asSmalltalkModuleName___: made, with ``Py'' before it when that would
	shadow the compile scope (___buildModuleClass:name:).  More
	than one class-name match and no __name__ match answers nil rather than
	guess."

	| wanted inst named byClass className |
	wanted := aModuleName asString.
	inst := self ___canonicalModules___ at: wanted otherwise: nil.
	inst isNil ifFalse: [^ inst].
	inst := (self @env1:modules) at: wanted ifAbsent: [nil].
	inst isNil ifFalse: [^ inst].
	className := (self ___asSmalltalkModuleName___: wanted) asString.
	byClass := OrderedCollection new.
	[module ___sessionInstances___ keysAndValuesDo: [:cls :mod |
		(named isNil and: [mod isKindOf: module]) ifTrue: [
			((mod at: #'__name__' otherwise: nil)
				ifNil: [false] ifNotNil: [:n | n asString = wanted])
					ifTrue: [named := mod]
					ifFalse: [
						((cls _extraDictAt: #'GrailModuleName')
							ifNil: [cls name asString = className or: [cls name asString = ('Py' , className)]]
							ifNotNil: [:owner | owner = wanted])
								ifTrue: [byClass add: mod]]]]]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil].
	named isNil ifFalse: [^ named].
	^ byClass size = 1 ifTrue: [byClass first] ifFalse: [nil]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irModuleNameOf___: aMethod [
	"The name of the module aMethod's def came from: its def id's, else its
	class's __module__, else nil."

	| id cls m |
	id := self ___irDefIdOf___: aMethod.
	(id notNil and: [(id indexOf: $|) > 1]) ifTrue: [
		m := id copyFrom: 1 to: (id indexOf: $|) - 1.
		m = '<doit>' ifFalse: [^ m]].
	cls := aMethod inClass.
	cls isMeta ifTrue: [cls := cls thisClass].
	m := [cls @env1:___pyAttrLoad___: #'__module__'] on: Error do: [:ex | ex return: nil].
	^ (m isKindOf: CharacterCollection) ifTrue: [m asString] ifFalse: [nil]

]

{ #category : 'Grail-IR Codegen' }
importlib class >> ___irModuleStatementsEnabled___ [
	"Whether the statement seam builds the simple module statements through IR
	(P4.2, ModuleBodySeam class >> irRefusalOf:) rather than keeping every
	statement in text helpers, as P4.1 did.  Asked only on the IR arm: the text
	arm has no seam at all.

	On by default, read once per session from GRAIL_IR_MODULE_STATEMENTS with
	the rule GRAIL_IR_CODEGEN uses (___irCodegenFlagFor___:).  Off is the A/B
	control.  ___irModuleStatementsForce___: seeds it for a test;
	___irCodegenEnabledInvalidate___ resets it."

	| temps on |
	temps := SessionTemps current.
	(temps includesKey: #'___grailIRModuleStatementsChecked___')
		ifTrue: [^ temps at: #'___grailIRModuleStatementsEnabled___' ifAbsent: [true]].
	on := self ___irCodegenFlagFor___: (System gemEnvironmentVariable: 'GRAIL_IR_MODULE_STATEMENTS').
	temps at: #'___grailIRModuleStatementsEnabled___' put: on.
	temps at: #'___grailIRModuleStatementsChecked___' put: true.
	^ on

]

{ #category : 'Grail-IR Codegen' }
importlib class >> ___irModuleStatementsForce___: aBoolean [
	"Seed ___irModuleStatementsEnabled___ for a test, bypassing the env var."

	| temps |
	temps := SessionTemps current.
	temps at: #'___grailIRModuleStatementsEnabled___' put: aBoolean.
	temps at: #'___grailIRModuleStatementsChecked___' put: true

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irNoBuilderCauseOf___: aMethod for: aClass [
	"Why no copy of aMethod could be generated for aClass, as a phrase for
	___irCopyRefused___:site:onto:'s TypeError.  The checks are
	___irRebuildBuilderFor___:'s, in its order, re-made on the failure path
	only, and never rebuilding: the caller's rebuild just failed."

	| id parts modName inst path |
	(self ___irBuilderCache___ at: aMethod otherwise: nil) notNil ifTrue: [
		^ 'it could not be generated for ''' , aClass name asString , ''''].
	id := self ___irDefIdOf___: aMethod.
	id isNil ifTrue: [
		^ 'it carries no def id to rebuild it from (a class built before Grail '
			, 'recorded def ids, and not rebuilt since)'].
	parts := id subStrings: '|'.
	modName := parts at: 1.
	modName = '<doit>' ifTrue: [
		^ 'it was compiled by exec(), whose source Grail does not keep, and its '
			, 'builder is no longer cached'].
	inst := self ___irModuleNamed___: modName.
	inst isNil ifTrue: [^ 'module ''' , modName , ''' is not loaded'].
	path := [self ___moduleCodeFilename___: inst] on: Error do: [:ex | ex return: nil].
	(path isNil or: [path == None]) ifTrue: [path := self @env1:___moduleNameToPath___: modName].
	path isNil ifTrue: [^ 'module ''' , modName , ''' has no source file'].
	path := (self ___codeFilenameOf___: path) asString.
	(GsFile existsOnServer: path) == true ifFalse: [
		^ 'its source file ' , path , ' is gone'].
	(self ___sourceIsAsBuiltOf___: modName) ifFalse: [
		^ 'its source file ' , path , ' has changed since the class was built'].
	^ 'it could not be rebuilt from ' , path
		, ' (the def there no longer matches it, or did not generate for '''
		, aClass name asString , ''')'

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irNoteCompiled___: aFunctionDef [
	"Record that aFunctionDef was compiled through the IR path.  Not while a
	rebuild from source makes a memo again (___irWithRebuildContextFor___:
	name:moduleClass:do:): the load that compiled the def counted it."

	| temps |
	temps := SessionTemps current.
	(temps at: #'___grailIRMemoRebuilding___' otherwise: false) == true ifTrue: [^ self].
	temps at: #'___grailIRCompiledCount___'
		put: (temps at: #'___grailIRCompiledCount___' otherwise: 0) + 1.

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irNoteDoit___: aKey [
	"Count one doit under aKey in ___irStats___'s #doit (since
	___irStatsReset___) and #sessionDoit (the whole session)."

	| temps |
	temps := SessionTemps current.
	#(#'___grailIRDoits___' #'___grailIRDoitsTotal___') do: [:slot |
		| d |
		d := temps at: slot otherwise: nil.
		d isNil ifTrue: [d := KeyValueDictionary new. temps at: slot put: d].
		d at: aKey put: (d at: aKey otherwise: 0) + 1]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irNoteDoitBuilt___: aKind [
	"A doit ran through IR (plan P5.2, ModuleAst >> ___irDoitRun:as:): count it
	(``built'' in ___irStats___'s #doit), and in the census
	(``ir:doit:built''), where the text it replaced would have counted
	``tx:doit''."

	self ___irNoteDoit___: 'built'.
	self ___irCensusOn___ ifTrue: [
		self ___irCensusNote___: #'ir:doit:built'
			module: self ___irCensusModuleName___ def: aKind asString count: 1]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irNoteDoitText___: aReason detail: aStringOrNil kind: aKind source: aSource [
	"A doit went to the text path, whole (plan P5.2, decision D1), for
	aReason -- ModuleAst >> ___irDoitRefusalIn___:'s census reason, or
	``buildRaised'' when a build the walk admitted raised (aStringOrNil is the
	error, or a refused def's inner reason).  Counted in ___irStats___'s #doit
	as ``text'' and ``text:<reason>''; the census counts it on the text path,
	whose probe judges the doit again.

	STRICT MODE REPORTS IT, AND DOES NOT RAISE (decision D7): until plan P5.5
	every refusal names a gap that a later part of P5 owns, and raising would
	fail every test that execs a class statement.  The report is one line on
	the gem's log (stdout in a linked session) per reason per session, and the
	shard runner's summary reads the counts (``GRAIL_SHARD_IR'').  It is not a
	Python warning, which a program can see -- record it, count it, turn it
	into an exception under -W error -- and which would make the doit's
	behaviour depend on the mode.  From P5.5 a refused doit raises."

	| temps reported key |
	self ___irNoteDoit___: 'text'.
	key := 'text:' , (aReason ifNil: ['?']) asString.
	self ___irNoteDoit___: key.
	self ___irStrict___ ifFalse: [^ self].
	temps := SessionTemps current.
	reported := temps at: #'___grailIRDoitTextReported___' otherwise: nil.
	reported isNil ifTrue: [
		reported := Set new.
		temps at: #'___grailIRDoitTextReported___' put: reported].
	(reported includes: key) ifTrue: [^ self].
	reported add: key.
	[| head |
	 head := (aSource ifNil: ['']) asString.
	 (head indexOf: Character lf) > 0 ifTrue: [head := head copyFrom: 1 to: (head indexOf: Character lf) - 1].
	 head size > 60 ifTrue: [head := head copyFrom: 1 to: 60].
	 GsFile gciLogServer: 'Grail IR strict mode (GRAIL_IR_STRICT): a doit (' , aKind asString
		, ') ran through the text path: ' , key
		, (aStringOrNil isNil ifTrue: [''] ifFalse: [' (' , aStringOrNil asString , ')'])
		, ' -- first seen in: ' , head printString
		, '. Further doits for this reason are counted in importlib ___irStats___ #doit, not reported.']
			on: Error do: [:ex | ex return: nil]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irNoteFallback___: aFunctionDef error: anException [
	"___irNoteFallback___:error:file: for a def compiled under the live compile
	context, whose sourcePath is the file the def came from."

	^ self ___irNoteFallback___: aFunctionDef error: anException file: CallAst sourcePath

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irNoteFallback___: aFunctionDef error: anException file: aPathOrNil [
	"Record that an ___irEligible___ def fell back to text compilation because
	the IR build raised anException; aPathOrNil is the file it came from, for
	strict mode's error.  Without strict mode this is only observability: the
	def still compiles correctly via the text path.  In strict mode
	(___irStrict___) it raises instead, after recording, so the counters still
	say what happened.

	Not while a rebuild from source makes a memo again
	(___irWithRebuildContextFor___:name:moduleClass:do:): a def whose build
	fails there failed when its module was compiled, was counted then, and
	registered nothing, so no install statement names it."

	| temps log |
	temps := SessionTemps current.
	(temps at: #'___grailIRMemoRebuilding___' otherwise: false) == true ifTrue: [^ self].
	temps at: #'___grailIRFallbackCount___'
		put: (temps at: #'___grailIRFallbackCount___' otherwise: 0) + 1.
	self ___irSessionCount___: #'___grailIRFallbackTotal___'.
	temps at: #'___grailIRLastError___'
		put: (aFunctionDef name asString , ': ' , (self ___irErrorText___: anException)).
	"Every fallback, not just the last: one build error in a batch of new
	methods is diagnosable from lastError, fifty-nine are not (cut 55).
	Capped so a runaway cannot grow the session unboundedly."
	log := temps at: #'___grailIRFallbackLog___' otherwise: nil.
	log isNil ifTrue: [log := OrderedCollection new. temps at: #'___grailIRFallbackLog___' put: log].
	log size < 500 ifTrue: [log add: (temps at: #'___grailIRLastError___')].
	self ___irStrict___ ifTrue: [
		self ___irStrictFail___: 'passed the IR eligibility check, but its IR build failed: '
				, (self ___irErrorText___: anException)
			def: aFunctionDef file: aPathOrNil]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irNoteInstall___: anOutcome id: anId [
	"Count one run of a class-method install statement
	(___irInstallDef:on:or:category:) by its outcome String: in ___irStats___'s
	#installs (zeroed by ___irStatsReset___) and #sessionInstalls (never), and,
	with the census on, as an ``ii:<outcome>'' row under the id's module.  The
	statement runs at class-creation time, in whichever session runs the class
	statement, so these count warm sessions too -- what the compile-time census
	rows (``in:'', ``lit:'') never see."

	| temps |
	temps := SessionTemps current.
	#(#'___grailIRInstalls___' #'___grailIRInstallsTotal___') do: [:k |
		| d |
		d := temps at: k otherwise: nil.
		d isNil ifTrue: [d := KeyValueDictionary new. temps at: k put: d].
		d at: anOutcome put: (d at: anOutcome otherwise: 0) + 1].
	self ___irCensusOn___ ifTrue: [
		| parts |
		parts := anId asString subStrings: '|'.
		self ___irCensusNote___: ('ii:' , anOutcome) asSymbol
			module: (parts size = 5 ifTrue: [parts at: 1] ifFalse: ['?'])
			def: anId asString count: 1]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irNoteModuleSeamFallback___: aModuleName error: anException [
	"The module body's statement seam (ModuleBodySeam, P4.1) failed after its
	emit, so the body compiles as the one text ``initialize'' instead.  Counted
	and logged as an IR fallback, like a def's (___irNoteFallback___:error:file:),
	and raised in strict mode: a seam that does not build is a Grail bug, and
	the text body only hides it."

	| temps log |
	temps := SessionTemps current.
	temps at: #'___grailIRFallbackCount___'
		put: (temps at: #'___grailIRFallbackCount___' otherwise: 0) + 1.
	self ___irSessionCount___: #'___grailIRFallbackTotal___'.
	temps at: #'___grailIRLastError___'
		put: ('<module> ' , aModuleName asString , ': ' , (self ___irErrorText___: anException)).
	log := temps at: #'___grailIRFallbackLog___' otherwise: nil.
	log isNil ifTrue: [log := OrderedCollection new. temps at: #'___grailIRFallbackLog___' put: log].
	log size < 500 ifTrue: [log add: (temps at: #'___grailIRLastError___')].
	self ___irCensusOn___ ifTrue: [
		self ___irCensusNote___: #'mh:fallback' module: self ___irCensusModuleName___
			def: '<module>' count: 1].
	self ___irStrict___ ifTrue: [
		^ SystemError @env1:___signal___:
			'Grail IR strict mode (GRAIL_IR_STRICT): the module body of '
				, aModuleName asString , ' (' , (CallAst sourcePath ifNil: ['<unknown file>']) asString
				, ') could not be built as statement helpers: '
				, (self ___irErrorText___: anException)
				, '. This is a Grail bug; without strict mode the body compiles as one text method instead.']

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irNoteModuleStatementsFallback___: aModuleName error: anException [
	"A group of module statements the statement seam admitted for IR (P4.2)
	raised while it was built, so it compiles as a text helper instead.
	Counted and logged as an IR fallback, like a def's.  Never reached in
	strict mode: there the seam lets the error through to its own handler,
	which raises (___irNoteModuleSeamFallback___:error:)."

	| temps log |
	temps := SessionTemps current.
	temps at: #'___grailIRFallbackCount___'
		put: (temps at: #'___grailIRFallbackCount___' otherwise: 0) + 1.
	self ___irSessionCount___: #'___grailIRFallbackTotal___'.
	temps at: #'___grailIRLastError___'
		put: ('<module statements> ' , aModuleName asString , ': ' , (self ___irErrorText___: anException)).
	log := temps at: #'___grailIRFallbackLog___' otherwise: nil.
	log isNil ifTrue: [log := OrderedCollection new. temps at: #'___grailIRFallbackLog___' put: log].
	log size < 500 ifTrue: [log add: (temps at: #'___grailIRLastError___')]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irNoteRegenerateFallback___: aSelector on: aClass error: anException [
	"A method-local class's memoized IR (cut 79) failed to generate for aClass,
	so ___irInstallDef:on:or:category: compiles the method's text instead.
	Counted and logged like ___irNoteFallback___:error:file:, and raised in
	strict mode.  No def AST survives in the memo, so the error names the
	method by class and selector."

	| temps text |
	temps := SessionTemps current.
	text := self ___irErrorText___: anException.
	temps at: #'___grailIRFallbackCount___'
		put: (temps at: #'___grailIRFallbackCount___' otherwise: 0) + 1.
	self ___irSessionCount___: #'___grailIRFallbackTotal___'.
	temps at: #'___grailIRLastError___' put: aSelector asString , ': ' , text.
	(temps at: #'___grailIRFallbackLog___' otherwise: nil) isNil
		ifTrue: [temps at: #'___grailIRFallbackLog___' put: OrderedCollection new].
	(temps at: #'___grailIRFallbackLog___') size < 500
		ifTrue: [(temps at: #'___grailIRFallbackLog___') add: (temps at: #'___grailIRLastError___')].
	self ___irStrict___ ifTrue: [
		^ SystemError @env1:___signal___:
			'Grail IR strict mode (GRAIL_IR_STRICT): the memoized IR of method '
				, aClass name asString , '>>' , aSelector asString
				, ' (a method-local class) failed to generate: ' , text
				, '. This is a Grail bug; without strict mode the method compiles through the text path instead.']

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irPathOfModule___: aModuleInstance named: aModuleName [
	"The source file a rebuild of aModuleName's defs reads: the instance's
	``__file__'', else the module search's answer for the name; nil when
	there is neither."

	| path |
	path := [self ___moduleCodeFilename___: aModuleInstance] on: Error do: [:ex | ex return: nil].
	(path isNil or: [path == None]) ifTrue: [path := self @env1:___moduleNameToPath___: aModuleName].
	(path isNil or: [path == None]) ifTrue: [^ nil].
	^ (self ___codeFilenameOf___: path) asString

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irPurgeDefTableForModule___: aModuleName [
	"Remove every pending class-method registration made while compiling
	aModuleName (the snapshot records moduleNameBeingCompiled)."

	| table victims modName |
	table := SessionTemps current at: #'___grailIRDefTable___' otherwise: nil.
	table isNil ifTrue: [^ self].
	modName := aModuleName asString.
	victims := OrderedCollection new.
	table keysAndValuesDo: [:id :entry |
		(((entry at: 2) at: #'moduleNameBeingCompiled' otherwise: nil) asString = modName)
			ifTrue: [victims add: id]].
	victims do: [:id | table removeKey: id ifAbsent: []]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irPythonNameOf___: aMethod [
	"The Python name of aMethod's def: the name its def id records, else its
	selector's first keyword."

	| id parts sel |
	id := self ___irDefIdOf___: aMethod.
	id notNil ifTrue: [
		parts := id subStrings: '|'.
		parts size = 5 ifTrue: [^ parts at: 4]].
	sel := aMethod selector asString.
	^ (sel indexOf: $:) > 0 ifTrue: [sel copyFrom: 1 to: (sel indexOf: $:) - 1] ifFalse: [sel]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRangeKindOf___: anOffset in: ranges [
	"What the class statement at anOffset is, judged from the module's
	top-level statement ranges alone: #module when it IS a top-level class
	statement, #local when it lies inside a top-level def or inside a
	top-level class other than at its start (a method-local class, or one
	nested in a class body), nil when that cannot be told without the emit (a
	class inside a top-level if/try/for/with/match)."

	ranges do: [:r |
		((r at: 1) <= anOffset and: [anOffset <= (r at: 2)]) ifTrue: [
			(r at: 3) == #def ifTrue: [^ #local].
			(r at: 3) == #class ifTrue: [
				^ (r at: 1) = anOffset ifTrue: [#module] ifFalse: [#local]].
			^ nil]].
	^ nil

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuildAstOf___: path name: modName at: anOffset [
	"The parsed module at path, prepared as ___irRebuildMemoIdsFor___:parts:
	module:path:moduleClass: builds from it, and its top-level statement
	spanning anOffset: { ast. statement }, or nil when no statement spans it.

	PARSED ONCE for consecutive rebuilds from one file (P4.6c).  Each memo id
	misses until its ENCLOSING statement is rebuilt, and a module with several
	such statements had its whole source parsed again for each.  The last
	file's AST is kept for the session, one entry only, so what is held is
	bounded by the largest module; it is reused while the file reads the same
	and the module name is the same, and never for a statement already built
	from it -- a second build of one statement (a forgotten memo) gets a fresh
	parse, as the load's emit is never run twice over one tree."

	| src temps cached ast stmt |
	src := self ___sourceStringForPath___: path.
	temps := SessionTemps current.
	cached := temps at: #'___grailIRRebuildAst___' otherwise: nil.
	(cached notNil
		and: [(cached at: 1) = path
		and: [(cached at: 2) = modName
		and: [(cached at: 3) = src]]]) ifTrue: [
			ast := cached at: 4.
			stmt := self ___irStatementOf___: ast at: anOffset.
			(stmt notNil and: [((cached at: 5) includes: stmt) not]) ifTrue: [
				(cached at: 5) add: stmt.
				^ { ast. stmt }]].
	ast := self ___irRebuildParseOf___: path name: modName source: src.
	self expandStarImports: ast.
	stmt := self ___irStatementOf___: ast at: anOffset.
	stmt isNil ifTrue: [^ nil].
	temps at: #'___grailIRRebuildAst___' put: { path. modName. src. ast.
		IdentitySet new add: stmt; yourself }.
	^ { ast. stmt }

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuildBuilderFor___: aMethod [
	"A builder for aMethod made afresh from its def's Python source, or nil.
	The cache-miss half of ___irBuilderForMethod___: -- a builder evicted, or
	one built in another session (a deployed class's methods, whose builders
	never existed in this one).

	From the method's def id (___irDefIdOf___:) it finds the module, reads and
	parses its source as a load does, re-runs the class's emit for the compile
	context (___irHarvestDefsFor___:from:name:moduleClass:) and builds every
	IR def of that class against the shared stand-in, deferring instVar offsets
	and class-statement helpers exactly as a method-local class's shared build
	does -- which is what makes the result generate for any class
	(___irRebuildClassFor___:parts:module:path:moduleClass:).  Each
	sibling whose method is still on the class is cached too: a consumer that
	copies one method of a class usually copies the rest.

	REFUSES rather than guess.  nil when the module's recorded source hash
	disagrees with the file (a tracked module), when the re-parsed def's text
	is not the text the method was built from, or on any error."

	| id parts modName inst modClass path home thisClass result memoKey built |
	id := self ___irDefIdOf___: aMethod.
	id isNil ifTrue: [^ nil].
	parts := id subStrings: '|'.
	parts size = 5 ifFalse: [^ nil].
	modName := parts at: 1.
	^ [
		inst := self ___irModuleNamed___: modName.
		inst isNil ifTrue: [^ nil].
		modClass := inst class.
		path := self ___irPathOfModule___: inst named: modName.
		path isNil ifTrue: [^ nil].
		(GsFile existsOnServer: path) == true ifFalse: [^ nil].
		(self ___sourceIsAsBuiltOf___: modName) ifFalse: [^ nil].
		"A rebuild of this def from this file that was refused once in this
		session is refused again without parsing the module (P2.3b): see
		___irRebuildRefusals___."
		memoKey := id , '|' , path , '|'
			, ([aMethod sourceString hash printString] on: Error do: [:ex | ex return: '?']).
		(self ___irRebuildRefusals___ includes: memoKey) ifTrue: [
			self ___irCensusOn___ ifTrue: [
				self ___irCensusCopy___: 'rebuild' route: 'refused-memo' source: nil of: aMethod].
			^ nil].
		built := self ___irRebuildClassFor___: id parts: parts module: modName
			path: path moduleClass: modClass.
		built isNil ifTrue: [^ nil].
		home := aMethod inClass.
		thisClass := home isMeta ifTrue: [home thisClass] ifFalse: [home].
		result := nil.
		built keysAndValuesDo: [:k :pair |
			| builder kparts owner sib |
			builder := pair at: 1.
			kparts := k subStrings: '|'.
			k = id
				ifTrue: [
					(self ___irRebuiltSourceOf___: builder matches: aMethod)
						ifTrue: [
							result := builder.
							self ___irCacheBuilder___: builder forMethod: aMethod]]
				ifFalse: [
					owner := (kparts at: 5) = 'c' ifTrue: [thisClass class] ifFalse: [thisClass].
					sib := owner compiledMethodAt: builder selector environmentId: 1 otherwise: nil.
					((self ___irDefIdOf___: sib) = k
						and: [self ___irRebuiltSourceOf___: builder matches: sib])
						ifTrue: [self ___irCacheBuilder___: builder forMethod: sib]]].
		result isNil ifTrue: [self ___irRebuildRefusals___ add: memoKey].
		result]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuildByIdRefusals___ [
	"This session's refused rebuilds by id (___irBuilderForId___:check:
	ifRefused:): ``<def id>|<path>|<check>'' -> the reason String.  The same id
	from the same file is refused the same way without parsing again -- which
	matters for a method-local class, whose install statement runs on every
	call of its def.  Cleared with the builder cache, and per module when the
	module is rebuilt."

	^ SessionTemps current at: #'___grailIRRebuildByIdRefusals___' ifAbsent: [
		SessionTemps current at: #'___grailIRRebuildByIdRefusals___' put: KeyValueDictionary new]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuildClassFor___: anId parts: parts module: modName path: path moduleClass: modClass [
	"The builders of the class statement anId's class offset names, rebuilt from
	the module's source at path: def id String -> { builder. the def's
	___irDefCheck___ }, for every IR def the class registers in the module's
	own emit -- or nil when the module could not be harvested.  EMPTY when the
	class registers nothing there: a method-local class, a class nested in a
	class body, a PEP 695 class, whose ids the build of an enclosing statement
	registers (P4.6c: ___irRebuildMemoIdsFor___:parts:module:path:moduleClass:).

	Parsed, re-emitted and built ONCE per session and file
	(___irRebuiltClasses___, ``<module>|<path>|<class offset>''): every later
	rebuild of a def of it only reads the result.  The top-level statements'
	ranges are kept per module and file too (___irRebuildRanges___), so an
	offset inside a top-level def, or inside a top-level class but not that
	class's own, is known to be a method-local or nested class without parsing
	or emitting anything."

	| classKey built classOff rangesKey ranges kind ast harvested src |
	classKey := modName , '|' , path , '|' , (parts at: 2).
	built := self ___irRebuiltClasses___ at: classKey otherwise: nil.
	built notNil ifTrue: [^ built].
	classOff := Integer fromString: (parts at: 2).
	rangesKey := modName , '|' , path.
	ranges := self ___irRebuildRanges___ at: rangesKey otherwise: nil.
	kind := ranges isNil ifTrue: [nil] ifFalse: [self ___irRangeKindOf___: classOff in: ranges].
	kind == #local ifFalse: [
		src := self ___sourceStringForPath___: path.
		ast := self ___irRebuildParseOf___: path name: modName source: src.
		ranges isNil ifTrue: [
			ranges := (ast body body collect: [:s |
				{ s beginPosition ifNil: [0].
				  s endPosition ifNil: [0].
				  (s isKindOf: FunctionDefAst)
					ifTrue: [#def]
					ifFalse: [(s isKindOf: ClassDefAst) ifTrue: [#class] ifFalse: [#other]] }]) asArray.
			self ___irRebuildRanges___ at: rangesKey put: ranges.
			kind := self ___irRangeKindOf___: classOff in: ranges].
		self expandStarImports: ast].
	kind == #local ifTrue: [
		"The parse that found the offset in a top-level def or a class body is
		the one the memo rebuild of the enclosing statement needs, which comes
		next (___irBuilderForId___:check:module:ifRefused:): hand it over
		rather than have ___irRebuildAstOf___:name:at: parse the file again.
		Nothing has been emitted over it.  It was half the cost of a
		session's first install of a method-local class (#2587)."
		ast notNil ifTrue: [
			SessionTemps current at: #'___grailIRRebuildAst___'
				put: { path. modName. src. ast. IdentitySet new }].
		built := Dictionary new.
		self ___irRebuiltClasses___ at: classKey put: built.
		^ built].
	harvested := self ___irHarvestDefsFor___: anId from: ast name: modName moduleClass: modClass.
	harvested isNil ifTrue: [^ nil].
	built := Dictionary new.
	harvested keysAndValuesDo: [:k :entry |
		| kparts builder |
		kparts := k asString subStrings: '|'.
		(kparts size = 5 and: [(kparts at: 2) = (parts at: 2)]) ifTrue: [
			builder := [CallAst ___withCompileContext___: (entry at: 2) do: [
					(entry at: 1) ___irBuilderFor___: ((kparts at: 5) = 'c'
						ifTrue: [self ___irShareStandInClass___ class]
						ifFalse: [self ___irShareStandInClass___])]]
				on: Error do: [:ex |
					(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
					ex return: nil].
			builder notNil ifTrue: [
				builder defId: k asString.
				built at: k asString put: { builder. (entry at: 1) ___irDefCheck___ }]]].
	self ___irRebuiltClasses___ at: classKey put: built.
	^ built

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuildMemoIdsFor___: anId parts: parts module: modName path: path moduleClass: modClass [
	"Make the memo (___irSharedMethodTable___) again for the memo id anId -- a
	def of a method-local class, a class nested in a class body or a PEP 695
	class -- by rebuilding its ENCLOSING top-level statement from the module's
	source at path; answer whether that build ran (P4.6c, design §2.4).

	Such a class's defs are built, and memoized by id, while the build of what
	encloses them runs (___irRegisterDef:forClass:name:classSide:), not when
	the module's own class emit runs, so the harvest finds nothing for them
	(___irRebuildClassFor___:... answers no builder).  In a session that did
	not compile the module -- a committed module, warm-bound, whose function is
	called again -- the memo is empty, and before P4.6c every such class's
	install compiled its literal, on every call.  The ids are deterministic,
	so building the enclosing statement again registers every one of them
	again, at every depth below it, and each later install finds the memo.

	Which statement, and how it is built, follows what the load did:

	  * a top-level def that is the module class's METHOD (the last top-level
	    def of its name, through IR): built as the load builds it
	    (FunctionDefAst >> ___irBuilderFor___:, which is the load's
	    ___installIRMethodOn___: stopped before the install).  That covers a
	    PEP 695 class at module level, whose parser rewrite is a top-level
	    def holding the class (``___generic_parameters_of_C___'');
	  * any other statement the module body's seam builds through IR -- a
	    module-level class, whose helper builds the classes nested in its body
	    (a PEP 695 one among them), or a compound statement holding a def or a
	    class: emitted as the seam's helper would be, into a builder that is
	    never generated (ModuleBodySeam, ___emitIRStatementOn___:);
	  * a statement the seam keeps on text, or whose IR emit raises (the load
	    would have fallen back): its text emit, as the harvest's;

	and then every module-scope class def that build registered for a deferred
	build is built, as its install statement would build it: a method-local
	class in a method registers when the METHOD is built.

	Every build is SHARED (PyMethodIRBuilder >> deferInstVars): a class
	statement's helper is not filed on the module class, which may be a
	committed one, and nothing else is installed.  It runs in a rebuild
	context (___irWithRebuildContextFor___:name:moduleClass:do:), which writes
	nothing persistent and counts nothing.  The module's hash and the def's
	check were judged by the caller (___irBuilderForId___:check:ifRefused:).
	One statement build per statement and session: after it the memo answers.
	Consecutive rebuilds from one file share its parse
	(___irRebuildAstOf___:name:at:)."

	| classOff found ast stmt table standIn |
	classOff := Integer fromString: (parts at: 2).
	found := self ___irRebuildAstOf___: path name: modName at: classOff.
	found isNil ifTrue: [^ false].
	ast := found at: 1.
	stmt := found at: 2.
	table := self ___irDefTable___.
	standIn := self ___irShareStandInClass___.
	^ self ___irWithRebuildContextFor___: ast name: modName moduleClass: modClass do: [:before |
		| isMethod built pending done |
		"The module's method is the LAST def of its name, and never a ``def _''
		(#2854): FunctionDefAst >> isModuleLevelDef, the rule the first build
		applied, asked here rather than spelled out again."
		isMethod := (stmt isKindOf: FunctionDefAst) and: [stmt isModuleLevelDef].
		built := false.
		isMethod
			ifTrue: [
				(self ___irAdmits___: stmt) ifTrue: [
					[stmt ___irBuilderFor___: modClass] on: CompileWarning do: [:ex | ex resume].
					built := true]]
			ifFalse: [
				| b |
				(self ___irModuleStatementsEnabled___
					and: [(ast ___withSeamContextDo: [ModuleBodySeam irRefusalOf: stmt]) isNil])
						ifTrue: [
							b := PyMethodIRBuilder class: modClass selector: #'___irMemoRebuild___' env: 1.
							b deferInstVars.
							built := [ast ___withSeamContextDo: [
										[stmt ___emitIRStatementOn___: b]
											on: CompileWarning do: [:ex | ex resume]].
									true]
								on: Error do: [:ex |
									(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
									ex return: false]].
				built ifFalse: [
					"The text emit, as the harvest runs it; a failed IR emit's
					registrations are dropped first, as its load dropped them."
					table keys do: [:k | (before includesKey: k) ifFalse: [table removeKey: k ifAbsent: []]].
					ast ___withSeamContextDo: [
						[| ws |
						ws := PrettyWriteStream on: Unicode7 new.
						ws markStartOfMethod.
						stmt printSmalltalkOn: ws]
							on: CompileWarning do: [:ex | ex resume]].
					built := true]].
		"Build each deferred registration the statement added -- and any its
		builds add -- under its own snapshot, as its install would."
		done := IdentitySet new.
		[pending := table keys reject: [:k | (before includesKey: k) or: [done includes: k]].
		 pending notEmpty] whileTrue: [
			pending do: [:k |
				| entry |
				entry := table at: k otherwise: nil.
				table removeKey: k ifAbsent: [].
				done add: k.
				entry notNil ifTrue: [
					[CallAst ___withCompileContext___: (entry at: 2) do: [
						(entry at: 1) ___irBuilderFor___: ((k asString subStrings: '|') last = 'c'
							ifTrue: [standIn class] ifFalse: [standIn])]]
						on: Error do: [:ex |
							(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
							ex return: nil]]]].
		built]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuildParseOf___: path name: modName source: src [
	"The module source src, read from path, parsed and prepared as a rebuild
	by id emits and builds from it, star imports not yet expanded.  One
	preparation for ___irRebuildClassFor___:parts:module:path:moduleClass:
	and ___irRebuildAstOf___:name:at:, so the first can hand its parse to the
	second."

	| ast |
	ast := (self ___compilingFile___: path do: [ModuleAst parseSource: src])
		path: path;
		yourself.
	ast name: modName.
	ast useTempsForBlock: false.
	ast setParent: nil.
	^ ast

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuildRanges___ [
	"``<module>|<path>'' -> the module's top-level statements as { begin. end.
	#def / #class / #other }, kept from the first parse a rebuild by id made
	(___irRebuildClassFor___:parts:module:path:moduleClass:).  Soft values;
	cleared with the builder cache, and per module when it is rebuilt."

	^ SessionTemps current at: #'___grailIRRebuildRanges___' ifAbsent: [
		SessionTemps current at: #'___grailIRRebuildRanges___' put: KeySoftValueDictionary new]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuildRefusals___ [
	"This session's rebuilds that were refused after the module was parsed
	(___irRebuildBuilderFor___:), as ``<def id>|<path>|<hash of the method's
	source>'' Strings.  The same method rebuilt from the same file is
	refused the same way, so it is not parsed again.

	WHY (P2.3b).  With no text twin to fall back on, every copy without a
	cached builder rebuilds, and a session reinstalls the dispatchers of
	every committed override at its start.  A committed class whose IR
	methods no longer match their module's source -- built by an older Grail,
	or from an older copy of the module, in an app namespace no install
	rebuilt -- was refused once per method and per class, each a parse of the
	module: measured, 24 such werkzeug copies cost seconds at every session
	start.  Cleared with the builder cache, and per module when the module
	is rebuilt."

	^ SessionTemps current at: #'___grailIRRebuildRefusals___' ifAbsent: [
		SessionTemps current at: #'___grailIRRebuildRefusals___' put: Set new]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuiltClasses___ [
	"This session's class statements rebuilt from source
	(___irRebuildBuilderFor___:): ``<module>|<path>|<class offset>'' -> def id
	-> the builder made for that def.  Soft values: the in-memory GC may
	clear one under pressure, which only costs the next rebuild a parse.

	WHY (P2.3b).  A rebuild parsed the module and re-emitted the class for
	every miss, and a refused one cached nothing.  Several committed copies
	of one class statement -- a module deployed into more than one app
	namespace, or rebuilt by successive installs, each copy's methods a miss
	of their own -- each paid the parse, and a session reinstalling their
	dispatchers paid it at every start.  Now the statement is built once and
	each copy's method only compares its source with the builder's.
	Cleared with the builder cache, and per module when it is rebuilt."

	^ SessionTemps current at: #'___grailIRRebuiltClasses___' ifAbsent: [
		SessionTemps current at: #'___grailIRRebuiltClasses___' put: KeySoftValueDictionary new]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRebuiltSourceOf___: aBuilder matches: aMethod [
	"Whether aBuilder, rebuilt from the def's source on disk, was built from
	the same Python aMethod was: the attached source slice is compared byte
	for byte, the position map trailer excluded.  The module hash already
	vouches for a tracked module; this also covers an untracked one, and is
	the check that the def id found the same def."

	| mine theirs |
	aMethod isNil ifTrue: [^ false].
	mine := aBuilder attachedSource.
	theirs := [aMethod sourceString] on: Error do: [:ex | ex return: nil].
	(mine isNil or: [theirs isNil]) ifTrue: [^ false].
	theirs size < mine size ifTrue: [^ false].
	^ (theirs copyFrom: 1 to: mine size) = mine

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irRegenerate___: aMethod onto: aClass category: aCategory [
	"Regenerate aMethod -- an IR-built Python method of some class -- for aClass
	and install it in aClass's env-1 dictionary under its own selector and
	aCategory; answer the new GsNMethod, or nil (not IR, cannot be rebuilt,
	does not fit aClass), in which case nothing was installed and the consumer
	refuses the copy (___irCopyRefused___:site:onto:, P2.3b).

	The regenerate API P2.2's consumers move onto: the MI merge and the enum
	gap-fill copying a base's method onto the class being built,
	@smalltalk_class moving a temporary class's defs onto a Smalltalk class.
	The new method gets aClass as its inClass and aClass's instVar offsets,
	and carries the same def id, so it can itself be regenerated later.

	Category as ___irRegenerateMethod___:selector:on:category: sets it: the
	runtime tells a def from a class-body value by category."

	| builder meth sel |
	builder := self ___irBuilderForMethod___: aMethod.
	builder isNil ifTrue: [^ nil].
	sel := aMethod selector.
	meth := [builder ___irRegenerateOn___: aClass definer: (self ___definingClassOf___: aMethod)]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil].
	meth isNil ifTrue: [^ nil].
	[aClass addCategory: aCategory environmentId: 1] on: Error do: [:e | e return: nil].
	[aClass moveMethod: sel toCategory: aCategory environmentId: 1]
		on: Error do: [:e | e return: nil].
	self ___irCacheBuilder___: builder forMethod: meth.
	^ meth

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irRegenerateMethod___: aBuilder selector: aSelector on: aClass category: aCategory [
	"Generate the memoized IR of a method-local class's method for aClass and
	install it there under aCategory; answer whether it went in.  A false answer
	sends the caller to the text source, which is the ordinary fallback -- unlike
	___copyMethod___:from:to:category:, whose failures may leave the subclass to
	inheritance, a class missing a method its Python body defines would simply
	DNU.

	The category is set the way ___installIRMethodOn___:category: sets it, and
	for the same reason: the runtime tells a def from a class-body value by
	category, so an uncategorised method would be misread -- and the @property
	pair test reads it too."

	^ [self ___irFailInstallGenerationHook___: aBuilder.
		aBuilder ___irRegenerateOn___: aClass.
		[aClass addCategory: aCategory environmentId: 1] on: Error do: [:e | e return: nil].
		[aClass moveMethod: aSelector toCategory: aCategory environmentId: 1]
			on: Error do: [:e | e return: nil].
		true]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			"A fallback like any other, though it used to go uncounted: the
			build was counted when the memo was made, and this is a second,
			per-class generation of it that failed."
			self ___irNoteRegenerateFallback___: aSelector on: aClass error: ex.
			ex return: false]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irRegisterDef: aDef forClass: aClassDefAst name: aName [
	"___irRegisterDef:forClass:name:classSide: for an instance-side def."

	^ self ___irRegisterDef: aDef forClass: aClassDefAst name: aName classSide: false

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irRegisterDef: aDef forClass: aClassDefAst name: aName classSide: classSideBool [
	"Register aDef (a class-body method ClassDefAst found IR-eligible) for a
	build; answer its id, or nil when the build was attempted HERE and failed
	(the emission loop then finds no entry and writes the plain
	___compileMethod: statement, which is the ordinary fallback).  Also remembers
	name -> id for aClassDefAst so the emission loop can find it
	(___irClassDefIdsFor___:).

	TWO KINDS OF REGISTRATION, and which one this is turns on whether the class
	is method-local:

	  * a MODULE-SCOPE class's def is DEFERRED -- the AST plus a compile-context
	    snapshot, built when the class-build statement runs and the class exists;
	  * a METHOD-LOCAL class's def is BUILT NOW and the GsNMethod memoized
	    (cut 79).  Its statement runs on every CALL of the enclosing def, and the
	    first of those may be long after the end-of-load purge, so there is no
	    deferral that both survives and does not retain the module's AST for the
	    session.  Building here is also building in the right context: this is
	    the point cut 76 chose for generating the class's text, so
	    functionBeingCompiled, the scope stack, classBeingCompiled and
	    selfParameterName are the ones the text path would have used."

	| id table ids builder |
	CallAst classDefIsModuleScope == false ifTrue: [
		builder := [| b |
				b := aDef ___irBuilderFor___: (classSideBool
					ifTrue: [self ___irShareStandInClass___ class]
					ifFalse: [self ___irShareStandInClass___]).
				"Generate once here and throw the method away: a build that
				generateFromIR: refuses must be found NOW, as a fallback with a
				name in the log, rather than at the first call of the enclosing
				def -- where the emitted statement would fall back to text with
				nothing counting the miss."
				b generatedMethod.
				b]
			on: Error do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				self ___irNoteFallback___: aDef error: ex.
				ex return: nil].
		builder isNil ifTrue: [^ nil].
		"Counted HERE, once, rather than at each install: ___irStats___'s
		``compiled'' means defs whose IR was built, and this one is built once
		however many classes it goes on to serve."
		self ___irNoteCompiled___: aDef].
	id := self ___irDefIdFor___: aDef inClass: aClassDefAst name: aName
		classSide: classSideBool.
	builder isNil
		ifTrue: [
			table := self ___irDefTable___.
			table at: id put: { aDef. CallAst ___compileContextSnapshot___ }]
		ifFalse: [
			"The id goes into the method too (PyMethodIRBuilder >> defId:).  The
			def's check value (P4.6 D8) goes into the memo, so a direct install
			statement whose check differs -- committed code from an older copy
			of the file, run beside a newer load of it -- is not given this
			def's method (P4.6c, ___irResolveInstall___:...).  So does the
			module class it was built for: a statement of another module whose
			id is the same (every app's top file is ``__main__'') is not given
			it either."
			builder defId: id asString.
			self ___irSharedMethodTable___ at: id
				put: { aDef ___irSelector___ asSymbol. builder. aDef ___irDefCheck___.
					CallAst moduleClassBeingCompiled }.
			"A rebuild of the enclosing statement asked for this def's text
			(___irDefEntryForId___:check:module:): its def and context, now."
			(SessionTemps current at: #'___grailIRMemoCapture___' otherwise: nil) ifNotNil: [:cap |
				(cap at: 1) = id ifTrue: [
					cap at: 2 put: { aDef. CallAst ___compileContextSnapshot___ }]]].
	ids := self ___irClassDefIdsFor___: aClassDefAst.
	"A def registered under this key EARLIER in the same class body is a def
	the class body redefines: only the last source with a key is emitted
	(P4.6 D2, ClassDefAst >> ___emitClassBodySource___:key:at:last:classSide:
	emitter:), so nothing will ever install the earlier registration.  Release
	it now rather than at the end-of-load purge -- a deferred entry holds the
	def's AST, and through the parent chain the module's."
	(ids at: aName asString otherwise: nil) ifNotNil: [:old |
		(old at: 1) = id ifFalse: [
			self ___irDefTable___ removeKey: (old at: 1) ifAbsent: [].
			(SessionTemps current at: #'___grailIRSharedMethods___' otherwise: nil)
				ifNotNil: [:t | t removeKey: (old at: 1) ifAbsent: []]]].
	"{ id. the method selector. the def } -- the selector is what the class-side
	text source table is keyed by, and only here is the method-mode context
	live; the def is what the emission loop matches a source against (D2)."
	ids at: aName asString put: { id. aDef ___irSelector___. aDef }.
	^ id

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irRegisteredDef___: anId [
	^ self ___irDefTable___ at: anId otherwise: nil

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irResolveInstall___: anId on: aClass check: aCheckOrNil category: aCategory text: aTextBlock refused: aRefusedBlock [
	"___irResolveInstall___:on:check:module:category:text:refused: with the
	module found by the id's name: the literal statement's and a module-scope
	class's direct one (P4.6b)."

	^ self ___irResolveInstall___: anId on: aClass check: aCheckOrNil module: nil
		category: aCategory text: aTextBlock refused: aRefusedBlock

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irResolveInstall___: anId on: aClass check: aCheckOrNil module: aModuleOrNil category: aCategory text: aTextBlock refused: aRefusedBlock [
	"Install the class-body def anId names on aClass, through IR, resolving
	the id cheapest and freshest first (P4.6a, P4.6 design §2.2):

	  memo       a method-local class's builder, built at emit time (cut 79);
	  deferred   a module-scope class's registration -- the def AST and the
	             compile context snapshotted at emit time -- built here, once;
	  id-cache   the builder an earlier install of the same id built in this
	             session: a class statement run again (a loop, a retry);
	  rebuilt    a builder made from the module's source by id alone
	             (___irBuilderForId___:check:module:ifRefused:, with
	             aCheckOrNil), for an id this session never registered -- a
	             committed class statement run in a later one.
	aModuleOrNil is nil, or a memo id's statement's { module class. file it
	was compiled from } (P4.6c): its module is then found by that class, not
	by name, and a memo or id-cache builder made for another module class is
	not taken (___irModuleLocationFor___:module:).

	Every install's outcome is counted (___irNoteInstall___:id:).  A build or
	generation that raises is counted as a fallback (raised in strict mode),
	then ``fallback-text'': the source ``aTextBlock value: entryOrNil''
	answers is compiled, given the deferred registration when there was one.
	An id that cannot be rebuilt is counted ``rebuild-refused:<reason>'' and
	answers ``aRefusedBlock value: reason''.  The two install statements differ
	only in those blocks (___irInstallDef:on:or:category:, ___irInstallDef:on:
	check:category:)."

	| entry ok shared builder idKey why stale |
	stale := false.
	shared := self ___irSharedMethodTable___ at: anId otherwise: nil.
	"Release a deferred registration now: a class-build statement runs once per
	execution of the module body, and holding every def AST and context
	snapshot for the session filled a cold flag-on shard's temporary object
	memory (4 x ``VM temporary object memory is full'' on the first sweep).
	A re-executed body finds the id cache instead."
	entry := self ___irRegisteredDef___: anId.
	entry notNil ifTrue: [self ___irDefTable___ removeKey: anId ifAbsent: []].
	"A METHOD-LOCAL class's method had its IR built at emit time (cut 79): the
	memo holds the builder, and generating from it gives THIS class its own
	method.  The memo is NOT released -- this statement runs again on the next
	call of the enclosing def, on a class that does not exist yet -- and nothing
	is counted as compiled again either, because the build was counted where it
	happened.

	A direct statement carries its def's check (P4.6c): a memo made from a
	DIFFERENT def under the same id -- the file was edited and reloaded in this
	session, and committed code from the old copy is running -- is not this
	statement's, and neither is any builder the id cache holds for it.  The
	rebuild by id decides instead, against the file."
	(shared notNil and: [(self ___irMemo___: shared fits: aCheckOrNil module: aModuleOrNil) not])
		ifTrue: [
			shared := nil.
			stale := true].
	shared notNil ifTrue: [
		^ self ___irInstall___: (shared at: 2) selector: (shared at: 1) on: aClass
			category: aCategory outcome: 'memo' id: anId text: aTextBlock].
	idKey := self ___irIdCacheKeyFor___: anId module: aModuleOrNil.
	entry notNil ifTrue: [
		"Built as a REUSABLE builder (P2.1) -- instVar offsets and class-statement
		helpers deferred, exactly as a method-local class's shared build -- and
		then generated for aClass.  The method that lands is the one
		___installIRMethodOn___:category: installed, but the builder survives
		it, in the session cache, carrying the def id in the method; so a
		consumer copying this method onto another class can regenerate it there
		(___irRegenerate___:onto:category:) instead of recompiling its text
		twin, and the same statement run again finds it by id."
		ok := [CallAst ___withCompileContext___: (entry at: 2) do: [
				| meth |
				self ___irFailInstallBuildHook___: (entry at: 1).
				builder := (entry at: 1) ___irBuilderFor___: aClass.
				builder defId: anId asString.
				meth := builder ___irRegenerateOn___: aClass.
				[aClass addCategory: aCategory environmentId: 1] on: Error do: [:ex | ex return: nil].
				aClass moveMethod: builder selector toCategory: aCategory environmentId: 1.
				self ___irCacheBuilder___: builder forMethod: meth.
				self ___irCacheBuilder___: builder forIdKey: idKey.
				true]]
			on: Error do: [:ex |
				"The snapshot's file: the live context is the module body
				that is running this statement, not the one the def came from."
				self ___irNoteFallback___: (entry at: 1) error: ex
					file: ((entry at: 2) at: #'sourcePath' otherwise: nil).
				ex return: false].
		ok ifTrue: [
			self ___irNoteCompiled___: (entry at: 1).
			self ___irNoteInstall___: 'deferred' id: anId.
			^ aClass].
		self ___irNoteInstall___: 'fallback-text' id: anId.
		^ aClass @env1:___compileMethod: (aTextBlock value: entry) category: aCategory].
	"Unknown here: this session's earlier build of the id, else a rebuild from
	the module's source."
	builder := (idKey isNil or: [stale])
		ifTrue: [nil] ifFalse: [self ___irIdCache___ at: idKey otherwise: nil].
	builder notNil ifTrue: [
		^ self ___irInstall___: builder selector: builder selector on: aClass
			category: aCategory outcome: 'id-cache' id: anId text: aTextBlock].
	builder := self ___irBuilderForId___: anId check: aCheckOrNil module: aModuleOrNil ifRefused: [:reason |
		why := reason.
		nil].
	builder notNil ifTrue: [
		self ___irCacheBuilder___: builder forIdKey: idKey.
		^ self ___irInstall___: builder selector: builder selector on: aClass
			category: aCategory outcome: 'rebuilt' id: anId text: aTextBlock].
	self ___irNoteInstall___: 'rebuild-refused:' , why asString id: anId.
	^ aRefusedBlock value: why

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irSendCensus___ [
	"The IR send census (issue #1155): nil while off, else an OrderedCollection
	of { targetClass. methodSelector. sends } with one entry per IR method
	build, where sends is an OrderedCollection of { selector. envId } -- every
	send node PyMethodIRBuilder built for that method, in build order.

	It exists because an IR-compiled method has no generated text to read, and
	GsNMethod>>_selectorPool merges both environments, so nothing in the
	compiled method says which of its sends are env 1.  The census records what
	the BUILDER asked for, which is what a guard needs to keep Grail's own
	plumbing out of env 1 under a Python-shaped selector.  When the kernel can
	answer the environment of each send (_selectorIdPool, proposed on #1155),
	ask the method instead.

	Off by default, and off costs one SessionTemps probe per method build:
	the builder captures the collection once, in initClass:selector:env:."

	^ SessionTemps current at: #'___grailIRSendCensus___' otherwise: nil

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irSendCensusOn: aBoolean [
	"Start (with an empty census) or stop recording ___irSendCensus___."

	aBoolean
		ifTrue: [SessionTemps current at: #'___grailIRSendCensus___' put: OrderedCollection new]
		ifFalse: [SessionTemps current removeKey: #'___grailIRSendCensus___' ifAbsent: []]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irSessionCount___: aKey [
	"Bump one of the SESSION-LONG IR tallies (___irStats___ #sessionFallbacks /
	#sessionInvariants).  Unlike #fallbacks, ___irStatsReset___ never zeroes
	these, so a test runner can read at the end of a session how many builds
	fell back across EVERY test -- including the ones that reset the counters
	to measure one import of their own."

	| temps |
	temps := SessionTemps current.
	temps at: aKey put: (temps at: aKey otherwise: 0) + 1

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irShadowRefused___: aMethod onto: aClass [
	"No dispatcher shadow for aMethod on aClass: aClass does not inherit the
	method's class, so the method cannot be shared there, and it could not be
	generated for aClass (P2.3b).  The store that asked keeps its value --
	outside lookups see the patch -- but with no shadow there is no
	dispatcher, so aClass's own methods do not.  That is not silent: a
	``cp:dispatch-shadow:refused'' row and a RuntimeWarning that names the
	method, its module and the cause.  A TypeError would be swallowed by the
	store's handler (object class >> ___grailInstallSelfSendDispatchers___)."

	self ___irCensusCopy___: 'dispatch-shadow' route: 'refused' source: nil of: aMethod.
	[((Python at: #warnings) ___instance___)
		@env1:warn: (self ___irCopyRefusal___: aMethod site: 'dispatch-shadow' onto: aClass)
			, '  The patch is seen from outside the class, but not by its own methods.'
		_: (Python at: #'RuntimeWarning')]
			on: Error do: [:e | e return: nil].
	^ nil

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irSharedMethodTable___ [
	"Session-side registry of METHOD-LOCAL class methods whose IR is already
	built: id -> { the selector. the PyMethodIRBuilder. the def's check value
	(P4.6 D8). the module class it was built for } -- a direct statement whose
	check or module class differs does not take it (P4.6c).  Filled by
	___irRegisterDef:forClass:name:classSide: at emit time, read by
	___irInstallDef:on:or:category: every time the class-build statement runs.

	It holds finished IR NODE TREES where ___irDefTable___ holds ASTs, and that
	is the whole point.  A method-local class is rebuilt on every CALL of its
	enclosing def, so its install statement cannot consume a registration once
	and be done, and the statement lives in a compiled helper that may not run
	until long after the module's end-of-load purge.  A def-table entry
	surviving both would hold the whole module's AST through the parent chain
	for the session -- the exact retention that killed the first cold flag-on
	sweeps (see ___irForgetClassDefIds___:).  An IR tree names no AST node: the
	position map is SmallIntegers, the attached source is a String, and the only
	class in it is the one ___irRegenerateOn___: replaces per call.

	It holds the BUILDER rather than the built GsNMethod because a method
	carries an inClass and whichClassIncludesSelector:environmentId: answers
	THAT, not the class whose dictionary holds the entry -- see
	PyMethodIRBuilder>>___irRegenerateOn___: for the @property pair that broke
	when one method was shared between classes."

	^ SessionTemps current at: #'___grailIRSharedMethods___' ifAbsent: [
		SessionTemps current at: #'___grailIRSharedMethods___' put: IdentityKeyValueDictionary new]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irShareStandInClass___ [
	"The class a shared method-local build is generated AGAINST -- PythonInstance,
	which is what ClassDefAst's emit subclasses for a class with no bases and the
	root of every other Python class.  A stand-in is sound because nothing in the
	build reads it: see FunctionDefAst>>___irBuilderFor___:.  Resolved
	off the symbol list rather than named, because importlib's own methods are
	compiled in env 0."

	^ System myUserProfile symbolList objectNamed: #'PythonInstance'

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irStatementOf___: aModuleAst at: anOffset [
	"The top-level statement of aModuleAst whose span holds anOffset, or nil."

	^ aModuleAst body body
		detect: [:s |
			(s beginPosition ifNil: [0]) <= anOffset
				and: [anOffset <= (s endPosition ifNil: [0])]]
		ifNone: [nil]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irStats___ [
	"A session-local snapshot of the direct-to-IR codegen path's activity: how
	many top-level defs it compiled, how many eligible defs fell back to text on
	an error, and the last fallback error.  Purely observational -- tests read it
	to confirm the IR path was exercised (``compiled > 0'', ``fallbacks = 0'').

	#sessionFallbacks and #sessionInvariants are the SESSION-LONG tallies of
	fallbacks and of ``invariant:'' refusals (___irSessionCount___:), which
	___irStatsReset___ leaves alone; #strict is whether strict mode is on
	(___irStrict___).  The SUnit shards print them at the end of a run.

	#installs and #sessionInstalls count class-method install statements by
	outcome (``deferred'', ``memo'', ``id-cache'', ``rebuilt'',
	``fallback-text'', ``literal:flag-off'', ``rebuild-refused:<reason>''; see
	___irInstallDef:on:or:category:), the first since ___irStatsReset___, the
	second for the session (P4.6a).

	#frameLimit counts the methods built since ___irStatsReset___ that a
	traceback could not place a frame of, and #frameLimitLog says which
	(___checkFrameLimitOf___:kind:label:, P4.6d); #frameLimitCountOnly and
	#frameLimitCountOnlyLog the same for module-body statements and exec/eval
	code, which are counted only (___frameLimitCountOnlyKinds___).  #frameMax, with the census
	on, is the largest last-step ip per kind of method and block
	(___irCensusFrameSizeOf___:kind:label:), or nil.

	#doit and #sessionDoit count exec / eval / REPL / SUnit doits by path
	(plan P5.2): ``built'' ran through IR, ``text'' ran as text, and
	``text:<reason>'' says why (___irNoteDoitText___:detail:kind:source:),
	since ___irStatsReset___ and for the session."

	| temps |
	temps := SessionTemps current.
	^ IdentityKeyValueDictionary new
		at: #compiled put: (temps at: #'___grailIRCompiledCount___' otherwise: 0);
		at: #fallbacks put: (temps at: #'___grailIRFallbackCount___' otherwise: 0);
		at: #lastError put: (temps at: #'___grailIRLastError___' otherwise: nil);
		at: #fallbackLog put: (temps at: #'___grailIRFallbackLog___' otherwise: #());
		at: #sessionFallbacks put: (temps at: #'___grailIRFallbackTotal___' otherwise: 0);
		at: #sessionInvariants put: (temps at: #'___grailIRInvariantTotal___' otherwise: 0);
		at: #strict put: self ___irStrict___;
		at: #installs put: (temps at: #'___grailIRInstalls___' otherwise: KeyValueDictionary new) copy;
		at: #sessionInstalls put: (temps at: #'___grailIRInstallsTotal___' otherwise: KeyValueDictionary new) copy;
		at: #frameLimit put: (temps at: #'___grailIRFrameLimitCount___' otherwise: 0);
		at: #frameLimitLog put: (temps at: #'___grailIRFrameLimitLog___' otherwise: #());
		at: #frameLimitCountOnly put: (temps at: #'___grailIRFrameLimitCountOnlyCount___' otherwise: 0);
		at: #frameLimitCountOnlyLog put: (temps at: #'___grailIRFrameLimitCountOnlyLog___' otherwise: #());
		at: #frameMax put: ((temps at: #'___grailIRCensus___' otherwise: nil)
			ifNotNil: [:c | c at: #frameMax otherwise: nil]);
		at: #doit put: (temps at: #'___grailIRDoits___' otherwise: KeyValueDictionary new) copy;
		at: #sessionDoit put: (temps at: #'___grailIRDoitsTotal___' otherwise: KeyValueDictionary new) copy;
		yourself

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irStatsReset___ [
	"Zero the IR codegen counters -- a test calls this before importing a
	module so ___irStats___ reflects just that import."

	| temps |
	temps := SessionTemps current.
	temps at: #'___grailIRCompiledCount___' put: 0.
	temps at: #'___grailIRFallbackCount___' put: 0.
	temps removeKey: #'___grailIRLastError___' ifAbsent: [].
	temps removeKey: #'___grailIRFallbackLog___' ifAbsent: [].
	temps removeKey: #'___grailIRInstalls___' ifAbsent: [].
	temps at: #'___grailIRFrameLimitCount___' put: 0.
	temps removeKey: #'___grailIRFrameLimitLog___' ifAbsent: [].
	temps at: #'___grailIRFrameLimitCountOnlyCount___' put: 0.
	temps removeKey: #'___grailIRFrameLimitCountOnlyLog___' ifAbsent: [].
	temps removeKey: #'___grailIRDoits___' ifAbsent: [].

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irStrict___ [
	"Is IR STRICT MODE on for this session?  P1.4 of the IR-only codegen plan.

	In strict mode the IR path does not fall back to text: an IR build that
	raises after the eligibility predicates admitted its def
	(___irNoteFallback___:error:file:), and an eligibility exit only a broken
	invariant can produce (___irAdmits___:), each raise a SystemError naming
	the def, its file and line, and the real cause.  Without it both keep the
	silent fallback users get today: the def compiles through the text path,
	correctly, and only ___irStats___ shows it happened.

	A SWITCH, OFF BY DEFAULT: the GRAIL_IR_STRICT environment variable, read
	once per session (___irStrictFlagFor___:).  The SUnit runner turns it on
	for the IR arm (scripts/run_tests.sh) and so does CI, where
	tests/github/ir_seam_control.gs proves it took.  Users keep the fallback
	until the text path is deleted (P6), when there is nothing left to fall
	back to.

	Meaningful only on the IR arm: with IR codegen off nothing is built
	through IR, so this answers false whatever the variable says.
	___irStrictForce___: seeds it for tests."

	| temps on raw |
	temps := SessionTemps current.
	(temps includesKey: #'___grailIRStrictChecked___')
		ifTrue: [on := temps at: #'___grailIRStrict___' ifAbsent: [false]]
		ifFalse: [
			raw := System gemEnvironmentVariable: 'GRAIL_IR_STRICT'.
			on := self ___irStrictFlagFor___: raw.
			temps at: #'___grailIRStrict___' put: on.
			temps at: #'___grailIRStrictChecked___' put: true].
	^ on and: [self ___irCodegenEnabled___]

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irStrictFail___: aWhat def: aDef file: aPathOrNil [
	"Raise strict mode's error: a SystemError -- CPython's exception for a
	failure inside the interpreter, which is what a fallback is -- that names
	the def, where it is, and what went wrong.  aWhat completes ``def <label>
	...''.  Python code can catch it like any SystemError; an import that
	meets it fails with it."

	^ SystemError @env1:___signal___:
		'Grail IR strict mode (GRAIL_IR_STRICT): def '
			, (self ___irDefLabel___: aDef file: aPathOrNil) , ' ' , aWhat
			, '. This is a Grail bug; without strict mode the def compiles through the text path instead.'

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irStrictFlagFor___: rawOrNil [
	"Does this raw GRAIL_IR_STRICT value turn strict mode ON?  The mirror of
	___irCodegenFlagFor___: with the opposite default, because strict mode is
	opt-in: unset or empty is OFF, the four off-words (any case) are OFF, and
	anything else is ON."

	rawOrNil isNil ifTrue: [^ false].
	rawOrNil isEmpty ifTrue: [^ false].
	^ (#('0' 'false' 'no' 'off') includes: rawOrNil asLowercase) not

]

{ #category : 'Grail-IR Strict Mode' }
importlib class >> ___irStrictForce___: aBooleanOrNil [
	"Seed this session's strict-mode flag, bypassing GRAIL_IR_STRICT, so an
	SUnit test can turn strict mode on or off without touching the OS
	environment.  nil forgets the seed: the next ___irStrict___ reads the
	variable again.  Pair a seed with ``___irStrictForce___: nil'' in tearDown."

	| temps |
	temps := SessionTemps current.
	aBooleanOrNil isNil ifTrue: [
		temps removeKey: #'___grailIRStrict___' ifAbsent: [].
		^ temps removeKey: #'___grailIRStrictChecked___' ifAbsent: []].
	temps at: #'___grailIRStrict___' put: aBooleanOrNil.
	temps at: #'___grailIRStrictChecked___' put: true

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___irTextOfDef___: anEntry [
	"The Smalltalk text of a class-body def's method, generated NOW from anEntry
	= { the FunctionDefAst. its compile-context snapshot } exactly as the class
	body's emit generates it (ClassDefAst >> printSmalltalkRuntimeWith:): the
	module-method form for a @staticmethod, the method form otherwise, with the
	position map as a comment.  What a direct install compiles when the def's
	IR build fails (P4.6 D4b), in place of the literal it no longer carries.

	Generated with the IR helper's ``no ___curPos___'' flag cleared: the text is
	a whole method, which declares ___curPos___, and the flag a class helper's
	emit sets would suppress its line stores (P4.6a Q3).  So the text equals
	what the text arm compiles for the def.

	A property accessor the class body moved off the plain name is renamed as
	the class body renames it; its private name is in the snapshot (CallAst
	class >> redirectedAccessor).  Under the plain name a setter's body was
	never found, and storing to the property recursed; a deleter's replaced
	the getter (#3569)."

	| def temps had |
	def := anEntry at: 1.
	temps := SessionTemps current.
	had := temps at: #'___grailIRHelperHasCurPos___' otherwise: #'___none___'.
	temps removeKey: #'___grailIRHelperHasCurPos___' ifAbsent: [].
	^ [CallAst ___withCompileContext___: (anEntry at: 2) do: [
			| s redirect |
			s := PrettyWriteStream on: Unicode7 new.
			s markStartOfMethod.
			(def isKindOf: StaticFunctionDefAst)
				ifTrue: [def generateModuleMethodSourceOn: s]
				ifFalse: [def generateMethodSourceOn: s].
			redirect := CallAst redirectedAccessor.
			(redirect notNil and: [redirect key == def])
				ifTrue: [ClassDefAst ___redirectedSourceOn___: s def: def to: redirect value]
				ifFalse: [
					s writeMapAsComment.
					s contents]]]
		ensure: [
			had == #'___none___'
				ifTrue: [temps removeKey: #'___grailIRHelperHasCurPos___' ifAbsent: []]
				ifFalse: [temps at: #'___grailIRHelperHasCurPos___' put: had]]

]

{ #category : 'Grail-IR Regeneration' }
importlib class >> ___irWithRebuildContextFor___: aModuleAst name: aModuleName moduleClass: aModuleClass do: aBlock [
	"Evaluate aBlock -- a rebuild from source that EMITS or BUILDS something of
	aModuleAst only to see what it registers -- under the compile context a
	module build sets up, and answer its value.  aBlock takes the def table as
	it was before (id -> entry): what the emit adds to it is the block's to
	read, and is taken out again afterwards.

	The context is FRESH, as a module build starts with: nothing an enclosing
	compile left in it may leak into the emit.  IR codegen is forced on,
	whatever this session's flag now says, because what is rebuilt is IR-arm
	code; the census is off, so a running census does not count the emit a
	second time; and ___grailIRMemoRebuilding___ is set, so a def the rebuild
	builds is not counted as compiled (___irNoteCompiled___:) or as a
	fallback (___irNoteFallback___:error:file:) -- the load that compiled it
	counted it.  All of it is restored on any exit, and every def-table entry
	that was there before is put back, including one the emit's own release
	(___irForgetClassDefIds___:) removed because it shared an id: a load of
	this very module may be in flight.

	Shared by the harvest (___irHarvestDefsFor___:from:name:moduleClass:) and
	the rebuild of a memo id's enclosing statement (___irRebuildMemoIdsFor___:
	parts:module:path:moduleClass:).  Nothing persistent is written."

	| table before temps saved savedIR savedCensus savedRebuilding savedScope scope resolved |
	table := self ___irDefTable___.
	before := IdentityKeyValueDictionary new.
	table keysAndValuesDo: [:k :v | before at: k put: v].
	temps := SessionTemps current.
	saved := temps at: #'GrailCompileContext' otherwise: nil.
	savedIR := { temps at: #'___grailIRCodegenEnabled___' otherwise: nil.
		temps at: #'___grailIRCodegenChecked___' otherwise: nil }.
	savedCensus := temps at: #'___grailIRCensusOn___' otherwise: nil.
	savedRebuilding := temps at: #'___grailIRMemoRebuilding___' otherwise: nil.
	savedScope := temps at: #'___grailIRRebuildModuleScope___' otherwise: nil.
	"Generated code reaches its module instance through the module class's
	NAME on the compile symbol list (AbstractNode >>
	___emitIRModuleReceiverOn___:), which resolves to the class being built
	while its module loads -- and in a later session may resolve to nothing
	(a session-local ``__main__'', an app's module from outside the app) or to
	another module (another file's ``__main__'').  Then the rebuild names
	aModuleClass itself, first (___grailCompileSymbolList___).  When the name
	resolves to it already, nothing is added, and the code is the load's."
	scope := nil.
	aModuleClass isNil ifFalse: [
		temps removeKey: #'___grailIRRebuildModuleScope___' ifAbsent: [].
		resolved := [self ___grailCompileSymbolList___ resolveSymbol: aModuleClass name asSymbol]
			on: Error do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: nil].
		(resolved isNil or: [resolved value ~~ aModuleClass]) ifTrue: [
			scope := SymbolDictionary new.
			scope at: aModuleClass name asSymbol put: aModuleClass]].
	scope isNil
		ifTrue: [temps removeKey: #'___grailIRRebuildModuleScope___' ifAbsent: []]
		ifFalse: [temps at: #'___grailIRRebuildModuleScope___' put: scope].
	temps at: #'GrailCompileContext' put: KeyValueDictionary new.
	self ___irCodegenForce___: true.
	temps removeKey: #'___grailIRCensusOn___' ifAbsent: [].
	temps at: #'___grailIRMemoRebuilding___' put: true.
	^ [
		CallAst sourcePath: aModuleAst path.
		CallAst moduleClassBeingCompiled: aModuleClass.
		CallAst moduleNameBeingCompiled: aModuleName.
		CallAst moduleFunctionNames: (IdentitySet withAll:
			((aModuleAst body body select: [:s | (s isKindOf: FunctionDefAst)
				and: [(NameAst ___isUnderscoreBinding___: s name) not]])
					collect: [:s | s name asSymbol])).
		CallAst moduleVariableNames: aModuleAst body variables.
		CallAst moduleClassNames: (IdentitySet withAll:
			((aModuleAst body body select: [:s | s isKindOf: ClassDefAst])
				collect: [:s | s name asSymbol])).
		CallAst moduleImportNames: (aModuleAst body ___importBoundNamesInto___: IdentitySet new).
		CallAst moduleReboundDefNames: aModuleAst ___reboundDefNames___.
		CallAst futureAnnotations: aModuleAst ___hasFutureAnnotations___.
		aBlock value: before]
		ensure: [
			| t |
			t := self ___irDefTable___.
			t keys do: [:k | (before includesKey: k) ifFalse: [t removeKey: k ifAbsent: []]].
			before keysAndValuesDo: [:k :v | t at: k put: v].
			saved isNil
				ifTrue: [temps removeKey: #'GrailCompileContext' ifAbsent: []]
				ifFalse: [temps at: #'GrailCompileContext' put: saved].
			(savedIR at: 2) isNil
				ifTrue: [
					temps removeKey: #'___grailIRCodegenEnabled___' ifAbsent: [].
					temps removeKey: #'___grailIRCodegenChecked___' ifAbsent: []]
				ifFalse: [
					temps at: #'___grailIRCodegenEnabled___' put: (savedIR at: 1).
					temps at: #'___grailIRCodegenChecked___' put: (savedIR at: 2)].
			savedCensus isNil ifFalse: [temps at: #'___grailIRCensusOn___' put: savedCensus].
			savedRebuilding isNil
				ifTrue: [temps removeKey: #'___grailIRMemoRebuilding___' ifAbsent: []]
				ifFalse: [temps at: #'___grailIRMemoRebuilding___' put: savedRebuilding].
			savedScope isNil
				ifTrue: [temps removeKey: #'___grailIRRebuildModuleScope___' ifAbsent: []]
				ifFalse: [temps at: #'___grailIRRebuildModuleScope___' put: savedScope]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isBuiltAgainWhenDeleted___: aModuleName [
	"Does an import of this deployed module, after ``del sys.modules[name]'',
	run its source again, where other modules' raises (D6 in
	docs/Persistent_Modules_and_Classes.md)?

	D6 is about state: an import that answered the deployed module would hand
	back what the program just tried to discard.  atexit has none to discard.
	CPython keeps its callbacks in the interpreter, and Grail in the session, so
	a second instance shares them with the first (bpo-42639)."

	^ aModuleName asString = 'atexit'

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isBuiltinRooted___: b [
	"Is b a built-in class, or a Python class that descends from one other than
	object?  In CPython such a class has a C type's instance layout, so it is
	the solid base beside any class that descends from object alone."

	| w |
	(b isKindOf: Behavior) ifFalse: [^ false].
	w := b.
	[w ~~ nil and: [w @env1:___grailIsPythonClass___]] whileTrue: [w := w superclass].
	^ w ~~ nil and: [w ~~ Object and: [w ~~ PythonInstance]]

]

{ #category : 'Grail-Class Construction' }
importlib class >> ___isCallableMetaclass___: aMetaclass [
	"Is aMetaclass, a class statement's ``metaclass='', one CPython's
	__build_class__ only CALLS -- ``aMetaclass(name, bases, ns, **kwds)'', the
	name bound to whatever that answers -- rather than one that builds the
	class as type does?  It is whenever aMetaclass is no subclass of type: a
	function, ``MyMeta[A, B]'' or another callable, and a CLASS that is no
	metaclass, such as ``class Meta(int)'' with a __new__ of its own
	(test_class testClassWithExtCall).  A Smalltalk metaclass -- ``Enum
	class'', what type(Enum) answers -- and every Python subclass of type build
	the class.  Python's issubclass decides any other class, so a metaclass
	Grail implements some other way still counts as one.

	Except a STUB: a class that says so with ``__grail_metaclass_stub__ =
	True'', its own or inherited, is ignored as every class that is no type
	was before -- the class is built from its bases alone.  Grail's vendored
	jinja2 and django rewrote their metaclasses as plain classes (nodes.NodeType,
	ModelBase, MediaDefiningClass, ...) whose bodies cannot build a class, and
	calling one fails the module (``NodeType() takes no arguments'')."

	| bi |
	aMetaclass isNil ifTrue: [^ false].
	(aMetaclass isKindOf: Behavior) ifFalse: [^ true].
	aMetaclass class == Metaclass3 ifTrue: [^ false].
	(aMetaclass == type or: [aMetaclass inheritsFrom: type]) ifTrue: [^ false].
	bi := builtins @env1:instance.
	(bi @env1:issubclass: aMetaclass _: type) == true ifTrue: [^ false].
	"issubclass misses a metaclass whose type base is not its first, as in
	``class Meta2(Base, type)'' (test_descr test_set_dict): type is in its
	__mro__ but not on its Smalltalk superclass chain."
	((self ___mroOf___: aMetaclass) includes: type) ifTrue: [^ false].
	^ (bi @env1:hasattr: aMetaclass _: '__grail_metaclass_stub__') ~~ true

]

{ #category : 'Grail-Traceback Building' }
importlib class >> ___isCommandLine___: aLine at: aNumber [
	"Is aLine line aNumber of the code given to ./grail -c?  A traceback shows
	that code's lines, as CPython's does.  Code that exec() runs is named
	<string> too, and shows none."

	| source lines |
	source := SessionTemps current at: #'GrailCommandSource' otherwise: nil.
	(source == nil or: [(aNumber isKindOf: Integer) not or: [(aLine isKindOf: CharacterCollection) not]])
		ifTrue: [^ false].
	lines := source @env1:splitlines.
	^ (aNumber between: 1 and: lines size)
		and: [(lines at: aNumber) trimSeparators = aLine trimSeparators]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isCurrentModule___: aName [
	"Whether aName was built under the current runtime generation (an install
	moves it: see ___canonicalGenerationCheck___), and every dependency its
	body imported is unchanged since aName was built (its OWN source is the
	caller's hash check).  A module with no record -- never cold-loaded since
	records existed -- keeps the old own-source-only rule.  A dependency that is no longer tracked is not
	evidence either way and is skipped.  A dependency already being checked
	(a cycle the record did not break) counts as current.  Memoised per
	session."

	| rec memo checking verdict |
	(self ___grailNeedsNamespaceOf___: aName) ifTrue: [
		^ self ___grailInNamespaceOf___: aName do: [self ___isCurrentModule___: aName]].
	rec := self ___canonicalModuleDeps___ ifNotNil: [:reg | reg at: aName asString otherwise: nil].
	rec isNil ifTrue: [^ true].
	(rec size >= 3 and: [(rec at: 3) = (UserGlobals at: #'GrailRuntimeGeneration' otherwise: 0)])
		ifFalse: [^ false].
	memo := self ___currencyMemo___.
	(memo at: aName asString otherwise: nil) ifNotNil: [:v | ^ v].
	checking := SessionTemps current at: #'GrailModuleCurrencyChecking' ifAbsentPut: [Set new].
	(checking includes: aName asString) ifTrue: [^ true].
	checking add: aName asString.
	verdict := true.
	[(rec at: 2) do: [:pair | | now |
		verdict ifTrue: [
			now := self ___generationNowOf___: (pair at: 1).
			(now isNil or: [now = (pair at: 2)]) ifFalse: [verdict := false]]]]
		ensure: [checking remove: aName asString ifAbsent: []].
	memo at: aName asString put: verdict.
	^ verdict

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isDatetimeValueClass___: b [
	"Is b one of the datetime value classes -- PyDate (and PyDateTime under
	it), PyTime, PyTimedelta, PyTzinfo -- or a subclass?

	Each sits DIRECTLY under Object, so the chain-depth fallback in
	___selectStorageBase___: ranks it below a plain Python mixin (two deep
	against three), and each builds its instances in a class-side
	___fromFields___: and checks its operands with isKindOf:.  Merged as a
	secondary base it keeps its Python methods but neither of those, so
	tomlkit's ``class Time(Item, time)'' -- Item first -- died in
	``time.__new__(cls, ...)'' with an uncatchable ``Time class does not
	understand ___fromFields___:...'', and the same for its Date and
	DateTime.  CPython agrees: each is a C type with its own fields, the
	solid base a subclass must extend."

	(b isKindOf: Behavior) ifFalse: [^ false].
	^ #(#'PyDate' #'PyTime' #'PyTimedelta' #'PyTzinfo') anySatisfy: [:rootName |
		| root |
		root := Python at: rootName otherwise: nil.
		root ~~ nil and: [(b == root) or: [b inheritsFrom: root]]]

]

{ #category : 'Grail-Self-Send Overrides' }
importlib class >> ___isDispatcherShadow___: aSelector [
	"Is aSelector one a self-send dispatcher keeps the original under:
	``___grailOrig_'' and the selector it stands for?"

	^ aSelector asString beginsWith: '___grailOrig_'

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isDunderName___: aSymbol [
	"Is aSymbol a ``__name__''-shaped name (and not one of Grail's ``___'' ones)?"

	| s |
	s := aSymbol asString.
	^ s size > 4 and: [(s beginsWith: '__') and: [(s endsWith: '__')
		and: [((s at: 3) = $_) not]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isEnumClass___: b [
	"Is b Enum or a subclass (Grail's Enum is a Smalltalk class)?"

	| root |
	(b isKindOf: Behavior) ifFalse: [^ false].
	root := Python at: #'Enum' otherwise: nil.
	^ root ~~ nil and: [(b == root) or: [b inheritsFrom: root]]

]

{ #category : 'Grail-Class Creation' }
importlib class >> ___isFinalType___: aBase [
	"Is aBase one of the types CPython lets nothing derive from?  Asked by
	identity, never by name: a class a program defines may be called range.

	_types' classes are asked of the registry, not of the module: a session that
	imports a deployed types has types.FunctionType without having loaded _types."

	| symbols reg |
	(aBase isKindOf: Behavior) ifFalse: [^ false].
	symbols := System myUserProfile symbolList.
	(self ___finalClassNames___ anySatisfy: [:name | (symbols objectNamed: name) == aBase])
		ifTrue: [^ true].
	reg := self ___canonicalClassRegistry___.
	^ self ___finalTypesModuleNames___ anySatisfy: [:key |
		(reg at: key otherwise: nil) == aBase]

]

{ #category : 'Grail-Selector Mangling' }
importlib class >> ___isGrailInternalName___: aString [
	"Private to the mangling API: the ___name___ convention Grail uses for its own
	generated and runtime selectors.  Both ends must match, so a Python name merely
	BEGINNING with three underscores still decodes."

	^ aString size > 6
		and: [(aString copyFrom: 1 to: 3) = '___'
		and: [(aString copyFrom: aString size - 2 to: aString size) = '___']]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isHiddenBase___: k of: aClass [
	"Is k, a Smalltalk ancestor of aClass, left out of aClass's PYTHON
	ancestry?  The one rule __mro__, __bases__ and __base__ share (Behavior >>
	__bases__ / __base__ walk past such a class to the next one).

	Two kinds.  A kernel class a built-in is implemented on
	(___builtinImplementationAncestors___) -- see ___visibleMroOf___:.  And
	an EXPOSED built-in that is only an implementation base of another: Grail
	builds bytearray as a subclass of ByteArray, which builtins binds as
	``bytes'', so the two share the byte-sequence methods.  CPython's
	bytearray does not derive from bytes -- ``bytearray.__mro__'' is
	(bytearray, object), and Grail's own issubclass(bytearray, bytes) already
	answers False -- yet __mro__ and __bases__ both reported bytes, and
	bytearray.__dict__, which folds in hidden ancestors only up to the first
	class the MRO names, stopped there and listed none of those methods."

	| ba mod |
	k == aClass ifTrue: [^ false].
	(self ___builtinImplementationAncestors___ includesIdentical: k) ifTrue: [^ true].
	"A third kind, named because nothing exposes it: PyGeneratorBase, the
	machinery generators, coroutines and async generators share.  CPython's
	three are siblings under object, so type(coro).__mro__ is (coroutine,
	object), and the base is no part of any of their Python ancestries."
	k == (Python @env0:at: #PyGeneratorBase otherwise: nil) ifTrue: [^ true].
	"And itertools_iterator, the machinery itertools' types share."
	k == (Python @env0:at: #'itertools_iterator' otherwise: nil) ifTrue: [^ true].
	"And PyStructSequence, the machinery struct_time, stat_result and
	version_info share: each of CPython's derives from tuple directly."
	k == (Python @env0:at: #PyStructSequence otherwise: nil) ifTrue: [^ true].
	"And the kernel dictionaries a MODULE is built on.  types.ModuleType is not
	bound in builtins, so the rule above never saw its ancestors, and
	``ModuleType.__mro__'' read (module, SymbolDictionary, IdentityDictionary,
	IdentityKeyValueDictionary, object) where CPython's is (module, object)."
	mod := Python @env0:at: #module otherwise: nil.
	(mod notNil
		and: [(aClass == mod or: [aClass inheritsFrom: mod])
		and: [k ~~ Object and: [mod inheritsFrom: k]]]) ifTrue: [^ true].
	ba := Python @env0:at: #bytearray otherwise: nil.
	^ ba notNil
		and: [k == ba superclass
		and: [aClass == ba or: [aClass inheritsFrom: ba]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isKernelClass___: aSubclass pythonSubclassOf: aClass [
	"Is aSubclass, a class the kernel has under aClass or under the class that
	stands in for it, a subclass of aClass in Python too?  SmallInteger is no
	class of Python's, and bytearray is no subclass of bytes.  Its __bases__
	says."

	(self ___exposedBuiltinFor___: aSubclass) == nil ifFalse: [^ false].
	^ ([aSubclass @env1:__bases__]
		on: AbstractException
		do: [:ex | ex return: #()]) includesIdentical: aClass

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isLeftoverGlobalName___: aSymbol value: aValue in: aModuleName [
	"May a rebuild drop global aSymbol, holding aValue, of module aModuleName
	(___dropGlobalsNotRebound___:name:ast:path:rebound:staleDefs:)?  Not one
	of the dunders the import system writes (__name__, __spec__ and the rest):
	every build writes them.  Not one of Grail's own ``___'' names.  And not a
	submodule bound on a package, which the import system put there and a
	fresh import of the package would find there too once the submodule is
	imported."

	| s |
	s := aSymbol asString.
	(#('__name__' '__spec__' '__loader__' '__package__' '__path__' '__file__'
		'__cached__' '__builtins__' '__doc__' '__dict__' '__persistent__' '__transient__')
			includes: s) ifTrue: [^ false].
	(s beginsWith: '___') ifTrue: [^ false].
	((aValue isKindOf: module)
		and: [((aValue at: #'__name__' otherwise: nil) ifNil: [''] ifNotNil: [:n | n asString])
			= (aModuleName asString , '.' , s)]) ifTrue: [^ false].
	^ true

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isLegalClassName___: aString [
	"Would GemStone accept aString as a class name?  Its own test, which a
	class definition applies: an underscore or a letter, then underscores,
	letters or digits, where letter and digit are Unicode's (a Greek letter is
	legal) -- anything else is ArgumentError 2149, ``An illegal identifier ...
	was used to name an instance variable or class''."

	^ aString isValidIdentifier

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___isLoadingSubmodule___: aName [
	"Is the module aName, a dotted name, still running its body -- CPython's
	_PyModuleSpec_IsUninitializedSubmodule, for the error a read of it off its
	package raises?  A source module is on the initializing stack; one a
	loader's exec_module runs is in ___loadingSubmodules___."

	^ (self ___initializingModuleStack___ includes: aName)
		or: [self ___loadingSubmodules___ includes: aName]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isMetaclassBuilt___: aClass [
	"Was aClass built by a metaclass that REWROTE the bases -- type >>
	__new__:_:_:_:'s fresh-class branch, which stamps it?  Such a class is
	what the class statement's name ends up bound to, and so what the registry
	records, but its bases are the METACLASS's (``class Movie(TypedDict)'' is a
	dict subclass), never the header's.  Comparing the two on a re-import is
	not a declared base change: the statement builds its class afresh and the
	metaclass rebuilds it again, exactly as the first import did.

	Asked of the new PARENT too: a metaclass-built class is minted afresh by
	every import (collections.namedtuple builds a new class each time), so a
	subclass of one sees a different parent under the same name -- the
	cascade the re-mint rule above already exempts, reached by another road."

	| h |
	(aClass isKindOf: Behavior) ifFalse: [^ false].
	h := [aClass perform: #'___dynInstVars___' env: 1]
		on: AbstractException do: [:ex | ex return: nil].
	^ h notNil and: [(h dynamicInstVarAt: #'___grailMetaclassBuilt___') == true]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isOwnClassInstance___: aValue of: aModuleName [
	"Is aValue an instance of a Python class that aModuleName's body defined:
	a class whose __module__ is that module?  Never a class itself, an
	instance of a built-in (a dict, a list) or a kernel object."

	| mod |
	(aValue isNil or: [aValue isSpecial or: [aValue isKindOf: Behavior]])
		ifTrue: [^ false].
	(aValue class @env1:___grailIsPythonClass___) ifFalse: [^ false].
	mod := [(aValue class @env1:___pyAttrLoad___: #'__module__') asString]
		on: Error, BaseException do: [:ex | ex return: nil].
	^ mod = aModuleName asString

]

{ #category : 'Grail-Import Errors' }
importlib class >> ___isPossiblyShadowing___: aPath [
	"CPython's _PyModule_IsPossiblyShadowing: is aPath, a module's file or a
	package's __init__.py, directly in the directory the running program put at
	sys.path[0]?  That is the entry as it was when the program started
	(___installSysPath0___:), whatever sys.path holds now.  CPython's entry for
	a -c string is the current directory, wherever that is by now."

	| home dir i |
	aPath isNil ifTrue: [^ false].
	(sys @env1:___hasInterpreterOption___: 'IP') ifTrue: [^ false].
	home := (SessionTemps current includesKey: #'GrailCommandSource')
		ifTrue: [[(os @env1:instance) @env1:getcwd]
			on: AbstractException do: [:ex | ex return: nil]]
		ifFalse: [SessionTemps current at: #GrailSysScriptDir otherwise: nil].
	home isNil ifTrue: [^ false].
	dir := (aPath endsWith: '/__init__.py')
		ifTrue: [aPath copyFrom: 1 to: aPath size - 12]
		ifFalse: [aPath].
	i := dir size.
	[i > 0 and: [(dir at: i) ~= $/]] whileTrue: [i := i - 1].
	^ i > 0 and: [(dir copyFrom: 1 to: i - 1) = home]

]

{ #category : 'Grail-Selector Mangling' }
importlib class >> ___isPythonIdentifier___: aString [
	"Private to the mangling API: does aString look like a Python identifier?
	Keeps binary selectors (#+, #<=) and punctuation out of the decoder's answers."

	| c |
	aString isEmpty ifTrue: [^ false].
	c := aString first.
	((c isLetter) or: [c == $_]) ifFalse: [^ false].
	aString do: [:ch |
		((ch isLetter) or: [(ch isDigit) or: [ch == $_]]) ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isReplayableBodyAttr___: aValue of: aModuleName depth: aDepth seen: aSet [
	"An attribute of an instance ___isReplayableBodyValue___:of: accepts: a
	value that accepts, or a list, set or dict of them (keys too).  Only here,
	inside such an instance: a bare container stored on a class is still not
	recorded."

	aDepth > 8 ifTrue: [^ false].
	(aValue isKindOf: PyDict) ifTrue: [
		aValue keysAndValuesDo: [:k :v |
			((self ___isReplayableBodyValue___: k of: aModuleName depth: aDepth + 1 seen: aSet)
				and: [self ___isReplayableBodyValue___: v of: aModuleName depth: aDepth + 1 seen: aSet])
					ifFalse: [^ false]].
		^ true].
	((aValue isKindOf: list) or: [aValue isKindOf: set]) ifTrue: [
		aValue do: [:each |
			(self ___isReplayableBodyValue___: each of: aModuleName depth: aDepth + 1 seen: aSet)
				ifFalse: [^ false]].
		^ true].
	^ self ___isReplayableBodyValue___: aValue of: aModuleName depth: aDepth seen: aSet

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isReplayableBodyValue___: aValue of: aModuleName [
	"May a module body's store of aValue on a canonical class be recorded for
	replay (___recordBodyClassAttr___:name:value:)?  Plain data
	(___isReplayableClassAttrValue___:depth:), or an instance of a class the
	same body defined whose attributes are, recursively, values this accepts,
	with lists, sets and dicts of them allowed among those attributes.

	CPython's logging is the case (#3068).  Its body ends

	    root = RootLogger(WARNING)
	    Logger.root = root
	    Logger.manager = Manager(Logger.root)

	and with plain data only, both stores were gone in every session that bound
	the deployed module, so getLogger() raised AttributeError there.  Such an
	instance is configuration the module built for itself, and it commits with
	the deployment just as the same body's module globals already do (``root''
	is one of them).  An instance that reaches anything else -- a lock, a
	socket, a generator, an object of another module's class -- is refused as a
	whole, so the reason for the rule (a body can hang session objects on a
	class) still holds.  Anything the walk cannot read answers false."

	^ [self ___isReplayableBodyValue___: aValue of: aModuleName depth: 0 seen: IdentitySet new]
		on: Error, BaseException do: [:ex | ex return: false]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isReplayableBodyValue___: aValue of: aModuleName depth: aDepth seen: aSet [
	"The walk behind ___isReplayableBodyValue___:of:.  aSet holds the instances
	already accepted on this walk, so a cycle among them (a parent link) ends."

	aDepth > 8 ifTrue: [^ false].
	(self ___isReplayableClassAttrValue___: aValue depth: 0) ifTrue: [^ true].
	(aValue isKindOf: tuple) ifTrue: [
		^ aValue allSatisfy: [:each |
			self ___isReplayableBodyValue___: each of: aModuleName depth: aDepth + 1 seen: aSet]].
	(aSet includesIdentical: aValue) ifTrue: [^ true].
	(self ___isOwnClassInstance___: aValue of: aModuleName) ifFalse: [^ false].
	aSet add: aValue.
	(PyInstanceDict on: aValue) keysAndValuesDo: [:k :v |
		(self ___isReplayableBodyAttr___: v of: aModuleName depth: aDepth + 1 seen: aSet)
			ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isReplayableClassAttrValue___: aValue depth: aDepth [
	"Is aValue safe to commit as a module body's class-attribute store, and
	identical in meaning in every session?  None, booleans, numbers, strings,
	classes, and tuples of those -- the configuration-shaped values a body
	stamps on a class.  Bounded depth for a tuple that contains itself."

	aDepth > 8 ifTrue: [^ false].
	(aValue isNil or: [aValue == None or: [aValue == true or: [aValue == false]]])
		ifTrue: [^ true].
	((aValue isKindOf: Number) or: [(aValue isKindOf: CharacterCollection)
		or: [aValue isKindOf: Behavior]]) ifTrue: [^ true].
	(aValue isKindOf: tuple) ifTrue: [
		^ aValue allSatisfy: [:each |
			self ___isReplayableClassAttrValue___: each depth: aDepth + 1]].
	^ false

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isSessionLocalModule___: aModuleName [
	"Is aModuleName built for THIS SESSION ONLY -- never filed in PythonModules,
	never recorded in the canonical registries, never warm-bound?

	True of ``__main__'', and that is the whole list.  The script under
	runPath:/runModule: is loaded under that one fixed name whatever file it
	is, so filing it persistently put EVERY session's script under the same key
	(issue #851): a script found the session dirty before its first line --
	``with gemdb.transaction():'' as its first statement was refused -- and two
	sessions running scripts wrote the same PythonModules entry and canonical
	registry keys, which is a commit conflict, with each other and with any cold
	import elsewhere (PythonModules is a plain SymbolDictionary).

	CPython re-executes __main__ every run; nothing about a script is meant to
	outlive it.  An instance of a class the script defines that the script
	COMMITS still persists, by reachability -- but its class has no name another
	session can resolve, as with pickle and CPython's __main__.

	...and of a module a test is importing FRESH, for the length of that one
	import: test.support.import_helper.import_fresh_module marks the name through
	grail._begin_fresh_import.  CPython's helper hands back a module nothing else
	holds, so a test can drop it and watch it be collected -- test_struct's
	test__struct_reference_cycle_cleaned_up does exactly that.  A normal import
	records its instance in the canonical registry, which by design holds it for
	the session; a session-local one is recorded nowhere, and built cold, which
	is what ``fresh'' means."

	"...except in an APP (docs/App_Namespaces_Design.md §5): there ``__main__''
	is the app's one top file, a canonical module like any other, and its
	committed instance is the app's persistent globals.  The collision #851
	removed cannot recur, since the key is the app's own."
	aModuleName asString = '__main__' ifTrue: [
		^ (SessionTemps current at: #'GrailCurrentApp' otherwise: nil) isNil].
	^ ((SessionTemps current at: #'GrailFreshImports' otherwise: nil)
		ifNil: [^ false]) includes: aModuleName asString

]

{ #category : 'Grail-Import Errors' }
importlib class >> ___isStdlibModuleName___: aName [
	"Is aName in sys.stdlib_module_names?  A program may have replaced or
	deleted that, and then nothing is."

	| names |
	names := [(self @env1:modules) at: #'sys' otherwise: nil]
		on: AbstractException do: [:ex | ex return: nil].
	names isNil ifTrue: [^ false].
	names := [names @env1:___dataGlobalAt___: #'stdlib_module_names']
		on: AbstractException do: [:ex | ex return: nil].
	((names isKindOf: frozenset) or: [names isKindOf: (Python at: #set)]) ifFalse: [^ false].
	^ [(names @env1:__contains__: aName) == true]
		on: AbstractException do: [:ex | ex return: false]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___isTrackedModule___: aName [
	"Whether aName is a deployed-or-deployable Python module whose staleness
	can be judged: it has a source hash AND a registry instance.  Native
	modules, C extensions and namespace packages have neither.  So does a
	module a deploy loaded and then deliberately un-registered (a test that
	forgets one in its own session to rebuild it; deployFrameworks.gs did it
	to re, threading, dataclasses and itertools before #2938) -- and treating
	that as a CHANGE would mark every dependent stale in every session, so it
	is treated as unknown."

	(self ___grailNeedsNamespaceOf___: aName) ifTrue: [
		^ self ___grailInNamespaceOf___: aName do: [self ___isTrackedModule___: aName]].
	^ (self ___canonicalModuleHashes___ includesKey: aName asString)
		and: [self ___canonicalModules___ includesKey: aName asString]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___kernelMultipleBases___ [
	"The classes Grail defines in Smalltalk whose CPython counterparts have more
	than one base, each with all of them.  A Smalltalk class has the first as its
	superclass; the others are registered as a class statement would register
	them.  io.UnsupportedOperation is (OSError, ValueError), as
	Modules/_io/_iomodule.c:659 builds it, and ExceptionGroup is
	(BaseExceptionGroup, Exception), as Objects/exceptions.c:1779-1793 builds it."

	^ {
		UnsupportedOperation -> { OSError. ValueError }.
		ExceptionGroup -> { BaseExceptionGroup. Exception } }

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___kernelSubclassesOf___: aClass [
	"What Class >> subclasses answers: aClass's direct subclasses among the
	classes the symbol list names, and the superclasses of those.  Do not
	modify it.

	The kernel makes a ClassOrganizer for each call, which scans the whole
	symbol list (4 ms), and a failed isinstance against an ABC asks once for
	each class below the ABC (#3923).  So its hierarchy is kept for the session.
	It is made again when a dictionary of the symbol list has gained or lost an
	entry, or when Grail has been installed again.  Python's own classes are in
	no dictionary, so defining one does not count: they come from
	___registeredSubclassesOf___:."

	| stamp cached |
	stamp := OrderedCollection new.
	stamp add: (UserGlobals at: #'GrailRuntimeGeneration' otherwise: 0).
	System myUserProfile symbolList do: [:each | stamp add: each asOop; add: each size].
	cached := SessionTemps current at: #'GrailKernelHierarchy' otherwise: nil.
	(cached ~~ nil and: [cached key = stamp]) ifFalse: [
		cached := stamp -> ClassOrganizer new hierarchy.
		SessionTemps current at: #'GrailKernelHierarchy' put: cached].
	^ cached value at: aClass otherwise: #()

]

{ #category : 'Grail-Configuration' }
importlib class >> ___lastPathComponentOf___: aPath [
	"'/a/b/Grail-1' -> 'Grail-1'.  Trailing slashes are ignored so
	'/a/b/Grail-1/' answers the same."

	| p i |
	aPath isNil ifTrue: [^ ''].
	p := aPath.
	[p isEmpty not and: [(p at: p size) = $/]]
		whileTrue: [p := p copyFrom: 1 to: p size - 1].
	i := p size.
	[i > 0 and: [(p at: i) ~= $/]] whileTrue: [i := i - 1].
	^ p copyFrom: i + 1 to: p size

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___layoutOf___: aClass suits: aBase [
	"mro_check's solid-base test: may aBase stand in aClass's MRO?  Only when
	aBase's instances are laid out as a prefix of aClass's -- for Grail, when
	aBase stands on object, or on the builtin aClass stands on or one above it."

	| mine theirs |
	theirs := aBase @env1:___grailBuiltinStorage___.
	theirs == Object ifTrue: [^ true].
	mine := aClass @env1:___grailBuiltinStorage___.
	mine == theirs ifTrue: [^ true].
	^ (mine isKindOf: Behavior) and: [(theirs isKindOf: Behavior) and: [mine inheritsFrom: theirs]]
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___lazyBindIsStale___: aName [
	"Whether the committed module aName, reached by the lazy first-touch bind
	(___canonicalInstanceForModuleClass___:), must be rebuilt before it is
	served: the same test an import makes, and the one a carried submodule is
	judged by -- its source as it is on disk now, its runtime generation (D7)
	and its dependencies (par.4.4), through ___generationNowOf___:.

	A module that is not tracked is never stale here, as it is never evidence
	for a dependent.  Nor is one whose source file is gone but that is
	otherwise current: an application deployed from a checkout that has since
	moved keeps working, as it did.  Without its source it cannot be rebuilt,
	so one that is ALSO stale for another reason is reported stale, and the
	rebuild's failure says why.  ___generationNowOf___: answers both, so a
	module importing this one reads it the same way (#2820)."

	| now |
	(self ___isTrackedModule___: aName) ifFalse: [^ false].
	now := self ___generationNowOf___: aName.
	^ now notNil and: [now ~= (self ___recordedGenerationOf___: aName)]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___loadingSubmodules___ [
	"The names whose loader's exec_module is running in this session
	(___loadFromSpec___:name:), innermost last."

	^ SessionTemps current
		at: #'GrailLoadingSubmodules'
		ifAbsentPut: [OrderedCollection new]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___loadModuleFromPath___: pathString name: moduleName [
	"Load a module from a file path and register it.  Returns the module
	instance -- see ___loadModuleFromPath___:name:file:, which does the work.

	A path holding surrogate escapes names a file under a directory whose name
	is not UTF-8 (#3314).  It cannot be compiled into a method's source or
	recorded as a String, so the build is given it as CPython's stderr writes
	it (___backslashReplaced___), and the file itself only where it is read and
	where Python sees it."

	^ self
		___loadModuleFromPath___: (self ___codeFilenameOf___: pathString)
		name: moduleName
		file: pathString

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___loadModuleFromPath___: pathString name: moduleName file: aFile [
	"Load a module from a file path and register it.
	Returns the module instance.

	pathString is the path as a String: what the build compiles into its code
	and records.  aFile is the file as Python names it, which is the same path
	unless that holds a surrogate escape (___loadModuleFromPath___:name:): the
	source is read from it, and the module's spec, so its __file__, names it.

	Creates a real Smalltalk class per Python module.  Module-level
	globals become instance variables on the generated class.  Top-level
	`def` statements compile as real env-1 methods with arity-specialized
	selectors.  The remaining module body compiles as an `initialize`
	method on the class.

	The generated class lives in the ``PythonModules`` SymbolDictionary,
	keyed by an encoded form of the Python name (``moduleName
	asSmalltalkClassName``).  Re-import returns the cached instance from
	sys.modules; the Smalltalk class is only consulted to allocate
	new instances when the cache is missed."

	| moduleAst moduleClass moduleInstance
	  srcString srcHash hashes hashState stateMap previousHash rebuiltInPlace imported buildChanged local rerun
	  earlyEntry previousEntry previousRecord unload unloaded staleDefs rebound withheld importing |
	"Both entry points must set the stack-error flavour: this is the path fixtures
	 and the test harnesses take, and ___canonicalGenerationCheck___ is the path an
	 ordinary import takes.  See ___ensureStackErrorFlavour___."
	self ___ensureStackErrorFlavour___.
	"Canonical-classes source hash (docs/Persistent_Modules_and_Classes.md).
	Hash the source FIRST and compare against
	the committed per-module hash: a match means the committed module class
	(and, via the emitted class-build guards, every canonical user class)
	can be reused verbatim -- skip the parse and every compile.  A miss
	(first-ever import, or the source changed) takes the cold path below and
	records the new hash -- in the current transaction only; import never
	commits.  The match/stale verdict is stashed session-locally so the
	___canonicalClassProbe___ calls inside the module body (which runs in
	both cases) know whether registry entries for THIS module are current."
	srcString := self ___sourceStringForPath___: aFile.
	srcHash := srcString sha1Sum.
	"A SESSION-LOCAL module (``__main__'', ___isSessionLocalModule___:) is
	never deployed, so it gets a scratch hash table: no previous hash means it
	is always built cold and never warm-bound, and every hash read and write
	below lands in an object nothing else can see instead of the committed
	registry, under a key every session would share (issue #851)."
	local := self ___isSessionLocalModule___: moduleName.
	hashes := local
		ifTrue: [KeyValueDictionary new]
		ifFalse: [self ___canonicalModuleHashes___].
	previousHash := hashes at: moduleName otherwise: nil.
	hashState := (previousHash = srcHash)
		ifTrue: [#'match'] ifFalse: [#'stale'].
	"Its own source is unchanged -- but a module body captures values out of
	what it imports, so it is only reusable while every module it imported is
	unchanged too (___canonicalModuleDeps___).  A changed dependency makes this
	module stale exactly as an edit to its own file would."
	(hashState == #'match' and: [(self ___isCurrentModule___: moduleName) not])
		ifTrue: [hashState := #'stale'].
	"Whether a build from here on is caused by a change -- or is a re-run of a
	module already current, which keeps its generation."
	buildChanged := hashState == #'stale'.
	"Unchanged source at the new file gemdb.modules.relocate announced: rebuilt
	in place from here so the new location is recorded (issue #1734).  Not a
	change -- buildChanged stays false, so the module keeps its generation and
	nothing that imports it is made stale."
	(local not and: [hashState == #'match'
		and: [self ___relocatesUnchanged___: moduleName to: pathString]])
			ifTrue: [hashState := #'stale'].
	"A DIFFERENT FILE with DIFFERENT SOURCE under a deployed name is refused
	before anything is built (D10, ___refuseForeignSourcePath___:for:).  Only a
	source change can trigger it -- a module stale merely because a dependency
	changed has the hash it was deployed with, whatever path it was found at."
	(local not and: [previousHash notNil and: [previousHash ~= srcHash]])
		ifTrue: [self ___refuseForeignSourcePath___: pathString for: moduleName].
    stateMap := self _stateMap .
	"Phase-5 warm BIND (doc par.10.2): a committed module INSTANCE with
	matching source binds -- register in sys.modules, adopt as the class's
	session singleton, return.  The module body does NOT re-run: the
	instance already carries everything the one deploy-time execution
	produced, so the classes and the state they captured stay one
	consistent graph.  Checked BEFORE recording this attempt's verdict:
	an existing hash-state entry means THIS session already imported the
	module, so reaching here (a sys.modules miss) means it was deleted --
	a deliberate fresh-execution request that binding would silently
	betray.  Raise with instructions instead (doc par.10.5; within a
	session, flag-on either matches CPython or raises).  A failed cold
	import never recorded a hash-state entry or a registry instance, so
	CPython's delete-then-retry recovery path stays cold and guard-free."
	rerun := false.
	hashState == #'match' ifTrue: [
		| committedInstance |
		committedInstance := self ___canonicalModules___ at: moduleName otherwise: nil.
		"An app's ``__main__'' (docs/App_Namespaces_Design.md §5.2): the top file
		RUNS every time -- that is what running a program means -- but over its
		committed instance, whose globals are the app's persistent state, and,
		the source being unchanged, with its committed class: no parse, no
		compile, and the class statements' probes HIT, so an unchanged re-run
		rebuilds nothing.  With identical stores skipped (module >>
		dynamicInstVarAt:put:) it writes nothing at all.  The body re-runs over
		globals that hold everything the last run's body produced, so reusing
		its classes is coherent here, unlike the reuse-code + re-run-body hybrid
		par.10.1 rules out for a module whose state is per session."
		((moduleName = '__main__') and: [committedInstance notNil and: [committedInstance isCommitted]]) ifTrue: [
			rerun := true.
			stateMap at: moduleName asSymbol put: #'match'.
			moduleClass := committedInstance class.
			moduleInstance := committedInstance.
			moduleClass ___adoptInstance___: moduleInstance.
			self registerModule: moduleName with: moduleInstance.
			self ___restoreCanonicalMetaclasses___: moduleName.
			self ___restoreCanonicalClassStructure___: moduleName.
			self ___restoreCanonicalMiRecords___.
			self ___restoreAllCanonicalMetaclasses___.
			self ___restoreAllBodyClassAttrs___.
			self ___restoreCanonicalFunctionSlots___.
			committedInstance := nil].
		"isCommitted is what makes ''deployed'' precise: a registry entry
		this session recorded in-transaction (and never committed) is NOT
		deployed -- a non-committing session keeps today's cold-ish
		semantics throughout (and its forced re-imports keep working,
		e.g. the flag-on overlay regression's per-test fixture reloads).
		Only an instance actually IN the committed repository binds or
		guards."
		(committedInstance isNil or: [committedInstance isCommitted not]) ifFalse: [
			"Guard = entry present AND sys.modules actually missing (the
			par.10.5 detection in full): a prior load this session followed
			by a genuine deletion is a deliberate fresh-execution request.
			A DIRECT loadModuleFromPath: call while the module is still
			cached (test harnesses do this) is not a deletion -- fall
			through and re-bind the same committed instance."
			((stateMap at: moduleName asSymbol otherwise: nil) notNil
				and: [(self @env1:lookupModule: moduleName) isNil]) ifTrue: [
				(self ___isBuiltAgainWhenDeleted___: moduleName) ifTrue: [
					^ self ___buildAgain___: pathString name: moduleName file: aFile].
				"The advice has to be followable from where the caller is STANDING.
				The message used to offer importlib.reload() and nothing else, and
				the pattern that trips this guard is the one that throws away the
				argument reload needs: delete the last sys.modules entry and the
				module object is unreachable, so the reader is told to call
				something they cannot call (issue #824).  Name the two Smalltalk
				operations that ARE reachable, and say which of the two questions
				each one answers -- they are different, and picking the wrong one
				is the other half of why this guard reads as a dead end."
				ImportError @env1:___signal___: 'module ''' , moduleName ,
					''' is canonical (deployed); it was removed from sys.modules in this session. From Python: importlib.reload(m) re-executes it -- but reload takes the module OBJECT, and deleting the last sys.modules entry discards it, so keep a reference before deleting, or assign a replacement into sys.modules to substitute it. From Smalltalk: ``importlib removeModule:'''' forgets that this session loaded it, so the next import binds the deployed instance exactly as a fresh session would; ``importlib ___forgetCanonicalModule___:'''' un-deploys it, so the next import re-executes the body.'].
			stateMap at: moduleName asSymbol put: #'match'.
			committedInstance class ___adoptInstance___: committedInstance.
			self registerModule: moduleName with: committedInstance.
			"Before the session hook, which may itself call a metaclass
			method on one of this module's classes."
			self ___restoreCanonicalMetaclasses___: moduleName.
			"The MI bases/MRO record and the direct-subclass links -- the other
			two things only the class build writes (par.4.3)."
			self ___restoreCanonicalClassStructure___: moduleName.
			"And the MI records of every OTHER deployed class, whose module this
			session may never bind -- see ___restoreCanonicalMiRecords___."
			self ___restoreCanonicalMiRecords___.
			"And the metaclass record of every other deployed class, for the
			same reason -- see ___restoreAllCanonicalMetaclasses___."
			self ___restoreAllCanonicalMetaclasses___.
			self ___restoreAllBodyClassAttrs___.
			"The def-time names of the functions the body made (#2407)."
			self ___restoreCanonicalFunctionSlots___.
			"The submodules the body imported, before the package's own hook:
			in the body those imports ran before its tail did."
			self ___bindBodySubmodulesOf___: moduleName.
			"What the body did to its own functions' defaults (#1717)."
			committedInstance ___replayDefaultsAssignments___.
			"...and what it gave to atexit.register() (#3853)."
			self ___replayExitCallbacksOf___: moduleName.
			"Session tier (par.10.4): the body did not run, so this is the
			one chance to re-bind per-session resources."
			self ___runSessionInit___: committedInstance.
			self ___refreshCarriedSubmodulesOf___: committedInstance named: moduleName.
			"A body that replaced its own sys.modules entry did not run to
			replace it again (#3428)."
			^ self ___moduleAfterWarmBindOf___: moduleName instance: committedInstance]].
	"Record #stale REGARDLESS of the hash verdict: this load is about to
	RE-RUN the module body (only the warm-bind branch above skips it),
	and par.10 semantics require re-execution to be FULLY cold -- the
	emitted class-def probes must MISS so definition wiring (metaclass
	hook, decorators, global injection) re-runs against freshly
	rebuilt classes.  Reuse-code + re-run-body was the incoherent
	hybrid par.10.1 documents; a probe hit is only ever sound when the
	whole committed instance binds.  (The entry's presence, not its
	value, is what the par.10.5 delete-and-reimport guard keys on.)
	A cold load is FULLY cold: the phase-1b module-CLASS reuse (skip
	parse+codegen on a same-session hash match) is gone too -- it made
	re-execution skip the codegen step, whose observable artifacts
	(the codegen-trace debug dumps, freshly compiled module-level defs)
	re-import is entitled to.  The compile savings live in the
	warm-bind path, where NOTHING re-runs."
	rerun ifFalse: [stateMap at: moduleName asSymbol put: #'stale'].

	moduleClass isNil ifTrue: [
		"THE CODE GENERATOR'S WARNINGS, which CPython emits while compiling a
		module as compile() does here (builtins >> _compile:kw:): an
		always-true assert, ``x is 1'', a literal called where a comma was
		meant.  A cold build compiles; a warm bind, like CPython's cached
		bytecode, does not.  Inside the filename wrap, so a warning a filter
		turns into an error names the module's file."
		moduleAst := (self ___compilingFile___: pathString do: [
				(ModuleAst parseSource: srcString)
					___emitCompileWarningsIn___: srcString filename: pathString;
					yourself])
			path: pathString;
			yourself.
		moduleAst name: moduleName.
		moduleAst useTempsForBlock: false.

		"Parent linkage must happen before star-import expansion so the
		ImportFromAst nodes can find their enclosing ModuleAst (for relative
		import resolution)."
		moduleAst setParent: nil.
		"Whether a top file may be restarted in the namespace its first
		statement chooses (___mainToRestartIn___:)."
		(local and: [moduleName = '__main__']) ifTrue: [
			SessionTemps current
				at: #'GrailMainLeadsWithUseNamespace'
				put: moduleAst ___leadsWithUseNamespace___].

		"Expand `from X import *` into explicit `from X import a, b, c`.
		Done by parsing the target module's source, collecting its top-level
		names, and rewriting the star AliasAst into one AliasAst per name.
		Each name is also declared on the body so it shows up in body.variables
		below (and therefore in the generated class's inst vars)."
		self expandStarImports: moduleAst.

		"The defs of the previous build that this one leaves for names it does
		not bind (___removeStaleModuleMethods___:from:boundBy:functions:), for
		a rebuild in place to drop with their names (#2779)."
		SessionTemps current at: #'GrailStaleDefMethods' put: OrderedCollection new.
		moduleClass := [self ___compilingFile___: pathString do: [
				self ___buildModuleClass: moduleAst name: moduleName]]
			ensure: [
				staleDefs := (SessionTemps current at: #'GrailStaleDefMethods' otherwise: nil)
					ifNil: [#()] ifNotNil: [:c | c asArray].
				SessionTemps current removeKey: #'GrailStaleDefMethods' ifAbsent: []].
		hashes at: moduleName put: srcHash].

	"Phase A: no per-variable accessor methods are generated.  Module
	globals live in dynamicInstVarAt: storage and are read/written
	directly via the codegen in NameAst/AssignAst/DeleteAst."

	"Create an instance, set metadata, register, then run.
	Must use @env0:new (not basicNew) because module inherits from
	SymbolDictionary, which requires internal structure initialization."
	"A DEPLOYED module that is stale is rebuilt INTO its committed instance,
	as importlib.reload() does, rather than into a new one.  Every committed
	reference to the module -- another deployed module's import m'', an
	application object -- is to that instance, and a second instance is the
	split this avoids: new methods (the class is recompiled in place) over the
	old globals, while sys.modules answers a different object.  The body
	re-executes over the existing namespace, so a name the new source no
	longer defines survives, again as reload() leaves it."
	"Never for a session-local module: an older extent may hold a committed
	``__main__'' from before #851, and rebuilding into it would write it."
	rerun ifFalse: [
	moduleInstance := local
		ifTrue: [nil]
		ifFalse: [self ___committedInstanceToRebuild___: moduleName class: moduleClass]].
	rebuiltInPlace := moduleInstance notNil.
	rebuiltInPlace ifFalse: [moduleInstance := moduleClass new].
	"Adopt as the class's singleton BEFORE running initialize.  Module
	body code that references its own class names through
	``(modCls @env0:___instance___) @env1:Foo'' (NameAst's emit for
	module-scope free names in class-method context) would otherwise
	trigger ``instance''s lazy-create path, mint a SECOND instance,
	run initialize on it, and produce parallel copies of every class
	the module defines.  See FlaskScaffoldingTestCase >>
	testModuleSingletonReturnsSameClass for the regression fixture."
	moduleClass ___adoptInstance___: moduleInstance.
	"PEP 451: build the SPEC, then derive every machinery attribute from it.

	``__name__'', ``__package__'', ``__file__'', ``__loader__'' and ``__path__''
	used to be written here one by one, each deciding for itself -- and
	``__spec__'' was never set at all, so ``mod.__spec__'' was None on every
	module in the corpus.  They now all come out of ___initModuleAttrsFrom___:on:,
	which is CPython's _init_module_attrs, so the spec and the mirrors cannot
	disagree.

	A PACKAGE IS ONE INPUT, not a second pass: an ``__init__.py'' path makes the
	containing directory the spec's submodule_search_locations, and parent,
	__path__ and __package__ all follow from that single field.  Before, the
	package case re-wrote __package__ after the fact, which is exactly the kind
	of second write that lets a mirror drift.

	``__loader__'' stays a PySourceFileLoader and is not cosmetic: linecache
	resolves a filename that is not on disk through the CALLING module's loader
	(get_source), which is how CPython shows source for a frame whose
	co_filename does not name a readable file.  With no __loader__ that lookup
	silently answered []."
	"A re-run keeps the spec it was committed with: same file, same source."
	"These stores, like the body's, build the module, so they go to the module
	even when it is a committed one being rebuilt in place, whose later
	stores are session-local (module >> ___globalStoreIsSessionLocal___).
	This session's own values for it are dropped first: the rebuild replaces
	what they changed."
	module ___forgetSessionGlobalsOf___: moduleName.
	rerun ifFalse: [module ___withPersistentGlobalStores___: [
	moduleInstance @env0:dynamicInstVarAt: #'__spec__' put: nil.
	aFile = '<string>' ifTrue: [self ___initCommandAttrsOf___: moduleInstance] ifFalse: [
	self
		___initModuleAttrsFrom___: (self
			___specFor___: moduleName
			origin: aFile
			loader: (PySourceFileLoader name: moduleName path: aFile)
			locations: ((pathString endsWith: '__init__.py')
				ifTrue: [{ aFile copyFrom: 1 to: aFile size - '/__init__.py' size }]
				ifFalse: [nil]))
		on: moduleInstance].
	"Register BEFORE execution so circular imports resolve.  The parent
	package gets the module only once the body has run, as in CPython
	(#3507): ___moduleAfterBodyOf___:built:deployed: binds it."
	self registerModule: moduleName with: moduleInstance bindOnParent: false]].
	"An app's ``__main__'' is recorded as the app's globals BEFORE its body
	runs, not after it like every other module.  A program commits from its
	own body -- there is nowhere else for a Python program to commit -- so
	recorded afterwards it would be left out of every commit the program
	makes, and each run would start with fresh globals.  A body that fails
	takes the entry back, as below for a module's sys.modules entry; what
	it already committed stays, as any committed write does."
	earlyEntry := local not and: [rerun not and: [moduleName = '__main__']].
	earlyEntry ifTrue: [
		previousEntry := self ___canonicalModules___ at: moduleName otherwise: nil.
		self ___canonicalModules___ at: moduleName put: moduleInstance.
		previousRecord := (self ___grailNamespace___ at: #'GrailCanonicalInstancesByClass' otherwise: nil)
			ifNotNil: [:reg | reg at: moduleInstance class otherwise: nil].
		self ___recordModuleInstance___: moduleInstance named: moduleName].
	"Execute the module body.  Registration happens BEFORE the body runs (so
	circular imports see a module object), which means a body that raises
	would otherwise leave a half-built module stuck in sys.modules — its
	top-level globals (e.g. re's ``RegexFlag'') never got assigned.  A later
	``import'' would then no-op and hand back that corrupt instance.  Unload
	it (whole subtree + session caches) on failure so the next import
	rebuilds cleanly from source, then re-signal."
	self ___resetMintedThisLoad___: moduleName.
	"___recursionGuard___ turns a runaway recursion in the module body into a
	catchable Python RecursionError instead of an AlmostOutOfStack notification
	that no ``except'' can contain.  It is INSIDE the unload handler so a module
	that overflows is still removed from sys.modules like any other failure."
	"The module name is pushed for the duration of the BODY so that code
	running at module level can be told which module it belongs to.  Grail's
	frame chain does not represent a module body as a Python frame -- a
	module-level sys._getframe(0) answers ``call stack is not deep enough'' --
	so ___callerModuleName___ has nothing to match there and falls back to
	this.  A STACK, not a variable, because a module body imports other
	modules and the innermost one is the answer.  ensure:, so a body that
	raises still pops."
	"A BODY UNWOUND WITHOUT AN EXCEPTION is unloaded too.  The handler below
	sees an exception that passes through it, and lets a Notification go on
	so that the body can resume; a handler further out that RETURNS from
	that notification instead, or a terminated process, unwinds the body
	past this method without ever reaching it.  The module then stayed in
	sys.modules with none of the globals its body had not reached, and the
	next import answered it: encodings.utf_16_le without even ``codecs'',
	which made pyexpat's next UTF-16 decode a NameError in a later test.
	CPython removes a module whose load did not finish
	(Lib/importlib/_bootstrap.py:938-944, in _load_unlocked)."
	unloaded := false.
	unload := [
		unloaded := true.
		self ___setInitializing___: importing to: false.
		self ___discardBodyRecordsOf___: moduleName.
		self removeModule: moduleName.
		earlyEntry ifTrue: [
			previousEntry isNil
				ifTrue: [self ___canonicalModules___ removeKey: moduleName ifAbsent: []]
				ifFalse: [self ___canonicalModules___ at: moduleName put: previousEntry].
			(self ___grailNamespace___ at: #'GrailCanonicalInstancesByClass' otherwise: nil) ifNotNil: [:reg |
				previousRecord isNil
					ifTrue: [reg removeKey: moduleInstance class ifAbsent: []]
					ifFalse: [reg at: moduleInstance class put: previousRecord]]].
		"A failed rebuild leaves the committed instance half re-executed
		(in this transaction only).  Put the old hash back so the next
		import sees the module as stale and retries, instead of finding a
		matching hash and binding the half-built instance."
		(rebuiltInPlace and: [rerun not]) ifTrue: [
			previousHash isNil
				ifTrue: [hashes removeKey: moduleName ifAbsent: []]
				ifFalse: [hashes at: moduleName put: previousHash]]].
	"A deployed module rebuilt in place runs without the globals only the
	previous build bound, as a fresh build does (#3097): they are taken out
	before the body, so a body that reads its own namespace before binding a
	name finds nothing the previous build left.  Taken out only after it, they
	were in sight while it ran, and socket.py's
	``IntEnum._convert_('AddressFamily', __name__, ...)'', which collects every
	AF_ name in the module's globals, found the AF_UNIX that _socket no longer
	defines, made it a member and stored it back -- a store of the body's own,
	so the drop kept it, and socket.socketpair() then asked for family 1.
	It is the same drop, with nothing rebound yet: what that keeps stays in
	sight (a store from outside, a package's submodule, the import system's
	dunders, a name the new source binds by a statement), and the drop after
	the body takes out only what the body itself left.  Done before the body's
	bookkeeping begins, which only the protected run below undoes."
	withheld := (rebuiltInPlace and: [rerun not and: [moduleName ~= '__main__']])
		ifTrue: [self ___dropGlobalsNotRebound___: moduleInstance name: moduleName ast: moduleAst
			path: pathString rebound: #() staleDefs: staleDefs]
		ifFalse: [#()].
	"Not a __main__, which CPython runs without an import; a re-run is always
	one, and must write nothing."
	importing := (moduleName ~= '__main__' and: [rerun not])
		ifTrue: [moduleInstance dynamicInstVarAt: #'__spec__']
		ifFalse: [nil].
	self ___setInitializing___: importing to: true.
	self ___pushInitializingModule___: moduleName.
	self ___claimModuleInit___: moduleName.
	self ___beginDepCollection___: moduleName.
	"A deployed module rebuilt in place notes what its body binds, so the
	globals only the previous build bound can be dropped after it (#2779).  Not
	an app's ``__main__'': its committed instance is the app's persistent
	globals, which the body re-runs over on purpose (docs/App_Namespaces_Design.md
	par.5.2)."
	rebound := (rebuiltInPlace and: [rerun not and: [moduleName ~= '__main__']])
		ifTrue: [self ___trackRebuildStoresOf___: moduleInstance]
		ifFalse: [nil].
	[[[BaseException @env1:___recursionGuard___: [moduleInstance @env1:initialize].
		"What the body stamped on the functions it made, while this session
		still holds it (#2407).  Inside the handler: a body whose record
		cannot be made is a failed load, not a deployment missing its names."
		self ___recordFunctionSlotsOf___: moduleInstance name: moduleName.
		"...and the handle each of its functions answers, so a later session's
		``m.f'' is the one another module's build captured (#3033)."
		self ___recordFunctionHandlesOf___: moduleInstance name: moduleName]
		on: AbstractException do: [:ex |
			"A NOTIFICATION IS NOT A FAILURE.  AlmostOutOfMemory (6013) arrives
			asynchronously whenever temporary object memory runs low, and it is
			resumable: its default action returns and the body carries on.  This
			handler used to take it for a failed body -- unload the module, then
			``ex outer'', whose resumption fell off the end of this block, so the
			on:do: RETURNED and the body was abandoned in silence.  The import
			reported success, the module was gone, and whatever imported it
			stopped at that line with no exception: ``with cm: import
			django.contrib.admin'' ended the whole program (test___all__, which
			imports every stdlib module in one session).  pass keeps it a
			notification -- any real handler above still sees it -- and the body
			resumes where it was.  BaseException is not a Notification, so every
			Python raise still takes the unload path below."
			(ex isKindOf: Notification) ifTrue: [ex pass].
			unload value.
			ex outer]]
				ifCurtailed: [unloaded ifFalse: [unload value]]]
		ensure: [
			rebound ifNotNil: [:s | self ___untrackRebuildStoresOf___: moduleInstance].
			imported := self ___endDepCollection___: moduleName.
			self ___finishBuiltClasses___: moduleName.
			self ___popInitializingModule___.
			self ___setInitializing___: importing to: false.
			self ___releaseModuleInit___: moduleName.
			"Registrations for this module's class methods that no class-build
			statement consumed -- a module whose class bodies were compiled but
			whose body did not run in this session (a deployed module bound
			from the repository) -- are dead once the load ends; drop them, or
			they hold the module's AST for the session (see ___irDefTable___)."
			self ___irPurgeDefTableForModule___: moduleName].
	"Persistent-state bind/capture for modules declaring ``__persistent__''
	(docs/Persistent_Modules_and_Classes.md par.6) -- a no-op for the rest."
	"A rebuild in place holds what a fresh build would: the globals only the
	previous build bound go (#2779).  Before the vanished-class check, so a
	leftover global no longer holds an instance of a class the source dropped."
	"What it dropped and stored is noted until the check passes: a refused
	rebuild's install releases what only those globals hold
	(___grailNoteRebuildOf___:instance:dropped:bound:)."
	"What it dropped is what was withheld before the body and not bound again,
	with whatever the drop after it takes out."
	rebound ifNotNil: [:s |
		self ___grailNoteRebuildOf___: moduleName instance: moduleInstance
			dropped: (withheld reject: [:n | s includes: n]) ,
				(self ___dropGlobalsNotRebound___: moduleInstance name: moduleName ast: moduleAst
					path: pathString rebound: s staleDefs: staleDefs)
			bound: s].
	"A class the PREVIOUS deployment defined and this body does not is refused --
	after the body, because only a completed run knows what it defined."
	self ___grailRefuseVanishedClasses___: moduleName.
	rebound ifNotNil: [:s |
		(SessionTemps current at: #'GrailRefusedRebuilds' otherwise: nil)
			ifNotNil: [:notes | notes removeKey: moduleName asString ifAbsent: []]].
	self ___dropUnbuiltClasses___: moduleName.
	self ___syncPersistentState___: moduleInstance.
	"Session tier (par.10.4): runs on the cold path too, so a module author
	gets ONE uniform per-session hook regardless of how the session
	acquired the module (cold build here, warm bind above)."
	self ___runSessionInit___: moduleInstance.
	"A session-local module is recorded in no canonical registry -- neither as
	a dependency record here nor as the deployed instance below.  What it
	answers is what its body left in sys.modules, as below (#3428):
	import_fresh_module's import is one of these."
	local ifTrue: [^ self ___moduleAfterBodyOf___: moduleName built: moduleInstance deployed: false].
	"A re-run of unchanged source has the record it was committed with."
	rerun ifTrue: [^ moduleInstance].
	self ___recordDepsOf___: moduleName srcHash: srcHash names: imported changed: buildChanged.
	"...the globals this build bound, for the next rebuild (#2779)..."
	self ___recordBodyNamesOf___: moduleName instance: moduleInstance ast: moduleAst rebound: rebound.
	"...and Rowan's record of the source it was built from (___recordSourceOf___:ast:path:hash:)."
	self ___recordSourceOf___: moduleName ast: moduleAst path: pathString hash: srcHash.
	"Phase-5 (doc par.10): record this cold import's instance in the
	canonical-module registry, IN-TRANSACTION (import never commits).  It
	persists -- with its whole globals graph, via reachability -- when the
	developer/deploy next commits; a later session's matching import then
	warm-BINDS it instead of re-running the body.  Recorded only after the
	body ran to completion (a raise above unloaded the module and
	re-signalled), so the registry never holds a half-built instance."
	self ___canonicalModules___ at: moduleName put: moduleInstance.
	"...and under its class, for the committed code that reaches it with no
	registry entry in sight (___adoptRecordedInstanceOf___:)."
	self ___recordModuleInstance___: moduleInstance named: moduleName.
	"A committed package rebuilt in place still carries the submodules bound on
	it before; its body re-imported only the ones it imports itself."
	rebuiltInPlace ifTrue: [
		self ___refreshCarriedSubmodulesOf___: moduleInstance named: moduleName].
	"What the body left in sys.modules under the name, which is not this
	module when the body replaced its own entry (#3428)."
	^ self ___moduleAfterBodyOf___: moduleName built: moduleInstance deployed: true

]

{ #category : 'Grail-Configuration' }
importlib class >> ___looksLikeGrailDir___: aPath [
	"Could aPath serve as grailDir -- does it hold the bundled stdlib that
	___moduleNameToPath___: searches?  Used both to choose between
	candidates and to tell a MISCONFIGURED session from a genuinely missing
	module.

	existsOnServer: answers nil (not false) when the probe itself errors, so
	compare == true and let nil route to false -- the same guard
	___moduleNameToPath___: applies to its own probes."

	| probe |
	aPath isNil ifTrue: [^ false].
	probe := GsFile existsOnServer: aPath , '/src/python/stdlib'.
	^ probe == true

]

{ #category : 'Grail-For Tests' }
importlib class >> ___lookupModule___: aName [
	^ self @env1:lookupModule: aName

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___mainToRestartIn___: appName [
	"The session-local ``__main__'' that choosing app appName should restart
	in it (___runTopFile___:), or nil when the call is not the running top
	file's -- code evaluated in a shell, or a top file loaded some other way --
	and the switch applies to later imports only, as it always has.

	The top file's body has to be the code calling: the innermost module body
	running is ``__main__''.  And the call has to be its first statement after a
	docstring and imports (ModuleAst >> ___leadsWithUseNamespace___), since
	the restart runs everything before it again.  Anywhere else in the top
	file it is refused rather than leaving the globals in the session while
	the program's imports go to the namespace: a program that asked for
	persistent globals and silently got per-run ones is the wrong answer."

	| temps stack main |
	temps := SessionTemps current.
	(temps at: #'GrailTopFileRun' otherwise: nil) isNil ifTrue: [^ nil].
	stack := self ___initializingModuleStack___.
	(stack notEmpty and: [stack last = '__main__']) ifFalse: [^ nil].
	main := (self @env1:modules) at: #'__main__' otherwise: nil.
	main isNil ifTrue: [^ nil].
	(temps at: #'GrailMainLeadsWithUseNamespace' otherwise: false) ifTrue: [^ main].
	^ RuntimeError @env1:___signal___: 'use_namespace(''' , appName ,
		''') must be the top file''s first statement, after its docstring and imports, for its globals to be the namespace''s; or choose the namespace with ./grail --namespace ' ,
		appName , ' or GEMDB_NAMESPACE'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___markBodyClassAttrsReplayed___: aModuleName [
	"This session is running aModuleName's body itself, so its stores reach the
	overlay first hand; a later replay must not add the committed record's
	(possibly older) values on top."

	| st done |
	st := SessionTemps current.
	done := st at: #'GrailBodyClassAttrsReplayed' otherwise: nil.
	done isNil ifTrue: [
		done := Set new.
		st at: #'GrailBodyClassAttrsReplayed' put: done].
	done add: aModuleName asString

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___mergeCommittedFunctionSlots___ [
	"Bring every committed function-slot record this session has not merged yet
	(___recordFunctionSlotsOf___:name:) into ExecBlockAttrs' tables, and answer
	whether there was one.  ExecBlockAttrs class >> ___mergeCommittedSlots___
	calls this on the first read that misses after a bind.

	EVERY module's record, not only the bound one's, for
	___restoreAllCanonicalMetaclasses___'s reason: a deployed module's
	functions are reachable through other modules' committed globals without
	that module ever being bound.  A record is merged once per session -- by
	identity, so one another session has since replaced is merged again -- and
	only into entries this session does not have, so a def this session ran
	keeps its own stamps.

	Writes only SessionTemps, and PEEKS the registries: a read leaves nothing
	to commit."

	| temps merged seeded any merge |
	temps := SessionTemps current.
	merged := temps at: #'GrailFunctionSlotsMerged' otherwise: nil.
	merged isNil ifTrue: [
		merged := IdentitySet new.
		temps at: #'GrailFunctionSlotsMerged' put: merged].
	seeded := temps at: #'GrailFunctionSlotsSeeded' otherwise: nil.
	seeded isNil ifTrue: [
		seeded := IdentitySet new.
		temps at: #'GrailFunctionSlotsSeeded' put: seeded].
	any := false.
	merge := [:ns |
		(ns at: #'GrailCanonicalFunctionSlots' otherwise: nil) ifNotNil: [:reg |
			reg keysAndValuesDo: [:modName :rec |
				((rec isKindOf: Array) and: [(merged includes: rec) not]) ifTrue: [
					merged add: rec.
					ExecBlockAttrs ___seedRecord___: rec seeded: seeded.
					any := true]]]].
	self ___grailSessionNamespacesDo___: merge.
	"And the namespaces of modules this session ADOPTED from outside the ones
	it reads -- an app's module reached from a session outside the app
	(___adoptRecordedInstanceOf___:): their functions are this session's too."
	(temps at: #'GrailAdoptedNamespaces' otherwise: nil) ifNotNil: [:adopted |
		adopted do: merge].
	^ any

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mergedArityForwarderSource___: aStem arity: nArgs [
	"FunctionDefAst >> generateInstanceFixedArityForwarderSource:'s forwarder,
	for a def the merge has only the compiled name of."

	| stream |
	stream := AppendStream on: Unicode7 new.
	nArgs = 0
		ifTrue: [stream nextPutAll: aStem]
		ifFalse: [
			stream nextPutAll: aStem; nextPutAll: ': ___fa1'.
			2 to: nArgs do: [:i |
				stream nextPutAll: ' _: ___fa'; nextPutAll: i printString]].
	stream lf; nextPutAll: '<grailCallForwarder>'; lf.
	stream nextPutAll: '^ self _'; nextPutAll: aStem; nextPutAll: ': {'.
	1 to: nArgs do: [:i |
		i > 1 ifTrue: [stream nextPutAll: '. '].
		stream nextPutAll: '___fa'; nextPutAll: i printString].
	stream nextPutAll: '} kw: nil'.
	^ stream contents

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mergeKeyErrorStr___: aClass [
	"Give aClass KeyError's __str__, the repr of a lone argument, when KeyError
	is one of its bases but not on its superclass chain and no class the MRO puts
	first has a __str__.

	The merge copies only from classes made from Python source.  Every other
	built-in exception that CPython gives a __str__ has fields too, and is the
	superclass for that (___exceptionLayoutBase___:); KeyError has none, so
	``class M(AttributeError, KeyError)'' is built on AttributeError (#3846)."

	((aClass inheritsFrom: BaseException) and: [(aClass inheritsFrom: KeyError) not])
		ifFalse: [^ self].
	(self ___visibleMroOf___: aClass) do: [:each |
		each == KeyError ifTrue: [
			^ self ___copyMethod___: #'__str__' from: KeyError to: aClass
				category: 'Grail-MI-Inherited'].
		"ImportError has a __str__ in CPython and needs none here."
		each == ImportError ifTrue: [^ self].
		(each == Object or: [(each isKindOf: Behavior) not]) ifFalse: [
			(each includesSelector: #'__str__' environmentId: 1) ifTrue: [^ self]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mergeSecondaryBases___: aClass bases: secondaryBases [
	"The raw-bases form, for callers that have not resolved them -- type() and
	the enum functional API.  Resolves here and hands both lists on.  A class
	STATEMENT resolves once itself and calls the resolved: variant directly, so
	its __mro_entries__ hooks run once rather than once per consumer."

	^ self ___mergeSecondaryBases___: aClass bases: secondaryBases
		resolved: (self ___resolveMroEntries___: secondaryBases)

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mergeSecondaryBases___: aClass bases: secondaryBases resolved: resolvedBases [
	"Multiple-inheritance method resolution.  ``aClass`` already
	inherits its PRIMARY base (the storage base selected by
	___selectStorageBase___, else ``bases first'') through Smalltalk
	single inheritance; this brings in the env-1 instance methods of
	the OTHER bases (and their Python ancestors) that the primary chain
	doesn't already provide.  The base that became the superclass dedups
	out (its methods are inherited, so ___primaryChainProvides___ sees
	them).

	Precedence honors left-to-right base order and Python override
	semantics: a selector defined by ``aClass`` itself or anywhere in
	its primary Python chain (down to, but excluding, the universal
	roots PythonInstance / Object) is NOT overridden; a selector from
	a secondary base DOES override the universal-root default (so a
	mixin/base ``__repr__`` beats ``object.__repr__``).  Because
	copied methods land on ``aClass`` first, an earlier secondary base
	wins over a later one.

	Methods are recompiled from source onto ``aClass``.  Grail stores
	instance attributes dynamically (no fixed slots), so a method
	written for the base runs correctly on ``aClass``.  Limitations:
	the walk stops at the first non-Python (built-in) ancestor, so a
	secondary base whose storage IS a built-in (e.g. a MultiDict over
	``dict``) is not fully reproduced; and ``super`` in a copied method
	resolves against ``aClass``'s primary superclass (cooperative
	mixins that chain via ``super`` may misbehave)."


	"C3 method precedence for the deepest-chain storage case.  When the
	storage base was chosen by DEPTH (not built-in storage), a leftmost
	mixin — declared before it — must OVERRIDE the methods the deep
	primary chain provides, not merely fill gaps: Python's C3 MRO puts
	that mixin first.  The motivating regression:
	``ThreadedWSGIServer(ThreadingMixIn, BaseWSGIServer)'' resolved
	``process_request'' to BaseServer's inline version instead of
	ThreadingMixIn's spawn-a-worker version, silently running requests
	on the main thread.

	Not needed for a built-in collection's storage (``storageBase
	inheritsFrom: Collection'' — e.g. ``class T(Mixin, list)''): there the
	gap-fill test itself reads the MRO, so a base written before the built-in
	hides its methods (___primaryChainProvides___:forClass:mergingFrom:).
	A method defined directly on aClass always wins; an earlier secondary
	base still beats a later one (copies land on aClass's own dict)."
	| storageBase storageIdx overrideEligible bases classSideNames valueNames |
	classSideNames := IdentitySet new.
	valueNames := IdentitySet new.
	"Phase 0 of real multiple inheritance: record the TRUE bases and the
	exact C3 linearization before any method merging.  __mro__ /
	__bases__ / isinstance / issubclass / super() all consult this
	registry; the copy-down merge below remains the dispatch mechanism
	for now (its approximate precedence is unchanged this phase)."
	self ___registerBases___: aClass bases: secondaryBases resolved: resolvedBases.
	"PEP 560 substitution, on the SAME rule ___selectStorageBase___: applies
	one line below -- both must see the same base list or the storage base
	will not be found in it.  ___registerBases___: is deliberately given the
	RAW list: it is what records __orig_bases__, which only exists to say what
	was written in the class header.

	Everything after this point walks CLASSES, and every walk is guarded by
	``isKindOf: Behavior'', so before this an unresolved base was not merged
	from -- it was silently skipped.  ``class C(Generic[K, V],
	MutableMapping[K, V])'' therefore built a class with none of the mapping
	mixins and raised nothing; the first sign was AttributeError on ``get''."
	bases := resolvedBases.
	storageBase := self ___selectStorageBase___: bases.
	storageIdx := bases indexOf: storageBase.
	"A C type is no Behavior: aClass's superclass is what stands for it."
	(storageBase isKindOf: ShimForeignObject) ifTrue: [storageBase := ShimForeignSubclass].
	overrideEligible := (storageBase isKindOf: Behavior)
		and: [(storageBase inheritsFrom: Collection) not].
	bases doWithIndex: [:base :baseIdx |
		| walker overrideMode |
		overrideMode := overrideEligible
			and: [storageIdx > 0 and: [baseIdx < storageIdx]].
		walker := base.
		"Walk only as far as the classes GENERATED FROM PYTHON SOURCE, which is
		what ___pyDefinedClass___ marks and what the limitation note above calls
		``stops at the first non-Python (built-in) ancestor''.

		The test used to be ``does its metaclass answer ___dynInstVars___?'', which is
		a per-class attribute HOLDER and only incidentally a proxy for generated:
		ClassDefAst happens to emit both on every class it builds.  A Smalltalk-
		written class acquiring a holder therefore silently joined the walk --
		which is what happened when Enum was given one so that it could carry
		``name'' and ``value'' as descriptors.  The walk then entered Enum for
		every ``class E(int, Enum)'' and evaluated its class-side attrs, one of
		which (_all_bits_) raises AttributeError on a non-flag enum by design:
		test_enum stopped importing at all.

		Measured before changing: of everything in the Python dictionary exactly
		one Smalltalk-written class carries a holder accessor, functools_cmpkey,
		and no Smalltalk-written class carries ___pyDefinedClass___.  So this
		swap changes the walk for that one class and for nothing else.

		``isKindOf: Behavior'' is not tidying.  A base need not be a class --
		``class C(list[int])'' passes a PyGenericAlias -- and the old test asked
		its METACLASS, which is a Behavior whatever the base is.  Asking the base
		directly has no such protection: without the guard, 28 SUnit tests died
		on ``a PyGenericAlias does not understand
		#whichClassIncludesSelector:environmentId:''."
		[(walker ~~ nil)
			and: [(walker ~~ PythonInstance)
			and: [(walker ~~ Object)
			and: [(walker isKindOf: Behavior)
			and: [(walker whichClassIncludesSelector: #'___pyDefinedClass___' environmentId: 1) ~~ nil]]]]]
			whileTrue: [
			| md mdc kernelSlots ownMd copied |
			ownMd := aClass methodDictForEnv: 1.
			md := walker methodDictForEnv: 1.
			copied := IdentitySet new.
			md ~~ nil ifTrue: [
				md keys do: [:sel |
					| shouldCopy |
					"Override mode guards only against aClass's OWN methods
					(class-body definitions + copies from an earlier
					leftmost base); gap-fill guards against the whole
					primary chain."
					shouldCopy := overrideMode
						ifTrue: [(ownMd isNil or: [(ownMd includesKey: sel) not])
							and: [(self ___mroDefinerOf___: sel forClass: aClass precedes: walker) not]]
						ifFalse: [(self ___primaryChainProvides___: sel forClass: aClass mergingFrom: walker) not].
					"Nor one an earlier class of the MRO hides: what it has of the name
					may be a def on the class side, or of another argument count, or a
					value, where the tests above do not look."
					(shouldCopy and: [self ___mroBinds___: sel
						forClass: aClass precedes: walker])
							ifTrue: [shouldCopy := false].
					"Never copy a base's SLOT machinery: its ___pySlotIndexFor___:
					table holds the BASE's instVar indices, and its inferred-slot
					accessors (``Grail-Inferred Slots'') read the base's
					``___slot_x___'' instVars, which aClass -- inheriting storage
					from the primary base only -- does not have.  A copied method
					body that sends ``self ___pyattr_x___'' is answered by
					PythonInstance's doesNotUnderstand hook through the attribute
					protocol instead.

					Nor its ___pySlotsStrict___ marker.  Strictness is a verdict
					ClassDefAst already reached for aClass itself -- true when
					it declares strict __slots__, false when it declares none
					over a strict primary chain -- and it reached it from the
					PRIMARY chain alone, before this merge runs.  So a class
					declaring no __slots__ whose strict base is SECONDARY found
					nothing to override, and the copy then made it strict:
					``class ExitStack(_BaseExitStack, AbstractContextManager)''
					with a ``__slots__ = ()'' ABC could not keep the
					_exit_callbacks its own __init__ assigned.  CPython gives a
					class without __slots__ a __dict__ whatever its bases say."
					"Nor a CLASS-SIDE FORWARDER (Behavior >>
					___grailInstallClassSideForwarders___): it is the instance-side
					way in to the base's @classmethod, which the class-side pass
					below copies itself.  Copied, it became an ordinary method of
					aClass -- a Grail-MI-Inherited one, which reads as a def -- and
					``S.__subclasshook__'' for ``class S(list, Mapping)'' answered
					that instance method unbound, so ABCMeta's
					``cls.__subclasshook__(C)'' raised ``type object 'S' has no
					method''.  aClass gets a forwarder of its OWN instead, filed as
					one, where instances need it (___grailMergeForwarder___:)."
					"Nor a self-send dispatcher's SHADOW on its own: see
					___copyShadowsOf___:from:to:."
					(shouldCopy and: [sel == #'___pySlotIndexFor___:'
						or: [sel == #'___pySlotsStrict___'
						or: [(self ___isDispatcherShadow___: sel)
						or: [| srcCat |
							srcCat := [walker categoryOfSelector: sel environmentId: 1]
								on: Error do: [:e | nil].
							srcCat = #'Grail-Class Side Forwarders'
								ifTrue: [aClass @env1:___grailMergeForwarder___: sel].
							srcCat = #'Grail-Inferred Slots'
								or: [srcCat = #'Grail-Class Side Forwarders']]]]]) ifTrue: [shouldCopy := false].
					shouldCopy ifTrue: [
						copied add: sel.
						self ___copyMethod___: sel from: walker to: aClass
							category: 'Grail-MI-Inherited'.
						"A class-body DECORATOR rebinds the name it decorates:
						the compiled method stays put and the DECORATED object
						lands in the base's ___dynInstVars___ holder, which is what
						``Cls.name'' actually reads.  Copying the method alone
						therefore hands the subclass the RAW, undecorated
						function -- ``@classproperty def MAX'' answered an
						UnboundMethod instead of running the descriptor, but
						only when the mixin was a SECONDARY base
						(``class Color(StrMixin, MaxMixin, Enum)''); as the
						primary base it inherits the holder through the chain
						and always worked (test_enum test_multiple_mixin).

						Tied to the method copy rather than done as its own
						sweep of the holder: this is exactly the rebinding that
						belongs to a def, so it inherits shouldCopy's
						precedence, and setattr-style class attributes -- and
						an enum base's member state -- are left alone."
						self ___copyDecoratorRebinding___: sel
							from: walker
							to: aClass
					]
				].
				self ___copyShadowsOf___: copied in: md from: walker to: aClass.
				self ___installMergedArityForwarders___: copied on: aClass from: walker
			].
			"Class-side merge: a secondary base's class attributes live in
			class-side accessor pairs plus per-metaclass instVar VALUES
			(classInstVars are per-class storage).  aClass's metaclass
			has no classInstVar slots for the base's attrs, so accessor
			sources can't be recompiled here — copy the VALUES into
			aClass's per-class ___dynInstVars___ holder (where
			___pyAttrStore___ also lands and ___pyAttrLoad___ probes),
			so ``IntegerFieldExact(IntegerFieldOverflow, Exact)'' sees
			Exact's ``lookup_name = 'exact'''.  Real class-side METHODS
			(@classmethod / @staticmethod, keyword selectors) are copied
			as source like the instance pass."
			kernelSlots := Object class allInstVarNames asIdentitySet.
			mdc := walker class methodDictForEnv: 1.
			mdc ~~ nil ifTrue: [ | copiedHere |
				copiedHere := OrderedCollection new.
				mdc keys do: [:sel |
					| cat |
					cat := [walker class categoryOfSelector: sel environmentId: 1]
						on: Error do: [:e | nil].
					((self ___metaChainProvides___: sel forClass: aClass mergingFrom: walker) not
						and: [(kernelSlots includes: sel) not
						and: [cat ~~ #'Grail-Class Attrs'
						"A base's ___pySlotLayout___ numbers ITS indexed slots; copying
						it would hand aClass positions from another hierarchy
						(docs/Instance_Attribute_Indexed_Slots.md).  Same reason the
						instance pass never copies ___pySlotIndexFor___:."
						"Nor its list of data descriptors, which aClass makes from
						every class of its MRO (Object class >>
						___grailMarkDataDescriptors___) -- by name, since one
						compiled for the session has no category."
						and: [sel ~~ #'___grailDataDescriptorNamed___:'
						and: [cat ~~ #'Grail-Slot Layout'
						"Nor a dispatcher's shadow on its own, as the instance pass;
						nor one an earlier class of the MRO hides."
						and: [(self ___isDispatcherShadow___: sel) not
						and: [(self ___mroBinds___: sel
							forClass: aClass precedes: walker) not]]]]]]) ifTrue: [
						classSideNames add: sel.
						copiedHere add: sel.
						"Through the copier, as the instance pass: a class-side
						IR-built @classmethod (cut 61) carries its PYTHON as
						sourceCodeAt:, which recompiled here as ``method compile
						failed'' (six SubclassAttrShadow errors, Django, a mixin) --
						the copier regenerates it from its IR builder (P2.2)."
						self ___copyMethod___: sel from: walker class to: aClass class
							category: 'Grail-MI-Inherited'
					].
					"Value pass for class attributes (unary getter in the
					Grail-Class Attrs category): copy into aClass's
					___dynInstVars___ holder when nothing shadows it -- or when
					the MRO puts this base AHEAD of the deep primary chain that
					also binds it (override mode).  aClass's holder is the first
					one the generated getter walks, so the copy is what
					``Both.policy'' answers for ``class Both(Mixin, Base)'' where
					Base is the storage base: Mixin's, as C3 has it.  It answered
					Base's, which is how every test_email test built on
					``class TestGenerator(TestGeneratorBase, TestEmailBase)'' ran
					under compat32 instead of the mixin's policy.default.  Not for
					an ancestor the storage base shares: C3 puts that after the
					storage base, whose own binding then wins.  It is copied, too,
					when the binding aClass would read comes from a class the MRO
					puts after this base: then this base's value is the one C3
					reads (#1769, ___classAttrBinding___:ofClass:comesAfter:)."
					(cat == #'Grail-Class Attrs'
						and: [(sel asString includes: $:) not
						and: [(kernelSlots includes: sel) not
						and: [sel ~~ #'__module__'
						and: [sel ~~ #'___dynInstVars___'
						and: [(self ___foreignBaseProvides___: sel forClass: aClass mergingFrom: walker) not
						and: [(aClass class whichClassIncludesSelector: sel environmentId: 1) isNil
							or: [(self ___classAttrBinding___: sel ofClass: aClass comesAfter: walker)
							or: [overrideMode
								and: [walker ~~ storageBase
								and: [(storageBase inheritsFrom: walker) not]]]]]]]]]]) ifTrue: [
						| v holder |
						"The value a read of the name finds in aClass's MRO, whichever
						class has it: not the one walker's accessor answers.  That
						reads walker's own, where a class between base and walker may
						have been given another since (pyyaml's Resolver fills the
						``yaml_implicit_resolvers'' its base declares, and SafeLoader
						was built with the base's empty one).

						nil when the first class that has the name has it as a def, or
						is a built-in with a method of it: ``class R(P, Q)'' with its
						own ``def m'' answered Q's ``m = 'x''', and ``class D(dict,
						Q)'' Q's ``items = 5''."
						v := self @env1:___mroStoredAttr___: sel of: aClass from: aClass.
						v isNil ifFalse: [
							holder := [aClass perform: #___dynInstVars___ env: 1] on: Error do: [:e | nil].
							holder isNil ifTrue: [
								holder := GrailClassAttrHolder new.
								[aClass perform: #___dynInstVars___: env: 1 withArguments: { holder }]
									on: Error do: [:e | nil]
							].
							(holder dynamicInstVarAt: sel) isNil ifTrue: [
								holder dynamicInstVarAt: sel put: v.
								"A COPY, not the class's own: __dict__ must not list it
								(GrailClassAttrHolder >> ___noteInherited___:)."
								[holder ___noteInherited___: sel] on: Error do: [:e | nil]
							]
						]
					].
					"``__iter__ = None'' from a base the MRO puts AHEAD of
					the primary chain must beat a METHOD that chain supplies --
					typing's _CallableGenericAlias(_NotIterable, _GenericAlias)
					is rooted at _GenericAlias, whose ``def __iter__'' a for loop
					reached by an ordinary send (iter() already consults the
					attribute).  Outside the value pass, which skips __iter__:
					``Object class'' defines one class-side, so the name always
					reads as shadowed there.  A refusal compiled on aClass is
					nearer than the chain; the pragma keeps it out of the class
					dict and of collections.abc.Iterable, as int's is."
					(overrideMode and: [sel == #'__iter__'
						and: [cat == #'Grail-Class Attrs'
						and: [(self @env1:___mroStoredAttr___: sel
							of: aClass from: aClass) == None]]])
						ifTrue: [
							aClass @env1:___compileMethod: '__iter__
	<grailProtocolRefusal>
	^ TypeError ___signal___: '''''''' @env0:, self ___pyTypeNameForError___
		@env0:, '''''' object is not iterable'''
								category: 'Grail-Protocol Refusal']
				].
				self ___copyShadowsOf___: copiedHere in: mdc
					from: walker class to: aClass class
			].
			valueNames addAll: (self ___valuesOf___: walker hidingMethodsOf: aClass).
			walker := walker superClass
		]
	].
	"ENUM SECONDARY BASE: the hand-written Enum metaclass carries the
	whole member-building/lookup protocol but declares no ___dynInstVars___,
	so the general class-side walk above skips it entirely -- an MI
	enum (``class E(date, ReprEnum)``) built NO members and had no
	_member_type_ (751 test_enum errors).  Recompile the fixed
	delegator set from Enum class, preserving each method's own
	category (_member_type_ must stay in Grail-Class Attrs for the
	class-attr read gate).  Emitted-merge order guarantees this runs
	BEFORE the ___pyClassDefined___: hook fires, so the copied hook
	builds the members."
	(bases anySatisfy: [:b |
		(b isKindOf: Behavior) and: [(b == Enum) or: [b inheritsFrom: Enum]]]) ifTrue: [
		| pyObjectClass |
		pyObjectClass := [(System myUserProfile symbolList objectNamed: #object) class]
			on: Error do: [:e | nil].
		#( #'___pyClassDefined___:' #'_member_type_' #'__contains__:'
		   #'__getitem__:' #'__iter__' #'__len__' #'__new__:' ) do: [:sel |
			| provider |
			provider := aClass class whichClassIncludesSelector: sel environmentId: 1.
			"The enum METACLASS protocol always wins over whatever the
			data base's chain provides: a universal-root no-op (object's
			___pyClassDefined___: blocked member building for
			class E(int, Flag)) or a kernel raiser (str's class-side
			__getitem__: 'type str is not subscriptable' blocked member
			accessors for str-mixin enums).  Skip the copy only when the
			provider IS enum machinery already."
			((provider == Enum class)
				or: [(provider == IntEnum class)
				or: [(provider == Flag class)
				or: [provider == aClass class]]]) ifFalse: [
				| src cat |
				src := [Enum class sourceCodeAt: sel environmentId: 1]
					on: Error do: [:e | nil].
				cat := [(Enum class categoryOfSelector: sel environmentId: 1) asString]
					on: Error do: [:e | 'Grail-MI-Inherited'].
				src ~~ nil ifTrue: [
					[aClass class perform: #'___compileMethod:category:' env: 1
						withArguments: { src. cat }]
						on: Error do: [:e | nil]]]].
		"The generic ClassDefAst instantiation (value:value:) blocks the
		enum value-lookup path; replace it with Enum's version so
		``E(3)`` resolves members (buildMembers would only REMOVE it,
		leaving dispatch to fall through to the data base's
		constructor)."
		[ | src |
		src := Enum class sourceCodeAt: #'value:value:' environmentId: 1.
		aClass class perform: #'___compileMethod:category:' env: 1
			withArguments: { src. 'Grail-Enum Metaclass' }]
			on: Error do: [:e | nil].
		"INSTANCE-side member protocol: the same ___dynInstVars___ gate that
		skipped the Enum metaclass also skips Flag/Enum in the general
		instance walk above, so an MI flag's members (class E(int, Flag)
		is AbstractPyInt-rooted) had no |/&/^/~ algebra, name/value
		accessors, or composed repr.  Gap-fill from each Enum-rooted
		secondary base's chain up through Enum (the method sources are
		storage-agnostic -- see Flag>>___flagOperand___:)."
		bases do: [:base |
			| eWalker |
			((base isKindOf: Behavior)
				and: [(base == Enum) or: [base inheritsFrom: Enum]]) ifTrue: [
				eWalker := base.
				[(eWalker ~~ nil) and: [(eWalker ~~ PythonInstance) and: [eWalker ~~ Object]]] whileTrue: [
					| emd copied |
					emd := eWalker methodDictForEnv: 1.
					copied := IdentitySet new.
					emd ~~ nil ifTrue: [
						emd keys do: [:sel |
							((self ___isDispatcherShadow___: sel) not
								and: [(self ___primaryChainProvides___: sel forClass: aClass mergingFrom: eWalker) not]) ifTrue: [
								| cat |
								cat := [(eWalker categoryOfSelector: sel environmentId: 1) asString]
									on: Error do: [:e | 'Grail-MI-Inherited'].
								copied add: sel.
								self ___copyMethod___: sel from: eWalker to: aClass category: cat]].
						self ___copyShadowsOf___: copied in: emd from: eWalker to: aClass].
					eWalker := eWalker superClass]]]].
	self ___mergeKeyErrorStr___: aClass.
	"A class-side def copied here over an ordinary one of the primary chain."
	aClass @env1:___grailForwardMergedClassSide___: classSideNames.
	"A def copied here hides the primary chain's of its name, as aClass's own do."
	aClass @env1:___grailCoverInheritedSpellings___.
	"A property one of those bases holds takes the stores this class's methods
	make, which have had a slot until now."
	aClass ___grailForwardMergedDataDescriptors___.
	"A value of one that hides a method of the primary chain."
	self ___forwardCallsToValues___: valueNames in: aClass

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___metaChainProvides___: aSelector forClass: aClass mergingFrom: aSource [
	"The class-side twin of ___primaryChainProvides___:forClass:mergingFrom:'s
	MRO rule, for the merge's @classmethod / @staticmethod pass: does aClass's
	metaclass chain already answer aSelector from somewhere the MRO puts AHEAD
	of aSource?

	It used to be the bare ``whichClassIncludesSelector:'' test, so a primary-
	chain ancestor's classmethod beat a secondary base the MRO puts first:
	``class Q(P, Y)'' with P(Base), Y(Base) and both Base and Y defining
	``cm'' answered Base.cm for ``Q.cm()'' where CPython answers Y.cm (#1454,
	the class-side half).  An owner the linearization does not list -- the
	universal roots, kernel metaclasses -- still counts, as before, and so does
	one not written in Python, for the reason the instance-side twin gives."

	| owner mro sourceIdx ownerIdx family |
	family := self ___pythonNameFamilyOf___: aSelector.
	(family size > 1
		and: [(self ___foreignBaseProvides___: family first forClass: aClass mergingFrom: aSource)
			or: [self ___numberProvides___: family forClass: aClass mergingFrom: aSource]])
				ifTrue: [^ true].
	mro := [self ___mroOf___: aClass] on: Error do: [:e | e return: #()].
	sourceIdx := mro indexOf: aSource.
	"A built-in listed before aSource has one class method of a name, whatever
	argument counts it takes them in: dict's ``fromkeys:'' hides a mixin's
	``_fromkeys:kw:'' (#3663)."
	(family size > 1 and: [sourceIdx > 0 and: [family anySatisfy: [:sel | | holder |
		holder := aClass class whichClassIncludesSelector: sel environmentId: 1.
		holder ~~ nil and: [holder isMeta
			and: [(holder thisClass includesSelector: #'___pyDefinedClass___' environmentId: 1) not
			and: [ | idx |
				idx := self ___builtinIndexOf___: holder thisClass in: mro.
				idx > 0 and: [idx < sourceIdx]]]]]]])
					ifTrue: [^ true].
	owner := aClass class whichClassIncludesSelector: aSelector environmentId: 1.
	owner isNil ifTrue: [^ false].
	owner == aClass class ifTrue: [^ true].
	"The UNIVERSAL ROOTS' class-side defaults are overridable by a secondary
	base, as the instance-side twin's are: a Python class anywhere in the MRO
	beats them.  Counted as provided, ``Object class >> __class_getitem__:''
	refused SQLAlchemy's Visitable.__class_getitem__ (``return cls'') to every
	class that reaches Visitable through a secondary base -- ClauseElement, and
	so Select -- and ``Select[...]'' went to typing, which refused it as not
	generic (sqlmodel's _expression_select_cls, at import)."
	(owner == Object class or: [owner == PythonInstance class]) ifTrue: [^ false].
	"So is OBJECT's own instance side, which every class reaches last, through
	Class and Behavior: a class is an object.  It is where object's
	``__subclasshook__:'' lives, and counted as provided it kept
	collections.abc's classmethod off ``class S(list, Mapping)'' -- whose
	metaclass chain runs through the kernel's, not PythonInstance class --
	so ``S.__subclasshook__'' read unbound and ABCMeta's call of it raised
	``type object 'S' has no method''."
	owner == Object ifTrue: [^ false].
	owner isMeta ifFalse: [^ true].
	"A built-in collection's stands where the built-in does, as on the
	instance side."
	ownerIdx := (owner thisClass includesSelector: #'___pyDefinedClass___' environmentId: 1)
		ifTrue: [mro indexOf: owner thisClass]
		ifFalse: [(self ___builtinIndexOf___: owner thisClass in: mro)
			max: (mro indexOf: (self ___numberHeldBy___: owner thisClass))].
	^ (sourceIdx > 0 and: [ownerIdx > sourceIdx]) not

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___methodDefiner___: aName from: aClass [
	"The class whose BODY holds the def that aName means on aClass: the first
	along ___methodLookupChainFor___: whose ___methodCodeTable___ names it.  nil
	when no class statement defines it -- a built-in type's method.

	That table is the one that can say so: ClassDefAst enters every def in it.
	The tables that list only SOME defs (the static ones, those that read
	__class__) are asked of this class alone; a class further on listing the
	name speaks for a method this one overrides."

	^ (self ___methodTable___: #'___methodCodeTable___' entryFor: aName from: aClass)
		ifNotNil: [:found | found at: 1]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___methodLookupChainFor___: aClass [
	"The classes to search, nearest first, for one of the per-class
	___method*Table___ dictionaries (___methodCodeTable___, ___methodDocTable___,
	___methodSignatureTable___, ...).

	The raw Smalltalk superclass chain is NOT enough.  A Python class with
	several bases is one Smalltalk class whose superclass is only its PRIMARY
	base; ___mergeSecondaryBases___ RECOMPILES the other bases' methods onto it,
	but the tables are per-class dictionaries built by ClassDefAst from one class
	body, so the copied method's PyCode / docstring / signature stays behind in
	the base's table -- which no superclass walk from the subclass can reach.

	THE MRO FIRST, then whatever the superclass chain has that it leaves out
	(Grail's own roots).  The chain used to come first, and in a diamond it
	reaches the shared base before the second base that overrides it: for
	``class D(B, C)'' over one A, D.m ran C.m while its name, docstring, code
	and signature were A.m's.  Answers a collection; never nil.

	Lives here rather than on BoundMethod (where it started, for test_gettext's
	``'method' object has no attribute '__code__''') because there are now three
	askers in two dictionaries: BoundMethod, and BaseException's live-frame
	filename derivation.  ``class TestTracebackFormat(unittest.TestCase,
	TracebackFormatMixin)'' put every mixin method's frame at file ``<grail>''
	while the bound method's __code__ beside it reported the real path."

	| chain c |
	chain := OrderedCollection new.
	chain addAll: ([self ___mroOf___: aClass] on: Error do: [:ex | ex return: #()]).
	c := aClass.
	[c == nil] whileFalse: [
		(chain includesIdentical: c) ifFalse: [chain add: c].
		c := c superclass].
	^ chain

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___methodTable___: aTableSelector entryFor: aName from: aClass [
	"What the class-side per-method table aTableSelector records for the method
	aName means on aClass: ``{ class. entry }'', the class being the one whose
	table it is, or nil when nothing is recorded for that method.

	THE SEARCH ENDS AT THE CLASS THAT DEFINES THE METHOD.  Most tables list only
	the defs that have the thing -- annotations, defaults, type parameters, a
	receiver -- so an absent entry means ``has none''.  Reading it as ``look
	further up'' gave an override its BASE's: with ``def m(self, x: int = 1) ->
	str'' in the base, an override ``def m(self, x)'' reported those annotations
	and that default, and inspect.signature and help() showed them.  The doc
	table had the same fault and records nil to stop the search (#1650); here
	___methodCodeTable___, which names every def, stops it for every table.

	Each class is asked for its OWN table, never one its metaclass inherits: the
	chain reaches that class anyway, and an annotate block reads its class's
	namespace through ``self''.

	BoundMethod, UnboundMethod, PyFrame and BaseException each had their own
	copy of this walk."

	| key |
	aClass isNil ifTrue: [^ nil].
	key := aName asString.
	(self ___methodLookupChainFor___: aClass) do: [:each |
		| table |
		table := self ___ownMethodTable___: aTableSelector of: each.
		(table notNil and: [table includesKey: key]) ifTrue: [^ { each. table at: key }].
		table := self ___ownMethodTable___: #'___methodCodeTable___' of: each.
		(table notNil and: [table includesKey: key]) ifTrue: [^ nil]].
	^ nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___mintedThisLoad___: aModuleName [
	"Per-module set of registry keys already bound by class statements
	DURING THE CURRENT body execution (a plain equality Set -- the keys
	are freshly built strings).  Session-local; reset before each body
	run so cross-execution identity-reuse is unaffected."

	| st map set |
	st := SessionTemps current.
	map := st at: #'GrailMintedThisLoad' otherwise: nil.
	map isNil ifTrue: [
		map := SymbolKeyValueDictionary new.
		st at: #'GrailMintedThisLoad' put: map].
	set := map at: aModuleName asString asSymbol otherwise: nil.
	set isNil ifTrue: [
		set := Set new.
		map at: aModuleName asString asSymbol put: set].
	^ set

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___miRegistry___ [
	"Identity registry: Python class -> Array {basesArray. mroArray}.
	Populated at class creation by ___registerBases___:bases: (reached
	from both ClassDefAst's emitted merge call and the 3-arg type()
	builtin).  SESSION-LOCAL (SessionTemps): the old classInstVar
	dirtied the committed importlib class at every MI class definition
	(multi-user commit conflicts).  A class DELIBERATELY committed by
	an application loses its MRO metadata in later sessions -- such
	sharing belongs in an application-managed RC* collection.

	It starts out holding the kernel's own multiple-inheritance classes, which
	no class statement builds (___kernelMultipleBases___)."

	| reg |
	reg := SessionTemps current at: #GrailMiRegistry otherwise: nil.
	reg ifNil: [
		reg := IdentityKeyValueDictionary new.
		SessionTemps current at: #GrailMiRegistry put: reg.
		self ___registerKernelBasesIn___: reg].
	^ reg

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___moduleAfterBodyOf___: moduleName built: moduleInstance deployed: deployed [
	"What an import of moduleName answers once its body has run: what
	sys.modules then holds under the name.  CPython's _load_unlocked reads the
	entry back after exec_module, and that is what lets a module replace itself
	while it runs, ``sys.modules[__name__] = other'', as CPython's decimal.py
	does with _pydecimal.  The loader answered the module it built, so the
	import that ran such a body bound the module it replaced, and only later
	imports got the replacement (#3428).  The replacement goes on the parent
	package too (___bindOnCurrentParent___:named:).

	DEPLOYED is a cold build that records its canonical entry.  A warm bind of
	it will not run the body, so nothing would replace the entry then.  When
	the replacement is a module sys.modules also holds under another name, that
	name is recorded (___canonicalModuleRedirects___) and a warm bind imports
	it.  A replacement held under no other name, an object the body made, is
	not recorded, and a warm bind of the module still answers the module built
	here.

	``__main__'' is not an import: a script that replaces its entry is still
	the script being run.  An entry the body deleted leaves the module built
	here as the answer; CPython raises KeyError."

	| now target |
	moduleName = '__main__' ifTrue: [^ moduleInstance].
	now := self @env1:modules at: moduleName ifAbsent: [nil].
	(now isNil or: [now == moduleInstance]) ifTrue: [
		deployed ifTrue: [self ___forgetCanonicalRedirectOf___: moduleName].
		"On the parent sys.modules holds now, which the body may have replaced
		(#3507)."
		now isNil ifFalse: [self ___bindOnCurrentParent___: moduleInstance named: moduleName].
		^ moduleInstance].
	self ___bindOnCurrentParent___: now named: moduleName.
	deployed ifTrue: [
		target := self ___otherNameOfModule___: now besides: moduleName.
		target isNil
			ifTrue: [self ___forgetCanonicalRedirectOf___: moduleName]
			ifFalse: [
				(self ___canonicalModuleRedirects___ ifNotNil: [:reg |
					reg at: moduleName asString otherwise: nil]) = target
						ifFalse: [self ___canonicalModuleRedirectsForWrite___
							at: moduleName asString put: target]]].
	^ now

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___moduleAfterWarmBindOf___: moduleName instance: committedInstance [
	"What a warm bind of moduleName answers.  The body did not run, so a body
	that replaced its own sys.modules entry when it was built
	(___moduleAfterBodyOf___:built:deployed:) has not replaced it now.  Its
	redirect names what it put there: import that, and put it in sys.modules
	and on the parent in place of committedInstance, as the body did.  For
	decimal that is the body's own ``import _pydecimal'' and
	``sys.modules[__name__] = _pydecimal''; whatever else it did to _pydecimal
	is in the committed _pydecimal it binds.

	os.py's body puts os.path in sys.modules, and posixpath and genericpath by
	importing them (#3388); its warm bind does so here."

	| target replacement |
	moduleName asString = 'os' ifTrue: [os @env1:instance @env1:___registerPathModule___].
	target := self ___canonicalModuleRedirects___ ifNotNil: [:reg |
		reg at: moduleName asString otherwise: nil].
	target isNil ifTrue: [^ committedInstance].
	(builtins ___instance___) @env1:___import__: { target } kw: nil.
	replacement := self @env1:modules at: target ifAbsent: [nil].
	(replacement isNil or: [replacement == None]) ifTrue: [^ committedInstance].
	self @env1:modules at: moduleName put: replacement.
	self ___bindOnCurrentParent___: replacement named: moduleName.
	^ replacement

]

{ #category : 'Grail-Naming' }
importlib class >> ___moduleClassKeyFor___: aPythonName spelled: aSymbol in: classes [
	"The name aPythonName's module class has, or is to be given, in classes:
	aSymbol, unless that is another module's.

	A GemStone class name has no ``.'', so ``pkg.sub'' is spelled pkg_sub, and
	so is a module named ``pkg_sub'' (and 'Py' makes PyArray of Array).  Both
	were given the one class: each build recompiled the other's methods, and a
	module importing its twin ran on without the ones that build had removed.
	The body of a long module is several methods, so it stopped partway, with no
	error (#2747).

	So a class records the module it was built for, and the second module to
	want a spelling takes its escaped one instead (___escapedModuleName___:),
	which no two names share.  It keeps that from then on, whether or not the
	first is still there: the class is the committed module's.  Which of the two
	has the plain spelling depends on which was built first, so nothing may
	compute a module's class name but by asking here."

	| wanted escaped existing owner |
	wanted := aPythonName asString.
	escaped := (self ___escapedModuleName___: wanted) asSymbol.
	(classes includesKey: escaped) ifTrue: [^ escaped].
	existing := classes at: aSymbol otherwise: nil.
	existing == nil ifTrue: [^ aSymbol].
	owner := self ___moduleNameOfClass___: existing.
	^ (owner == nil or: [owner = wanted]) ifTrue: [aSymbol] ifFalse: [escaped]

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___moduleClassKeys___ [
	"class -> the PythonModules key it was filed under, for the module
	classes this session registered in sys.modules.  An
	IdentityKeyValueDictionary in SessionTemps.

	PROVENANCE, not liveness.  An entry records only HOW a module reached
	sys.modules: Grail built the class, filed it in PythonModules under this
	key, and registered its instance.  That fact cannot go stale, so session
	memory is the right place for it; the question that CAN go stale -- does
	the repository still describe this module? -- is asked of PythonModules
	itself on every lookup (___moduleEntryIsLive___:).

	Modules NOT recorded here are never second-guessed: the builtins seeded
	by initializeBuiltinModules (their classes live in the Python dictionary,
	not PythonModules), a backend C-extension stand-in, and any object a
	developer assigns straight into sys.modules -- the substitution the
	deployed-module guard itself recommends -- keep working exactly as
	before.  Keyed by CLASS, not by module name, for the same reason:
	replacing sys.modules['x'] puts a different class under a recorded name,
	and the substitute must not inherit the original's check.

	Storing the KEY rather than recomputing it also keeps the lookup free of
	the name encoding: the ``Py'' prefix ___buildModuleClassBody___ applies
	to a module whose plain name would shadow the compile scope is recorded
	here once, at the registration that observed it."

	| tmps map |
	tmps := SessionTemps current.
	map := tmps at: #'GrailModuleClassKeys' otherwise: nil.
	map isNil ifTrue: [
		map := IdentityKeyValueDictionary new.
		tmps at: #'GrailModuleClassKeys' put: map].
	^ map

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___moduleCodeFilename___: aModule [
	"The co_filename of aModule's code: its __file__ (___codeFilenameOf___:), or
	<string> for the ``__main__'' of ./grail -c, which has no __file__.  Nil for
	a module with neither."

	| file |
	file := aModule dynamicInstVarAt: #'__file__'.
	^ (file == nil and: [aModule == (SessionTemps current at: #'GrailCommandModule' otherwise: nil)])
		ifTrue: ['<string>']
		ifFalse: [self ___codeFilenameOf___: file]

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___moduleDefinesItsOwnName___: moduleAst as: aName [
	"True when the module's own body defines a top-level CLASS or FUNCTION
	whose name is the module's own name -- ``class socket'' inside socket.py.

	That is the second way a module backing class can be ambiguous, and it is
	self-inflicted rather than a collision with something else.  Generated code
	refers to the module singleton by its BARE SMALLTALK NAME
	(``socket @env0:___instance___'', see AbstractNode >>
	___moduleStoreReceiverExpr___), so when the module also defines that name
	the reference has two plausible referents and the module loses.  CPython's
	socket.py is exactly this shape -- module socket, ``class socket'' at line
	218, and ``fromfd'' calling the class by bare name -- and it failed with
	``a socket class does not understand #___instance___'': the module
	self-reference had resolved to the class.

	Prefixing 'Py' is the same escape the compile-scope collision already uses,
	and it costs nothing visible: the backing class name is internal, while
	``__name__'' and sys.modules keep the real module name.

	Classes are checked as well as functions because topLevelDefs (the list
	this method deliberately does NOT reuse) selects FunctionDefAst only, and
	the shape that actually bites is a CLASS.

	A LOCAL of the module's own name is the third way, and only the text arm
	sees it: every Python local is a Smalltalk temp of the same name, so in
	CPython's random.py -- ``random = self.random'' in _gauss, _choices and
	_randbelow_without_getrandbits -- every module-global read in that method
	sent ``___instance___'' to the BoundMethod in the temp.  The IR arm binds
	the class by association and was never affected, which is why only CI's
	text shards failed.  locale.py (``setlocale(category, locale=None)'') has
	the same shape.  AbstractNode>>___bindsSmalltalkTempNamed___: finds
	parameters, body locals and comprehension targets anywhere in the module."

	^ (moduleAst body body
		detect: [:stmt |
			(((stmt isKindOf: ClassDefAst) or: [stmt isKindOf: FunctionDefAst])
				and: [(stmt respondsTo: #name)
					and: [stmt name notNil and: [stmt name asSymbol == aName]]])]
		ifNone: [nil]) notNil
		or: [moduleAst ___bindsSmalltalkTempNamed___: aName asSymbol]

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___moduleEntryIsLive___: aModule [
	"Is this sys.modules entry still one the repository describes?

	sys.modules is SESSION-local and an abort does not touch it, while the
	module's generated class, its PythonModules registration, its canonical
	registry entry and its source hash were all written IN the transaction --
	so an abort (gemdb.abort(), gemdb.refresh(), or a transaction block
	abandoned by an exception) takes all four and leaves the session holding
	a module the repository no longer knows.  The session used to keep
	serving it: the next ``import'' was an ordinary cache hit, and work built
	on that hit -- new instances of the module's classes -- committed against
	a class nothing names, so the NEXT session's import rebuilt a different
	class and the committed instances answered isinstance() False against it.

	So every read of the registry asks the REPOSITORY, not the session,
	whether the entry still stands: one identity-dictionary probe for the key
	the module was filed under and one identity compare against what
	PythonModules holds there now.  Nothing has to notice the abort, and no
	commit-time or abort-time bookkeeping has to be kept in step with it --
	what decides is the binding GemStone's own rollback already governs.

	Identity, not presence: a name whose binding has been REPLACED (another
	session deployed a different class under it) is as stale as one that is
	gone."

	| cls key |
	cls := aModule class.
	key := self ___moduleClassKeys___ at: cls otherwise: nil.
	key isNil ifTrue: [^ true].
	^ self ___grailFiledModuleClass___: cls under: key

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___moduleGeneratedMethodsOf___: aModuleClass [
	"Every method a module build generates from the source, as it stands now
	-- a pair of selector -> GsNMethod maps, the instance side's
	``Grail-Methods'' (the defs, each in one or more call shapes) plus the
	module body's statement helpers (``___irModStmt_<offset>___'', P4.1) and
	its class statements' helpers (``___irClassDef_<offset>_<C>___'', in
	``Grail-IR Class Helpers'': a module-level class's since P4.4b, and a
	method-local class's in a top-level def), and the class side's ``Grail-Python
	Metadata'' (the docstring and PEP 695 tables, emitted only when the source
	has them).  Empty for a class just created.

	Read from the PERSISTENT method dictionaries, so a session method installed
	over a selector cannot stand in for the compiled one."

	| out |
	out := Array with: IdentityDictionary new with: IdentityDictionary new.
	{ aModuleClass -> 'Grail-Methods'. aModuleClass class -> 'Grail-Python Metadata' }
		doWithIndex: [:pair :i | | b pmd |
			b := pair key.
			pmd := b persistentMethodDictForEnv: 1.
			pmd ifNotNil: [
				pmd keysAndValuesDo: [:sel :meth |
					((b categoryOfSelector: sel environmentId: 1) asString = pair value
						or: [i = 1 and: [(ModuleBodySeam isHelperSelector: sel)
							or: [(b categoryOfSelector: sel environmentId: 1) asString
								= 'Grail-IR Class Helpers']]])
							ifTrue: [(out at: i) at: sel put: meth]]]].
	^ out

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___moduleInitOwners___ [
	"Module name -> the GsProcess running that module's body, for every body
	running now.  CPython's per-module import lock, in the one form Grail
	needs: registration happens BEFORE the body runs (so a circular import
	finds the module), which means another THREAD importing the same name
	meanwhile found it in sys.modules and took a half-built module as done.
	test_pickle's test_unpickle_module_race unpickles a class from a module
	whose body is blocked on a barrier, from two threads at once; the second
	got ``module 'locking_import' has no attribute 'ToBeUnpickled'''.  See
	___awaitModuleInit___:."

	^ SessionTemps current at: #'GrailModuleInitOwners'
		ifAbsentPut: [KeyValueDictionary new]

]

{ #category : 'Grail-Naming' }
importlib class >> ___moduleNameOfClass___: aClass [
	"The Python name of the module aClass was built for, or nil if it cannot be
	told.  A class built before classes recorded it is a module's that this
	session or the repository still holds, if any: that module's __name__."

	| recorded |
	recorded := aClass _extraDictAt: #'GrailModuleName'.
	recorded == nil ifFalse: [^ recorded].
	{ self ___canonicalModules___ . self @env1:modules } do: [:registry |
		registry keysAndValuesDo: [:name :mod |
			mod class == aClass ifTrue: [^ name asString]]].
	^ nil

]

{ #category : 'Grail-Naming' }
importlib class >> ___moduleNameShadowsCompileScope___: aSymbol [
	"True if a module backing-class named aSymbol would shadow a name that
	generated code resolves, in the Grail compile symbol list, to something
	OTHER than a module: a Python builtin / exception / runtime class (the
	Python dict) or one of the curated kernel classes (___grailKernelDict___).
	PythonModules itself is NOT consulted -- a same-named module IS this module.
	Globals is NOT consulted either: it is deliberately absent from the compile
	symbol list, so a kernel name Python never sees cannot be shadowed.  With
	case now preserved, this fires only for the genuine overlaps (a module
	literally named 'Array', 'object', ...), where the call site prefixes 'Py'."

	(Python includesKey: aSymbol) ifTrue: [^ true].
	^ self ___grailKernelDict___ includesKey: aSymbol

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___moduleNotFoundMessage___: aName [
	"CPython's ``No module named 'x''' wording, plus a configuration hint
	when this session's Grail directory cannot satisfy ANY filesystem
	import.

	The hint is appended only when grailDir holds no src/python/stdlib -- in
	which case no .py-backed module can possibly be found and the bare
	CPython wording actively misleads, naming whichever module happened to
	be imported first.  A correctly configured session gets the CPython text
	unchanged, so conformance tests that match on it are unaffected.

	A dotted name whose parent is loaded but is a module, not a package, gets
	CPython's ``; 'a' is not a package'' after it (#1433)."

	| msg gd parts |
	msg := 'No module named ''' , aName , ''''.
	((aName includes: $.) and: [self @env1:___parentIsNoPackage___: aName]) ifTrue: [
		parts := $. split: aName.
		msg := msg , '; ''' , ('.' join: (parts copyFrom: 1 to: parts size - 1)) ,
			''' is not a package'].
	gd := self grailDir.
	(self ___looksLikeGrailDir___: gd) ifTrue: [^ msg].
	^ msg , ' -- and this session''s Grail directory (' , gd printString ,
		') holds no src/python/stdlib, so NO .py-backed module can be found.' ,
		'  Send `importlib grailDir: ''<checkout>''` first (every runner script' ,
		' does), or export GRAIL_DIR, or launch topaz from the checkout root.'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___modulePathChangeAllowed___: aModuleName [
	"Whether gemdb.modules.relocate lifted the source-path refusal for
	aModuleName -- and if so, CONSUME the allowance: it covers the one import
	it was granted for, which records the new location, so a later import of
	the old file in the same session is refused like any other foreign file."

	| allowed |
	allowed := SessionTemps current at: #'GrailModulePathChangeAllowed' otherwise: nil.
	(allowed notNil and: [allowed includes: aModuleName asString]) ifFalse: [^ false].
	allowed remove: aModuleName asString ifAbsent: [].
	^ true

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___moduleSpecClass___ [
	"The one ModuleSpec class.

	importlib/__init__.py used to define its own four-slot ``_ModuleSpec'' and
	alias it as ``ModuleSpec''.  That cannot stand beside a Smalltalk one: two
	classes with one name means ``isinstance(spec, ModuleSpec)'' is false for a
	spec the machinery built, and third-party code does ask.  The .py now takes
	its ``_ModuleSpec'' from here, so ``from importlib.machinery import
	ModuleSpec'', ``importlib.util.spec_from_file_location'' and ``mod.__spec__''
	are all the same type."

	^ Python @env0:at: #'ModuleSpec'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___movedClassSource___: aModuleName [
	"The module that used to define the classes aModuleName does, for a Grail
	module whose classes moved between releases, or nil.  Read by
	___adoptMovedClass___:name:.

	_types, from types: types.py wrote its own FunctionType, MethodType,
	SimpleNamespace and the rest until December 2026, and takes them from _types
	now, as CPython's does."

	aModuleName asString = '_types' ifTrue: [^ 'types'].
	^ nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mroBinds___: aSelector forClass: aClass precedes: aWalker [
	"Does a Python class before aWalker in aClass's MRO, aClass itself included,
	have aSelector's NAME, as a def on either side and in any spelling, or as a
	value?  Then aWalker's is hidden, and the merge must not copy it.

	A name is one entry in CPython's class dict.  Grail files a @staticmethod or
	@classmethod on the metaclass and an ordinary def on the class, under a
	selector that spells its argument count, and keeps a value in a holder.
	Each pass of the merge asked about its own home, and aClass itself about one
	exact selector.  So with

	    class A:
	        @staticmethod
	        def m(a): ...
	    class B:
	        def m(self, a): ...
	    class C(A, B): pass

	B's was copied onto C's instance side, and ``C().m(1)'', a send to the
	instance, ran it; a base's ``def m(self)'' was copied beside C's own
	``def m(self, *, k=1)'' and answered ``C().m()''; with ``m = 'x''' in B,
	every read of C's m answered 'x'; and with it in A, ``self.m()'' ran B's.

	A def or value of the class's own, not a merge's copy of one: the MRO
	reaches the class it came from.  And only a class written in Python, for the
	reason ___primaryChainProvides___:forClass:mergingFrom: gives; a class
	type() built has values alone."

	| mro family |
	family := self ___pythonNameFamilyOf___: aSelector.
	family size = 1 ifTrue: [^ false].
	mro := [self ___mroOf___: aClass] on: Error do: [:e | e return: #()].
	1 to: (mro indexOf: aWalker) - 1 do: [:i | | each |
		each := mro at: i.
		(each @env1:___grailIsPythonClass___ and: [
			((each includesSelector: #'___pyDefinedClass___' environmentId: 1)
				and: [{ each. each class } anySatisfy: [:side |
					family anySatisfy: [:sel |
						(side includesSelector: sel environmentId: 1) and: [ | cat |
							cat := side categoryOfSelector: sel environmentId: 1.
							(side @env1:___grailIsDefCategory___: cat)
								and: [cat ~= #'Grail-MI-Inherited']]]]])
			or: [(self @env1:___ownHolderValue___: family first of: each) notNil
			or: [(self @env1:___ownBodyAttr___: family first of: each) notNil]]])
				ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mroConflictMessageFor___: sequences [
	"CPython's set_mro_error (Objects/typeobject.c:3209): the head of every
	sequence still unmerged when none can be taken, each class once, in that
	order, by its __name__ -- ``... for bases object, Generic''.  Grail's ended
	at ``for bases'', naming none of them."

	| heads message |
	heads := OrderedCollection new.
	sequences do: [:sequence |
		(sequence isEmpty not and: [(heads anySatisfy: [:head | head == sequence first]) not])
			ifTrue: [heads add: sequence first]].
	message := WriteStream on: String new.
	message nextPutAll: 'Cannot create a consistent method resolution order (MRO) for bases'.
	heads doWithIndex: [:each :index |
		message
			nextPutAll: (index = 1 ifTrue: [' '] ifFalse: [', ']);
			nextPutAll: (self ___pythonNameOf___: each)].
	^ message contents

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mroDefinerOf___: aSelector forClass: aClass precedes: aWalker [
	"In OVERRIDE mode -- a base written LEFT of the storage base -- does a
	Python class that DEFINES aSelector's name come before aWalker in aClass's
	MRO?  Then aWalker's method is not the one CPython finds, and copying it
	over would be wrong.

	Override mode copies a left base's methods past the primary chain because
	that base precedes the chain in the MRO -- but the walk climbs the base's
	whole ancestry, and an ancestor deep enough can come AFTER classes of the
	primary chain.  SQLAlchemy's Select lists HasSyntaxExtensions[...] (a
	Generic) left of its storage base, so Generic.__class_getitem__ was copied
	onto Select over Visitable.__class_getitem__, which the MRO puts first
	(index 41 to Generic's 42): ``Select[...]'' went to typing and was refused
	as not generic (sqlmodel, at import).

	The definer is the first class in the MRO after aClass whose OWN methods
	include the name: a merge COPY (Grail-MI-Inherited) or a protocol forwarder
	does not define it, so a copy's position in the MRO cannot stand in for
	its origin's.  Only a definer written in PYTHON counts, for the reason
	___primaryChainProvides___:forClass:mergingFrom: gives -- the linearization
	is exact only for those, and a Smalltalk-written stand-in keeps override
	mode's old answer."

	| mro family walkerIdx |
	mro := [self ___mroOf___: aClass] on: Error do: [:e | e return: #()].
	walkerIdx := mro indexOf: aWalker.
	walkerIdx <= 1 ifTrue: [^ false].
	family := self ___pythonNameFamilyOf___: aSelector.
	2 to: walkerIdx - 1 do: [:i | | c md |
		c := mro at: i.
		((c isKindOf: Behavior)
			and: [c includesSelector: #'___pyDefinedClass___' environmentId: 1]) ifTrue: [
			md := c methodDictForEnv: 1.
			(md notNil and: [family anySatisfy: [:sel |
				(md includesKey: sel)
					and: [| cat |
						cat := c categoryOfSelector: sel environmentId: 1.
						cat ~= #'Grail-MI-Inherited'
							and: [cat ~= #'Grail-Protocol Forwarders']]]])
				ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___mroForCall___: aClass [
	"What ``aClass.mro()'' answers (Behavior >> mro).

	In CPython that is a call of the METACLASS's mro(), and Grail cannot make it
	one: the metaclass is recorded, not the class's class, so the send finds
	Behavior's.  So it answers what that mro() last made __mro__ -- except while
	the hook is running for aClass (___callMroOf___:hooked:), where the calls
	that reach here are ``type.mro(cls)'' and ``super().mro()'': they want C3
	over the bases aClass has now (___defaultMroOf___:), not the hook's previous
	answer, which after a __bases__ assignment orders bases the class no longer
	has, and which does not exist yet during the first call."

	| running |
	running := SessionTemps current at: #'GrailMroRunning' otherwise: nil.
	(running notNil and: [running includes: aClass])
		ifTrue: [^ self ___defaultMroOf___: aClass].
	^ self ___visibleMroOf___: aClass
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___mroHierarchy___: aClass into: records visited: seen [
	"CPython's mro_hierarchy: recompute aClass's MRO, then its subclasses', depth
	first and each subclass in name order, adding a record of each to records so
	a failure can put them back (___restoreMro___:).  A REENTRANT recomputation
	of aClass -- its mro() assigned its bases again, and that assignment did
	this whole walk itself -- ends this one, as mro_internal's zero does.

	A class whose MRO is not STORED -- single inheritance, no metaclass mro() --
	derives it from its base's on every read (___mroOf___:), so there is nothing
	to recompute for it.  Its subclasses are still walked: one of them may be a
	multiple-inheritance class, whose C3 merge can now fail
	(test_mutable_bases_catch_mro_conflict).

	seen stops a walk that meets a class twice, which a diamond does."

	| record |
	(seen includes: aClass) ifTrue: [^ self].
	seen add: aClass.
	(self ___mroIsStored___: aClass) ifTrue: [
		record := self ___mroInternal___: aClass.
		record isNil ifTrue: [^ self].
		records add: record].
	(self ___pythonSubclassesOf___: aClass) do: [:sub |
		self ___mroHierarchy___: sub into: records visited: seen]
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___mroHookMethodFor___: aClass [
	"The compiled mro() of aClass's metaclass -- defined there or inherited from
	a metaclass above it -- or nil when there is none any more."

	| meta owner |
	meta := aClass @env1:___grailMetaclass___.
	meta isNil ifTrue: [^ nil].
	owner := meta whichClassIncludesSelector: #mro environmentId: 1.
	owner isNil ifTrue: [^ nil].
	^ owner compiledMethodAt: #mro environmentId: 1 otherwise: nil
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___mroInternal___: aClass [
	"CPython's mro_internal: ask for aClass's linearization (___callMroOf___:hooked:)
	and record it.  Answers { aClass. the new MRO. what it replaced } for a
	rollback, or nil when the call RE-ENTERED and recorded an MRO of its own,
	which then stands: the recorded MRO is compared by identity before and after,
	as mro_internal compares tp_mro."

	| snapshot old hooked new |
	snapshot := self ___mroSnapshotOf___: aClass.
	old := self ___storedMroOf___: aClass.
	hooked := self ___hasMroHook___: aClass.
	new := self ___callMroOf___: aClass hooked: hooked.
	(self ___storedMroOf___: aClass) == old ifFalse: [^ nil].
	self ___recordMro___: new for: aClass hooked: hooked.
	^ { aClass. new. snapshot }
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___mroIsPending___: aClass [
	"Is aClass's first mro() call running (___mroPendingSet___)?  One probe of
	SessionTemps when no class is pending, which is almost always."

	| pending |
	pending := SessionTemps current at: #GrailMroPending otherwise: nil.
	^ pending notNil and: [pending includes: aClass]
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___mroIsStored___: aClass [
	"Does aClass have an MRO of its own to recompute -- a stored one, or a
	metaclass mro() to ask?"

	^ (self ___storedMroOf___: aClass) notNil or: [self ___hasMroHook___: aClass]
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mroLeavesTheChainOf___: aClass [
	"Can ___mroOf___: aClass name a class that is not on aClass's superclass
	chain?  Only when a metaclass's mro() wrote it, or a class on the chain has
	a base other than its superclass: several, or a built-in that another class
	stands in for.  Else a caller that has walked the chain need not build it."

	| registry c |
	(self ___mroOverrideRegistry___ at: aClass otherwise: nil) == nil ifFalse: [^ true].
	registry := self ___miRegistry___.
	c := aClass.
	[c == nil] whileFalse: [
		(registry at: c otherwise: nil) ifNotNil: [:entry | | bases |
			bases := entry at: 1.
			(bases size = 1 and: [(bases at: 1) == c superclass]) ifFalse: [^ true]].
		c := c superclass].
	^ false

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mroOf___: aClass [
	"aClass's method resolution order as an Array.  Registered
	(multiple-inheritance) classes answer their stored C3
	linearization; everything else derives the Smalltalk superclass
	chain -- for single inheritance the two coincide.

	The chain is then put through ___withoutImplementationRoots___:for:, which
	drops the Grail-internal ``PythonInstance'' root so the result names only
	classes CPython also names.  Everything ELSE the Smalltalk chain carries --
	Number and Magnitude above int, CharacterCollection above str -- is still
	reported; see that method for why only this one root is hidden."

	| result c override |
	"A METACLASS mro() OVERRIDE wins, because in CPython that hook does not
	observe the linearization -- it PRODUCES it.  Grail derives the MRO on demand
	instead of storing one, so honouring the hook means preferring what the hook
	recorded (object >> ___grailApplyMroHook___:).

	An IDENTITY REGISTRY rather than a class attribute, for two reasons.  It is a
	single lookup on a path that is already walked per class, where a
	___dynamicClassAttr___ probe would add a whole superclass walk of its own to
	every MRO computation in the system.  And it is keyed by identity, so a
	SUBCLASS cannot inherit its parent's override and report the parent's
	linearization as its own -- which a chain-walking read would have done.

	Session-local, exactly as ___miRegistry___ is and for the same reason: a
	committed importlib dirtied at every such class definition is a multi-user
	commit conflict.  A class deliberately committed loses its override in a
	later session, which is the tradeoff already documented there."
	override := self ___mroOverrideRegistry___ at: aClass otherwise: nil.
	"NOT filtered: the hook PRODUCED this linearization, so it is reported
	verbatim.  A hook spelled ``return super().mro()'' is already filtered,
	because that super call lands here."
	override ifNotNil: [^ Array withAll: override].
	result := OrderedCollection new.
	c := aClass.
	[c == nil] whileFalse: [
		| entry |
		entry := self ___miRegistry___ at: c otherwise: nil.
		entry
			ifNil: [
				(result includesIdentical: c) ifFalse: [result add: c].
				c := c superclass]
			ifNotNil: [
				"c is a multiple-inheritance class: splice its full stored C3
				MRO (which carries its SECONDARY bases and everything above)
				and stop.  A single-inheritance subclass of an MI class must
				NOT re-walk the raw Smalltalk superclass chain past c -- that
				chain omits the secondary bases, so issubclass(sub, aSecondary)
				and C3 linearization through sub would both miss them.  Kept in
				lockstep with Behavior>>__mro__."
				(entry at: 2) do: [:m |
					(result includesIdentical: m) ifFalse: [result add: m]].
				^ self ___withoutImplementationRoots___: result for: aClass]].
	^ self ___withoutImplementationRoots___: result for: aClass

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___mroOverrideRegistry___ [
	"Identity registry: Python class -> the Array its metaclass's ``mro()''
	answered.  Populated at class creation by object >> ___grailApplyMroHook___:,
	and read by ___mroOf___: ahead of the ordinary derivation.

	Empty for every class in the corpus: only a metaclass that defines ``mro'' in
	PYTHON ever writes here, and outside test_super nothing does.

	Session-local (SessionTemps), matching ___miRegistry___ -- see the note
	there about why the committed classInstVar was wrong."

	| reg |
	reg := SessionTemps current at: #GrailMroOverrideRegistry otherwise: nil.
	reg ifNil: [
		reg := IdentityKeyValueDictionary new.
		SessionTemps current at: #GrailMroOverrideRegistry put: reg].
	^ reg

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___mroPendingSet___ [
	"The classes whose FIRST mro() call is running: CPython's tp_mro is still
	NULL then, so ``cls.__mro__'' reads None (MroTest
	test_incomplete_set_bases_on_self) and the class cannot be subclassed yet
	(test_incomplete_extend).  Session-local, like every registry here."

	^ SessionTemps current at: #GrailMroPending ifAbsentPut: [IdentitySet new]
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___mroSnapshotOf___: aClass [
	"What ___restoreMro___: needs to put aClass's stored MRO back: { its
	metaclass mro()'s answer or nil. its record's MRO or nil }."

	| entry |
	entry := self ___miRegistry___ at: aClass otherwise: nil.
	^ { self ___mroOverrideRegistry___ at: aClass otherwise: nil.
		entry isNil ifTrue: [nil] ifFalse: [entry at: 2] }
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___nameDeleted___: aName from: aClass wasDef: aBoolean [
	"``del C.m'' has taken aName, a def or a value, out of aClass.

	A class with several bases that has aClass in its MRO was given one base's m
	when it was made, the one the MRO put first
	(___mergeSecondaryBases___:bases:resolved:), and that may have been aClass's:
	see ___remergeName___:into:without:wasDef:after:.  Nor was aClass given any,
	having its own.

	And where a store of the name installed a dispatcher, over aClass's def or one
	of those classes' copies, or over either inherited, the dispatcher falls
	through to that.  It is replaced, whatever the bases.

	Ancestors first, which have the shorter MRO: what a class inherits decides
	what it is given, and what its dispatchers fall through to.

	What reads of the name came to is forgotten first, and again when the classes
	have been given another base's."

	| temps classes entry lost moved |
	PyKnownCall forget: aName.
	temps := SessionTemps current.
	classes := IdentitySet with: aClass.
	(temps at: #'GrailMroReachers' otherwise: nil) ifNotNil: [:reached |
		entry := reached at: aClass otherwise: nil.
		entry == nil ifFalse: [classes addAll: (entry at: 1)]].
	classes := classes select: [:each | (self ___basesOf___: each) size > 1].
	lost := classes copy.
	aBoolean ifTrue: [lost add: aClass].
	(temps at: aClass ___grailSelfSendDispatcherKey___ otherwise: nil) ifNotNil: [:considered |
		considered keysAndValuesDo: [:each :names |
			((names includes: aName)
				and: [lost anySatisfy: [:one | each == one or: [each inheritsFrom: one]]])
					ifTrue: [classes add: each]]].
	moved := aBoolean.
	(classes asSortedCollection: [:a :b | (self ___mroOf___: a) size <= (self ___mroOf___: b) size])
		do: [:each |
			moved := (self ___remergeName___: aName into: each without: aClass
				wasDef: aBoolean after: moved) or: [moved]].
	(Object @env1:___grailIsStoreHookName___: aName) ifTrue: [
		self ___storeHookChanged___: aName on: aClass.
		"A class below with a value of its own may have asked it from a dispatcher
		over the def that is gone."
		aClass ___grailClassesBelow___ do: [:each |
			self ___settleStoreHook___: aName on: each]].
	PyKnownCall forget: aName

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___namesARegisteredHandler___: anErrorsName [
	"Whether anErrorsName is not one of the eight handlers str.encode and
	bytes.decode implement themselves (codecs_builtin_error_handlers,
	Python/codecs.c:22-26), so names one codecs.register_error registers."

	^ (#('strict' 'ignore' 'replace' 'xmlcharrefreplace' 'backslashreplace'
		'namereplace' 'surrogatepass' 'surrogateescape') includes: anErrorsName) not

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___namesNoFile___: aSyntaxError [
	"Whether aSyntaxError is located in its source but names the parser's
	``<string>'' for the file.  One with no line is left alone: re-signalling
	it keeps its message only (ModuleAst class >> ___resignalSyntaxError___:)."

	| lineno |
	lineno := [aSyntaxError dynamicInstVarAt: #'lineno']
		on: AbstractException do: [:ex | ex return: nil].
	lineno isNil ifTrue: [^ false].
	^ ([aSyntaxError dynamicInstVarAt: #'filename']
		on: AbstractException do: [:ex | ex return: nil]) = '<string>'

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___namespaceLoaderFor___: aSpec path: aList [
	"The loader CPython's _init_module_attrs gives a namespace package, whose
	spec has submodule_search_locations and no loader: an
	importlib.machinery.NamespaceLoader whose ``_path'' is aList, the module's
	__path__: a list, or the _NamespacePath the import found (#2992).  It is stored as the spec's loader as well, as CPython
	stores it.  Answers nil, and the module keeps no loader, when
	importlib.machinery cannot be imported or the spec refuses the store.

	This imports in the middle of a build, which ___initModuleAttrsFrom___:on:
	otherwise must not do (see its comment).  It is safe here because only a
	package with no loader gets this far, and that is a namespace package,
	which has no code: nothing importlib.machinery imports can reach it."

	| machinery cls loader |
	loader := [
		machinery := ((builtins @env0:___instance___)
				@env1:___import__: { 'importlib.machinery' } kw: nil)
			@env1:___pyAttrLoad___: #'machinery'.
		cls := machinery @env1:___pyAttrLoad___: #'NamespaceLoader'.
		cls @env1:___pyCallValue___: {
				self @env1:___specAttr___: aSpec named: #'name'.
				aList.
				None }
			kw: nil]
		on: AbstractException do: [:ex | ex return: nil].
	loader == nil ifTrue: [^ nil].
	[aSpec @env1:___pyAttrStore___: #'loader' put: loader]
		on: AbstractException do: [:ex | loader := nil. ex return: nil].
	^ loader

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___nativePackageLocationsFor___: aClass named: aName [
	"nil unless aClass implements in Smalltalk a module that CPython ships as
	a PACKAGE (NativeModule class >> ___isPythonPackage___); for one that is,
	a list of the directories in Grail's own tree its submodules are imported
	from -- the spec's submodule_search_locations and the module's __path__.

	The directories are the ones that exist: html's names the ported
	html/parser.py, and json's is empty, because Grail implements every part of
	json it has here.  Empty still makes json a package, as CPython's is, and
	searching an empty __path__ finds nothing; None, which the package used to
	answer, means ``search sys.path'', so pkgutil.iter_modules(json.__path__)
	listed every top-level module there is (#2709)."

	| rel dirs |
	((aClass isSubclassOf: NativeModule) and: [aClass ___isPythonPackage___])
		ifFalse: [^ nil].
	rel := '/' join: ($. split: aName asString).
	dirs := OrderedCollection new.
	(self @env1:___grailOwnRoots___) do: [:root | | dir |
		dir := root , '/' , rel.
		"isServerDirectory: answers nil, not false, for a path that does not exist."
		(GsFile isServerDirectory: dir) == true ifTrue: [dirs add: dir]].
	^ list withAll: dirs

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___nativeSpecFor___: aName [
	"The spec an import of aName would give it when it is a module implemented
	in Smalltalk (sys.builtin_module_names), or nil.  A module file found under
	that name on sys.path is what the import loads (lookupModule:), so then it
	is nil too.  So is one of the C shim's modules in a session whose C
	extensions come from the embedded interpreter.  Nothing is imported: this is
	what find_spec answers for math or html once it is out of sys.modules
	(#3500)."

	| nm cls |
	nm := aName asString.
	(((Python at: #sys) ___instance___ @env1:builtin_module_names) includes: nm)
		ifFalse: [^ nil].
	(self @env1:___moduleNameToPath___: nm) isNil ifFalse: [^ nil].
	((CPythonShim builtinModuleNames includes: nm asSymbol)
		and: [CPythonShim isImportBackend not]) ifTrue: [^ nil].
	cls := Python at: nm asSymbol otherwise: nil.
	cls isNil ifTrue: [^ nil].
	^ self ___builtinSpecFor___: nm
		locations: (self ___nativePackageLocationsFor___: cls named: nm)

]

{ #category : 'Grail-Error Messages' }
importlib class >> ___notAnAcceptableBaseMessageFor: aTypeName [

	^ 'type ''' , aTypeName asString , ''' is not an acceptable base type'

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___noteCodecFailure___: ex for: aSelector named: aName [
	"Attach CPython's codec-failure note to ex: ``encoding with 'X' codec
	failed'', or ``decoding'' -- the text Python/codecs.c formats with
	``%s with %R codec failed''.  test_codecs' ExceptionNotesTest reads it
	back as ``exc.__notes__[0]'' for all four entry points (str.encode,
	bytes.decode, codecs.encode, codecs.decode), and TransformCodecTest for
	the bytes-to-bytes codecs.

	Guarded on the exception's class actually implementing ``add_note:'' in
	env 1 rather than on a broad handler around the send: a raw Smalltalk
	error can reach here, and a handler wide enough to cover it would also
	cover AlmostOutOfStack, which must never be swallowed."

	| op target |
	"UNWRAPPED FIRST.  A re-raised exception does not arrive here as itself:
	___signalCarrying___: builds a CARRIER -- ``payload class new'', a fresh
	instance of the same class -- because an exception with live frames
	cannot be signalled twice, and the payload rides inside it.  Handlers see
	the carrier; Python sees the payload, because ___payloadOf___: is the one
	sanctioned crossing back.

	Noting the carrier therefore wrote to an object nobody would ever look
	at.  It went unnoticed because the FIRST raise of an instance needs no
	carrier, so the note landed on the real exception and everything looked
	right -- and test_codecs' ExceptionNotesTest raises ONE instance four
	times over, clearing __notes__ between, so every raise after the first
	found the list empty and __notes__[0] was an IndexError."
	target := BaseException @env0:___payloadOf___: ex.
	(target @env0:class @env0:whichClassIncludesSelector: #'add_note:'
		environmentId: 1) == nil ifTrue: [^ self].
	op := aSelector @env0:asString @env0:= 'encode'
		ifTrue: ['encoding']
		ifFalse: ['decoding'].
	target @env1:add_note: (op @env0:, ' with ''' @env0:, aName @env0:asString
		@env0:, ''' codec failed')

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___noteEditOf___: aModule global: aSymbol value: aValue removed: isRemoval [
	"A store into, or delete from, the globals of a deployed module that commits with the session (module >> dynamicInstVarAt:put:): the module in the database no longer matches the file it was built from, so tell Rowan which definition changed, and to what: a function defined by a doit of this session carries its def's text (___definitionTextOf___:), and anything else carries none.

	Not an edit: a store while the module's body runs (that is the build, which Rowan records whole), Grail's own restores of persistent state, a dunder (__file__, __persistent__ and the rest are the module's machinery), a name the module lists in __persistent__ (changing those is their job), and a module Rowan has no record of. A name is told to Rowan again only when what it is told changes, so a global a program rebinds on every request costs a lookup, not a write."

	| globalName registry modName loaded persistentNames existing text |
	aModule ___bodyIsRunning___ ifTrue: [ ^ self ].
	(SessionTemps current at: #'GrailPersistentGlobalStores' otherwise: nil) == true
		ifTrue: [ ^ self ].
	globalName := aSymbol asString.
	((globalName beginsWith: '__') and: [ globalName endsWith: '__' ])
		ifTrue: [ ^ self ].
	registry := self ___sourceRegistry___.
	registry isNil ifTrue: [ ^ self ].
	modName := aModule at: #'__name__' otherwise: nil.
	modName isNil ifTrue: [ ^ self ].
	modName := modName asString.
	loaded := registry loadedModuleNamed: modName ifAbsent: [ ^ self ].
	persistentNames := aModule dynamicInstVarAt: #'__persistent__'.
	((persistentNames isKindOf: Collection) and: [ persistentNames anySatisfy: [ :each | each asString = globalName ] ])
		ifTrue: [ ^ self ].
	"A Rowan that can only mark a whole module dirty"
	(loaded respondsTo: #'markEdited:text:')
		ifFalse: [
			loaded isDirty ifFalse: [ registry markDirty: modName ].
			^ self ].
	existing := loaded edits detect: [ :change | change qualifiedName = globalName ] ifNone: [ nil ].
	"Removing a rebinding of a def the file made shows that def again: the module is back to its file there"
	(isRemoval and: [ aModule @env1:___hasMethodBackedGlobal___: aSymbol ])
		ifTrue: [
			(loaded module segmentNamed: globalName ifAbsent: [ nil ])
				ifNotNil: [ :segment | registry markEdited: globalName in: modName text: segment fullText ].
			^ self ].
	isRemoval
		ifTrue: [
			(existing notNil and: [ existing isRemoval ]) ifTrue: [ ^ self ].
			registry markRemoved: globalName in: modName ]
		ifFalse: [
			text := self ___definitionTextOf___: aValue.
			(existing notNil
				and: [ existing isRemoval not and: [ self ___text: existing newText sameAs: text ] ])
				ifTrue: [ ^ self ].
			registry markEdited: globalName in: modName text: text ]
]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___noteExitCallback___: anEntry [
	"atexit.register() was called, and anEntry is what it stored: a tuple of the
	function, its arguments and its keywords.  Called while a module's body runs,
	it is one more thing the body does only once: a session that binds the
	deployed module does not run it, so ``logging'' registered its shutdown() in
	the session that built it and in no other (#3853).  Recorded with the module,
	and registered again by ___replayExitCallbacksOf___:.

	Not for ``__main__'', whose body every run executes, in an app too, nor for
	a session-local module, which nothing binds and which has no set of records."

	| moduleName recs |
	moduleName := self ___initializingModuleName___.
	(moduleName isNil or: [moduleName = '__main__']) ifTrue: [^ self].
	recs := self ___pendingBodyRecordsOf___: moduleName.
	recs isNil ifTrue: [^ self].
	"Registered here by the body: not once more for a module that imports this one."
	self ___exitCallbacksRegistered___ add: moduleName.
	(recs at: #'GrailCanonicalExitCallbacks' ifAbsent: [
		recs at: #'GrailCanonicalExitCallbacks' put: OrderedCollection new.
		recs at: #'GrailCanonicalExitCallbacks']) add: anEntry

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___noteExitCallbackGone___: anEntry [
	"atexit dropped anEntry (unregister(), or it ran).  One registered by a body
	that is still running is not to be registered in later sessions either."

	(SessionTemps current at: #'GrailPendingBodyRecords' otherwise: nil) ifNotNil: [:pend |
		pend do: [:entry |
			((entry at: 2) at: #'GrailCanonicalExitCallbacks' otherwise: nil)
				ifNotNil: [:list | list removeAllSuchThat: [:each | each == anEntry]]]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___noteImport___: absoluteName fromlist: fromlist [
	"An import statement just produced absoluteName: note it, its parent
	packages, and any ``from absoluteName import sub'' submodule, against the
	innermost module body being executed.  Outside a module body (a function
	called later) this is a no-op, which is right: a function-level import
	goes through the import machinery on every call, so it checks itself.  (A
	script's functions run inside its __main__ body, so their imports do come
	here, on every call.)

	A submodule the statement imported is in sys.modules by now, so that is the
	only place to look.  lookupModule: went on to search the symbol list and the
	disk for a module named after every function and class imported: 120 us for
	``from types import SimpleNamespace'' (#3378)."

	| stack names dotted dot |
	stack := self ___depCollectorStack___.
	stack isEmpty ifTrue: [^ self].
	names := stack last at: 2.
	dotted := absoluteName asString.
	dot := dotted indexOf: $. .
	[dot > 1] whileTrue: [
		names add: (dotted copyFrom: 1 to: dot - 1).
		dot := dotted indexOf: $. startingAt: dot + 1].
	names add: dotted.
	fromlist == nil ifTrue: [^ self].
	fromlist do: [:each | | sub |
		(each isKindOf: CharacterCollection) ifTrue: [
			sub := dotted , '.' , each asString.
			(self @env1:___registeredModule___: sub ifAbsent: [nil]) notNil
				ifTrue: [names add: sub]]]

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___noteOffChainClasses___: aClass mro: anArray [
	"Record, for this session, every class in anArray -- aClass's MRO -- that
	aClass does not reach through its Smalltalk superclass chain: a secondary
	base, or one of its ancestors that the primary base lacks.

	Grail's per-class attribute walks follow that chain, so ``D.__mro__'' and
	what those walks see agree everywhere except at these classes.  A value one
	of them holds is the only one a chain walk can get wrong -- ``class D(B,
	C)'', then ``C.__hash__ = f'': hash(d) must find C's before A's, and the
	chain D, B, A never reaches C.  So the names such a class holds are
	recorded too (___noteOffChainNamesOf___:), and ___classHolderAttrStore___:
	records each name stored on one later; ___dynamicClassAttr___: walks the
	MRO for those names alone, and only from a class whose superclass chain
	has such a base.

	Every class of that MRO, on the chain or off it, is also given aClass in
	#GrailMroReachers (Object >> ___mergedCopyHolders___:): a store on any of
	them may supersede a method or value the merge copied onto aClass.

	Only ever added to: a class that stops being off-chain merely costs an MRO
	walk the chain would have answered the same way."

	| set byClass |
	anArray isNil ifTrue: [^ self].
	anArray do: [:k |
		((k isKindOf: Behavior)
			and: [k ~~ aClass
			and: [(aClass inheritsFrom: k) not]]) ifTrue: [
				set isNil ifTrue: [
					set := SessionTemps current at: #'GrailOffChainClasses'
						ifAbsentPut: [IdentitySet new].
					"...and aClass as a class with such a base, so the MRO walk is
					taken only from a class whose chain has one (Object >>
					___isOffChainName___:from:)."
					(SessionTemps current at: #'GrailOffChainReachers'
						ifAbsentPut: [IdentitySet new]) add: aClass].
				(set includes: k) ifFalse: [
					set add: k.
					self ___noteOffChainNamesOf___: k]]].
	set isNil ifTrue: [^ self].
	byClass := SessionTemps current at: #'GrailMroReachers'
		ifAbsentPut: [IdentityKeyValueDictionary new].
	anArray do: [:k |
		((k isKindOf: Behavior) and: [k ~~ aClass and: [k @env1:___grailIsPythonClass___]])
			ifTrue: [ | entry |
				entry := byClass at: k ifAbsentPut: [{ IdentitySet new. IdentitySet new }].
				(entry at: 1) add: aClass.
				"aClass may hold a copy of a name none held before."
				entry at: 2 put: IdentitySet new]]
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___noteOffChainNamesOf___: aClass [
	"Record the names aClass, newly off some class's superclass chain, already
	holds (see ___noteOffChainClasses___:mro:): a value stored on it BEFORE the
	class that reaches it off-chain was defined is missed by a chain walk as
	surely as one stored after.  Its holder's, and the session overlay's for a
	canonical class.  Not a merge copy, which belongs to the class it came
	from, and not one of Grail's own ``___'' names, which are per-class
	plumbing rather than attributes anything inherits.

	Those the merge does NOT copy go in a second set, #GrailOffChainValues, for
	the attribute read (Object >> ___secondaryBaseAttr___:name:): an attribute
	the class BODY binds has an accessor pair, and ___mergeSecondaryBases___
	copies its value onto the class that reaches this one, so a read finds it on
	the chain and need not walk the MRO."

	| holder names ov note values |
	note := [:sym |
		(sym asString beginsWith: '___') ifFalse: [
			names isNil ifTrue: [
				names := SessionTemps current at: #'GrailOffChainStores'
					ifAbsentPut: [IdentitySet new]].
			names add: sym asSymbol.
			((holder isNil not
				and: [aClass class includesSelector: sym asSymbol environmentId: 1])
				and: [(aClass class categoryOfSelector: sym asSymbol environmentId: 1)
					= #'Grail-Class Attrs']) ifFalse: [
				values isNil ifTrue: [
					values := SessionTemps current at: #'GrailOffChainValues'
						ifAbsentPut: [IdentitySet new]].
				values add: sym asSymbol]]].
	"The overlay's first, while holder is nil: a runtime store over a body's
	attribute is not what the merge copies."
	ov := SessionTemps current at: #'GrailClassAttrOverlay' otherwise: nil.
	ov isNil ifFalse: [(ov at: aClass otherwise: nil) ifNotNil: [:inner | inner keysDo: note]].
	(aClass class whichClassIncludesSelector: #'___dynInstVars___' environmentId: 1)
		isNil ifTrue: [^ self].
	holder := [aClass perform: #'___dynInstVars___' env: 1] on: Error do: [:e | nil].
	(holder isKindOf: GrailClassAttrHolder) ifFalse: [^ self].
	holder dynamicInstanceVariables do: [:sym |
		(holder ___isInherited___: sym) ifFalse: [note value: sym]]
]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___numberHeldBy___: aClass [
	"int or float, for a class that stands in for one in the superclass chain of
	its Python subclasses (___rootsOfSubclassesOf___:), or for such a subclass;
	else nil."

	(aClass == AbstractPyInt or: [aClass inheritsFrom: AbstractPyInt]) ifTrue: [^ Integer].
	(aClass == AbstractPyFloat or: [aClass inheritsFrom: AbstractPyFloat]) ifTrue: [^ Float].
	^ nil

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___numberProvides___: family forClass: aClass mergingFrom: aSource [
	"Does int or float, which the MRO of aClass puts ahead of aSource, have the
	name that family spells?  Then aSource's is not merged: ``class E(float,
	Mixin)'' takes its hex() from float.

	The chain tests do not see it, for a subclass of int or float is built on a
	class that holds a number and forwards to it what it does not have.  The
	special methods it has itself, and an enum's come from Enum's rules."

	| number mro idx pyName allowed |
	number := self ___numberHeldBy___: aClass.
	number == nil ifTrue: [^ false].
	pyName := family first asString.
	((pyName beginsWith: '__') and: [pyName endsWith: '__']) ifTrue: [^ false].
	mro := [self ___mroOf___: aClass] on: Error do: [:e | e return: #()].
	idx := mro indexOf: number.
	(idx > 0 and: [idx < (mro indexOf: aSource)]) ifFalse: [^ false].
	allowed := number @env1:___grailPythonDictNames___.
	(allowed == nil or: [allowed includes: pyName]) ifFalse: [^ false].
	^ { number. number class } anySatisfy: [:side |
		family anySatisfy: [:sel | | owner |
			owner := side whichClassIncludesSelector: sel environmentId: 1.
			owner ~~ nil and: [owner ~~ Object
				and: [side isMeta not or: [owner isMeta and: [owner thisClass ~~ Object]]]]]]

]

{ #category : 'Grail-Private' }
importlib class >> ___openServerFile___: pathString mode: modeString [
	"Open a server-side file, or raise a legible error naming the path and the
	reason (issue #900).

	GsFile>>open:mode:onClient: answers NIL on failure rather than raising, so
	every unchecked send turned a missing or unreadable file into
	``a UndefinedObject does not understand #contentsAsUtf8'' one line later --
	a message naming neither the file nor the problem, and pointing at the read
	rather than at the open.

	``GsFile serverErrorString'' already includes the path (measured: ``No such
	file or directory : /x/y.py''), but the path is repeated here anyway: that
	string is whatever the server last recorded, so on a failure mode that
	leaves it empty the caller would otherwise be told nothing at all.

	Deliberately NOT guarded with ``GsFile existsOnServer:'' first: that
	predicate answers NIL rather than false on a failed probe, and a nil in an
	inlined ifTrue: is an uncatchable error 2085.  Checking the open's own
	result has no such hole, and is one round trip rather than two."

	| file |
	file := GsFile open: (self ___fsPath___: pathString) mode: modeString onClient: false.
	file isNil ifTrue: [
		| why |
		why := [GsFile serverErrorString] on: Error do: [:ex | ex return: nil].
		Error signal: 'GsFile open failed for ' , pathString printString ,
			' (mode ' , modeString printString , '): ' ,
			((why isNil or: [why isEmpty])
				ifTrue: ['no server error string available']
				ifFalse: [why])].
	^ file

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___orphanedSubmodules___ [
	"Dotted name -> module, for each submodule registerModule:with: registered
	while its parent was not in sys.modules.  A KeyValueDictionary in
	SessionTemps, as sys.modules itself is session-local.  The parent's own
	registration binds and removes its entries (___bindOrphansOf___:on:)."

	| tmps map |
	tmps := SessionTemps current.
	map := tmps at: #'GrailOrphanedSubmodules' otherwise: nil.
	map isNil ifTrue: [
		map := KeyValueDictionary new.
		tmps at: #'GrailOrphanedSubmodules' put: map].
	^ map

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___otherNameOfModule___: aModule besides: moduleName [
	"A name other than moduleName that sys.modules holds aModule under, or nil:
	what a warm bind can import to find the module a body replaced its own
	entry with.  Not ``__main__'', which names a different script in each
	session, and not for None, which sys.modules holds under every blocked
	name."

	aModule == None ifTrue: [^ nil].
	self @env1:modules keysAndValuesDo: [:k :v |
		(v == aModule and: [k ~= moduleName and: [k ~= '__main__']])
			ifTrue: [^ k asString]].
	^ nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___ownMethodTable___: aTableSelector of: aClass [
	"The class-side per-method table aTableSelector that aClass's OWN body
	compiled, or nil.  The code table through its per-session memo, so a method's
	__code__ is the same object each time it is asked for.  A table that cannot be
	built reads as absent: this runs while a stack is being reported.

	Not a COPY: ___mergeSecondaryBases___: copies a second base's class-side
	methods onto the class, the tables among them, and that copy describes the
	base's defs.  Taken for the class's own, it put the class where the method
	was not defined, so ``class D(A, B)'' found none of B's parameter defaults,
	which are kept on B."

	"Compiled in environment 1: an env-0 probe would never see it."
	(aClass class includesSelector: aTableSelector environmentId: 1) ifFalse: [^ nil].
	(aClass class categoryOfSelector: aTableSelector environmentId: 1)
		== #'Grail-MI-Inherited' ifTrue: [^ nil].
	^ [aTableSelector == #'___methodCodeTable___'
			ifTrue: [aClass @env1:___grailMethodCodeTable___]
			ifFalse: [aClass perform: aTableSelector env: 1]]
		on: AbstractException do: [:ex | ex return: nil]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___pendingBodyRecordsOf___: aModuleName [
	"The records aModuleName's running body is building
	(___beginBodyRecordsOf___:), registry key -> record, or nil when its body
	is not running in this session."

	| pend entry |
	pend := SessionTemps current at: #'GrailPendingBodyRecords' otherwise: nil.
	pend isNil ifTrue: [^ nil].
	entry := pend at: aModuleName asString otherwise: nil.
	entry isNil ifTrue: [^ nil].
	^ entry at: 2

]

{ #category : 'Grail-Persistent State' }
importlib class >> ___persistentModuleState___ [
	"Committed (module dotted-name -> (global-name -> value)) store backing
	the ``__persistent__ = [...]'' module marker
	(docs/Persistent_Modules_and_Classes.md par.6).  Module globals are
	session-local by default; a name listed in a module's ``__persistent__''
	list is bound from here on import and flushed back here by
	gemstone.system.commit().  Lazily created in the current transaction;
	persists only when the developer / deploy action commits.  Concurrency
	is the developer's concern: Grail imposes no RC* policy -- a plain
	shared value that conflicts is the signal to choose a conflict-safe one."

	| store |
	store := self ___grailNamespace___ at: #'GrailPersistentModuleState' otherwise: nil.
	store isNil ifTrue: [
		store := KeyValueDictionary new.
		self ___grailNamespace___ at: #'GrailPersistentModuleState' put: store].
	^ store

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___popInitializingModule___ [
	"The body on top of the stack has finished.  Once it is no longer running at
	all -- a re-entrant import of a module can push it twice -- what it recorded
	is committed (___endBodyRecordsOf___:)."

	| stack finished |
	stack := self ___initializingModuleStack___.
	stack @env0:isEmpty ifTrue: [^ self].
	"The last module body to finish: put back what D15 set aside, while
	reads still answer the objects' own."
	(self ___aModuleBodyIsBuilding___ and: [
		stack @env0:size @env0:= 1 or: [
			(stack @env0:at: stack @env0:size @env0:- 1) @env0:asString @env0:= '__main__']])
		ifTrue: [self ___sessionLocalBuildEnds___].
	finished := stack @env0:removeLast.
	(stack @env0:anySatisfy: [:each | each @env0:= finished])
		ifFalse: [self @env0:___endBodyRecordsOf___: finished]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___previousBuiltClass___: aName module: aModuleName parent: aParent [
	"The class a PREVIOUS build of aModuleName made by a call named aName, found
	without a key: for a module committed by a Grail that recorded none
	(before #1802), so the first upgrade from it keeps the class too, as every
	later one does through the key (___builtSubclassOf:...).

	A rebuild runs the body over the committed instance's old globals, so at the
	claim the global aName still names the previous build's class -- ``Pair =
	namedtuple('Pair', ...)'', ``Built = type('Built', ...)'', and the namedtuple
	``class TP(typing.NamedTuple)'' is bound to.  For ``class Span(namedtuple(
	'Span', ...))'' the global is the subclass, and the namedtuple its
	superclass.  A candidate must be COMMITTED (never something this run made),
	be named aName, have aParent as its superclass, and not be a class
	statement's own class -- in the canonical class set -- unless a metaclass
	built it.  Anything else answers nil, and the class is minted."

	| inst g |
	inst := self ___canonicalModules___ at: aModuleName asString otherwise: nil.
	(inst isNil or: [inst isCommitted not]) ifTrue: [^ nil].
	g := [inst @env1:___pyAttrLoad___: aName asString asSymbol]
		on: AbstractException do: [:ex | ex return: nil].
	(g isKindOf: Behavior) ifFalse: [^ nil].
	{ g. g superclass } do: [:c |
		((c isKindOf: Behavior)
			and: [c isCommitted
			and: [c superclass == aParent
			and: [([(c @env1:___pyAttrLoad___: #'__name__') asString = aName asString]
					on: AbstractException do: [:ex | ex return: false])
			and: [((self ___canonicalClassKnown___: c) not
				or: [self ___isMetaclassBuilt___: c])]]]])
					ifTrue: [^ c]].
	^ nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___previousGenericClass___: aName module: aModuleName parent: aParent [
	"The class a previous build of aModuleName made for a module-level ``class
	aName[T]'', found without a key: for a module committed by a Grail that
	recorded none (before #2509), so that the first upgrade from it keeps the
	class, and the instances stored of it, as every later one does by the key.

	A rebuild runs the body over the committed module's old globals, so the
	global aName still names that class.  It must be committed, descend from the
	same parent, and have type parameters, which no class recorded without a key
	has unless its statement did.  Anything else answers nil, and the class is
	minted."

	| inst g |
	inst := self ___canonicalModules___ at: aModuleName asString otherwise: nil.
	(inst isNil or: [inst isCommitted not]) ifTrue: [^ nil].
	g := [inst @env1:___pyAttrLoad___: aName asString asSymbol]
		on: AbstractException do: [:ex | ex return: nil].
	((g isKindOf: Behavior)
		and: [g isCommitted
		and: [g superclass == aParent
		and: [(self ___canonicalClassKnown___: g) not
		and: [(g includesSelector: #'___pyTypeBuiltClass___' environmentId: 1) not]]]])
			ifFalse: [^ nil].
	^ [((g @env1:___pyAttrLoad___: #'__type_params__') size > 0
			and: [(g @env1:___pyAttrLoad___: #'__name__') asString = aName asString
			and: [(g @env1:___pyAttrLoad___: #'__module__') asString = aModuleName asString]])
				ifTrue: [g] ifFalse: [nil]]
		on: AbstractException do: [:ex | ex return: nil]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___primaryChainProvides___: aSelector forClass: aClass [
	^ self ___primaryChainProvides___: aSelector forClass: aClass mergingFrom: nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___primaryChainProvides___: aSelector forClass: aClass mergingFrom: aSource [
	"True if aSelector is defined on aClass or any superclass in its
	primary chain, EXCLUDING the universal roots (PythonInstance /
	Object) — those defaults must be overridable by a secondary base.
	Used by ___mergeSecondaryBases___ to decide what to inherit.

	BY PYTHON NAME up the ancestors that PRECEDE aSource in the MRO.  A Python
	class has ONE attribute per name, and the arity it compiles to is Grail's
	detail: dict supplies ``__iter__'' as the unary selector (on
	KeyValueDictionary), while collections.abc's abstract ``def __iter__(self)''
	compiles to the varargs ``___iter__:kw:''.  Asking for the exact selector
	found no ``___iter__:kw:'' and copied the abstract one onto ``class S(dict,
	MutableMapping)'', where ABCMeta then refused to instantiate Flask's
	NullSession for abstract __iter__ and __len__.

	...but only up to the first class aSource ALSO inherits from.  Such a shared
	ancestor comes AFTER aSource in the MRO, so what it defines is exactly what
	aSource is entitled to override: in test_enum's ``class JobStatus(
	CaseInsensitiveStrEnum, LenientStrEnum)'', LenientStrEnum's ``__init__''
	precedes str's and Enum's, and asking the whole chain by name lost it.
	aSource nil means no stop, the old unbounded walk.

	aClass's own dictionary is asked EXACTLY: it is where this merge is writing
	its copies, one selector at a time, and asked by name the first arity
	copied (``_register:kw:'') refused the rest -- the varargs forwarder then
	performed a fixed selector that never arrived.

	THE C TYPE a class is built on is asked itself, in ShimForeignSubclass's
	place.  That class forwards every operator there is, so a mixin's __len__
	was refused for numpy.float64, which has no length; and it names none of the
	type's methods, so a mixin's conjugate() was copied over float64's.

	AND ONLY AN ANCESTOR THE MRO PUTS BEFORE aSource COUNTS AT ALL.  The shared-
	ancestor rule above went from ``by name'' to ``by exact selector'' and no
	further, so an ancestor that comes after aSource in aClass's MRO still
	blocked a copy of the very same selector.  pytest's collectors are that
	shape:

	    class PyCollector(Mixin, Collector): def collect(self) ...
	    class Module(File, PyCollector)    -- File -> FSCollector -> Collector

	The MRO is Module, File, FSCollector, PyCollector, Mixin, Collector, ...,
	so ``Module().collect()'' is PyCollector's.  But the primary chain reaches
	Collector, which defines ``collect'' too, so the copy was refused and the
	abstract Collector.collect answered (#1454).  The C3 linearization is
	registered before this merge runs (___registerBases___:), so ask it: a
	primary-chain ancestor positioned AFTER aSource does not provide the name as
	far as aClass is concerned.  When either class is missing from the
	linearization the rules above decide, as before.

	Only for an ancestor written in PYTHON (ClassDefAst's ___pyDefinedClass___
	marker, on the class itself) -- or a built-in EXCEPTION, whose Smalltalk
	classes are CPython's own single-inheritance chain, so the linearization is
	exact for them too.  Without that, ``class NewFirst(WithNew, WithInit)''
	over OSError never got WithInit's __init__: BaseException's own
	``___init__:kw:'' blocked the copy, where CPython's MRO puts BaseException
	after WithInit (test_exception_hierarchy test_init_new_overridden).  The linearization is exact for those, being
	built from class statements; for Grail's Smalltalk-written stand-ins it is
	not -- ``class HelloEnum(EnumMixin, StrEnum)'' linearizes as HelloEnum,
	EnumMixin, Enum, StrEnum, str where CPython has StrEnum, str, ReprEnum,
	Enum -- and trusting it there copied Enum's __eq__ over str's, so
	``HelloEnum.eight == '8''' went False (test_enum test_strenum).

	And for a built-in COLLECTION -- dict, list, set, frozenset, tuple, str,
	bytes, bytearray -- whose Smalltalk classes are one class to Python: dict is
	PyDict and the kernel dictionaries above it, KeyValueDictionary chief among
	them, with nothing between it and object.  Only the class the Python name is
	bound to is IN the linearization, so the kernel classes carrying the
	built-in's methods were never found there and always blocked: a base
	written left of a dict storage base lost every name dict has.  ``class C(Sized,
	OrderedDict)'' ran OrderedDict's __init__ with Sized's argument
	(test_ordered_dict's PySimpleLRUCacheTests), and ``class
	ImmutableDict(ImmutableDictMixin, dict)'' stayed mutable.  So each of them
	stands where dict does (___builtinIndexOf___:in:).  Safe only because dict's
	own methods do not dispatch to the names a mixin now overrides:
	KeyValueDictionary >> ___pyUpdate___: says so for its initialiser.  dict
	alone had this at first, and ``class T(Mixin, list)'' ran list's methods for
	every name the two share (#2832).

	And for io.BytesIO and io.StringIO, each one Smalltalk class directly under
	Object, so the linearization is exact for them as well.  test_io's ``class
	CMockFileIO(MockFileIO, io.BytesIO)'' got MockFileIO's varargs ``_read:kw:''
	but no ``read:'' forwarder into it, so ``m.read(2)'' ran BytesIO's read and
	the mock never saw it."

	| walker family mro sourceIdx |
	family := self ___pythonNameFamilyOf___: aSelector.
	mro := (aSource isKindOf: Behavior)
		ifTrue: [[self ___mroOf___: aClass] on: Error do: [:e | e return: #()]]
		ifFalse: [#()].
	sourceIdx := mro indexOf: aSource.
	(family size > 1 and: [sourceIdx > 0
		and: [self ___numberProvides___: family forClass: aClass mergingFrom: aSource]])
			ifTrue: [^ true].
	walker := aClass.
	[(walker ~~ nil) and: [(walker ~~ PythonInstance) and: [walker ~~ Object]]]
		whileTrue: [
		| md |
		(walker == ShimForeignSubclass and: [family size > 1]) ifTrue: [
			^ self ___foreignBaseProvides___: family first forClass: aClass mergingFrom: aSource].
		md := walker methodDictForEnv: 1.
		md ~~ nil ifTrue: [ | has |
			"A PROTOCOL FORWARDER on an ancestor is not a method that ancestor
			defines: it stands for a function ASSIGNED to the name
			(object >> ___grailInstallProtocolForwarder___:value:), which this
			merge never counted when it was only a holder entry.  Counting the
			forwarder stopped Enum's __repr__ being copied over a @dataclass
			mixin's generated one -- ``<Creature.DOG: CreatureDataMixin(...)>''."
			has := [:sel | (md includesKey: sel)
				and: [(walker categoryOfSelector: sel environmentId: 1)
					~= #'Grail-Protocol Forwarders']].
			(walker == aClass
				ifTrue: [md includesKey: aSelector]
				ifFalse: [
					(((aSource isKindOf: Behavior)
						and: [aSource == walker or: [aSource inheritsFrom: walker]])
							ifTrue: [has value: aSelector]
							ifFalse: [family anySatisfy: [:sel | has value: sel]])
						and: [(sourceIdx > 0
							and: [((mro indexOf: walker) > sourceIdx
								and: [(walker includesSelector: #'___pyDefinedClass___' environmentId: 1)
									or: [walker == BaseException or: [(walker inheritsFrom: BaseException)
									or: [walker == BytesIO or: [walker == StringIO]]]]])
							or: [(self ___builtinIndexOf___: walker in: mro) > sourceIdx]]) not]])
					ifTrue: [^ true]].
		walker := walker superClass
	].
	^ false

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___pushInitializingModule___: aName [
	"Also the point at which the module's PREVIOUS body execution is superseded,
	so the subclass registrations it made are taken back -- see
	___forgetSubclassesFromModule___:.  Here rather than in
	___resetMintedThisLoad___:, which is the natural sibling, because that one
	only runs when canonical classes are enabled and this must run always."

	| building |
	self @env0:___forgetSubclassesFromModule___: aName @env0:asString.
	self @env0:___beginBodyRecordsOf___: aName @env0:asString.
	self @env0:___markBodyClassAttrsReplayed___: aName @env0:asString.
	module @env0:___forgetSessionGlobalsOf___: aName @env0:asString.
	building := self ___aModuleBodyIsBuilding___.
	self ___initializingModuleStack___ @env0:addLast: aName @env0:asString.
	(building not and: [self ___aModuleBodyIsBuilding___])
		ifTrue: [self ___sessionLocalBuildBegins___]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___pythonBasesOf___: aClass [
	"The registered TRUE bases of a multiple-inheritance class, or nil
	for unregistered (single-inheritance) classes."

	| entry |
	entry := self ___miRegistry___ at: aClass otherwise: nil.
	^ entry ifNil: [nil] ifNotNil: [entry at: 1]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___pythonFilenameOf___: aCodeFilename [
	"The str Python sees for aCodeFilename, a filename as compiled into code:
	the __file__ of the module, where that holds surrogate escapes and so could
	not be compiled in (___codeFilenameOf___:, #3553).  Any other filename is
	its own answer.

	A file really named with the text ``\udcff'' has the same code form as one
	named with the byte.  It is misread only in a session that has loaded
	both."

	| known |
	known := SessionTemps current at: #'___grailSurrogateFilenames___' otherwise: nil.
	known isNil ifTrue: [^ aCodeFilename].
	(aCodeFilename isKindOf: CharacterCollection) ifFalse: [^ aCodeFilename].
	^ known at: aCodeFilename asString otherwise: aCodeFilename

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___pythonNameFamilyOf___: aSelector [
	"Every selector the Python name behind aSelector compiles to -- the unary
	``n'', the keyword forms ``n:'' .. ``n:_:_:_:_:_:'', and the varargs
	``_n:kw:'' -- or just aSelector itself when it is Grail plumbing (a name
	beginning with three underscores) rather than a Python name."

	| s pyName |
	s := aSelector asString.
	pyName := ((s size > 4) and: [(s endsWith: ':kw:') and: [(s at: 1) == $_]])
		ifTrue: [s copyFrom: 2 to: s size - 4]
		ifFalse: [(s indexOf: $:) > 0
			ifTrue: [s copyFrom: 1 to: (s indexOf: $:) - 1]
			ifFalse: [s]].
	((pyName size >= 3) and: [(pyName copyFrom: 1 to: 3) = '___'])
		ifTrue: [^ Array with: aSelector].
	^ Array new: 0 streamContents: [:out | | sel |
		out nextPut: pyName asSymbol.
		sel := pyName , ':'.
		out nextPut: sel asSymbol.
		1 to: 5 do: [:i |
			sel := sel , '_:'.
			out nextPut: sel asSymbol].
		out nextPut: ('_' , pyName , ':kw:') asSymbol]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___pythonNameForSelector___: aSelector [
	"The bare Python name a compiled selector came from, or nil if it is not a
	shape this mapping covers.  Used by ___copyDecoratorRebinding___ to find the
	class-attribute holder key for a method it is copying.

	A property accessor's private name counts as the property's: the holder keeps
	a decorated property under ``x'', and its methods are ``___propGetter_x'' and
	``___propSetter_x:'' (UnboundMethod class >> ___writtenNameOf___:).

	The three shapes ClassDefAst emits, and only these:
	  * ``foo''        -- ``def foo(self)'', the sole unary case  -> foo
	  * ``foo:_:''     -- fixed-arity, simple positional params   -> foo
	  * ``_foo:kw:''   -- varargs (defaults / *args / **kwargs)   -> foo

	The varargs form is the one that needs care: its leading underscore is added
	by codegen, so it must be stripped -- but ONLY for that form.  ``def _foo
	(self, a)'' is a genuinely underscore-prefixed name compiling to the
	fixed-arity ``_foo:'', where stripping would answer ``foo'' and copy a
	rebinding onto the wrong attribute.  Keying the strip to the ``:kw:'' suffix
	keeps the two apart, and round-trips ``__init__'' (``___init__:kw:'') too."

	| s idx |
	s := aSelector asString.
	idx := s indexOf: $:.
	idx = 0 ifTrue: [^ (UnboundMethod ___writtenNameOf___: s) asSymbol].
	((s size > 4) and: [(s copyFrom: s size - 3 to: s size) = ':kw:'])
		ifTrue: [
			((s at: 1) == $_ and: [idx > 2]) ifFalse: [^ nil].
			^ (UnboundMethod ___writtenNameOf___: (s copyFrom: 2 to: idx - 1)) asSymbol].
	idx < 2 ifTrue: [^ nil].
	^ (UnboundMethod ___writtenNameOf___: (s copyFrom: 1 to: idx - 1)) asSymbol

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___pythonNameOf___: aClass [
	"aClass's Python __name__, or ``?'' when it cannot answer one, as CPython's
	class_name falls back."

	^ [(aClass @env1:___pyAttrLoad___: #'__name__') asString]
		on: Error do: [:ex | ex return: '?']

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___pythonSubclassesOf___: aClass [
	"aClass's direct subclasses, in name order, from the two registries a Python
	class is found in -- under its primary root, and by its record for any other
	base.  Not functools >> ___pyDirectSubclassesOf___:, which also scans the
	symbol dictionaries for Smalltalk-written classes: that is slow, and no
	class it finds there can be below a class whose __bases__ are assigned."

	| out |
	out := OrderedCollection new.
	(self ___registeredSubclassesOf___: aClass) do: [:sub |
		(out includesIdentical: sub) ifFalse: [out add: sub]].
	self ___miRegistry___ keysAndValuesDo: [:sub :entry |
		(((entry at: 1) includesIdentical: aClass) and: [(out includesIdentical: sub) not])
			ifTrue: [out add: sub]].
	^ (out asSortedCollection: [:a :b |
		(self ___pythonNameOf___: a) asString <= (self ___pythonNameOf___: b) asString]) asArray
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___pythonThreadOf___: aProcess [
	"The GsProcess that is aProcess's Python THREAD.  A generator (or
	coroutine) body runs on a process of its own, but in Python it runs on the
	thread that resumed it -- whose process is blocked in that resume while
	the body runs.  So the answer follows each generator body to its current
	resumer until it reaches a process that is no generator's body
	(PythonGenerator >> _forkBody stamps the process).

	Without this, a generator in a module's own body that imported the module
	-- pickle.loads of a class defined there, from a generator expression --
	found the module owned by ANOTHER process, the one running the body, and
	waited for it forever: that process was waiting for the generator."

	| p gen hops |
	p := aProcess.
	hops := 0.
	[hops < 64
		and: [(gen := p environmentAt: #'GrailPyGenerator' ifAbsent: [nil]) ~~ nil
		and: [gen ___consumerProcess___ ~~ nil]]]
			whileTrue: [
				p := gen ___consumerProcess___.
				hops := hops + 1].
	^ p

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___rebuildCarriedSubmodule___: aDottedName [
	"Load the stale carried submodule aDottedName through the ordinary path --
	see ___refreshCarriedSubmodulesOf___:named:, which says why a failure is
	dropped here.

	Parents first, as an import of the dotted name would: a stale ``pkg.sub.mod''
	reached through a current ``pkg.sub'' that this session has not imported
	binds ``pkg.sub'' too, rather than registering a module whose package is
	missing from sys.modules.  Binding a parent judges what it carries, so the
	leaf may be loaded by then; each step looks first."

	| prefix subPath |
	[prefix := nil.
	($. split: aDottedName) do: [:part |
		prefix := prefix isNil ifTrue: [part] ifFalse: [prefix , '.' , part].
		(self @env1:lookupModule: prefix) isNil ifTrue: [
			subPath := self @env1:___moduleNameToPath___: prefix.
			subPath isNil ifTrue: [^ self].
			self loadModuleFromPath: subPath name: prefix]]]
		on: AbstractException do: [:ex |
			((ex isKindOf: Notification) or: [ex isKindOf: AlmostOutOfStackError])
				ifTrue: [ex pass].
			ex return: nil]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___rebuildStaleLazyBind___: aName instance: anInstance [
	"Rebuild the stale committed module aName, which committed code reached
	without importing it (___canonicalInstanceForModuleClass___:), into its
	committed instance anInstance, and answer it -- or refuse with an
	ImportError when the rebuild fails (issue #1805).

	WHY A REBUILD AND NOT A REFUSAL.  The lazy bind stands in for the import
	the committed code's own module made when it was deployed, so it does
	what that import would do in this session: an import of a stale module
	rebuilds it in place (par.4.4), and so does binding a package that carries
	a stale submodule (___refreshCarriedSubmodulesOf___:named:).  Refusing
	instead would turn an install whose redeploy was skipped into a failure at
	every first touch -- every request a deployed application serves -- for a
	module the new runtime builds perfectly well.  The cost is the cost any
	import of a stale module already has: the rebuild writes in this
	transaction (par.8.1), so ``with gemdb.transaction():'' after it refuses
	as it would after the import, and a commit publishes the rebuild, after
	which no session rebuilds it again.  The way to avoid both is the one
	install.sh takes: scripts/redeployModules.gs.

	WHY A REFUSAL WHEN IT FAILS.  The previous build's code against the
	current runtime is what this exists to stop serving, and a failed
	rebuild leaves nothing better.  The ImportError names the module and the
	failure.  The loader has already taken the half-built module out of
	sys.modules and put its old hash back, so the next touch tries again and
	is refused again, rather than being served the stale build.

	Through the ordinary path, parents first, as ___rebuildCarriedSubmodule___:
	does: ``pkg.mod'' reached with ``pkg'' unimported imports ``pkg'' too, and
	binding a package judges what it carries, so the leaf may be loaded by
	then; each step looks first.  Each from the file it was deployed from.

	RE-ENTRY.  The loader adopts the instance as the session singleton before
	the body runs, so the body's own reads never come back here.  Anything
	that reaches this module's ``instance'' before that, while it is being
	rebuilt, is answered the committed instance being rebuilt rather than
	starting a second rebuild of it."

	| inProgress prefix failure result |
	inProgress := SessionTemps current at: #'GrailLazyRebuilding' ifAbsentPut: [Set new].
	(inProgress includes: aName) ifTrue: [
		anInstance class ___adoptInstance___: anInstance.
		^ anInstance].
	inProgress add: aName.
	result := [[prefix := nil.
		($. split: aName) inject: nil into: [:loaded :part | | path |
			prefix := prefix isNil ifTrue: [part] ifFalse: [prefix , '.' , part].
			(self @env1:lookupModule: prefix)
				ifNil: [
					path := (self ___deployedSourcePathOf___: prefix)
						ifNil: [self @env1:___moduleNameToPath___: prefix].
					path isNil ifTrue: [
						ImportError @env1:___signal___: 'no source file for ''' , prefix , ''''].
					self loadModuleFromPath: path name: prefix]
				ifNotNil: [:m | m]]]
		on: AbstractException do: [:ex | | text |
			((ex isKindOf: Notification) or: [ex isKindOf: AlmostOutOfStackError])
				ifTrue: [ex pass].
			text := [ex messageText] on: Error do: [:e | e return: nil].
			failure := ex class name asString
				, (text isNil ifTrue: [''] ifFalse: [': ' , text asString]).
			ex return: nil]]
		ensure: [inProgress remove: aName ifAbsent: []].
	failure isNil ifTrue: [^ result].
	^ ImportError @env1:___signal___: 'module ''' , aName ,
		''' is deployed but stale -- built under an earlier install of Grail, or its source or a module it imports has changed since -- and rebuilding it where this session first reached it failed with ' ,
		failure ,
		'. Its previous build is not run against the current runtime. Import it to see the full error; scripts/redeployModules.gs rebuilds every stale deployed module.'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___recordBodyClassAttr___: aClass name: aSym value: aValue [
	"Remember, COMMITTED, a class-attribute store a module BODY made on a
	canonical class -- one object >> ___classAttrOverlayStore___:name:value:
	routed into this session's overlay.

	That routing is right for runtime mutation and wrong for a module body,
	whose stores are part of what importing the module MEANS.  A session that
	binds the deployed module does not run the body, so the store never
	happened there.  typing is the case that showed it:

	    ByteString = _DeprecatedGenericAlias(collections.abc.ByteString, 0,
	                                         removal_version=(3, 17))

	_BaseGenericAlias.__setattr__ forwards ``self._removal_version = ...'' to
	the ORIGIN, collections.abc.ByteString -- already canonical -- so it went
	to the deploy session's overlay, and every later session's
	``isinstance(b'', typing.ByteString)'' raised AttributeError
	(test_typing's CollectionsAbcTests.test_bytestring, once deployFrameworks
	had run).  This is the write side docs/Persistent_Modules_and_Classes.md
	par.4.3 records as open: record what the body did, replay it on bind
	(___restoreAllBodyClassAttrs___).

	PLAIN DATA, or an instance of a class the same body defined that holds
	only such data (___isReplayableBodyValue___:of:, #3068), and not abc's
	cache stamps.  The record commits with the deployment, and a body can hang
	anything on a class -- a lock, a socket, a cache of session objects --
	that must not be swept into a commit.
	Anything else stays exactly as before: session-local, gone on bind.

	Keyed by the module whose body made the store, and superseded when that
	body runs again (___beginBodyRecordsOf___:), as the direct-metaclass record
	is."

	| origin inner attrs |
	origin := self ___initializingModuleName___.
	origin isNil ifTrue: [^ self].
	(self ___isSessionLocalModule___: origin) ifTrue: [^ self].
	(self ___isReplayableBodyValue___: aValue of: origin) ifFalse: [^ self].
	"abc's cache bookkeeping (``_abc_negative_cache_version'' and friends) is
	not a definition: the version stamps a WeakSet cache that is not
	replayable, and a stamp replayed without its cache would vouch for a
	cache this session never built."
	((aSym asString size >= 5) and: [(aSym asString copyFrom: 1 to: 5) = '_abc_'])
		ifTrue: [^ self].
	inner := self ___bodyRecord___: #'GrailCanonicalBodyClassAttrs' of: origin.
	inner isNil ifTrue: [
		inner := IdentityKeyValueDictionary new.
		self ___bodyRecord___: #'GrailCanonicalBodyClassAttrs' of: origin put: inner].
	attrs := inner at: aClass otherwise: nil.
	attrs isNil ifTrue: [
		attrs := KeyValueDictionary new.
		inner at: aClass put: attrs].
	attrs at: aSym asSymbol put: aValue

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___recordBodyDeletedDef___: aSym of: aModule [
	"Remember, COMMITTED, that aModule's body deleted its own top-level def aSym
	(module >> ___deleteOwnDef___:), so a session that BINDS the deployed module
	-- and so never runs the body -- hides the name too
	(___restoreAllBodyDeletedDefsIn___:).  pickletools defines, calls and
	deletes assure_pickle_consistency at deploy; without the record every later
	session's pickletools still had it (test_pickletools test__all__).

	The same shape as ___recordBodyClassAttr___:name:value:: an RcKeyValueDictionary
	in the module's namespace, keyed by the module's name, superseded when that
	body runs again (___beginBodyRecordsOf___:), and never for a session-local
	module (``__main__''), which nothing binds.  The value is the module and the
	names it deleted: the module is the committed instance a bind adopts, and the
	session tombstone is keyed by that identity."

	| origin rec |
	origin := self ___initializingModuleName___.
	origin isNil ifTrue: [^ self].
	(self ___isSessionLocalModule___: origin) ifTrue: [^ self].
	rec := self ___bodyRecord___: #'GrailCanonicalBodyDeletedDefs' of: origin.
	(rec isNil or: [(rec at: 1) ~~ aModule]) ifTrue: [
		rec := Array with: aModule with: IdentitySet new.
		self ___bodyRecord___: #'GrailCanonicalBodyDeletedDefs' of: origin put: rec].
	(rec at: 2) add: aSym asSymbol

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___recordBodyNamesOf___: aModuleName instance: aModule ast: moduleAst rebound: rebound [
	"Record the globals this build of aModuleName bound, for the next rebuild
	(___canonicalBodyNames___): the names its statements bind, and what its
	body stored -- every global the module holds after a fresh build
	(rebound nil), the stores the body made after a rebuild in place (rebound,
	which leaves out a global something else stored into the module before).
	A dunder is recorded only when a statement binds it (``__all__ = ...''):
	the build itself stores others."

	| names stored |
	names := self ___bodyBoundNamesOf___: moduleAst functions: #().
	rebound isNil
		ifTrue: [
			stored := aModule ___storedGlobalPairs___.
			1 to: stored size by: 2 do: [:i | | n |
				n := (stored at: i) asSymbol.
				((self ___isDunderName___: n) not
					and: [self ___isLeftoverGlobalName___: n value: (stored at: i + 1) in: aModuleName])
						ifTrue: [names add: n]]]
		ifFalse: [
			rebound do: [:n |
				((self ___isDunderName___: n) not
					and: [self ___isLeftoverGlobalName___: n value: nil in: aModuleName])
						ifTrue: [names add: n]]].
	self ___canonicalBodyNamesForWrite___ at: aModuleName asString put: names asArray.
	^ names

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___recordDepsOf___: aName srcHash: srcHash names: importedNames changed: aBoolean [
	"After aName's body ran to completion: record what it imported, with each
	dependency's build generation, and aName's own generation, in-transaction
	(import never commits).

	THE GENERATION CHANGES ONLY WHEN THE BUILD WAS CAUSED BY A CHANGE
	(aBoolean): a first build, a new source hash, or a dependency that had
	changed.  A re-run of a module that was already current -- a session
	re-executing a module it has not committed, deployFrameworks loading a
	closure member a second time by name -- keeps the generation it had.
	Recomputing it from the inputs on every build was measured to churn:
	inside an import cycle the inputs depend on build ORDER (a dependency
	still executing is left out, below), so the second build of werkzeug.http
	got a different value from the first, and 46 of 156 freshly deployed
	modules read as stale in every later session.

	NOR DOES A BUILD WHOSE INPUTS ARE THE RECORDED ONES -- the same source
	hash, the same dependencies at the same generations, under the same
	runtime generation -- even though it counts as a change.  That is an
	un-registered module (deployFrameworks did it to itertools, threading, re
	and dataclasses before #2938: it dropped their instance and hash so the
	suite could reset them, and kept this record), imported again: with no hash it is a first build, so it used to
	get a new generation every time.  random records itertools, so a
	framework deploy that re-imported itertools before importing random
	rebuilt random under a new generation, and every deployed module that had
	recorded the old one -- werkzeug.test, so all of flask -- read as stale
	in the next session, which rebuilt them and moved random again: the
	Flask deploy acceptance's warm bind wrote 5,739 objects.  The source hash
	is kept in the fourth slot for this comparison; a record without one
	moves, once.

	A dependency still executing -- an ancestor on the collector stack, i.e.
	a circular import -- is left out: it has no final generation yet."

	| inProgress seen deps rec gen stream runtimeGen |
	inProgress := Set new.
	self ___depCollectorStack___ do: [:e | inProgress add: (e at: 1)].
	seen := Set new.
	deps := OrderedCollection new.
	"Sorted, so the record does not depend on import order."
	((importedNames ifNil: [#()]) collect: [:n | n asString]) asSortedCollection do: [:ns | | g |
		((ns = aName asString) or: [(seen includes: ns) or: [inProgress includes: ns]]) ifFalse: [
			seen add: ns.
			g := self ___recordedGenerationOf___: ns.
			g isNil ifFalse: [deps add: { ns . g }]]].
	rec := self ___canonicalModuleDeps___ ifNotNil: [:reg | reg at: aName asString otherwise: nil].
	runtimeGen := UserGlobals at: #'GrailRuntimeGeneration' otherwise: 0.
	(rec notNil and: [aBoolean not or: [
			rec size >= 4
				and: [(rec at: 4) = srcHash
				and: [(rec at: 3) = runtimeGen
				and: [(rec at: 2) = deps asArray]]]]])
		ifTrue: [gen := rec at: 1]
		ifFalse: [
			"Deterministic in its inputs, so two sessions rebuilding the same
			change agree; the previous generation is one of them, so a rebuild
			always moves it."
			stream := WriteStream on: String new.
			stream nextPutAll: srcHash asString; nextPut: $|.
			rec isNil ifFalse: [stream nextPutAll: (rec at: 1) asString].
			deps do: [:pair | stream nextPut: $|; nextPutAll: (pair at: 1); nextPut: $=; nextPutAll: (pair at: 2) asString].
			gen := stream contents sha1Sum].
	"The third slot is the runtime generation it was built under: an install
	moves that, and ___isCurrentModule___: then reads the module as stale.  The
	fourth is the source hash it was built from (above)."
	self ___canonicalModuleDepsForWrite___
		at: aName asString
		put: { gen . deps asArray . runtimeGen . srcHash }.
	"Built here, so current for the rest of the session; and every OTHER
	module's verdict may have depended on the old version."
	SessionTemps current removeKey: #'GrailModuleCurrency' ifAbsent: [].
	self ___currencyMemo___ at: aName asString put: true.
	^ gen

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___recordDirectMetaclass___: aClass meta: aMetaclass [
	"Remember, COMMITTED, that aClass -- built by a DIRECT metaclass call while
	a module body runs -- is an instance of aMetaclass.

	A class statement's metaclass is persisted by ___canonicalClassRegister___,
	but a class minted by ``type.__new__(M, name, bases, ns)'' or ``M(name,
	bases, ns)'' passes through no class statement.  typing mints the two roots
	its class syntax hangs off exactly that way:

	    _NamedTuple = type.__new__(NamedTupleMeta, 'NamedTuple', (), {})
	    _TypedDict = type.__new__(_TypedDictMeta, 'TypedDict', (), {})

	The metaclass record is session-local, so once typing was deployed a later
	session saw _TypedDict with no metaclass: ``class Movie(TypedDict)'' never
	ran _TypedDictMeta, ``total=False'' reached __init_subclass__ as a stray
	keyword, and every jinja2 Token -- a NamedTuple -- lost its fields.

	Keyed by the module whose body made the call, and superseded when that
	body runs again (___beginBodyRecordsOf___:), so a rebuild re-records what
	it mints rather than accumulating the classes it superseded."

	| origin inner |
	origin := self ___initializingModuleName___.
	origin isNil ifTrue: [^ self].
	((aClass isKindOf: Behavior) and: [aMetaclass isKindOf: Behavior]) ifFalse: [^ self].
	inner := self ___bodyRecord___: #'GrailCanonicalDirectMetaclasses' of: origin.
	inner isNil ifTrue: [
		inner := IdentityKeyValueDictionary new.
		self ___bodyRecord___: #'GrailCanonicalDirectMetaclasses' of: origin put: inner].
	inner at: aClass put: aMetaclass

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___recordedFunctionHandleOf___: aModule selector: aSymbol [
	"The handle aModule's build recorded for its function aSymbol
	(___recordFunctionHandlesOf___:name:), or nil.  BoundMethod's per-session
	intern asks this on a MISS for a module receiver, so a session's first
	``m.f'' answers the handle the deploy committed -- the very object any
	module built against m captured -- instead of minting one of its own
	(#3033).  Asked once per (module, name) per session.

	The running body's own record first, while it has one: it is what this
	session's build handed out.  Then the committed one, in each namespace the
	session reads and each it adopted a module from.  An entry counts only if
	its receiver IS aModule: a record left by a module since forgotten and
	built anew, or one under the same name in another namespace, names a
	different instance and is passed over.

	PEEKS every registry and writes nothing: a read leaves nothing to commit
	(#851)."

	| modName found look temps app |
	modName := aModule at: #'__name__' otherwise: nil.
	modName isNil ifTrue: [^ nil].
	modName := modName asString.
	look := [:rec |
		(found isNil and: [rec isKindOf: AbstractDictionary]) ifTrue: [
			(rec at: aSymbol otherwise: nil) ifNotNil: [:h |
				((h isKindOf: BoundMethod) and: [h receiver == aModule])
					ifTrue: [found := h]]]].
	(self ___pendingBodyRecordsOf___: modName) ifNotNil: [:recs |
		look value: (recs at: #'GrailCanonicalFunctionHandles' otherwise: nil)].
	found isNil ifFalse: [^ found].
	temps := SessionTemps current.
	app := temps at: #'GrailCurrentApp' otherwise: nil.
	({ UserGlobals. app }
		, ((temps at: #'GrailAdoptedNamespaces' otherwise: nil)
			ifNil: [#()] ifNotNil: [:adopted | adopted asArray])) do: [:ns |
		(found isNil and: [ns notNil]) ifTrue: [
			(ns at: #'GrailCanonicalFunctionHandles' otherwise: nil) ifNotNil: [:reg |
				look value: (reg at: modName otherwise: nil)]]].
	^ found

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___recordedGenerationOf___: aName [
	"aName's build generation as recorded, or nil when it is not tracked.  A
	tracked module without a dependency record (deployed before records
	existed) answers its source hash."

	| rec |
	(self ___grailNeedsNamespaceOf___: aName) ifTrue: [
		^ self ___grailInNamespaceOf___: aName do: [self ___recordedGenerationOf___: aName]].
	(self ___isTrackedModule___: aName) ifFalse: [^ nil].
	rec := self ___canonicalModuleDeps___ ifNotNil: [:reg | reg at: aName asString otherwise: nil].
	^ rec isNil
		ifTrue: [self ___canonicalModuleHashes___ at: aName asString]
		ifFalse: [rec at: 1]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___recordedInstanceOf___: aModuleClass [
	"{ namespace . module name . instance } for the committed instance recorded
	for aModuleClass (___recordModuleInstance___:named:), or nil.  Looked for in
	the shared base, then the current app, then every other app of this user,
	whether or not the session joined it: a class belongs to one namespace, so
	the first record found is the only one.  O(1) per namespace.  PEEKS."

	| look app apps |
	look := [:ns | | reg entry |
		reg := ns at: #'GrailCanonicalInstancesByClass' otherwise: nil.
		entry := reg isNil ifTrue: [nil] ifFalse: [reg at: aModuleClass otherwise: nil].
		(entry notNil
			and: [(entry at: 2) class == aModuleClass
			and: [(entry at: 2) isCommitted]])
				ifTrue: [^ { ns . entry at: 1 . entry at: 2 }]].
	look value: UserGlobals.
	app := SessionTemps current at: #'GrailCurrentApp' otherwise: nil.
	app isNil ifFalse: [look value: app].
	apps := self ___grailApps___.
	apps isNil ifFalse: [
		apps do: [:ns | (ns == app or: [ns == UserGlobals]) ifFalse: [look value: ns]]].
	^ nil

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___recordFunctionHandlesOf___: aModule name: aModuleName [
	"Record, COMMITTED, the handle each of aModule's top-level defs answers,
	so that every session answers the SAME object for ``m.f'' (#3033).

	A module function's handle (a BoundMethod on the module) is cached in the
	module's slot only while the module is being built: once it is committed,
	a read answers BoundMethod's per-session intern, so that a read writes
	nothing (#851, module >> ___mayCacheFunctionHandles___).  But a module
	built LATER that reads ``m.f'' -- ``from m import f'', ``from m import *''
	-- stores the handle that read answered, and its deploy commits it.  Every
	later session then minted another, and ``os.path.exists is
	genericpath.exists'' and ``hmac.compare_digest is
	_hashlib.compare_digest'' were False, as were most such cross-module pairs
	in the deployed stdlib.

	So the build hands out one handle per def and records it here; the intern
	reads this record on a miss (___recordedFunctionHandleOf___:selector:).
	The handle is, in order: the one the body cached in the def's slot; the
	one this session already interned, which something built in it may hold;
	the one the previous build recorded, so a rebuild keeps every captured
	handle valid and an unchanged record writes nothing; else a new one,
	which is also made this session's intern.

	The SLOT stays empty: a def's slot holding its handle would block rebinding
	detection in CallAst's bare-call dispatch (module >> ___globalAt___:otherwise:).

	Only a def whose slot is empty or holds its own handle: a decorated or
	rebound def's name answers the slot's value, never a handle, and an
	unbound one (#2166) answers no function.  Into the run's own record set
	(___beginBodyRecordsOf___:), so it commits with the deployment only if it
	changed, is superseded when the body runs again, and goes with the module
	(___forgetFunctionHandlesOf___:).  Nothing for a session-local module,
	which nothing binds."

	| cls md previous interned names rec |
	(self ___pendingBodyRecordsOf___: aModuleName) isNil ifTrue: [^ self].
	cls := aModule class.
	md := cls methodDictForEnv: 1.
	md isNil ifTrue: [^ self].
	previous := (self ___grailNamespace___ at: #'GrailCanonicalFunctionHandles' otherwise: nil)
		ifNotNil: [:reg | reg at: aModuleName asString otherwise: nil].
	interned := (SessionTemps current at: #'GrailBoundMethodCache' otherwise: nil)
		ifNotNil: [:tbl | tbl at: aModule otherwise: nil].
	"A def's names, from what it compiled into the module class: ``_f:kw:''
	for its varargs entry, ``f'', ``f:'', ``f:_:'' ... for its fixed arities
	(a def with no parameters has only the unary one)."
	names := IdentitySet new.
	md keysDo: [:sel |
		| s |
		s := sel asString.
		((cls categoryOfSelector: sel environmentId: 1) ifNil: ['']) asString = 'Grail-Methods'
			ifTrue: [
				((s size > 5) and: [(s at: 1) == $_ and: [s endsWith: ':kw:']])
					ifTrue: [s := s copyFrom: 2 to: s size - 4]
					ifFalse: [(s indexOf: $:) > 0 ifTrue: [s := s copyFrom: 1 to: (s indexOf: $:) - 1]].
				(s isEmpty or: [s includes: $:]) ifFalse: [names add: s asSymbol]]].
	rec := KeyValueDictionary new.
	names do: [:defName |
		| slot h |
		slot := aModule dynamicInstVarAt: defName.
		(slot isNil
			or: [(slot isKindOf: BoundMethod)
				and: [slot receiver == aModule and: [slot selector == defName]]])
			ifTrue: [
				h := slot.
				(h isNil and: [interned notNil]) ifTrue: [
					h := interned at: defName otherwise: nil].
				(h isNil and: [previous isKindOf: AbstractDictionary]) ifTrue: [
					h := (previous at: defName otherwise: nil) ifNotNil: [:p |
						((p isKindOf: BoundMethod) and: [p receiver == aModule])
							ifTrue: [p] ifFalse: [nil]]].
				"The intern: a miss reads ``previous'' too, so this is the case
				nothing has made one yet, and it becomes this session's."
				h isNil ifTrue: [h := BoundMethod @env1:receiver: aModule selector: defName].
				rec at: defName put: h]].
	rec isEmpty ifTrue: [^ self].
	self ___bodyRecord___: #'GrailCanonicalFunctionHandles' of: aModuleName put: rec

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___recordFunctionSlotsOf___: aModule name: aModuleName [
	"Record, COMMITTED, what aModule's body stamped on the functions it left
	reachable from its globals and its classes: each def site's def-time names
	and code (``__name__'', ``__qualname__'', ``__module__'', ``__code__'', ...)
	and each function's per-object names -- the ones functools.wraps copies,
	and ``__wrapped__'' (#2407).

	Those stamps live in ExecBlockAttrs' session tables.  A session that BINDS
	the deployed module does not run its body, so a function the body made --
	a def under a class-body ``if'', a closure a module function returned into
	a class body, a functools.wraps wrapper, a PEP 695 generic method -- read
	``<closure>'' for its names and had no ``__code__'' or ``__wrapped__''.
	docs/Persistent_Modules_and_Classes.md par.4.3's rule again: what the build
	writes and is not on the class needs a committed record.

	Called once the body has run (loadModuleFromPath:), into the run's own
	record set (___beginBodyRecordsOf___:), so it commits with the deployment
	only if it changed, is superseded when the body runs again, and is dropped
	with the module (___forgetFunctionSlotsOf___:).  Nothing for a
	session-local module, which nothing binds.

	The record is { def-site method -> slots. function -> { slots. dict } },
	keyed by the committed block and its method, so it can only ever name the
	functions it was made for: a rebuild compiles new methods and makes new
	functions, and the old record's keys match neither.  The walk follows
	globals, class attributes (nested classes too), classmethod/staticmethod
	and property functions, and ``__wrapped__''; ExecBlockAttrs class >>
	___deployRecordOf___:into:previous: decides what each function
	contributes.

	The walk finds functions, but the def-site stamps are keyed by method, so
	every def site the body stamped is recorded too, whether or not the walk
	reached a function it made (ExecBlockAttrs class >>
	___deployDefSitesOf___:into:previous:).  A function held only in a dict, a
	list, a SimpleNamespace or a functools.partial has no other way in (#2936)."

	| rec seen visit pairs pyObject previous |
	(self ___pendingBodyRecordsOf___: aModuleName) isNil ifTrue: [^ self].
	rec := { IdentityKeyValueDictionary new. IdentityKeyValueDictionary new }.
	"The committed record this run supersedes: what it has for a function the
	run did not make again carries over (ExecBlockAttrs class >>
	___deployRecordOf___:into:previous:)."
	previous := (self ___grailNamespace___ at: #'GrailCanonicalFunctionSlots' otherwise: nil)
		ifNotNil: [:reg | reg at: aModuleName asString otherwise: nil].
	(previous isKindOf: Array) ifFalse: [previous := nil].
	seen := IdentitySet new.
	pyObject := Python at: #'object' otherwise: nil.
	visit := nil.
	visit := [:v :depth |
		(depth <= 6 and: [v notNil]) ifTrue: [
			(v isKindOf: ExecBlock)
				ifTrue: [
					(seen includes: v) ifFalse: [
						seen add: v.
						ExecBlockAttrs ___deployRecordOf___: v into: rec previous: previous.
						((ExecBlockAttrs table at: v ifAbsent: [nil])
							ifNotNil: [:d | d at: '__wrapped__' ifAbsent: [nil]])
								ifNotNil: [:w | visit value: w value: depth + 1]]]
				ifFalse: [
					((v isKindOf: Behavior) and: [pyObject notNil
						and: [(v == pyObject or: [v inheritsFrom: pyObject])
						and: [(seen includes: v) not]]]) ifTrue: [
							| holder ps |
							seen add: v.
							holder := [v perform: #'___dynInstVars___' env: 1]
								on: Error do: [:e | e return: nil].
							(holder isKindOf: GrailClassAttrHolder) ifTrue: [
								ps := holder dynamicInstVarPairs.
								2 to: ps size by: 2 do: [:i |
									visit value: (ps at: i) value: depth + 1]]].
					((v isKindOf: PyClassMethod) or: [v isKindOf: PyStaticMethod]) ifTrue: [
						visit value: (v dynamicInstVarAt: #'__func__') value: depth].
					(v isKindOf: AbstractPropertyDescriptor) ifTrue: [
						{ v @env1:fget. v @env1:fset. v @env1:fdel } do: [:f |
							visit value: f value: depth]]]]].
	pairs := aModule ___storedGlobalPairs___.
	2 to: pairs size by: 2 do: [:i | visit value: (pairs at: i) value: 0].
	ExecBlockAttrs ___deployDefSitesOf___: aModuleName into: rec previous: previous.
	((rec at: 1) isEmpty and: [(rec at: 2) isEmpty]) ifTrue: [^ self].
	self ___bodyRecord___: #'GrailCanonicalFunctionSlots' of: aModuleName put: rec

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___recordModuleInstance___: anInstance named: aModuleName [
	"Record anInstance, just registered as the deployed module aModuleName, under
	its CLASS, in the current namespace's ``GrailCanonicalInstancesByClass'' --
	what ___adoptRecordedInstanceOf___: serves to a method of one of its classes
	when no registry the session reads names the module.

	WHY KEYED BY CLASS.  A method reaches its module through the module class
	(module class >> instance), never by name, and the name-keyed registry
	answers only for the namespaces the session reads and only while the name
	is registered.  The class is the one key every reader holds, and it stays
	the module's across a rebuild (``module subclass:'' re-parents the class it
	already filed), so an entry is rewritten in place rather than accumulating.

	WHY PER NAMESPACE, as the other records are.  An app's classes go with the
	app's namespace, and so does this record of them: dropping an app leaves no
	entry pinning its modules.

	Written in the same transaction as the registry entry it mirrors, and only
	when it differs, so a deploy that re-registers the same instance writes
	nothing here.  An app's ``__main__'' is recorded before its body runs, as its
	registry entry is (the body commits)."

	| ns reg entry |
	ns := self ___grailNamespace___.
	reg := ns at: #'GrailCanonicalInstancesByClass' otherwise: nil.
	entry := reg isNil ifTrue: [nil] ifFalse: [reg at: anInstance class otherwise: nil].
	(entry notNil and: [(entry at: 2) == anInstance and: [(entry at: 1) = aModuleName asString]])
		ifTrue: [^ self].
	reg isNil ifTrue: [
		"Reduced-conflict, as the registry it mirrors."
		reg := RcKeyValueDictionary new.
		ns at: #'GrailCanonicalInstancesByClass' put: reg].
	reg at: anInstance class put: { aModuleName asString . anInstance }

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___recordMro___: anArray for: aClass hooked: hooked [
	"Store anArray as aClass's MRO: as its metaclass mro()'s answer when hooked,
	in its bases record otherwise (dropping an answer from an mro() the
	metaclass no longer has).  aClass's MRO is no longer pending."

	| entry |
	hooked
		ifTrue: [self ___mroOverrideRegistry___ at: aClass put: anArray]
		ifFalse: [
			self ___mroOverrideRegistry___ removeKey: aClass ifAbsent: [nil].
			entry := self ___miRegistry___ at: aClass otherwise: nil.
			entry isNil
				ifTrue: [self ___miRegistry___ at: aClass put: { self ___basesOf___: aClass. anArray }]
				ifFalse: [entry at: 2 put: anArray]].
	self ___noteOffChainClasses___: aClass mro: anArray.
	(SessionTemps current at: #GrailMroPending otherwise: nil)
		ifNotNil: [:pending | pending remove: aClass ifAbsent: [nil]]
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___recordRegisteredInstances___ [
	"Record every committed module instance the current namespace's registry
	holds that its class record lacks (___recordModuleInstance___:named:), and
	answer how many were written.  For scripts/redeployModules.gs, which runs at
	every install and commits: a module deployed before the record existed, and
	current, is never rebuilt, and a warm bind must write nothing, so without
	this it would gain its record only at its next rebuild.  Writes nothing once
	every entry is there."

	| mods n |
	mods := self ___grailNamespace___ at: #'GrailCanonicalModules' otherwise: nil.
	mods isNil ifTrue: [^ 0].
	n := 0.
	mods keysAndValuesDo: [:aName :inst |
		((inst isKindOf: module) and: [inst isCommitted]) ifTrue: [ | reg entry |
			reg := self ___grailNamespace___ at: #'GrailCanonicalInstancesByClass' otherwise: nil.
			entry := reg isNil ifTrue: [nil] ifFalse: [reg at: inst class otherwise: nil].
			(entry notNil and: [(entry at: 2) == inst]) ifFalse: [
				self ___recordModuleInstance___: inst named: aName.
				n := n + 1]]].
	^ n

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___recordSourceOf___: moduleName ast: aModuleAst path: pathString hash: srcHash [
	"Rowan's record of this load (Rowan-SourceUnits): the module as its segments, in the source registry of the namespace it was built in. Called where a build that ran its body to completion is recorded, beside ___recordDepsOf___:srcHash:names:changed:, so a load that raised records nothing. Recorded in-transaction, like the rest of the import, and committed with it."

	aModuleAst isNil ifTrue: [ ^ self ].
	"A Rowan older than its source registry records nothing, rather than failing every import"
	self ___sourceUnitsAvailable___ ifFalse: [ ^ self ].
	self ___sourceRegistryForWrite___
		recordLoad:
			(GrailSourceModuleReader
				moduleFrom: aModuleAst
				name: moduleName
				path: pathString
				fingerprint: srcHash printString)
]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___redeployPlanFor___: aModuleName [
	"What install's redeploy (scripts/redeployModules.gs) does with the stale
	deployed module aModuleName, judged against this checkout: see
	___redeployPlanFor___:grailDir:."

	^ self ___redeployPlanFor___: aModuleName grailDir: self grailDir

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___redeployPlanFor___: aModuleName grailDir: aGrailDir [
	"What install's redeploy (scripts/redeployModules.gs) rebuilds the deployed
	module aModuleName from, as {kind. file}, or nil when there is nothing to
	rebuild it from and it is skipped.  The kinds:

	  #relocated -- one of GRAIL'S OWN modules, recorded under another
	     checkout's src/python/ (___grailOwnedSourceFor___:in:), whose source
	     in aGrailDir differs.  Rebuilt from aGrailDir's file as if
	     gemdb.modules.relocate had been run for it.
	  #moved -- the same source at another file: Grail's own module from
	     aGrailDir's file, or, when the recorded file is gone, any module from
	     the file found under its name (___moduleNameToPath___:).  D10 already
	     takes the same source at another path for the same module, so this
	     is the rebuild the next import would do anyway.
	  #recorded -- the file it was deployed from, which exists.
	  #removed -- one of Grail's own STDLIB modules, deployed from some
	     checkout's src/python/stdlib/, that aGrailDir does not have
	     (___grailRemovedStdlibSource___:in:): this Grail removed it, or
	     replaced it with a native module.  The redeploy forgets it rather
	     than rebuilding it, unless something is stored against its classes.

	WHY.  The recorded file is gone whenever the checkout that deployed the
	module was removed -- a git worktree, on a stone where each worktree is a
	GemStone user -- and the redeploy used to skip every such module as having
	no source.  Measured on 2026-11-19: all 202 of one user's deployed
	modules, every install, so none of them was ever rebuilt by an install
	again.  Their classes kept the code of whatever Grail built them, IR
	methods with no def id among it (P2.3a's case 1).

	WHY GRAIL'S OWN ARE RELOCATED.  A Grail module from another checkout is
	the same module whatever its source: the install IS a new version of
	Grail, and its stdlib comes with it.  Left at the old checkout's changed
	file, every import of it from this checkout is refused (D10) -- and with
	it every module that imports it: measured, a changed types.py failed the
	rebuild of 110 of one user's 210 modules.  Only the SHARED base's
	modules count (D11): an app's module is the app's, wherever its file is.
	Anything else with a changed source is still skipped -- only
	gemdb.modules.relocate can say a changed file is the same module -- and
	D10's refusal at import is unchanged.

	WHY GRAIL'S OWN ARE FORGOTTEN WHEN THEY ARE GONE (#2820).  Rebuilt from
	the recorded file, or skipped when it is gone, a stdlib module this Grail
	no longer ships stays deployed: ``import hashlib'' bound the vendored
	module a branch had deployed in place of main's native one, and with its
	source gone it read as ``changed:nil'' to every module importing it, so
	those were rebuilt in every session (2,466 objects written by a warm bind
	of a Flask app that imports hashlib).  Only the stdlib counts: an app's
	module may live under a src/python/ of its own."

	| deployed hash owned found sameSource |
	deployed := self ___deployedSourcePathOf___: aModuleName.
	deployed isNil ifTrue: [^ nil].
	hash := self ___canonicalModuleHashes___ at: aModuleName otherwise: nil.
	sameSource := [:path | hash notNil
		and: [([(self ___sourceStringForPath___: path) sha1Sum] on: Error do: [:ex | ex return: nil]) = hash]].
	owned := self ___grailNamespace___ == UserGlobals
		ifTrue: [self ___grailOwnedSourceFor___: deployed in: aGrailDir]
		ifFalse: [nil].
	owned isNil ifFalse: [
		^ Array
			with: ((sameSource value: owned) ifTrue: [#moved] ifFalse: [#relocated])
			with: owned].
	(self ___grailNamespace___ == UserGlobals
		and: [self ___grailRemovedStdlibSource___: deployed in: aGrailDir])
			ifTrue: [^ Array with: #removed with: deployed].
	(GsFile existsOnServer: deployed) == true ifTrue: [^ Array with: #recorded with: deployed].
	found := [self @env1:___moduleNameToPath___: aModuleName]
		on: Error do: [:ex | ex return: nil].
	(found isNil or: [found == None]) ifTrue: [^ nil].
	found := found asString.
	(GsFile existsOnServer: found) == true ifFalse: [^ nil].
	(sameSource value: found) ifFalse: [^ nil].
	^ Array with: #moved with: found

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___refreshCarriedSubmodulesOf___: aPackage named: aName [
	"Bring up to date the submodules a committed package CARRIES that this
	session has not imported (issue #1223).  Called where a session acquires a
	committed package -- the warm bind, and the rebuild of a stale one into its
	committed instance.

	registerModule:with: binds a submodule onto its package, and a committed
	package keeps the binding, so in a fresh gem ``import pkg; pkg.mod''
	answers whatever ``pkg.mod'' was when some session committed it.  No import
	asks for it, so the staleness check an import makes never runs on it.  Its
	package's own check covers it only when the package BODY imported it, as a
	dependency (___isCurrentModule___:); a submodule bound by an import made
	elsewhere -- ``import pkg.mod'' in the session that deployed -- is
	recorded nowhere but on the package.

	So each such submodule is judged here, as a dependency would be.  A stale
	one is loaded through the ordinary path, which rebuilds it into the same
	committed instance and registers it; that rebuild calls back here for the
	submodules it carries in turn.  A current one is left as it is, but what IT
	carries is judged too, because ``pkg.sub.mod'' reaches through it.

	HERE AND NOT ON THE READ.  CPython's answer for a submodule nothing
	imported is AttributeError, and only a check on every module attribute
	read could give it: ``os.path.join'' in a loop would pay for it on each
	pass.  Judged once per session per package instead, a current submodule
	stays bound -- as though the import that bound it had run in this session
	-- and a stale one is never served.  The verdicts and the source hashes
	behind them are memoised per session (___generationNowOf___:), so a
	package's dependency check has usually paid for them already.

	A rebuild that fails is not this import's error: the program asked for the
	package, and CPython would not have touched the submodule.  The failure is
	left for the import that does ask for it, which retries (a failed rebuild
	puts the old hash back) and raises.  Notifications pass, as in the loader."

	(self @env1:___isPackageForFromlist___: aPackage) ifFalse: [^ self].
	aPackage dynamicInstanceVariables do: [:leaf | | child sub gen |
		child := aPackage dynamicInstVarAt: leaf.
		sub := aName asString , '.' , leaf asString.
		(self @env1:___isUnimportedSubmodule___: child named: sub) ifTrue: [
			gen := self ___recordedGenerationOf___: sub.
			gen isNil ifFalse: [
				(self ___generationNowOf___: sub) = gen
					ifTrue: [self ___refreshCarriedSubmodulesOf___: child named: sub]
					ifFalse: [self ___rebuildCarriedSubmodule___: sub]]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___refuseDuplicateBases___: bases [
	"CPython's type.__new__ refuses the same class twice among its bases --
	``class D(int, int)'', or ``class R(Protocol[T], Protocol[S])'' once both
	entries resolve to Protocol -- with ``duplicate base class int''.

	Asked where CPython asks it, which is NOT at base resolution: PEP 560 may
	legitimately yield a duplicate that a metaclass then discards.
	``class M(GenericParent[int], GenericParent[float])'' for a TypedDict
	resolves to (GenericParent, GenericParent, Generic), and _TypedDictMeta
	builds the class from other bases entirely.  So type >> __new__:_:_:_:
	asks, and a class statement asks only when no constructing metaclass
	stands between it and type (object class >>
	___grailPrepareNamespace___:bases:keywords:)."

	(bases isKindOf: SequenceableCollection) ifFalse: [^ self].
	1 to: bases size do: [:i |
		((bases at: i) @env0:isKindOf: Behavior) ifTrue: [
			i + 1 to: bases size do: [:j |
				(bases at: i) == (bases at: j) ifTrue: [
					^ TypeError @env1:___signal___: 'duplicate base class '
						, ([(bases at: i) @env1:___pyAttrLoad___: #'__name__']
							on: AbstractException do: [:ex | ex return: (bases at: i) name])
							asString]]]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___refuseForeignSourcePath___: pathString for: moduleName [
	"Refuse an import that found a DIFFERENT FILE under a deployed module name,
	with different source (docs/Persistent_Modules_and_Classes.md D10).

	A module name is one module per repository namespace -- the import cache is
	persistent and shared by every program the user runs -- so two programs
	that each have their own ``models'' would otherwise take turns rebuilding
	ONE set of classes in place: measured, app A's committed User answered app
	B's methods after app B merely imported its own models.py.  The same name
	at the same path is an edit (rebuilt in place, as always); the same SOURCE
	at another path (another checkout, another host) is the same module and is
	never refused.  What is refused is the one combination that silently
	substitutes another program's code: a different file with different source.
	The two ways forward are commands, named in the message."

	| deployed |
	(self ___modulePathChangeAllowed___: moduleName) ifTrue: [^ self].
	deployed := self ___deployedSourcePathOf___: moduleName.
	deployed isNil ifTrue: [^ self].
	(self ___sameSourcePath___: pathString as: deployed) ifTrue: [^ self].
	"Recorded for install's redeploy (scripts/redeployModules.gs), which must
	tell this refusal -- of the module it rebuilds or of one it imports --
	from any other failure: no later pass can clear it, so the module is not
	retried, and the report names this module and the command for it."
	SessionTemps current at: #'GrailForeignSourceRefusal'
		put: (Array with: moduleName asString with: deployed with: pathString asString).
	^ ImportError @env1:___signal___:
		'module ''' , moduleName asString , ''' is deployed from ' , deployed ,
		', and this import found a different file with different source, ' , pathString asString ,
		'. A module name stands for one module in this repository, so importing it would replace the deployed module''s classes in place, under every object stored against them. If the module MOVED, run gemdb.modules.relocate(''' ,
		moduleName asString , ''') and import it again in the same session, then commit. If it is a DIFFERENT module that shares the name, run gemdb.modules.forget(''' ,
		moduleName asString , ''') under a clean transaction (it refuses while instances of its classes exist), or rename one of them.'

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___refuseLayoutConflict___: bases [
	"TWO BASES THAT EACH CARRY STORAGE cannot both be the Smalltalk superclass,
	and CPython's best_base refuses the same combination for the same reason --
	``multiple bases have instance lay-out conflict''.  ___selectStorageBase___
	simply picked the leftmost, so ``class C(list, dict)'' answered a list that
	claimed dict among its bases and behaved as neither, and ``class M(ModuleType,
	str)'' a module that was no str (test_descr's test_errors and
	test_module_subclasses).  type() and, with no metaclass to speak first, the
	class statement ask here (object class >> ___grailPrepareNamespace___...).

	Asked of each base's STORAGE ROOT -- the built-in its storage comes from,
	past any Python classes -- as CPython asks of solid bases: two str mixins
	share str's layout however unrelated the mixins are (test_enum's
	test_multiple_mixin_with_common_data_type).  And related as PYTHON sees it,
	not only on the Smalltalk chain: a Python int subclass is built on
	AbstractPyInt, a SIBLING of Integer (builtins.int)."

	| seen bi |
	seen := nil.
	bi := (Python at: #builtins) ___instance___.
	bases do: [:base |
		((base isKindOf: Behavior) and: [self ___hasBuiltinStorage___: base]) ifTrue: [ | b |
			b := base.
			[(b @env1:___grailIsPythonClass___) and: [b superclass notNil]] whileTrue: [b := b superclass].
			seen isNil
				ifTrue: [seen := b]
				ifFalse: [
					((seen == b) or: [(seen inheritsFrom: b) or: [(b inheritsFrom: seen)
						or: [[((bi @env1:issubclass: b _: seen) @env1:___isTruthy___)
								or: [(bi @env1:issubclass: seen _: b) @env1:___isTruthy___]]
							on: AbstractException do: [:ex | ex return: true]]]])
						ifFalse: [
							^ TypeError @env1:___signal___:
								'multiple bases have instance lay-out conflict']]]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___refuseNonTextCodec___: aCodecInfo named: aName for: aSelector [
	"A BYTES-TO-BYTES codec is not reachable through str.encode or
	bytes.decode, however well registered it is.  ``base64_codec'' and its
	siblings take bytes and answer bytes; ``rot_13'' takes str and answers
	str; neither is a TEXT encoding, and CPython refuses both from the
	string methods with a message that names the way out:

	    'base64_codec' is not a text encoding;
	    use codecs.encode() to handle arbitrary codecs

	The name is quoted AS THE CALLER WROTE IT, which is why the round trip
	carries it separately: bytes.decode normalises underscores to hyphens
	before it looks anything up, so the refusal for
	``b'x'.decode('base64_codec')'' read ``'base64-codec' is not a text
	encoding'' -- naming an encoding the caller never typed.

	CodecInfo has carried the flag all along (``_is_text_encoding'', default
	true).  Nothing read it, because Grail shipped no codec that sets it
	false -- so adding the transform codecs would have made
	``'x'.encode('base64')'' quietly answer base64 OF THE UTF-8 BYTES rather
	than raise, which is the kind of wrong answer that survives a test suite.

	LookupError, and raised FRESH: CPython leaves __cause__ None here
	(test_codecs asserts it), so this must not be chained onto whatever the
	lookup was doing."

	| isText verb |
	isText := [aCodecInfo @env1:___pyAttrLoad___: #'_is_text_encoding']
		@env0:on: AbstractException do: [:ex | ex @env0:return: true].
	isText == false ifFalse: [^ self].
	verb := aSelector == #'encode' ifTrue: ['encode'] ifFalse: ['decode'].
	^ LookupError @env1:___signal___:
		'''' , aName @env0:asString , ''' is not a text encoding; use codecs.'
			, verb , '() to handle arbitrary codecs'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___refuseUnacceptableBases___: bases [
	"CPython's best_base refuses a base whose type does not allow subclassing,
	``type 'NoneType' is not an acceptable base type'' (Objects/typeobject.c,
	best_base), wherever it stands among the bases -- before the duplicate
	check, which the MRO makes later.  Grail built a class over NoneType,
	range, a function's type, a generator and the rest (test_descr
	test_unsubclassable_types, test_errors).

	A class statement hands over a sole base as written, so a Behavior is
	asked as one base.

	A wheel's type is asked in C, for Py_TPFLAGS_BASETYPE, and named by its
	tp_name, as CPython's message does: ``type 'rpds.List' is not an
	acceptable base type'' (#2315).  A PyO3 #[pyclass] lacks the flag unless
	declared with `subclass`.

	A class whose FIRST mro() call is still running has no MRO yet, and CPython
	refuses to extend it: ``Cannot extend an incomplete type 'A''' (mro_implementation;
	MroTest test_incomplete_extend).  See ___mroPendingSet___."

	((bases isKindOf: Behavior) ifTrue: [{ bases }] ifFalse: [bases]) do: [:base |
		((base isKindOf: Behavior) and: [self ___mroIsPending___: base]) ifTrue: [
			^ TypeError @env1:___signal___: 'Cannot extend an incomplete type '''
				, (base @env1:___pyAttrLoad___: #'__name__') asString , ''''].
		(self ___isFinalType___: base) ifTrue: [
			^ TypeError @env1:___signal___: (self ___notAnAcceptableBaseMessageFor:
				(base @env1:___pyAttrLoad___: #'__name__'))].
		((base isKindOf: ShimForeignObject)
			and: [(CPythonShim current foreignIsBaseType: base cPtr) == false])
				ifTrue: [
					^ TypeError @env1:___signal___:
						(self ___notAnAcceptableBaseMessageFor: base typeName)]]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registerBases___: aClass bases: basesArray [
	"The raw-bases form, for callers that have not resolved them: resolves here
	and hands both lists on.  See the resolved: variant."

	^ self ___registerBases___: aClass bases: basesArray
		resolved: (self ___resolveMroEntries___: basesArray)

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registerBases___: aClass bases: basesArray resolved: resolvedBases [
	"Record aClass's TRUE Python bases and its C3 linearization.
	Python computes the MRO once at class creation and it is fixed
	thereafter -- same here.  An inconsistent hierarchy raises
	TypeError, matching CPython's class-creation behavior."

	| mro resolved |
	"PEP 560: a base that is not a class is replaced by whatever its
	__mro_entries__ answers, spliced in at that position.  This is where the
	class's TRUE bases are decided, so it is where the substitution belongs --
	__bases__ and __mro__ both read the entry written below.

	__orig_bases__ is recorded ONLY when the hook actually fired, matching
	CPython: an ordinary class has no such attribute at all."
	"RESOLVED ONCE, BY THE CALLER.  PEP 560 asks each non-class base for
	__mro_entries__ exactly once per class statement, and a class statement
	used to resolve the same header three times -- here, in
	___selectStorageBase___:, and again in ___mergeSecondaryBases___: -- so a
	hook with side effects ran three times.  The caller now resolves and passes
	both lists.  __orig_bases__ is still decided by IDENTITY: the resolver
	answers the SAME array when no hook fired, a new one when one did."
	resolved := resolvedBases.
	resolved == basesArray ifFalse: [
		aClass @env1:___classHolderAttrStore___: #'__orig_bases__'
			put: (tuple @env0:withAll: basesArray)].
	"No base left -- ``class C(*()): pass'', or a sole base whose __mro_entries__
	answers () -- is object, as type.__new__ has it (#2663)."
	resolved isEmpty ifTrue: [resolved := { Object }].
	mro := self ___c3Linearize___: aClass bases: resolved.
	self ___miRegistry___ at: aClass put: { Array withAll: resolved. mro }.
	self ___registerMiExceptionBases___: aClass mro: mro.
	self ___noteOffChainClasses___: aClass mro: mro.
	^ mro

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registeredCodecInfoFor___: aName [
	"The CodecInfo registered for aName, or nil.

	str>>encode and Bytes>>decode each carry their own table of built-in
	encodings; this is what they consult when it misses, so a codec
	installed with codecs.register() -- or shipped by the encodings package
	-- is reachable from ``s.encode(name)'' and not only from
	codecs.encode(s, name).

	codecs is IMPORTED ON DEMAND if it is not loaded yet.  It used to be
	consulted only when something else had already imported it, which is
	right for a codec a program REGISTERS -- none can exist earlier -- and
	far too strict for one the encodings package SHIPS.  The result was a
	cliff nothing in the source showed: ``b'\xa1'.decode('iso-8859-3')''
	worked from a module that imported codecs and raised ``unknown
	encoding'' from one that did not, where CPython needs no import at all.

	The reason it was left out is real -- loading a module reads a file and
	reading one decodes, so the bridge can re-enter itself -- and it is
	handled here rather than avoided: see ___importCodecsForLookup___.

	The other re-entrancy guard, the one keyed by codec NAME, lives in
	___codecRoundTrip___:selector:with:errors:asWritten:, which is what
	callers should use: it has to span the CALL, not just this lookup."

	| codecsMod |
	codecsMod := (self @env1:modules) @env0:at: #codecs ifAbsent: [nil].
	codecsMod == nil ifTrue: [codecsMod := self ___importCodecsForLookup___].
	codecsMod == nil ifTrue: [^ nil].
	^ [codecsMod @env1:lookup: aName @env0:asString]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registeredSubclassesOf___: aBase [
	"The direct subclasses recorded for aBase, or an empty collection."

	^ (self ___subclassRegistry___ at: aBase otherwise: nil)
		ifNil: [#()]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registerKernelBasesIn___: aRegistry [
	"Enter each of the kernel's multiple-inheritance classes in aRegistry, the
	session's ___miRegistry___, as ___registerBases___:... enters a class a class
	statement builds: its bases and its C3 linearization."

	self ___kernelMultipleBases___ do: [:each |
		aRegistry
			at: each key
			put: { Array withAll: each value. self ___c3Linearize___: each key bases: each value }]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registerKernelExceptionBases___ [
	"Tell BaseException which bases of the kernel's multiple-inheritance
	exception classes are off their Smalltalk chain, so ``except'' catches them
	there too.  Committed state, so it is done once, by the install."

	self ___kernelMultipleBases___ do: [:each |
		self ___registerMiExceptionBases___: each key mro: (self ___mroOf___: each key)]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registerMiExceptionBases___: aClass mro: mroArray [
	"Tell BaseException which classes in aClass's MRO are reachable ONLY through
	multiple inheritance, so ``except <that class>:'' can catch aClass.

	``on:do:'' resolves handlers with #handles:, which reads the Smalltalk
	superclass chain -- and a Python class's secondary bases are not on it.  So
	_pydecimal's ``class DivisionByZero(DecimalException, ZeroDivisionError)''
	was catchable as a DecimalException and as an ArithmeticError but NOT as a
	ZeroDivisionError, while issubclass and __mro__ both reported it as one
	(issue #867).

	Only the OFF-CHAIN entries are registered.  Everything reachable by
	``inheritsFrom:'' already works, and registering it would put a class like
	Exception into the filter for no gain -- #handles: pays a slow path for every
	class in that set whose cheap test has already failed.

	What BaseException records is COMMITTED, in the same transaction as the class
	itself, so a warm-bound deployed module needs nothing further -- which is the
	point: the session MI registry is SessionTemps state and a bound module's
	classes can be live while their registered bases are not (measured: a raised
	_pydecimal.DivisionByZero reporting ``__bases__ == ('DecimalException',)'' in
	a suite worker).  A fix reading that registry would work only in the session
	that imported the module cold.

	Called from ___restoreCanonicalClassStructure___: as well, so a repository
	whose map predates this -- or lost it -- heals on the next bind rather than
	staying wrong until someone re-imports cold."

	| be |
	(aClass isKindOf: Behavior) ifFalse: [^ self].
	be := Python at: #BaseException otherwise: nil.
	be == nil ifTrue: [^ self].
	(aClass inheritsFrom: be) ifFalse: [^ self].
	mroArray do: [:each |
		((each isKindOf: Behavior)
			and: [(aClass == each or: [aClass inheritsFrom: each]) not])
				ifTrue: [be ___registerMiSecondaryBase___: each for: aClass]].
	^ self

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registerSubclass___: aClass of: aBase [
	"Record aClass as a direct subclass of aBase.  Called from Class.gs's
	___subclass___, the one choke point every Python class creation passes
	through -- including ``type(name, bases, ns)'', which routes there via
	builtins ___typeNew___.

	Idempotent: re-running a module re-creates its classes, and a class object
	that is identical to one already recorded must not be listed twice."

	^ self
		___registerSubclass___: aClass
		of: aBase
		origin: self ___initializingModuleName___

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___registerSubclass___: aClass of: aBase origin: aModuleNameOrNil [
	"The registration, crediting it to aModuleNameOrNil's body -- the module
	whose re-run ___forgetSubclassesFromModule___: lets take it back.

	Separate from the creation entry above because a BIND is not a creation.
	___restoreCanonicalClassStructure___ re-derives a bound module's links while
	some OTHER module's body may be the innermost one running -- the one that
	said ``import collections.abc'' -- and crediting the links to that importer
	meant its next re-run forgot them: after a re-import of DunderNewTestCase's
	fixture, Sequence.__subclasses__() answered only the fixture's own MySeq,
	so issubclass(list, Sequence) no longer reached MutableSequence's
	registration and answered False the moment the ABC caches were cold."

	| bucket origin |
	(aClass isKindOf: Behavior) ifFalse: [^ aClass].
	(aBase isKindOf: Behavior) ifFalse: [^ aClass].
	bucket := self ___subclassRegistry___ at: aBase otherwise: nil.
	bucket ifNil: [
		bucket := OrderedCollection new.
		self ___subclassRegistry___ at: aBase put: bucket].
	(bucket includesIdentical: aClass) ifFalse: [bucket add: aClass].
	"Remember WHICH MODULE BODY created this, so that body re-running can take
	it back -- see ___forgetSubclassesFromModule___:.  nil outside any import
	(``type(name, bases, ns)'' from a test, a class built in a function called
	after the import): nothing supersedes those, so nothing tracks them."
	origin := aModuleNameOrNil.
	origin isNil ifFalse: [
		| trail |
		trail := self ___subclassOriginRegistry___ at: origin otherwise: nil.
		trail ifNil: [
			trail := OrderedCollection new.
			self ___subclassOriginRegistry___ at: origin put: trail].
		(trail anySatisfy: [:pair | (pair at: 2) == aClass])
			ifFalse: [trail add: (Array with: aBase with: aClass)]].
	^ aClass

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___rehomeSubclass___: aClass [
	"Move aClass to the __subclasses__ of the bases it has now, as type_set_bases
	does once an assignment has succeeded.  Its record in the
	multiple-inheritance registry already names those bases, which is how each
	one that is not its primary root finds it (functools >>
	___pyDirectSubclassesOf___:); the subclass registry keeps it under that root
	alone, as Class >> ___subclass___: registered it."

	self ___subclassRegistry___ valuesDo: [:bucket |
		bucket removeAllSuchThat: [:c | c == aClass]].
	self ___registerSubclass___: aClass of: aClass superclass
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___releaseModuleInit___: aName [
	| owners |
	owners := self ___moduleInitOwners___.
	(owners at: aName asString otherwise: nil)
			== (self ___pythonThreadOf___: Processor activeProcess)
		ifTrue: [owners removeKey: aName asString]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___relocatesUnchanged___: moduleName to: pathString [
	"Whether this import of the deployed module moduleName, whose source is
	UNCHANGED, found it at a new file that gemdb.modules.relocate announced --
	and if so, CONSUME the allowance (___modulePathChangeAllowed___:).

	The refusal relocate lifts (___refuseForeignSourcePath___:for:) is only
	ever reached by a source CHANGE: the same source at another path is the
	same module, so it warm-binds the committed instance, whose __file__ and
	__spec__ still name the old file.  Left there, the old path stays the
	recorded one and the allowance stays pending, and once the old file is
	gone neither reload nor a rebuild can read it (issue #1734).  So a
	relocated module is rebuilt in place from the file this import found,
	exactly as an edited one is, and records that location.  Paths that name
	the same file (___sameSourcePath___:as:) are no move, and leave the
	allowance for the import it was meant for."

	| deployed |
	deployed := self ___deployedSourcePathOf___: moduleName.
	deployed isNil ifTrue: [^ false].
	(self ___sameSourcePath___: pathString as: deployed) ifTrue: [^ false].
	^ self ___modulePathChangeAllowed___: moduleName

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___remergeName___: aName into: aClass without: aBase wasDef: aBoolean after: aChange [
	"aBase, aClass itself or a class of its MRO, no longer has aName.  Do what
	___mergeSecondaryBases___:bases:resolved: does, for one name and the classes
	as they are now: take out what aClass was given, if anything, and give it what
	the first class in its MRO to have the name has -- unless the superclass chain
	leads there.  No copy changes when that class comes before aBase, nor when
	aClass has that one's already, as it does when a patch is undone: a store is
	seen through the dispatchers, and leaves the copies alone.

	A value a session stored on an imported class is not copied: it is not the
	class's to commit, and the dispatchers find it.

	The dispatchers of a store go too, as they lead to what is taken out, and are
	put back over what replaces it: an instance may have an m of its own.  A
	handle on either keeps its method (___setAside___:of:).

	aChange is whether a method of the name has gone from aBase or changed on a
	class before this one.  If not, the dispatchers of an unchanged class are
	right as they are, and a patch undone costs no compile.  Answer whether
	anything of aClass's changed."

	| reached mro provider giver unchanged holder dispatched removed |
	mro := self ___mroOf___: aClass.
	giver := mro detect: [:each |
		(each isKindOf: Behavior)
			and: [(self @env1:___ownCommittedValue___: aName of: each) ~~ nil
			or: [(self @env1:___ownBodyAttr___: aName of: each) ~~ nil
			or: [self @env1:___compilesPythonDef___: each name: aName]]]] ifNone: [nil].
	"Then only a dispatcher can lead to what is gone, which has no category."
	unchanged := (giver ~~ nil
		and: [giver == aClass or: [(mro indexOf: giver) < (mro indexOf: aBase)]])
			or: [aBoolean not and: [self ___has___: aName of: giver givenTo: aClass]].
	(unchanged and: [aChange not]) ifTrue: [^ false].
	removed := unchanged
		ifTrue: [#(nil)]
		ifFalse: [#(nil 'Grail-MI-Inherited' 'Grail-Attr Method Shadows'
			'Grail-Class Side Forwarders' 'Grail-Fixed Arity Forwarders')].
	dispatched := aClass ___grailSelfSendNameConsidered___: aName.
	{ aClass. aClass class } do: [:side |
		((side selectorsForEnvironment: 1) select: [:sel |
			aClass ___grailSelectorMatchesPythonName___: sel name: aName asString]) do: [:sel | | category |
				category := side categoryOfSelector: sel environmentId: 1.
				(removed includes: (category ifNotNil: [category asString])) ifTrue: [ | shadow |
					"Only a def is kept: a handle on a stand-in has a def's selector too."
					(category == nil or: [category = #'Grail-MI-Inherited'])
						ifTrue: [self ___setAside___: sel of: side].
					shadow := ('___grailOrig_' , sel asString) asSymbol.
					(side includesSelector: shadow environmentId: 1)
						ifTrue: [side @env1:___removeSelector: shadow environmentId: 1].
					side @env1:___removeSelector: sel environmentId: 1]]].
	aClass ___grailForgetSelfSendNameConsidered___: aName.
	"``C.m'' for a @classmethod or @staticmethod is one handle a class and name,
	stamped when it was made: the next read has to make another."
	(SessionTemps current at: #'GrailBoundMethodCache' otherwise: nil) ifNotNil: [:handles |
		handles keysAndValuesDo: [:receiver :byName |
			((receiver isKindOf: Behavior)
				and: [receiver == aClass or: [receiver inheritsFrom: aClass]])
					ifTrue: [byName removeKey: aName ifAbsent: []]]].
	holder := aClass @env1:___dynInstVars___.
	(unchanged not and: [(holder isKindOf: GrailClassAttrHolder) and: [holder ___isInherited___: aName]])
		ifTrue: [holder removeDynamicInstVar: aName].
	(giver == nil or: [unchanged or: [aClass inheritsFrom: giver]])
		ifFalse: [self ___give___: aName of: giver to: aClass].
	"A value hides the methods the superclass chain has, for plain sends too."
	unchanged ifFalse: [
		provider := mro detect: [:each |
			(each isKindOf: Behavior)
				and: [(self @env1:___ownHolderValue___: aName of: each) ~~ nil
				or: [each == giver]]] ifNone: [nil].
		provider == nil ifFalse: [
			self ___forwardCallsToValues___: ((self ___valuesOf___: provider hidingMethodsOf: aClass)
				select: [:each | each == aName]) in: aClass]].
	dispatched ifTrue: [aClass ___grailInstallSelfSendDispatchers___: aName].
	"aClass may hold a copy where it held none (Object >> ___mergedCopyHolders___:)."
	reached := SessionTemps current at: #'GrailMroReachers' otherwise: nil.
	reached == nil ifFalse: [
		mro do: [:each | (reached at: each otherwise: nil) ifNotNil: [:entry |
			(entry at: 2) remove: aName ifAbsent: []]]].
	^ true

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___remintedThisSession___ [
	"Classes this session RE-MINTED -- minted while a live previous class of the
	same registry key existed.  Read by the base-change refusal in
	___canonicalSubclassOf:name:module:instVarNames:classInstVarNames:, because
	a re-mint cascades: a subclass of a re-minted class sees a different parent
	object under the same name and is not changing its own bases.

	Session-local and never reset. Suppressing a later refusal about a
	descendant of a class whose instances are already stranded is the safe
	direction; a false refusal would make a module un-importable."

	| st set |
	st := SessionTemps current.
	set := st at: #'GrailRemintedClasses' otherwise: nil.
	set isNil ifTrue: [
		set := IdentitySet new.
		st at: #'GrailRemintedClasses' put: set].
	^ set

]

{ #category : 'Grail-Install' }
importlib class >> ___removeStaleChangeStamps___ [
	"Remove the change stamps Grail's own runtime compiles left in the user's
	session-method packages, and answer how many entries were removed (#1971).

	Before #1962 and #2108, an environment-0 compile Grail made at runtime -- a
	class's or a module's ``__transient__'' readers, a module's spilled globals,
	a C extension's module class -- went through Behavior >>
	compileMethod:dictionaries:category:environmentId:.  The method went into the
	class's own method dictionary, but with the user's GsPackagePolicy enabled
	the kernel also stamps it: GsPackage >> setStamp:forBehavior:forMethod: files
	the class in the package's environment-0 map as

	  aClass -> {methodDict. categoryDict. stampDict. pragmaDict}

	with both method dictionaries EMPTY and stampDict at: aClass holding the
	stamps.  Once committed, that entry alone kept the class persistent: a
	session-local ``__main__'' class, or a deployed module's class that
	``forget'' cannot reach.  Nothing reads the stamp of a method no package
	holds, so the entry is dead weight.

	An entry is removed only when ALL of these hold:
	- it holds no session method: its method dictionary is empty, so removing it
	  removes no code;
	- its class is not a kernel class: no dictionary in the policy's
	  externalSymbolList holds a version of it -- the test
	  GsPackagePolicy >> permitSessionMethodFor:selector:environmentId: applies
	  -- so Grail-Kernel's entries and a stamp on any kernel class are kept;
	- its class is one Grail built: a Python class statement's class (it
	  answers ___pyDefinedClass___ in environment 1) or a module class, so a
	  stamp a Smalltalk tool left on the user's own Smalltalk class is kept.
	Only environment 0 is looked at: no environment-1 compile stamps, and a
	@smalltalk_class extension of a kernel class is an environment-1 session
	method.  A second run finds nothing."

	| policy kernel removed |
	policy := GsPackagePolicy current.
	kernel := [:cls | (policy externalSymbolList ifNil: [#()]) anySatisfy: [:dict | | k |
		k := dict at: cls name otherwise: nil.
		k isBehavior and: [cls isVersionOf: k]]].
	removed := 0.
	policy packages_Do: [:package | | map stale |
		map := package sessionMethods.
		stale := map isNil
			ifTrue: [#()]
			ifFalse: [map keys select: [:behavior | | cls |
				cls := behavior theNonMetaClass.
				((map at: behavior) at: 1) isEmpty
					and: [(kernel value: cls) not
					and: [(cls whichClassIncludesSelector: #'___pyDefinedClass___' environmentId: 1) notNil
						or: [(cls allSuperclasses detect: [:each | each isVersionOf: module] ifNone: [nil]) notNil]]]]].
		stale do: [:behavior | map removeKey: behavior].
		removed := removed + stale size.
		false].
	^ removed

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___removeStaleModuleMethods___: previousMethods from: aModuleClass boundBy: moduleAst functions: functionNames [
	"Remove what the previous build of aModuleClass generated and this one did
	not compile again (issue #1219).

	A rebuild -- importlib.reload, or a fresh gem rebuilding a stale committed
	module INTO its instance -- recompiles the module class in place, and a
	build only ever adds methods.  A def compiles to one selector per call
	shape: ``def f(a, b)'' to the fixed ``f:_:'' plus ``_f:kw:'', ``def f(a,
	b=None)'' to ``_f:kw:'' alone.  So after that edit the old ``f:_:'' was
	still there, BoundMethod tries the fixed form first, and ``f(1, 2)'' ran
	the OLD body while ``f(1)'' ran the new one -- committed with the rebuild,
	for every later gem too.

	A method is stale when the build left it untouched: the same GsNMethod
	still sits under its selector.  Removed when the new source still BINDS its
	Python name -- as a def in another shape, a variable, a class or an import
	-- because then the old body can only be wrong.  A name the new source does
	not mention at all keeps its old def here, as CPython's reload keeps the old
	function in the module's namespace.  A load that is not a reload
	(___loadModuleFromPath___:name:) collects those in SessionTemps
	(#'GrailStaleDefMethods') and drops them with the rest of the name
	(___dropGlobalsNotRebound___:name:ast:path:rebound:staleDefs:, #2779).

	The class side's metadata is regenerated whole, so anything there the
	build did not recompile -- a docstring or a type-parameter table the source
	no longer has -- is gone.  So is a module body's statement helper
	(``___irModStmt_<offset>___'', ModuleBodySeam), and a class statement's
	helper (``___irClassDef_<offset>_<C>___'', P4.4b): each selector names the
	statement's offset, so an edit above it renames it, and a rebuild on the
	text arm compiles none -- either way the old helper belongs to no build."

	| bound sides stash |
	bound := self ___bodyBoundNamesOf___: moduleAst functions: functionNames.
	stash := SessionTemps current at: #'GrailStaleDefMethods' otherwise: nil.
	sides := Array with: aModuleClass with: aModuleClass class.
	1 to: 2 do: [:i | | b pmd |
		b := sides at: i.
		pmd := b persistentMethodDictForEnv: 1.
		(previousMethods at: i) keysAndValuesDo: [:sel :meth |
			(pmd ~~ nil and: [(pmd at: sel otherwise: nil) == meth]) ifTrue: [ | pyName |
				pyName := nil.
				(i = 2 or: [(ModuleBodySeam isHelperSelector: sel)
					or: [(BaseException ___classBodyHelperClassNameFor___: sel) notNil
					or: [pyName := self pythonNameOfSelector: sel.
						pyName notNil and: [bound includes: pyName asSymbol]]]])
					ifTrue: [b @env1:___removeSelector: sel environmentId: 1]
					ifFalse: [(stash notNil and: [pyName notNil]) ifTrue: [
						stash add: { b. sel. meth. pyName asSymbol }]]]]].
	^ aModuleClass

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___renewDispatchersOf___: aModuleClass [
	"aModuleClass has been built again into the same class.  A name this session
	had put dispatchers over -- ``m.f = g'' from outside, a decorated def, or a def
	the module binds again (module >> ___divertCallsOfDef___:) -- still had them,
	and they fall through to a copy of the method the last build compiled: after
	importlib.reload(m), m.f(x) ran the old def.

	So drop them and make them afresh from the methods there are now.  Made, and
	not left to the next store: a name the new source does not mention keeps the
	value it was given.

	Only them: a selector whose ``___grailOrig_'' shadow is beside it, and the
	shadow.  The module object survives the rebuild, and with it the globals this
	session stored in it (module class >> ___installSessionGlobalReaders___).
	Without their readers, which are session methods too, pydoc.pager read as the
	def for ever after one store, a reload and another store."

	| considered names |
	considered := SessionTemps current
		at: aModuleClass ___grailSelfSendDispatcherKey___ otherwise: nil.
	considered isNil ifTrue: [^ self].
	names := considered at: aModuleClass otherwise: nil.
	(names isNil or: [names isEmpty]) ifTrue: [^ self].
	names := names asArray.
	considered removeKey: aModuleClass ifAbsent: [].
	{ aModuleClass. aModuleClass class } do: [:c |
		(c @env1:___dropSessionMethods___) ifNotNil: [:byEnv |
			byEnv keysAndValuesDo: [:env :methods |
				methods keysAndValuesDo: [:sel :meth |
					((sel asString beginsWith: '___grailOrig_')
						or: [methods includesKey: ('___grailOrig_' , sel asString) asSymbol])
							ifFalse: [c @env1:___installSessionMethod: meth as: sel environmentId: env]]]]].
	names do: [:each |
		[aModuleClass ___grailInstallSelfSendDispatchers___: each]
			on: AbstractException do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: nil]]

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___reopenToStores___: aClass [
	"A store of a name on a class, or on one in its MRO, put a dispatcher over the
	method the class runs for it, its own def or one it inherits (Object class >>
	___grailInstallSelfSendDispatchers___:).  aClass is to have other methods: take
	away the dispatchers over those it does not define, and answer their names and
	those it was asked about in vain, for the caller to ask again about what it has
	then.  A dispatcher over a def of its own stays."

	| considered names reopened |
	considered := SessionTemps current at: aClass ___grailSelfSendDispatcherKey___ otherwise: nil.
	names := considered == nil ifTrue: [nil] ifFalse: [considered at: aClass otherwise: nil].
	names == nil ifTrue: [^ #()].
	reopened := OrderedCollection new.
	names asArray do: [:name | | keeps |
		keeps := false.
		{ aClass. aClass class } do: [:side |
			(self ___pythonNameFamilyOf___: name) do: [:sel | | methods shadow |
				methods := side transientMethodDictForEnv: 1.
				shadow := ('___grailOrig_' , sel asString) asSymbol.
				(methods ~~ nil
					and: [(methods at: sel otherwise: nil) ~~ nil
					and: [side includesSelector: shadow environmentId: 1]]) ifTrue: [
						(#(nil #'Grail-MI-Inherited') includes: (side categoryOfSelector: sel environmentId: 1))
							ifTrue: [
								self ___setAside___: sel of: side.
								side @env1:___removeSelector: sel environmentId: 1]
							ifFalse: [keeps := true]]]].
		keeps ifFalse: [
			aClass ___grailForgetSelfSendNameConsidered___: name.
			reopened add: name]].
	^ reopened
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___reparent___: aClass to: aRoot [
	"Make aRoot aClass's Smalltalk superclass, on the class and the metaclass, so
	the VM's method lookup in every environment, and every walk of the
	superclass chain -- isKindOf:, an ``except'' clause's handles: -- follow the
	new base.

	The kernel has no message that changes a superclass (``instVarAt:put:'' on a
	class's own slots is refused), so the slot is written directly.  That is
	sound only between classes of the same shape, which ___rootForBases___:of:
	has established.  The method lookup caches remember the old answers: the
	merge that comes next asks whether the superclass chain has a method, and
	left out an old superclass's @classmethod that it no longer has."

	| slot |
	slot := Behavior allInstVarNames indexOf: #superClass.
	aClass _unsafeAt: slot put: aRoot.
	aClass class _unsafeAt: slot put: aRoot class.
	Behavior _clearLookupCaches: 1; _clearLookupCaches: 0
]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___replayExitCallbacksOf___: aModuleName [
	"This session binds the deployed module aModuleName and does not run its
	body: register what the body gave to atexit.register()
	(___noteExitCallback___:), once in a session.

	Those of the modules it imports first, as CPython's import would: the
	session may use this module without ever binding them, and a callback has to
	run whether or not anything else of its module is used.

	Straight into atexit's session state, whose shape src/python/stdlib/atexit.py
	gives, so that binding a module does not import atexit."

	| seen deps record module state callbacks |
	seen := self ___exitCallbacksRegistered___.
	(seen includes: aModuleName asString) ifTrue: [^ self].
	(self ___grailNeedsNamespaceOf___: aModuleName) ifTrue: [
		^ self ___grailInNamespaceOf___: aModuleName do: [
			self ___replayExitCallbacksOf___: aModuleName]].
	seen add: aModuleName asString.
	deps := self ___canonicalModuleDeps___ ifNotNil: [:reg | reg at: aModuleName asString otherwise: nil].
	deps isNil ifFalse: [
		(deps at: 2) do: [:pair | self ___replayExitCallbacksOf___: (pair at: 1)]].
	record := self ___bodyRecord___: #'GrailCanonicalExitCallbacks' of: aModuleName.
	(record isNil or: [record isEmpty]) ifTrue: [^ self].
	"A module that another imports is not bound yet, and its callback reads its
	globals: logging's shutdown() a list that __session_init__ makes.  Bound
	here, as an import would; this method is then done for it (seen)."
	module := self ___canonicalModules___ at: aModuleName asString otherwise: nil.
	(module notNil and: [
		(module class ___sessionInstances___ at: module class otherwise: nil) isNil])
			ifTrue: [self ___canonicalInstanceForModuleClass___: module class].
	state := (Python at: #gemstone) @env1:instance @env1:sessionDict: 'atexit'.
	callbacks := state @env1:get: 'callbacks'.
	(callbacks == nil or: [callbacks == None]) ifTrue: [
		callbacks := OrderedCollection new.
		state @env1:__setitem__: 'callbacks' _: callbacks].
	record do: [:each | callbacks addFirst: each]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___resetClassAttrOverlay___: aClass [
	"Warm-reuse hygiene (docs/Persistent_Modules_and_Classes.md par.7).  Drop
	any session-local class-attr overlay entries recorded for aClass on a
	PRIOR import in this session, so re-executing the module body -- e.g. a
	test that removed the module from sys.modules to force a fresh import, or
	the in-run re-imports the warm-reuse path is built to make cheap -- starts
	the class's runtime attribute state clean instead of inheriting the
	previous run's ``Cls.x = v'' overlay.  Removes only aClass's OWN entry
	(superclass overlay entries belong to other classes); committed
	definitional state on the class itself is untouched.  Returns aClass so it
	can sit inline in the class-build emit."

	| st ov |
	st := SessionTemps current.
	ov := st at: #'GrailClassAttrOverlay' otherwise: nil.
	ov == nil ifTrue: [^ aClass].
	(ov includesKey: aClass) ifTrue: [ov removeKey: aClass].
	^ aClass

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___resetMintedThisLoad___: aModuleName [
	"Called right before a module body executes (cold import / reload)."

	| map |
	map := SessionTemps current at: #'GrailMintedThisLoad' otherwise: nil.
	map isNil ifFalse: [
		map removeKey: aModuleName asString asSymbol ifAbsent: []].
	"...and what it built by a claim (___builtSubclassOf:...)."
	map := SessionTemps current at: #'GrailBuiltThisLoad' otherwise: nil.
	map isNil ifFalse: [
		map removeKey: aModuleName asString asSymbol ifAbsent: []].

]

{ #category : 'Grail-Configuration' }
importlib class >> ___resolveGrailDir___ [
	"Best guess at the checkout root for a session that never sent
	grailDir:.  Two candidates, in preference order:

	  1. GRAIL_DIR from the GEM's environment.  install.sh exports it
	     (derived from its own location), and a LINKED gem IS the topaz
	     process, so it sees the value exported by the shell.  An RPC gem
	     inherits the NetLDI's environment instead -- which is why
	     tests/scripts/runConcurrentImportRpc.gs templates the path into
	     its script text rather than reading the variable.
	  2. The directory topaz was launched from.

	A candidate that actually holds src/python/stdlib beats one that does
	not, so a stale GRAIL_DIR naming another checkout (this host has more
	than one) or a directory that has since moved cannot outrank a correct
	CWD.  If neither validates, the first non-nil candidate is answered
	anyway -- never worse than the nil this used to return, and
	___moduleNotFoundMessage___: then turns the resulting import failure
	into a configuration message instead of a bogus missing-module one.

	No ``^'' out of the do: block: this is reachable from the CPython
	shim's PyInit user-action callback by way of ___moduleNameToPath___:,
	where a non-local return from a real block raises RT_ERR_CANT_RETURN
	(2079).  Same constraint, and same workaround, as that method."

	| candidates result |
	candidates := OrderedCollection new.
	(System gemEnvironmentVariable: 'GRAIL_DIR') ifNotNil: [:e |
		e isEmpty ifFalse: [candidates add: e]].
	GsFile serverCurrentDirectory ifNotNil: [:c |
		c isEmpty ifFalse: [candidates add: c]].
	result := nil.
	candidates do: [:each |
		(result isNil and: [self ___looksLikeGrailDir___: each])
			ifTrue: [result := each]].
	(result isNil and: [candidates isEmpty not])
		ifTrue: [result := candidates first].
	^ result

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___resolveMroEntries___: basesArray [
	"PEP 560's base substitution.  Answers basesArray ITSELF when nothing
	changed, so the caller can tell whether the hook fired without comparing
	contents.

	Each non-class base is asked for __mro_entries__(bases), given the WHOLE
	original bases tuple -- not just itself -- because a base may want to know
	what it is sitting among.  The answer is a tuple spliced in at that
	position, and an EMPTY one removes the base entirely: ``class D(A, c)''
	where c contributes nothing is just ``class D(A)''.

	A non-class base with no __mro_entries__ is left exactly where it was, so
	whatever diagnosis it would have produced still happens further down
	rather than being turned into a confusing failure here."

	| out any origTuple |
	any := false.
	out := OrderedCollection new.
	origTuple := tuple @env0:withAll: basesArray.
	basesArray do: [:b |
		(b isKindOf: Behavior)
			ifTrue: [out add: b]
			ifFalse: [
				| entries hook |
				"The hook may be a compiled ``__mro_entries__'' method OR a
				callable ASSIGNED onto a function -- ``NamedTuple.__mro_entries__
				= _namedtuple_mro_entries'' in CPython's typing.py.  Sending the
				selector reaches only the first, so the second raised a DNU that
				the guard below then read as 'this base has no hook' and left the
				BoundMethod in place.  ___grailMroEntriesHook___ knows both homes;
				see it for why there are two."
				hook := [b @env1:___grailMroEntriesHook___]
					on: AbstractException do: [:ex | ex return: nil].
				"The CALL is not guarded, only the lookup above.  A hook that
				raises is how a base says it cannot be subclassed -- ``class
				D(Ts)'' is CPython's ``Cannot subclass an instance of
				TypeVarTuple'', raised from TypeVarTuple.__mro_entries__ -- and
				swallowing it left the base in place for a later, wrong
				diagnosis about a non-class base."
				entries := hook == nil
					ifTrue: [#'___noHook___']
					ifFalse: [b @env1:___grailMroEntriesFor___: origTuple hook: hook].
				entries == #'___noHook___'
					ifTrue: [out add: b]
					ifFalse: [
						"CPython's __build_class__ refuses anything but a tuple --
						a hook answering None was a Smalltalk DNU on ``do:''
						that took the whole session down."
						"Array, not tuple: Grail's own hooks (PyGenericAlias's)
						answer a Smalltalk Array, of which tuple is a subclass."
						(entries @env0:isKindOf: Array) ifFalse: [
							^ TypeError @env1:___signal___:
								'__mro_entries__ must return a tuple'].
						any := true.
						entries do: [:each | out add: each]]]].
	"A base that is still not a class once every hook has run is type.__new__'s
	``bases must be types'' -- ``class A(List[int], object())''.  Only when
	there is more than one base, which is where CPython's message comes from
	(a sole non-class base reaches ___subclass___:, which has its own
	diagnosis), and never for a BoundMethod: Grail's canonical ``type'' and
	its module-level class stand-ins are BoundMethods, and ___subclass___:
	handles those."
	any ifTrue: [
		out size > 1 ifTrue: [
			out do: [:each |
				((each @env0:isKindOf: Behavior) or: [(each @env0:isKindOf: BoundMethod)
					or: [(each @env0:isKindOf: ShimForeignObject)
						and: [(each @env1:___grailForeignTypeCheck___: each subclass: true) @env0:notNil]]])
					ifFalse: [^ TypeError @env1:___signal___: 'bases must be types']]].
		^ out asArray].
	^ basesArray

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreAllBodyClassAttrs___ [
	"Replay every deployed module body's recorded class-attribute stores into
	this session's overlay -- see ___recordBodyClassAttr___:name:value:.

	ALL modules, not just the one being bound, for ___restoreAllCanonical-
	Metaclasses___'s reason: a deployed module's classes are reachable through
	other modules' committed globals without that module ever being bound.

	Once per session per module (GrailBodyClassAttrsReplayed), so a later bind
	cannot resurrect an attribute this session deleted, and only into an EMPTY
	overlay slot, so it never overwrites this session's own store.  A module
	whose body ran in this session is marked too: its stores are already in the
	overlay, first hand.  PEEKS the registry, since this is a read path."

	self ___grailSessionNamespacesDo___: [:ns |
		self ___restoreAllBodyClassAttrsIn___: ns.
		self ___restoreAllBodyDeletedDefsIn___: ns.
		self ___seedTransientClassAttrsIn___: ns].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreAllBodyClassAttrsIn___: ns [
	"___restoreAllBodyClassAttrs___ for one namespace."

	| st done ov |
	st := SessionTemps current.
	done := st at: #'GrailBodyClassAttrsReplayed' otherwise: nil.
	done isNil ifTrue: [
		done := Set new.
		st at: #'GrailBodyClassAttrsReplayed' put: done].
	self ___bodyRecordsIn___: ns key: #'GrailCanonicalBodyClassAttrs' do: [:modName :inner |
		(done includes: modName asString) ifFalse: [
			done add: modName asString.
			inner keysAndValuesDo: [:cls :attrs |
				(cls isKindOf: Behavior) ifTrue: [
					ov := st at: #'GrailClassAttrOverlay' otherwise: nil.
					ov isNil ifTrue: [
						ov := IdentityKeyValueDictionary new.
						st at: #'GrailClassAttrOverlay' put: ov].
					attrs keysAndValuesDo: [:sym :val | | slot |
						slot := ov at: cls otherwise: nil.
						slot isNil ifTrue: [
							slot := KeyValueDictionary new.
							ov at: cls put: slot].
						(slot includesKey: sym) ifFalse: [slot at: sym put: val].
						cls @env1:___noteClassDunderStore___: sym.
						cls @env1:___grailNoteMetaclassStore___: val]]]]].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreAllBodyDeletedDefsIn___: ns [
	"Replay every deployed module body's recorded deletions as this session's
	tombstones -- see ___recordBodyDeletedDef___:of:.  Once per session per
	module (GrailBodyDeletedDefsReplayed), for ___restoreAllBodyClassAttrsIn___:'s
	reason; a module whose body ran in this session tombstoned its names first
	hand, and marking them again changes nothing.  PEEKS the registry."

	| st done |
	st := SessionTemps current.
	done := st at: #'GrailBodyDeletedDefsReplayed' otherwise: nil.
	done isNil ifTrue: [
		done := Set new.
		st at: #'GrailBodyDeletedDefsReplayed' put: done].
	self ___bodyRecordsIn___: ns key: #'GrailCanonicalBodyDeletedDefs' do: [:modName :rec |
		(done includes: modName asString) ifFalse: [
			done add: modName asString.
			(rec at: 2) do: [:sym | (rec at: 1) @env1:___markGlobalDeleted___: sym]]].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreAllCanonicalMetaclasses___ [
	"Install the committed metaclass record for EVERY deployed class that has
	one, not just for the module being bound -- ___restoreCanonicalMiRecords___'s
	reasoning, applied to the other record only the class build writes.

	``_collections_abc'' is the shape that needed it.  It is a bridge whose body
	is ``from collections.abc import *'', so once deployed its body does not run
	and collections.abc is never bound by it -- yet collections.abc's classes are
	reachable the whole time through its committed globals.  pathlib reaches
	Sequence exactly that way.  When pathlib then REBUILT (stale because ``re'',
	which deployFrameworks deliberately leaves undeployed, was imported first),
	``class _PathParents(Sequence)'' found no metaclass on Sequence's chain, so
	ABCMeta.__new__ never ran: no __abstractmethods__ of its own, the inherited
	Sequence set in its place, and ``Path('/a/b').parents'' refused to
	instantiate.  Measured in a fresh session after a deploy:

	    import re, pathlib, collections.abc      -> parents[0] raises TypeError
	    import collections.abc, re, pathlib      -> '/a'

	so, like the MI record, the answer depended on whether anything had bound
	the owning module yet.  A metaclass record says what type(C) IS, so it is
	wrong rather than early when missing.

	Fills only what is MISSING, so it never overwrites a record this session's
	own cold build wrote, and re-running it is free: 65 entries across 16
	modules on a deployed gs40."

	"Every namespace the session reads, as ___restoreCanonicalMiRecords___ does."
	self ___grailSessionNamespacesDo___: [:ns | self ___restoreAllCanonicalMetaclassesIn___: ns].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreAllCanonicalMetaclassesIn___: ns [
	"___restoreAllCanonicalMetaclasses___ for one namespace."

	| reg classes |
	reg := ns at: #'GrailCanonicalMetaclasses' otherwise: nil.
	classes := ns at: #'GrailCanonicalClasses' otherwise: nil.
	(reg isNil or: [classes isNil]) ifFalse: [reg keysAndValuesDo: [:modName :inner |
		inner isNil ifFalse: [
			inner keysAndValuesDo: [:aClassName :meta |
				| cls |
				cls := classes
					at: (modName asString , '.' , aClassName asString)
					otherwise: nil.
				((cls isKindOf: Behavior) and: [(meta isKindOf: Behavior)
					and: [(cls @env1:___grailOwnMetaclass___) isNil]])
						ifTrue: [cls @env1:___grailSetMetaclass___: meta]]]]].
	"And the classes a module body minted by calling a metaclass directly --
	see ___recordDirectMetaclass___:meta:.  Keyed by the class itself, since
	such a class has no registry name."
	self ___bodyRecordsIn___: ns key: #'GrailCanonicalDirectMetaclasses' do: [:modName :inner |
		inner keysAndValuesDo: [:cls :meta |
			((cls isKindOf: Behavior) and: [(meta isKindOf: Behavior)
				and: [(cls @env1:___grailOwnMetaclass___) isNil]])
					ifTrue: [cls @env1:___grailSetMetaclass___: meta]]].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreCanonicalClassStructure___: aModuleName [
	"Re-establish, for a module whose body did NOT run, the two session-local
	class registries the build would have written: the MI bases/MRO record and
	the direct-subclass links.  Called from the same places as
	___restoreCanonicalMetaclasses___ -- the warm bind and the singleton adopt.

	The subclass links need no committed record: ___subclass___ registers a class
	under the base it ROOTS it at, which is its Smalltalk superclass, so the link
	is re-derivable from the class itself.  A secondary base finds the class
	through the MI record instead (see ___subclassRegistry___), which is why
	restoring that record is what makes __subclasses__ whole for an MI class.

	FIDELITY LIMIT, stated rather than hidden: CPython's __subclasses__ answers
	definition order and this restores registry-iteration order.  Nothing in the
	suite or the corpus asserts that order, and abc.py -- the one stdlib consumer
	that matters here -- reads __mro__, which IS restored exactly.

	PEEK the registries, never the creating accessors: this is a READ path, and
	lazily creating a registry here would write UserGlobals and dirty a session
	that has merely imported something (docs/GemDB_Module.md, session hygiene).
	The generation check has already run by the time a bind reaches here."

	| classes prefix inner |
	classes := self ___grailNamespace___ at: #'GrailCanonicalClasses' otherwise: nil.
	classes isNil ifTrue: [^ self].
	prefix := aModuleName asString , '.'.
	inner := (self ___grailNamespace___ at: #'GrailCanonicalClassStructure' otherwise: nil)
		ifNil: [nil]
		ifNotNil: [:reg | reg at: aModuleName asString otherwise: nil].
	classes keysAndValuesDo: [:key :cls |
		| ks |
		ks := key asString.
		((ks size > prefix size)
			and: [(ks copyFrom: 1 to: prefix size) = prefix
			and: [cls isKindOf: Behavior]]) ifTrue: [
				| shortName rec |
				shortName := ks copyFrom: prefix size + 1 to: ks size.
				"Idempotent: ___registerSubclass___ ignores a class already
				recorded under that base, so re-binding a module in the same
				session changes nothing."
				"Credited to the BOUND module, whose body would have made the
				link, never to whichever importer is running -- see
				___registerSubclass___:of:origin:."
				cls superclass isNil ifFalse: [
					self ___registerSubclass___: cls of: cls superclass
						origin: aModuleName asString].
				rec := inner isNil ifTrue: [nil] ifFalse: [inner at: shortName otherwise: nil].
				rec isNil ifFalse: [
					"Same shape ___registerBases___: stores: {basesArray. mroArray}."
					self ___miRegistry___ at: cls put: rec.
					"And the exception-handler filter the class body would have
					populated had it run -- see ___registerMiExceptionBases___:mro:."
					self ___registerMiExceptionBases___: cls mro: (rec at: 2).
					"...and which of its bases a superclass-chain walk misses
					(___noteOffChainClasses___:mro:)."
					self ___noteOffChainClasses___: cls mro: (rec at: 2)]]].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreCanonicalFunctionSlots___ [
	"A module was bound from the repository, or adopted, without its body
	running: the def-time names of the functions its body made are in its
	committed record (___recordFunctionSlotsOf___:name:), not in this session.

	Nothing is read here.  The record is merged on the first function-attribute
	read that misses afterwards (ExecBlockAttrs class >>
	___mergeCommittedSlots___), so a bind costs one SessionTemps removal and a
	session that never asks a deployed function its name pays nothing more.
	Writes nothing persistent."

	ExecBlockAttrs ___committedSlotsStale___.
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreCanonicalMetaclasses___: aModuleName [
	"Re-establish this session's metaclass records for a module whose body did
	NOT run -- the warm bind and the singleton adopt.  A no-op for a module that
	recorded none, which is nearly all of them.

	Reads the class registry DIRECTLY rather than through
	___canonicalClassProbe___: the probe additionally requires this session's
	hash-state map to say #match, which the singleton-adopt path never sets --
	it binds committed code to committed dependencies with no hash check at all.
	Restoring the record is the same operation either way.

	___grailSetMetaclass___ is idempotent and per session, so re-running this
	for an already-restored module costs a few dictionary reads and changes
	nothing."

	| reg inner classes |
	"PEEK the registries, never the creating accessors: this is a READ
	path (the warm bind and the singleton adopt), and lazily creating a
	registry here writes UserGlobals -- on an image where only gemdb was
	deployed, a fresh session's first ``import gemdb'' materialised
	GrailCanonicalMetaclasses and marked the session as needing a commit
	(docs/GemDB_Module.md, session hygiene: reads leave nothing to
	commit).  The generation check has already run by the time a warm
	bind reaches here (___canonicalModules___ runs it), and an absent
	registry means the same thing a missing inner entry does: nothing
	to restore."
	reg := self ___grailNamespace___ at: #'GrailCanonicalMetaclasses' otherwise: nil.
	reg isNil ifTrue: [^ self].
	inner := reg at: aModuleName asString otherwise: nil.
	inner isNil ifTrue: [^ self].
	classes := self ___grailNamespace___ at: #'GrailCanonicalClasses' otherwise: nil.
	classes isNil ifTrue: [^ self].
	inner keysAndValuesDo: [:aClassName :meta |
		| cls |
		cls := classes
			at: (aModuleName asString , '.' , aClassName asString)
			otherwise: nil.
		((cls isKindOf: Behavior) and: [meta isKindOf: Behavior]) ifTrue: [
			cls @env1:___grailSetMetaclass___: meta]].
	^ self

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___restoreCanonicalMiRecords___ [
	"Install the committed MI bases/MRO record for EVERY deployed class that has
	one, not just for the module being bound.

	The per-module restore is not enough, because a deployed module's committed
	globals can name classes belonging to a module this session never binds.
	``decimal'' was exactly that shape while it was a Grail shim whose whole body
	was ``from _pydecimal import *'' (before #3428), and a DEPLOYED module's body
	does not run -- so the star-import never executed, _pydecimal was never
	imported, never appeared in sys.modules, and nothing ever called the restore
	for it.  Its classes were reachable the whole time, through decimal's
	committed globals.

	Measured on gs40, in one session against a repository with the closure
	deployed:

	    import decimal
	    decimal.DivisionByZero.__bases__           -> ('DecimalException',)
	    issubclass(.., ZeroDivisionError)          -> False
	    <raise one>                                 -- adopts _pydecimal's singleton
	    decimal.DivisionByZero.__bases__           -> ('DecimalException', 'ZeroDivisionError')
	    issubclass(.., ZeroDivisionError)          -> True

	so the answer depended on whether anything had happened to touch the owning
	module yet -- and the committed record was sitting in
	``GrailCanonicalClassStructure'' the entire time, correct and unread.

	Driven from the STRUCTURE registry rather than from the class registry: only
	MI classes have a record at all, so this walks a handful of entries where the
	per-module restore scans every canonical class.  That is what makes it
	affordable on every bind instead of needing a once-per-session memo -- and a
	memo would have to be invalidated by the D7 generation check, one more
	invariant to keep in step by hand.

	Fills only what is MISSING, so it never overwrites a record this session's own
	cold import wrote, and re-running it is free.

	Deliberately NOT the subclass links, which the per-module restore also does.
	Those are reported by __subclasses__, and CPython lists a subclass only once
	its module has been imported; the MI record answers __bases__, __mro__ and
	issubclass, which describe the class itself and are wrong rather than merely
	early."

	"Every namespace the session reads: the shared base's classes are reachable
	from an app's globals exactly as another module's are from a module's."
	| reg |
	reg := self ___miRegistry___.
	self ___grailSessionNamespacesDo___: [:ns |
		| structure classes |
		structure := ns at: #'GrailCanonicalClassStructure' otherwise: nil.
		classes := ns at: #'GrailCanonicalClasses' otherwise: nil.
		(structure isNil or: [classes isNil]) ifFalse: [
			structure keysAndValuesDo: [:modName :inner |
				inner isNil ifFalse: [
					inner keysAndValuesDo: [:shortName :rec |
						| cls |
						cls := classes
							at: (modName asString , '.' , shortName asString)
							otherwise: nil.
						((cls isKindOf: Behavior) and: [(reg includesKey: cls) not])
							ifTrue: [reg at: cls put: rec]]]]]].
	^ self

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___restoreCompileFilename___: aFilenameOrNil [
	"Put back the filename the tokenizer's warnings name, or none."

	aFilenameOrNil isNil
		ifTrue: [SessionTemps current removeKey: #'GrailCompileFilename' ifAbsent: [nil]]
		ifFalse: [SessionTemps current at: #'GrailCompileFilename' put: aFilenameOrNil]

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___restoreMro___: aRecord [
	"Undo one ___mroInternal___: -- unless the class has been given a newer MRO
	since, which then stands (``Do not rollback if cls has a newer version of
	MRO'', type_set_bases)."

	| cls snapshot entry |
	cls := aRecord at: 1.
	(self ___storedMroOf___: cls) == (aRecord at: 2) ifFalse: [^ self].
	snapshot := aRecord at: 3.
	(snapshot at: 1) isNil
		ifTrue: [self ___mroOverrideRegistry___ removeKey: cls ifAbsent: [nil]]
		ifFalse: [self ___mroOverrideRegistry___ at: cls put: (snapshot at: 1)].
	entry := self ___miRegistry___ at: cls otherwise: nil.
	entry isNil ifTrue: [^ self].
	(snapshot at: 2) isNil
		ifTrue: [self ___miRegistry___ removeKey: cls ifAbsent: [nil]]
		ifFalse: [entry at: 2 put: (snapshot at: 2)]
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___restructureForBases___: aClass [
	"Rebuild aClass's dispatch for the bases now recorded for it: re-rooted at
	their solid base, what an earlier merge copied in taken out, the secondary
	bases' merged in again, and a metaclass mro()'s order applied over that --
	what a class statement with these bases would have built.

	Re-rooting changes which classes aClass reaches through its superclass
	chain, so they are noted again (___noteOffChainClasses___:mro:): the MRO
	was recorded while the old chain still stood."

	| bases root |
	bases := self ___basesOf___: aClass.
	root := self ___rootForBases___: bases of: aClass.
	aClass superclass == root ifFalse: [self ___reparent___: aClass to: root].
	self ___dropMergedMethods___: aClass.
	"What it asks an old base's hook with would keep a new base's def out; the
	caller settles the two when every class has its methods."
	#(#'__setattr__' #'__delattr__') do: [:each |
		(self @env1:___ownHolderValue___: each of: aClass) == nil
			ifTrue: [aClass @env1:___grailRemoveProtocolForwarders___: each]].
	bases size > 1 ifTrue: [self ___mergeSecondaryBases___: aClass bases: bases].
	self ___applyMroOverrideDispatch___: aClass.
	self ___noteOffChainClasses___: aClass mro: (self ___mroOf___: aClass).
	aClass ___grailMarkDataDescriptors___
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___rootForBases___: bases of: aClass [
	"The Smalltalk superclass a class statement with these bases roots its class
	at -- the solid base, with the substitutions Class >> ___subclass___: makes
	-- refused when it lays its instances out differently from the superclass
	aClass has now.

	The caller has already refused bases whose BUILTIN storage differs
	(Object >> ___refuseBasesLaidOutOtherwise___:, compatible_for_assignment's
	message).  This is the backstop ___reparent___:to: depends on: the slot it
	writes is only sound between classes whose instances, and whose class
	objects, have the same shape."

	| root old |
	root := self ___subclassRootOf___: (self ___selectStorageBase___: bases).
	root == Object ifTrue: [root := PythonInstance].
	old := aClass superclass.
	root == old ifTrue: [^ root].
	((root instSize = old instSize
		and: [root class instSize = old class instSize])
		and: [root isBytes = old isBytes and: [root isIndexable = old isIndexable]])
			ifFalse: [
				^ TypeError @env1:___signal___: '__bases__ assignment: '''
					, (root @env1:___grailPyNameForError___) asString
					, ''' object layout differs from '''
					, (old @env1:___grailPyNameForError___) asString , ''''].
	^ root
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___rootsOfSubclassesOf___: aClass [
	"The classes that a Python subclass of aClass may have as its Smalltalk
	superclass: aClass, and where Grail builds one on a class of its own
	(Behavior >> ___subclass___:), that class."

	aClass == Integer ifTrue: [^ { aClass. AbstractPyInt }].
	aClass == Float ifTrue: [^ { aClass. AbstractPyFloat }].
	aClass == Object ifTrue: [^ { aClass. PythonInstance }].
	aClass == (Python at: #str) ifTrue: [^ { aClass. AbstractPyStr. Unicode32 }].
	^ { aClass }

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___runExitFunctions___ [
	"Run what the program gave to atexit.register(), the last one first, as
	CPython's Py_FinalizeEx does when a program ends.  For whoever RAN a
	program as ``__main__'': scripts/grail.tpz calls it once the program and
	the report of its uncaught exception are done.  Not part of runPath:, which
	a test or an embedder calls many times in one session.

	Costs a dictionary lookup when nothing was registered.  The function comes
	from atexit's session state and not from the module, because the program may
	have dropped the module (``del sys.modules['atexit']'').  It reports a failing
	callback itself, through sys.unraisablehook."

	| state callbacks run |
	state := SessionTemps current at: #'___GrailSessionDict___atexit' otherwise: nil.
	state == nil ifTrue: [^ self].
	callbacks := state @env1:get: 'callbacks'.
	(callbacks == nil or: [callbacks == None or: [callbacks isEmpty]]) ifTrue: [^ self].
	run := state @env1:get: 'run'.
	"Nobody imported atexit: a deployed module's callbacks were registered when
	the module was bound (___replayExitCallbacksOf___:)."
	(run == nil or: [run == None]) ifTrue: [
		run := (((Python at: #builtins) @env1:instance) @env1:___import__: { 'atexit' } kw: nil)
			@env1:___pyAttrLoad___: #'_run_exitfuncs'].
	run @env1:___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___runSessionInit___: moduleInstance [
	"SESSION TIER (docs/Persistent_Modules_and_Classes.md par.10.4): run the
	module's ``def __session_init__():`` hook, when it defines one.  The
	hook is the explicit home for per-session resources a committed module
	instance cannot carry across sessions -- open files/sockets, GsFile /
	Transcript handles, environment snapshots -- re-binding them each
	session the way GemStone code re-initializes SessionTemps state.

	Called once per session per module, at every point the session
	ACQUIRES the module's code: after a cold body run, after a warm BIND
	of the committed instance (where the body did not run), and after an
	explicit reload().  A sys.modules cache hit does not re-run it.  Values
	the hook binds land on the module instance like any global; a hook that
	ran before a developer commit may leave a dead handle committed, but
	the next session's hook re-binds the name at import before use --
	correctness first, extent hygiene via SessionDict
	(src/python/stdlib/_grail_session.py) where it matters.

	Zero-arg by contract (it is a module function, not a method); a hook
	declared with parameters fails its unary dispatch loudly rather than
	being silently skipped."

	((moduleInstance class whichClassIncludesSelector: #'__session_init__' environmentId: 1) ~~ nil)
		ifTrue: [moduleInstance perform: #'__session_init__' env: 1].
	^ moduleInstance

]

{ #category : 'Grail-App Namespaces' }
importlib class >> ___runTopFile___: pathString [
	"Load pathString as ``__main__'' for runPath: and runModule:.

	A top file whose first statement (after a docstring and imports) is
	gemdb.use_namespace(name) gets the namespace's persistent globals, as
	``./grail --namespace name'' would give it (D11).  Whether ``__main__'' is
	session-local is decided when its class is built, before that statement
	runs, so the call cannot simply switch it: ___grailSetApp___: signals
	GrailMainRestart instead, and this drops the session-local ``__main__''
	(the loader has already removed it from sys.modules), chooses the namespace
	and runs the file again.  The second time its imports are found loaded and
	the call does nothing, so nothing that ran before it runs twice."

	| temps restart |
	temps := SessionTemps current.
	temps at: #'GrailTopFileRun' put: true.
	restart := [[^ self loadModuleFromPath: pathString name: '__main__']
			on: GrailMainRestart do: [:ex | ex return: ex]]
		ensure: [
			temps removeKey: #'GrailTopFileRun' ifAbsent: [].
			temps removeKey: #'GrailMainLeadsWithUseNamespace' ifAbsent: []].
	(self ___sessionModuleClasses___ keyAtValue: restart moduleClass ifAbsent: [nil])
		ifNotNil: [:key | self ___sessionModuleClasses___ removeKey: key].
	self ___grailSetApp___: restart appName.
	^ self loadModuleFromPath: pathString name: '__main__'

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___sameBlockContext___: aBlockOrContext as: otherBlockOrContext [
	"Do two blocks, or two of the contexts they close over, capture the same
	objects?  Slot by slot and by identity, up the chain of enclosing contexts
	-- for a module function's defaults block that is one context, holding the
	module itself.

	Two blocks need not have the same class.  The VM gives a block a class for
	its arity (ExecBlock0, ...) the first time it is evaluated, and only in
	memory: a committed block reads back as a plain ExecBlock, while the same
	block made again and evaluated in this session is an ExecBlock0.  A
	defaults block is evaluated at its def statement (#1451), so without this
	an unchanged re-run compared unequal and wrote its record again (#1862)."

	| a b parentIndex |
	a := aBlockOrContext.
	b := otherBlockOrContext.
	a == b ifTrue: [^ true].
	(a isNil or: [b isNil]) ifTrue: [^ false].
	(a isKindOf: ExecBlock)
		ifTrue: [(b isKindOf: ExecBlock) ifFalse: [^ false]]
		ifFalse: [a class == b class ifFalse: [^ false]].
	a _basicSize = b _basicSize ifFalse: [^ false].
	1 to: a _basicSize do: [:i | (a _at: i) == (b _at: i) ifFalse: [^ false]].
	(a isKindOf: ExecBlock) ifTrue: [
		^ self ___sameBlockContext___: a staticLink as: b staticLink].
	parentIndex := a class allInstVarNames indexOf: #'parent'.
	parentIndex = 0 ifTrue: [^ false].
	^ self ___sameBlockContext___: (a instVarAt: parentIndex) as: (b instVarAt: parentIndex)

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___sameBodyRecord___: aRecord as: otherRecord [
	"Would committing otherRecord over aRecord change what a later session reads
	from it?  Structural over the shapes ___bodyRecordKeys___'s records take --
	dictionaries, arrays and sets of plain data, classes, modules and blocks --
	so that a body run again recording the same things compares equal.

	A block (an ``__annotate__'' or defaults block) is made afresh each time
	its body runs, so it compares by what it would do: the same compiled code
	over the same receiver and the same captured values
	(___sameBlockContext___:as:), whatever class the VM has given it -- which
	is why blocks are compared before classes.

	So is a def site's ``__code__'' (GrailCanonicalFunctionSlots): a PyCode
	holds plain data in its dynamic instVars, and compares by them.  By
	identity, a def the body stamps again -- ``made = call(lambda: 1)'' in a
	body run again over its committed globals -- read as changed on every run,
	and the run wrote its record (#2936)."

	| a b |
	a := aRecord.
	b := otherRecord.
	a == b ifTrue: [^ true].
	(a isNil or: [b isNil]) ifTrue: [^ false].
	(a isKindOf: ExecBlock) ifTrue: [
		^ (b isKindOf: ExecBlock)
			and: [a method == b method
			and: [a selfValue == b selfValue
			and: [self ___sameBlockContext___: a as: b]]]].
	a class == b class ifFalse: [^ false].
	(a isKindOf: AbstractDictionary) ifTrue: [
		a size = b size ifFalse: [^ false].
		a keysAndValuesDo: [:k :v | | w |
			w := b at: k otherwise: nil.
			(self ___sameBodyRecord___: v as: w) ifFalse: [^ false]].
		^ true].
	(a isKindOf: CharacterCollection) ifTrue: [^ a = b].
	(a isKindOf: SequenceableCollection) ifTrue: [
		a size = b size ifFalse: [^ false].
		1 to: a size do: [:i |
			(self ___sameBodyRecord___: (a at: i) as: (b at: i)) ifFalse: [^ false]].
		^ true].
	(a isKindOf: IdentitySet) ifTrue: [
		^ a size = b size and: [a allSatisfy: [:each | b includes: each]]].
	(a isKindOf: PyCode) ifTrue: [
		^ self ___sameBodyRecord___: a dynamicInstVarPairs as: b dynamicInstVarPairs].
	(a isKindOf: Behavior) ifTrue: [^ false].
	^ a = b

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___sameSourcePath___: aPath as: otherPath [
	"Whether two source paths name the same file.  Each is canonicalised with
	POSIX realpath (GsFile serverRealPath:, on the GEM's host, which is where
	Grail reads source), so a symlink, /tmp against /private/tmp, or a relative
	sys.path entry does not read as a different module.  A path that does not
	resolve compares as written.  In particular a recorded file that no longer
	exists is NOT taken to mean ``moved'': a client session may run on another
	host, where the deploying session's path means nothing at all."

	| canon |
	canon := [:p | [(GsFile serverRealPath: p) asString] on: Error do: [:e | e return: p asString]].
	^ (canon value: aPath) = (canon value: otherPath)

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___seedTransientClassAttrsIn___: ns [
	"Give this session its own copy of every recorded class's transient
	class attributes (object class >> ___grailSeedTransientClassAttrs___;
	docs/Persistent_Modules_and_Classes.md §8.2).  Beside the body-store
	replay, and for the same reason: the class body does not run in a session
	that binds the deployed module.  Seeding fills only empty overlay slots, so
	repeating it on a later bind is harmless -- and restores a copy a ``del''
	took away rather than exposing the template."

	| reg |
	reg := ns at: #'GrailTransientClassAttrClasses' otherwise: nil.
	reg isNil ifTrue: [^ self].
	reg do: [:cls |
		[cls @env1:___grailSeedTransientClassAttrs___]
			on: Error do: [:e | e return: nil]].
	^ self

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___selectStorageBase___: rawBases [
	"Pick the Smalltalk superclass for a multi-base Python class.
	Return the LEFTMOST base whose class chain reaches a built-in
	storage collection (Grail ``dict'' / ``list'' / ``set'' are
	Dictionary / SequenceableCollection / Set subclasses, all under
	``Collection''), so the new class keeps that primitive storage —
	e.g. ``ImmutableMultiDict(ImmutableMultiDictMixin, MultiDict)''
	selects ``MultiDict'' (dict-backed) over the storage-less mixin.
	Plain mixins / user classes are rooted at ``PythonInstance'' (not a
	Collection), so they're skipped.  Falls back to the first base when
	none has built-in storage — the common diamond-free Python-only
	case (unchanged behaviour).  ___mergeSecondaryBases___ then folds in
	the other bases' methods.

	PEP 560 FIRST.  A base need not be a class: ``class C(typing.Generic[K, V],
	typing.MutableMapping[K, V])'' passes two ordinary objects, each of which
	says via __mro_entries__ what should stand in its place -- nothing, and
	``collections.abc.MutableMapping'', respectively.  Choosing among the
	UNRESOLVED bases could only ever answer ``bases first'', because the
	built-in-storage and chain-depth tests both require a Behavior, so the
	class was rooted at the wrong object (or at a non-class, which
	___subclass___: then rejected).  The sole-base path has resolved these
	since PEP 560 landed -- object >> ___subclass___:instVarNames:... does it
	-- so this is the multi-base half of the same rule, and it is where the
	decision has to be made: the answer becomes the Smalltalk superclass.

	An EMPTY resolution means every base removed itself; that is
	``class C:'' , which is rooted at PythonInstance."

	| bases layoutBase foreign candidates |
	bases := self ___resolveMroEntries___: rawBases.
	"``object'' NAMED AS A BASE is the same root as no base at all.  A class
	statement maps ``class R(object):'' to PythonInstance, but
	``type('R', (object,), ns)'' rooted the class at the kernel Object -- a
	different class from the identical statement, with no Python instance
	layout: a declared __slots__ had nowhere to live, so every slotted class
	CPython's dataclasses rebuilds (it passes the original bases, which are
	``(object,)'' for a class with none) refused its own fields."
	bases := bases reject: [:b | b == Object].
	bases isEmpty ifTrue: [^ PythonInstance].
	"A C EXTENSION'S TYPE, or a class built on one, is the solid base whatever
	stands beside it: an instance is a body in the type's C layout, which only
	ShimForeignSubclass's chain makes.  ``class M(numpy.float64, Mixin)'' was
	built on Mixin, and nothing of float64 was left in it.

	An enum must stay on Enum's chain, as below, where its members would have
	no such body.  Refused: building them ended the process."
	foreign := bases
		detect: [:b | (b isKindOf: ShimForeignObject)
			or: [(b isKindOf: Behavior) and: [b inheritsFrom: ShimForeignSubclass]]]
		ifNone: [nil].
	foreign ifNotNil: [
		(bases anySatisfy: [:b | self ___isEnumClass___: b]) ifFalse: [^ foreign].
		TypeError @env1:___signal___: 'Grail cannot yet make an Enum of the C type '''
			, (self ___pythonNameOf___: (self ___foreignTypeAmong___: bases)) , ''''].
	bases do: [:b |
		(self ___hasBuiltinStorage___: b)
			ifTrue: [^ self ___widenStrBase___: b]
	].
	"A DATETIME base is the solid base too -- see ___isDatetimeValueClass___:
	-- in an enum as well, whose members are dates then (#3912).  Not part of
	___hasBuiltinStorage___:, which 3-arg type() asks as well."
	bases do: [:b |
		(self ___isDatetimeValueClass___: b) ifTrue: [^ b]].
	"A base carrying SLOTS carries storage too -- CPython's ``solid base'',
	the one whose instance layout the new class must extend -- so it wins
	over chain depth.  Slots are positions in the Smalltalk class's indexed
	part, and only the SUPERCLASS contributes those: a secondary base's
	methods are merged, its layout is not.  collections.abc's
	``class KeysView(MappingView, Set)'' is the case: Set's chain (through
	Collection) is deeper, so it was chosen, MappingView's ``__slots__ =
	'_mapping''' went with it, and every dict-view mixin raised
	AttributeError on its own __init__."
	bases do: [:b |
		(self ___carriesSlots___: b) ifTrue: [^ b]].
	"An EXCEPTION base with fields of its own is CPython's solid base for the
	same reason.  ``class MyEG(BaseExceptionGroup, ValueError)'' must extend
	BaseExceptionGroup's layout (message, exceptions) -- CPython picks it as the
	best base -- but ValueError's chain is one class deeper, so the depth rule
	below chose ValueError, BaseExceptionGroup was merged as a mixin without its
	instVars, and the class answered neither ``exceptions'' nor the group's
	construction checks (test_exception_group
	test_BEG_and_E_subclass_does_not_wrap_base_exceptions).  See
	___exceptionLayoutBase___:."
	layoutBase := self ___exceptionLayoutBase___: bases.
	layoutBase == nil ifFalse: [^ layoutBase].
	"ANY OTHER BUILT-IN base is solid too, however few classes it is deep: a
	partial, a property, a zip, a weakref.ref, a type.  ``class P(Mixin,
	property)'' tied on depth, was rooted at the mixin, and refused its
	arguments (``P() takes no arguments''), as did ``class Meta(Mixin, type)''.
	Not in an enum, for the reason above."
	candidates := bases.
	(bases anySatisfy: [:b | self ___isEnumClass___: b]) ifFalse: [
		candidates := bases select: [:b | self ___isBuiltinRooted___: b].
		candidates isEmpty ifTrue: [candidates := bases]].
	"No built-in storage base.  Prefer the base with the DEEPEST
	superclass chain: the ``class DateField(DateTimeCheckMixin, Field)''
	idiom (and Django's exception / descriptor hierarchies) puts a
	shallow mixin first, but ``super().__init__'' from the subclass
	must reach the substantial base — so that base has to be the
	Smalltalk superclass, or the primary chain dead-ends before it.
	Ties keep left-to-right preference.  Method-precedence is then
	restored to C3 by ___mergeSecondaryBases___, which lets a leftmost
	mixin OVERRIDE this deeper base (see there).

	Depth is a PROXY for ``carries storage'', which is why the test above
	runs first: a base that really does carry storage must never be
	decided by chain length.  See ___hasBuiltinStorage___:."
	^ [ | best bestDepth |
	best := candidates first.
	bestDepth := -1.
	candidates do: [:b |
		| d w |
		(b isKindOf: Behavior) ifTrue: [
			d := 0.
			w := b.
			[w ~~ nil] whileTrue: [d := d + 1. w := w superclass].
			d > bestDepth ifTrue: [bestDepth := d. best := b]
		]
	].
	self ___widenStrBase___: best ] value

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___sessionLocalBuildBegins___ [
	"A module body is about to run, and none was running (D15,
	docs/Persistent_Modules_and_Classes.md).  What a body builds commits with
	it, so a __session_local__ list, dict or set it reaches must be the
	object's own, not the copy this session took of it: else its
	``loggerDict[name] = logger'' lands in the copy, and the committed
	Manager never learns of the module's logger.  So each copy this session
	holds in place of an object's container is set aside -- reads during the
	body fall through to the object's, which the read rule does not copy then
	-- with a snapshot of that container, and ___sessionLocalBuildEnds___
	puts it back.  A body sees the session's own scalar values as before."

	| reg stale |
	reg := SessionTemps current at: #'GrailSessionLocalBases' otherwise: nil.
	reg isNil ifTrue: [^ self].
	stale := OrderedCollection new.
	reg keysAndValuesDo: [:copy :rec | | d |
		d := (rec at: 1) ___sessionLocalAttrsCreate: false.
		(d notNil and: [(d at: (rec at: 2) otherwise: nil) == copy])
			ifTrue: [
				rec at: 4 put: (rec at: 3) copy.
				d removeKey: (rec at: 2)]
			ifFalse: [stale add: copy]].
	stale do: [:copy | reg removeKey: copy]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___sessionLocalBuildEnds___ [
	"The last module body running is about to finish.  Each copy
	___sessionLocalBuildBegins___ set aside goes
	back, given what the body did to the object's container meanwhile (its
	snapshot against the container now: an append, a new key, a removal), so
	this session sees the body's work and keeps its own.  A body that
	replaced or deleted the attribute made the object's value the session's
	too, as a body's store does (Object >> ___sessionLocalAttrAt___:put:), so
	that copy is dropped."

	| reg stale |
	reg := SessionTemps current at: #'GrailSessionLocalBases' otherwise: nil.
	reg isNil ifTrue: [^ self].
	stale := OrderedCollection new.
	reg keysAndValuesDo: [:copy :rec | | obj attr base before d |
		obj := rec at: 1.
		attr := rec at: 2.
		base := rec at: 3.
		before := rec at: 4.
		rec at: 4 put: nil.
		before isNil ifFalse: [
			d := obj ___sessionLocalAttrsCreate: true.
			((obj ___sessionLocalStoredAt___: attr) == base and: [(d at: attr otherwise: nil) isNil])
				ifTrue: [
					self ___sessionLocalReplayFrom___: before to: base onto: copy.
					d at: attr put: copy]
				ifFalse: [stale add: copy]]].
	stale do: [:copy | reg removeKey: copy]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___sessionLocalReplayFrom___: before to: after onto: target [
	"Do to target what turned before into after, all three the same kind of
	plain container (Object >> ___sessionLocalCopies___:): elements of a list
	by identity, appended at the end; keys of a dict and elements of a set by
	their Python equality.  A change target already shows is not made twice.
	For a dict, a key removed is removed only where target still holds the
	value before had."

	| absent |
	after class == OrderedCollection ifTrue: [
		before do: [:e | (after includesIdentical: e) ifFalse: [ | i |
			i := target indexOfIdentical: e.
			i > 0 ifTrue: [target removeIndex: i]]].
		after do: [:e | ((before includesIdentical: e) or: [target includesIdentical: e])
			ifFalse: [target addLast: e]].
		^ self].
	after class == (Python at: #'PyDict') ifTrue: [
		absent := Object new.
		before keysDo: [:k |
			((after at: k otherwise: absent) == absent and: [
				(target at: k otherwise: absent) == (before at: k)])
					ifTrue: [target removeKey: k]].
		after keysAndValuesDo: [:k :v |
			(before at: k otherwise: absent) == v ifFalse: [target at: k put: v]].
		^ self].
	after class == (Python at: #'set') ifTrue: [
		before do: [:e | ((after includes: e) not and: [target includes: e])
			ifTrue: [target remove: e]].
		after do: [:e | ((before includes: e) or: [target includes: e])
			ifFalse: [target add: e]]]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___sessionModuleClasses___ [
	"The SESSION-LOCAL counterpart of PythonModules: a SymbolDictionary in
	SessionTemps holding the backing classes of the modules
	___isSessionLocalModule___: names.  ___grailCompileSymbolList___ puts it
	ahead of PythonModules, so generated code resolves such a class by name
	exactly as it does a persistent module's -- and a stale ``__main__'' an
	older extent committed into PythonModules is shadowed rather than reused."

	^ SessionTemps current at: #'GrailSessionModuleClasses' ifAbsentPut: [
		| d |
		d := SymbolDictionary new.
		d name: #'GrailSessionModuleClasses'.
		d]

]

{ #category : 'Grail-Self-Send Overrides' }
importlib class >> ___setAside___: aSelector of: aClass [
	"aClass, or a metaclass, is about to lose the method it has for aSelector, by
	``del'' or with the base it came from.  Keep that method for the handles
	already taken on it: CPython's ``o.m'' holds the function.  A handle of
	Grail's holds the selector, and BoundMethod class >>
	___grailOriginalAt___:in:before: finds the method for it.

	NOT AS THE DISPATCHER'S SHADOW, ``___grailOrig_m'', where a ``del'' used to
	leave it.  The class may answer m again, with what it inherits or another
	base gives it, and a dispatcher installed over THAT by a later store found a
	shadow there and took it for the original: after ``del C.m'' and ``o.m = f'',
	every other instance ran the deleted m.  So it has a name of its own, the
	shadow's shadow, and a pin of its own.

	The first one lost is kept: a class that loses a second method of the name
	keeps no more than that.

	A def's keyword form ends in a send of the def, which has to go to what is
	set aside with it (Object class >> ___grailKeywordForm___:forwarding:under:)."

	| spelling shadow aside shadowed original more source |
	spelling := aSelector asString.
	shadow := ('___grailOrig_' , spelling) asSymbol.
	aside := ('___grailOrig_' , shadow asString) asSymbol.
	(aClass includesSelector: aside environmentId: 1) ifFalse: [
		shadowed := aClass includesSelector: shadow environmentId: 1.
		original := aClass
			compiledMethodAt: (shadowed ifTrue: [shadow] ifFalse: [aSelector])
			environmentId: 1.
		"What to put before the original's own selector to make it aside."
		more := shadowed ifTrue: ['___grailOrig_'] ifFalse: ['___grailOrig____grailOrig_'].
		((spelling at: 1) == $_ and: [(spelling endsWith: ':kw:') and: [original sourceString ~~ nil]]) ifTrue: [
			source := self
				___grailKeywordForm___: original sourceString asString
				forwarding: (shadowed ifTrue: ['___grailOrig_'] ifFalse: [''])
					, (spelling copyFrom: 2 to: spelling size - 4)
				under: more].
		self ___irCensusCopy___: 'del-shadow'
			route: (source == nil ifTrue: ['shared'] ifFalse: ['text'])
			source: source of: original.
		source == nil
			ifTrue: [aClass @env1:___installSessionMethod: original as: aside]
			ifFalse: [
				aClass @env1:___compileSessionMethod: more , source
					category: 'Grail-Dynamic Rebinding Originals'
					scope: (self ___copyScopeFor___: original in: aClass)].
		BoundMethod @env1:___grailPinSelector___: shadow in: aClass.
		BoundMethod @env1:___grailPinSelector___: aSelector in: aClass].
	(aClass includesSelector: shadow environmentId: 1)
		ifTrue: [aClass @env1:___removeSelector: shadow environmentId: 1]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___setInitializing___: aSpec to: aBoolean [
	"``spec._initializing = aBoolean'', which CPython's _load_unlocked stores
	around an import's body: import errors read it (module >>
	___isInitializing___), and so does code such as Django's import_string
	(#3582).  A finder may answer a spec of any class.  A failed import clears
	it at the raise, since an except clause's body runs before the frames below
	it unwind."

	(aSpec isNil or: [aSpec == ExecBlock ___pyNone___]) ifTrue: [^ self].
	aSpec class == ModuleSpec
		ifTrue: [aSpec dynamicInstVarAt: #'_initializing' put: aBoolean]
		ifFalse: [(builtins @env1:instance) @env1:setattr: aSpec _: '_initializing' _: aBoolean]

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___settleStoreHook___: aName on: aClass [
	"aName is __setattr__ or __delattr__.  When the first class in aClass's MRO to
	have it has it as a value, and is aClass or is off its superclass chain, give
	aClass the method that asks it (Object >> ___grailTakeStoreHook___:), and
	otherwise take away the one it was given.  On the chain, aClass inherits that
	class's; and a def off the chain is copied."

	| giver |
	giver := (self ___mroOf___: aClass) detect: [:each |
		(each isKindOf: Behavior)
			and: [(self @env1:___ownHolderValue___: aName of: each) ~~ nil
			or: [self @env1:___compilesPythonDef___: each name: aName]]] ifNone: [nil].
	((giver == nil or: [(self @env1:___ownHolderValue___: aName of: giver) == nil])
		or: [giver ~~ aClass and: [aClass inheritsFrom: giver]])
			ifTrue: [aClass @env1:___grailRemoveProtocolForwarders___: aName]
			ifFalse: [aClass @env1:___grailTakeStoreHook___: aName]
]

{ #category : 'Grail-Import Errors' }
importlib class >> ___shadowingHintFor___: aModuleName origin: aPath initializing: aBlock [
	"CPython's `` (consider renaming ...)'' for the errors that a module lacks a
	name, or nil.  A module whose file, aPath, is in the running program's own
	directory was perhaps meant to be another one of its name: a standard
	library module when that is a name of one, else, only while its import is
	running (aBlock), some library."

	(self ___isPossiblyShadowing___: aPath) ifFalse: [^ nil].
	(self ___isStdlibModuleName___: aModuleName) ifTrue: [
		^ ' (consider renaming ''' , aPath , ''' since it has the same name as the standard library module named '''
			, aModuleName , ''' and prevents importing that standard library module)'].
	^ aBlock value
		ifTrue: [' (consider renaming ''' , aPath
			, ''' if it has the same name as a library you intended to import)']
		ifFalse: [nil]

]

{ #category : 'Grail-MI Merge' }
importlib class >> ___shiftGrailPosMap___: aMapComment by: delta after: aPosition [
	"aMapComment -- a ``___GRAILPOS___'' comment, six numbers per entry of
	which the first two are Smalltalk source offsets -- with every such offset
	past aPosition moved by delta.  See ___unshadowInstVarsIn___:for:."

	| words out nums |
	words := ((aMapComment copyReplaceAll: '"' with: ' ') subStrings: ' ')
		reject: [:w | w isEmpty].
	(words notEmpty and: [words first = '___GRAILPOS___']) ifFalse: [^ aMapComment].
	nums := (words copyFrom: 2 to: words size) collect: [:w | w asNumber].
	out := WriteStream on: String new.
	out nextPutAll: '"___GRAILPOS___ '.
	nums doWithIndex: [:n :k | | v |
		v := n.
		(((k - 1) \\ 6) < 2 and: [n > aPosition]) ifTrue: [v := n + delta].
		out print: v; nextPut: $ ].
	out nextPut: $".
	^ out contents

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___sourceHashNowOf___: aName [
	"The sha1 of aName's source as it is on disk NOW, memoised per session by
	path (each file is hashed at most once per session, however many
	dependents ask), or nil when no source file can be found.

	The committed __file__ is where the module was when it was deployed.  One
	that is relative (committed before #1254) or no longer there says nothing
	about the module an import finds now, so the name is resolved, as the
	module's own check does.  Without that, every module importing it read as
	changed and was rebuilt, in every session."

	| inst path hash |
	(self ___grailNeedsNamespaceOf___: aName) ifTrue: [
		^ self ___grailInNamespaceOf___: aName do: [self ___sourceHashNowOf___: aName]].
	inst := self ___canonicalModules___ at: aName asString otherwise: nil.
	path := inst isNil ifTrue: [nil] ifFalse: [inst dynamicInstVarAt: #'__file__'].
	(path isNil or: [path == None]) ifFalse: [
		((path isKindOf: CharacterCollection) and: [(path beginsWith: '/') not])
			ifFalse: [
				hash := self ___sourceHashNowOfPath___: path.
				hash isNil ifFalse: [^ hash]]].
	path := self @env1:___moduleNameToPath___: aName asString.
	^ path isNil ifTrue: [nil] ifFalse: [self ___sourceHashNowOfPath___: path]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___sourceHashNowOfPath___: aPath [
	"The sha1 of the source file aPath as it is on disk NOW, or nil when there
	is no such file; memoised per session by path, so each file is hashed at
	most once (___sourceHashNowOf___:)."

	| memo file key |
	"A path holding surrogate escapes (#3314) is read as itself and memoised
	under its code form."
	file := (aPath isKindOf: PyStrSurrogate) ifTrue: [aPath] ifFalse: [aPath asString].
	key := (self ___codeFilenameOf___: file) asString.
	memo := SessionTemps current at: #'GrailSourceHashNow' ifAbsentPut: [KeyValueDictionary new].
	^ memo at: key ifAbsent: [ | h |
		h := (GsFile existsOnServer: (self ___fsPath___: file)) == true
			ifTrue: [(self ___sourceStringForPath___: file) sha1Sum]
			ifFalse: [nil].
		memo at: key put: h.
		h]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___sourceIsAsBuiltOf___: aName [
	"Whether aName's source on disk is the source its classes were built from:
	true for a module whose staleness cannot be judged (___isTrackedModule___:),
	else whether the file's hash now is the recorded one.

	Every part is read in aName's own namespace.  A stdlib module's hash is in
	the shared base even while an app is current, and the app's registry has
	none: comparing the shared hash now against the app's record refused every
	rebuild of a stdlib method from inside an app, so no app class could take
	typing.Generic as a secondary base (#2371)."

	(self ___grailNeedsNamespaceOf___: aName) ifTrue: [
		^ self ___grailInNamespaceOf___: aName do: [self ___sourceIsAsBuiltOf___: aName]].
	(self ___isTrackedModule___: aName) ifFalse: [^ true].
	^ (self ___sourceHashNowOf___: aName)
		= (self ___canonicalModuleHashes___ at: aName asString otherwise: nil)

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___sourceRegistry___ [
	"The current namespace's Rowan source registry (RwSourceRegistry), or nil before anything was recorded in it. Read-only, as ___canonicalModuleDeps___ is: a read never creates it."

	^ self ___grailNamespace___ at: #'GrailSourceRegistry' otherwise: nil
]

{ #category : 'Grail-Source Registry' }
importlib class >> ___sourceRegistryForWrite___ [
	"Reduced-conflict, like the namespace's other module registries: two sessions recording different modules both commit."

	| reg |
	reg := self ___sourceRegistry___.
	reg isNil
		ifTrue: [
			reg := Rowan sourceUnits registryOn: RcKeyValueDictionary new.
			self ___grailNamespace___ at: #'GrailSourceRegistry' put: reg ].
	^ reg
]

{ #category : 'Grail-Source Registry' }
importlib class >> ___sourceRegistryOfApp___: appNameOrNil [
	"The source registry of app appNameOrNil's namespace -- the default namespace for nil or an empty name -- or nil when there is none"

	| ns |
	ns := (appNameOrNil isNil or: [ appNameOrNil asString isEmpty ])
		ifTrue: [ UserGlobals ]
		ifFalse: [ self ___grailAppNamed___: appNameOrNil asString create: false ].
	ns isNil ifTrue: [ ^ nil ].
	^ ns at: #'GrailSourceRegistry' otherwise: nil
]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___sourceStringForPath___: pathString [
	"The decoded source text of a .py file -- the read half of astForPath:,
	split out so loadModuleFromPath: can hash the source before deciding
	whether to parse it at all.

	Decoded as CPython decodes source (builtins >> ___decodedSource___:): by
	the encoding a PEP 263 declaration names, a UTF-8 BOM dropped, and a file
	that is not UTF-8 refused with the ``Non-UTF-8 code'' SyntaxError.  Grail
	read every file as UTF-8, so a module declared Latin-1 failed to import
	with a Smalltalk ``ill-formed Utf8'' error.  A file with no BOM that
	declares UTF-8 or nothing -- nearly all of them -- keeps the native
	decode.

	A null byte is refused before anything is decoded, as compile() refuses
	it (Python/pythonrun.c:1644).  Grail read the file, and one in a comment
	or a string was accepted.  For the script itself the refusal says where
	(builtins >> ___signalNullByteAt___:inScript:)."

	| file contents builtinsModule text nullIndex |
	pathString = '<string>' ifTrue: [
		(SessionTemps current at: #'GrailCommandSource' otherwise: nil)
			ifNotNil: [:source | ^ source]].
	file := self ___openServerFile___: pathString mode: 'rb'.
	contents := file contentsAsUtf8.
	file close.
	builtinsModule := builtins ___instance___.
	"indexOf: refuses an empty collection, and many an __init__.py is empty."
	nullIndex := contents isEmpty ifTrue: [0] ifFalse: [contents indexOf: 0].
	nullIndex = 0 ifFalse: [
		^ self ___compilingFile___: pathString do: [
			(SessionTemps current at: #'GrailScriptPath' otherwise: nil) = pathString
				ifTrue: [builtinsModule ___signalNullByteAt___: nullIndex inScript: contents asByteArray]
				ifFalse: [SyntaxError @env1:___signal___: 'source code string cannot contain null bytes']]].
	(builtinsModule ___needsSourceDecoding___: contents) ifFalse: [
		text := [contents decodeToUnicode] on: Error do: [:ex | ex return: nil].
		text isNil ifFalse: [^ text]].
	^ self ___compilingFile___: pathString do: [
		builtinsModule ___decodedSource___: contents asByteArray]

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___sourceUnitsAvailable___ [
	"Does this database's Rowan have the source registry (Rowan class >> sourceUnits, Rowan masterV4 8bc7230dc and later)?"

	^ Rowan respondsTo: #'sourceUnits'
]

{ #category : 'Grail-Module Registry' }
importlib class >> ___specFor___: aName origin: anOrigin loader: aLoader locations: locsOrNil [
	"Build the ModuleSpec for a module Grail is about to create.

	ONE CONSTRUCTION POINT for every loader path, so ``__file__'',
	``__loader__'', ``__package__'' and ``__path__'' are all computed from the
	same four inputs rather than each path deciding for itself.  That was the
	state before: four creation sites each wrote the mirrors independently, and
	``__spec__'' was None everywhere."

	| spec cached |
	spec := (Python @env0:at: #'ModuleSpec')
		@env0:name: aName
		loader: aLoader
		origin: anOrigin
		submoduleSearchLocations: locsOrNil.
	"A SPEC WITH A LOCATION IS MARKED AS spec_from_file_location MARKS ONE:
	``_set_fileattr'' true, which is what CPython's has_location answers, and
	``cached'' the bytecode path for its origin (___cachedPathFor___:).  Stored
	now rather than left for ModuleSpec >> cached to compute on a read, since
	that calls Python code and this runs for every module, the ones that code
	imports included.  ___initModuleAttrsFrom___:on: sets ``__cached__'' from
	it.  A spec Python code builds by calling ModuleSpec keeps
	``_set_fileattr'' false and computes ``cached'' as CPython's property does."
	(spec @env0:dynamicInstVarAt: #'has_location') == true ifTrue: [
		spec @env0:dynamicInstVarAt: #'_set_fileattr' put: true.
		cached := self ___cachedPathFor___: anOrigin.
		cached isNil ifFalse: [spec @env0:dynamicInstVarAt: #'_cached' put: cached]].
	^ spec

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___stackErrorFlavour___ [
	"What ___ensureStackErrorFlavour___ actually achieved: true, false, or a
	string describing the refusal.  nil means it has not run in this session.

	Exists so a harness can REPORT the configuration rather than assume it.  The
	nightly CPython suite prints it per module, which is how a session running
	the notification flavour -- where runaway recursion is fatal instead of a
	catchable RecursionError -- becomes visible in the .out instead of only in
	the shape of a crash."

	^ SessionTemps @env0:current @env0:at: #'GrailStackErrorFlavour' otherwise: nil

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___stampBuiltinsOn___: aModule [
	"Write ``__builtins__'' into aModule's namespace, as CPython's import
	machinery does for every module it makes.

	THE VALUE IS THE BUILTINS MODULE'S DICT, not the module.  CPython uses the
	module only in __main__, and Grail is never __main__: everything here
	arrives through the import machinery.  It is the one memoised PyModuleDict
	view, so ``mod.__builtins__ is builtins.__dict__'' and every function's
	``__builtins__'' are the identical object -- test_funcattrs asserts that
	chain with assertIs, so a fresh view per module would not do.

	A DYNAMIC INSTVAR, which is what puts the name in ``mod.__dict__'' and
	makes ``dir(mod)'' and ``vars(mod)'' list it the way CPython does.  The
	alternative -- computing it on a miss in module >> ___globalAt___:otherwise:
	-- serves every READ just as well and costs nothing per module, but leaves
	the name invisible to anything that iterates a module namespace.  Storing
	it is a few dozen slots per session (a heavy session holds ~71 modules),
	measured, which is not worth a visible divergence from CPython.

	ORDERING IS WHY THIS CAN ANSWER NIL.  The builtins module is itself
	registered through here, and the earliest bootstrap modules register before
	it exists, so the view is genuinely unavailable for a handful of them.
	Those are left unstamped rather than stamped with a placeholder, and
	module >> ___globalAt___:otherwise: still answers the name for them by
	computing it -- so a read never depends on this having run, and only
	``is it listed in __dict__'' does.  Stamping the builtins module itself is
	skipped for the same reason CPython does not make that entry meaningful
	here: it would be the module's own dict, and building it during its own
	registration is the recursion this guard avoids."

	| view |
	aModule isNil ifTrue: [^ self].
	"Already stamped, or the module bound its own -- either way, do not
	overwrite: a module that rebinds ``__builtins__'' (how a sandbox restricts
	one) must keep its binding."
	(aModule @env0:dynamicInstVarAt: #'__builtins__') isNil ifFalse: [^ self].
	view := [(Python @env0:at: #'PyModuleDict') @env0:___forModuleNamed___: 'builtins']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	view isNil ifTrue: [^ self].
	"THE BUILTINS MODULE ITSELF IS EXCLUDED, because CPython excludes it:
	measured on 3.14.6, ``'__builtins__' in builtins.__dict__'' is False.
	Compare against the MODULE, not against ``view'' -- the view is the
	PyModuleDict wrapper and is never identical to the module, so an earlier
	``view == aModule'' guard silently matched nothing and stamped builtins
	along with everything else."
	self ___builtinsModuleOrNil___ == aModule ifTrue: [^ self].
	aModule @env0:dynamicInstVarAt: #'__builtins__' put: view.
	"FIRST TIME THE VIEW EXISTS, CATCH UP THE BOOTSTRAP SET.  Measured before
	this sweep: 30 of 55 modules in a session carried the name, and the 25
	missing were exactly the ones a bare session starts with (json, enum,
	datetime, ...) -- they had registered before the builtins module did, so
	the guard above skipped them and nothing ever came back.  Triggering off
	the view becoming available rather than off the builtins module's own
	registration keeps this correct however builtins gets into sys.modules."
	(SessionTemps current @env0:at: #GrailModuleBuiltinsSwept otherwise: nil) isNil ifTrue: [
		SessionTemps current @env0:at: #GrailModuleBuiltinsSwept put: true.
		self ___sweepBuiltinsIntoLoadedModules___: view].

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___stampBuiltinSpecOn___: aModule [
	"Give a module that has no ``__spec__'' the built-in shape, so every module
	in sys.modules carries a real spec rather than None.

	FOR SMALLTALK-IMPLEMENTED MODULES (json, string, sys, ...).  They are not
	produced by any loader -- ``module class >> instance'' mints the singleton
	directly -- so none of the four spec-driven creation paths sees them, and
	before this they kept ``__spec__ = None''.  CPython's own C modules are the
	same kind of thing and DO get a spec: measured on 3.14.6, ``sys.__spec__''
	is ``ModuleSpec(name='sys', loader=BuiltinImporter, origin='built-in')''.
	So ``built-in'' here is the correct description, not a placeholder.

	THE MIRRORS ARE LEFT ALONE, unlike ___initModuleAttrsFrom___:on:.  That is
	the one place in this change where the spec does NOT drive them, and the
	reason is that for a hand-written Smalltalk module there is no loader that
	knows better than the module does: the module IS the source, and the spec
	describes it.  Re-deriving ``__package__'' from the spec's parent here would
	rewrite a None the module chose into '' on the strength of a spec this
	method just invented.

	EXCEPT ``__path__'', for the few such modules that are packages (json,
	html: ___nativePackageLocationsFor___:named:).  No loader sets it and the
	module has no value of its own to lose, so it is the spec's list itself, as
	CPython's _init_module_attrs makes it -- and only when the module has not
	set one.

	Never overwrites: a module that already has a spec came from a loader path
	that knew its real origin.

	And never ``__main__'', which is not a built-in module: CPython's startup
	__main__ has __spec__ None, and argparse names the program from
	sys.argv[0] only when it is (#2958, ___loadEmptyMainModule___)."

	| nm locs spec |
	aModule isNil ifTrue: [^ self].
	[(aModule @env0:dynamicInstVarAt: #'__spec__') isNil ifFalse: [^ self].
	"A spec in the namespace counts too.  ``module.__spec__ = spec'' stores
	there, and that is how importlib.util's _init_module_attrs gives the
	module a meta-path loader's create_module made its spec, just before
	registerModule:with: runs (___loadFromSpec___:name:).  Read through the
	instVar this stamps, the invented built-in spec hid the finder's."
	((aModule @env0:includesKey: #'__spec__')
		and: [(aModule @env0:at: #'__spec__') ~~ None]) ifTrue: [^ self].
	nm := [aModule @env1:__name__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	nm isNil ifTrue: [^ self].
	nm asString = '__main__' ifTrue: [^ self].
	locs := self ___nativePackageLocationsFor___: aModule class named: nm.
	spec := self ___builtinSpecFor___: nm locations: locs.
	aModule @env0:dynamicInstVarAt: #'__spec__' put: spec.
	(locs notNil
		and: [(aModule @env0:includesKey: #'__path__') not
		and: [(aModule @env0:dynamicInstVarAt: #'__path__') isNil]])
			ifTrue: [aModule @env1:__path__: locs]]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___stampDocstringOn___: aModule [
	"Copy aModule's compiled docstring onto the instance, so ``mod.__doc__''
	and ``mod.__dict__['__doc__']'' both answer it -- CPython's import machinery
	puts the docstring IN the namespace, not merely within reach of a getattr.

	DOES NOT OVERWRITE an entry already there.  Two cases depend on that: a
	module body that assigns ``__doc__ = ...'' itself, and types.ModuleType,
	whose constructor stores None before this runs.  Both must keep what they
	set.

	NONE WHEN THE CLASS CARRIES NO ``___pyModuleDoc___'' -- a module with no
	docstring compiles no such method.  Stored, not left for module >> __doc__
	to answer on a read: CPython puts ``__doc__'' in every module's namespace,
	None when there is no docstring, so ``dir(m)'' and ``vars(m)'' list it
	(test_pkg test_6 and test_7).  A read alone answered None and left both
	blind.  No module class answers __doc__ from a method of its own, so the
	stored None hides nothing."

	| cls |
	aModule isNil ifTrue: [^ self].
	[(aModule @env0:includesKey: #'__doc__') ifTrue: [^ self].
	cls := aModule @env0:class.
	"environmentId: 1, not canUnderstand:.  The method is compiled in env 1, so
	an env-0 canUnderstand: answers false for a selector that is plainly there
	-- the same trap BoundMethod >> ___methodCodeTableFor___: documents for
	___methodCodeTable___, and walked into again here: every module reported a
	nil docstring while the compiled method sat on the class."
	(cls @env0:class @env0:whichClassIncludesSelector: #'___pyModuleDoc___' environmentId: 1)
		isNil ifTrue: [^ aModule @env0:at: #'__doc__' put: None].
	aModule @env0:at: #'__doc__' put: (cls @env0:perform: #'___pyModuleDoc___' env: 1)]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___starExportNamesFor___: aModuleAst [
	"Answer the Array of names from a top-level ``__all__ = [ 'a',
	'b' ]'' literal (list or tuple of plain string constants), or nil
	when the module doesn't declare one statically."

	aModuleAst body body do: [:stmt |
		((stmt isKindOf: AssignAst)
			and: [(stmt ___boundTargetNames___) includes: #'__all__']) ifTrue: [
			| valNode elts names ivars idx ok |
			ivars := stmt class allInstVarNames.
			idx := ivars indexOf: #value.
			valNode := stmt instVarAt: idx.
			((valNode isKindOf: ListAst) or: [valNode isKindOf: TupleAst]) ifTrue: [
				elts := valNode elts.
				names := OrderedCollection new.
				ok := true.
				elts do: [:e |
					((e isKindOf: ConstantAst)
						and: [(e value isKindOf: CharacterCollection)])
						ifTrue: [names add: e value asString]
						ifFalse: [ok := false]].
				ok ifTrue: [^ names asArray]
			]
		]
	].
	^ nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___starModuleBindsAll___: aModuleAst [
	"True when aModuleAst binds __all__ at module scope: a top-level assignment
	of any value, or one inside a block such as ``try'' or ``if''.
	expandStarImports: does not guess the names of a star import of such a
	module (#3548)."

	^ ((aModuleAst body variables ifNil: [#()])
		detect: [:n | n asString = '__all__']
		ifNone: [nil]) notNil

]

{ #category : 'Grail-Class Construction' }
importlib class >> ___storageBase: aBase metaclass: aMetaclass [
	"The two-argument form, which code compiled before the header's bases were
	passed still sends: no bases, so no metaclass is taken from them."

	^ self ___storageBase: aBase metaclass: aMetaclass bases: nil

]

{ #category : 'Grail-Class Construction' }
importlib class >> ___storageBase: aBase metaclass: aMetaclass bases: bases [
	"The class a class statement builds its Smalltalk class on, given aBase,
	the one it would build on otherwise, the header's ``metaclass='' (nil when
	there is none) and the bases __prepare__ is handed.

	A metaclass that is only CALLED (___isCallableMetaclass___:) is handed the
	bases as written, and they need not be classes: ``class A(0, 1,
	metaclass=M)'' is ``M('A', (0, 1), ns)'' in CPython, which subclasses
	nothing.  Grail builds a class before any metaclass runs, and building it
	on 0 was ``cannot subclass a non-class base''.  So a base that is no class,
	and names none through __mro_entries__, gives way to PythonInstance, the
	root of ``class A:'', and the metaclass is still handed the header's bases
	(___grailHeaderBases___).

	With no keyword, the metaclass is the one CPython takes from the bases
	(___implicitMetaclassOf___:), which is only ever a called one when the
	first base is no class (#3039)."

	(aBase isKindOf: Behavior) ifTrue: [^ aBase].
	(self ___isCallableMetaclass___:
		(aMetaclass ifNil: [self ___implicitMetaclassOf___: bases])) ifFalse: [^ aBase].
	(aBase @env1:___grailMroEntriesHook___) == nil ifFalse: [^ aBase].
	^ PythonInstance

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___storedCachedPathOf___: aSpec [
	"aSpec's ``cached'' as ModuleSpec >> cached answers it -- the stored path,
	or for a spec marked ``_set_fileattr'' the path its origin names -- without
	the import that accessor makes to compute one (___initModuleAttrsFrom___:on:
	says why).  A computed path is stored, as the accessor stores it.  Nil when
	there is none."

	| stored origin flag |
	stored := aSpec dynamicInstVarAt: #'_cached'.
	(stored notNil and: [stored ~~ None]) ifTrue: [^ stored].
	flag := aSpec dynamicInstVarAt: #'_set_fileattr'.
	flag == true ifFalse: [^ nil].
	origin := aSpec dynamicInstVarAt: #'origin'.
	stored := self ___cachedPathFor___: origin.
	stored isNil ifTrue: [^ nil].
	aSpec dynamicInstVarAt: #'_cached' put: stored.
	^ stored

]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___storedMroOf___: aClass [
	"The linearization STORED for aClass -- its metaclass mro()'s answer, else
	its multiple-inheritance or reassigned-bases record's -- or nil when it has
	none and ___mroOf___: derives one from the superclass chain.  Compared by
	identity to detect reentrance (___mroInternal___:)."

	| entry |
	(self ___mroOverrideRegistry___ at: aClass otherwise: nil) ifNotNil: [:mro | ^ mro].
	entry := self ___miRegistry___ at: aClass otherwise: nil.
	^ entry isNil ifTrue: [nil] ifFalse: [entry at: 2]
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___storeHookChanged___: aName on: aClass [
	"aName, __setattr__ or __delattr__, was assigned to aClass or deleted from it.
	What its instances ask, and those of each class with aClass in its MRO, may be
	another class's now (#4135)."

	self ___settleStoreHook___: aName on: aClass.
	(SessionTemps current at: #'GrailMroReachers' otherwise: nil) ifNotNil: [:reached |
		(reached at: aClass otherwise: nil) ifNotNil: [:entry |
			(entry at: 1) asArray do: [:each | self ___settleStoreHook___: aName on: each]]]
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___subclassOriginRegistry___ [
	"Module name -> the {base. subclass} pairs registered while THAT module's
	body was the innermost one running.  The undo log for
	___subclassRegistry___.

	Session-local, like the registry it shadows."

	| reg |
	reg := SessionTemps current at: #GrailSubclassOrigins otherwise: nil.
	reg ifNil: [
		reg := KeyValueDictionary new.
		SessionTemps current at: #GrailSubclassOrigins put: reg].
	^ reg

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___subclassRegistry___ [
	"Identity registry: base class -> OrderedCollection of the DIRECT subclasses
	created under it, in creation order.  Grail's answer to the bookkeeping
	CPython does in tp_subclasses.

	It has to be a registry because Grail's classes are ANONYMOUS: Class.gs's
	___subclass___ creates every Python class with ``inDictionary: nil'', so the
	class is reachable only from the module (or the local frame) that defined it.
	GemStone's own ``Behavior>>subclasses'' is
	``ClassOrganizer new subclassesOf: self'', which finds classes by scanning
	symbol dictionaries -- so it answers a correct list for the Smalltalk-defined
	Python classes and an EMPTY one for everything a Python module defines.  That
	is not a small gap: it is every user class in the system.

	Keyed by the base ___subclass___ actually roots the class at, which is not
	always the base Python named.  ``class MyInt(int)'' is rooted at
	AbstractPyInt by the sealed-kernel substitution, so it registers there and
	``int.__subclasses__()'' does not name it -- the same seam issubclass papers
	over with an explicit widening.  A multiple-inheritance class registers under
	its PRIMARY base only; its secondary bases find it through ___miRegistry___,
	which functools ___pyDirectSubclassesOf___: already consults for exactly this
	reason.

	Session-local, matching ___miRegistry___ and ___mroOverrideRegistry___ -- see
	the note on the former about why a committed classInstVar was wrong.  This
	holds a strong reference to every class created in the session, where
	CPython's list is weak; gc.collect() takes the classes nothing else refers
	to out of all three (ClassRecordEphemeron, #3308)."

	| reg |
	reg := SessionTemps current at: #GrailSubclassRegistry otherwise: nil.
	reg ifNil: [
		reg := IdentityKeyValueDictionary new.
		SessionTemps current at: #GrailSubclassRegistry put: reg].
	^ reg

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___subclassRootOf___: aParent [
	"The class a ``class X(aParent)'' is rooted at -- its Smalltalk superclass.
	aParent itself, except for a sealed kernel number: Integer and Float (and
	their concrete classes) cannot be subclassed with storage of their own, so
	Class >> ___subclass___: substitutes the Number-sibling that boxes the
	value, AbstractPyInt or AbstractPyFloat.

	One answer for both sides of a rebuild: the class build that substitutes,
	and the reuse tests (___canonicalSubclassOf:..., ___builtSubclassOf:...)
	that ask whether a registered class still descends from what the
	statement names.  They compared with aParent, so a float or int subclass
	never matched and was minted afresh on every rebuild (#1863)."

	((aParent == Integer)
		or: [aParent == SmallInteger or: [aParent == LargeInteger]]) ifTrue: [^ AbstractPyInt].
	((aParent == Float)
		or: [aParent == SmallDouble or: [aParent == BinaryFloat]]) ifTrue: [^ AbstractPyFloat].
	^ aParent

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___sweepBuiltinsIntoLoadedModules___: aView [
	"Stamp ``__builtins__'' onto every module already in sys.modules that does
	not have it.  Runs once per session, the moment the builtins view first
	becomes available -- see ___stampBuiltinsOn___:.

	Errors are swallowed per module rather than allowed to escape: this runs
	inside registerModule:with:, on the import path, and a module whose
	namespace cannot take the slot must not take an import down with it.  The
	computed fallback in module >> ___globalAt___:otherwise: still answers the
	name for anything missed here, so the worst case is the old behaviour for
	that module rather than a failure."

	| mods selfMod |
	mods := [self @env1:modules] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	mods isNil ifTrue: [^ self].
	"Excluded for the same reason as in ___stampBuiltinsOn___:, and by the
	same identity -- the MODULE, not the view."
	selfMod := self ___builtinsModuleOrNil___.
	[mods valuesDo: [:m |
		[(m notNil
			and: [(m @env0:isKindOf: module)
			and: [m ~~ selfMod
			and: [(m @env0:dynamicInstVarAt: #'__builtins__') isNil]]])
				ifTrue: [m @env0:dynamicInstVarAt: #'__builtins__' put: aView].
		"``__spec__'' rides the same sweep, for the same reason and with the
		same measurement behind it: the bootstrap SEED never passes through
		registerModule:with: in a fresh session, so stamping only there left 25
		of 35 modules with __spec__ None -- json, string, sys and every other
		seeded Smalltalk-implemented module among them.

		THE SWEEP COVERS THE SEED, NOT EVERY SMALLTALK MODULE, and reading it as
		the latter is what hid a second gap.  It fires ONCE, at the first
		registration of the session; a module minted afterwards by lookupModule:'s
		symbol-list fallback is past it, and used to be stored bare.  That is
		fixed at the store instead -- widening the sweep could not have fixed it,
		because there is no later moment at which the sweep runs."
		[m notNil ifTrue: [self ___stampBuiltinSpecOn___: m]]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]]]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].

]

{ #category : 'Grail-Persistent State' }
importlib class >> ___syncPersistentState___: aModule [
	"Bind-or-capture pass run after a module's body executes.  For each
	name in the module's ``__persistent__'' list: when the committed store
	already holds the name, REBIND the module global to the committed value
	(the body's initializer ran, but the committed value wins -- CPython's
	``initializer runs once per process'' lifted to once per repository);
	when absent, CAPTURE the initializer's value into the store
	(first-import, in-transaction only -- import never commits).  A module
	with no ``__persistent__'' global is untouched.

	The intended usage is a persistent MUTABLE object (an RC* collection,
	a dict): the binding is restored here, and in-place mutations are
	ordinary GemStone object writes the developer commits.  REBINDING a
	persistent name mid-session persists at the developer's own
	gemstone.system.commit(), which flushes via
	___flushPersistentState___."

	| names store inner modName |
	names := aModule dynamicInstVarAt: #'__persistent__'.
	names == nil ifTrue: [^ aModule].
	(names isKindOf: Collection) ifFalse: [^ aModule].
	modName := (aModule @env1:__name__) asString.
	store := self ___persistentModuleState___.
	inner := store at: modName otherwise: nil.
	inner isNil ifTrue: [
		inner := KeyValueDictionary new.
		store at: modName put: inner].
	names do: [:each |
		| nameStr sym current |
		nameStr := each asString.
		sym := nameStr asSymbol.
		(inner includesKey: nameStr)
			ifTrue: [aModule dynamicInstVarAt: sym put: (inner at: nameStr)]
			ifFalse: [
				current := aModule dynamicInstVarAt: sym.
				current == nil ifFalse: [inner at: nameStr put: current]]].
	^ aModule

]

{ #category : 'Grail-Source Registry' }
importlib class >> ___text: aString sameAs: anotherString [
	"Compared as Unicode, so a String and a Unicode string of the same characters are the same text in either comparison mode; nil is the same only as nil"

	(aString isNil or: [ anotherString isNil ])
		ifTrue: [ ^ aString == anotherString ].
	^ aString asUnicodeString = anotherString asUnicodeString
]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___textSourceFor___: aMethod in: aClass selector: aSelector [
	"The SMALLTALK source of aClass's env-1 method aSelector, for the consumers
	that re-compile a method's source (the MI merge, the enum gap-fill, the
	grail.smalltalk_class copier, the dispatcher's shadow), or nil.  A
	text-compiled method's sourceString is that.

	nil for an IR-built method: its sourceString is its PYTHON (native line
	mapping), and no text twin is kept for it.  Until P2.3b every IR class
	carried a class-side ___irTextSources___ table of the text each IR method
	replaced, for these consumers to fall back on; every one of them now
	generates an IR method from its builder instead (___irMethodFor___:on:as:,
	___irRegenerate___:onto:category:), and the table -- a fifth of all the
	Smalltalk Grail compiled -- is gone.  Text-compiled methods
	(GRAIL_IR_CODEGEN=0, and any class body still on the text path) keep
	this route until P6.  aClass and aSelector are no longer needed."

	(BaseException ___isIRPythonMethod___: aMethod) ifTrue: [^ nil].
	^ [aMethod sourceString] on: Error do: [:e | e return: nil]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___trackRebuildStoresOf___: aModule [
	"Start noting the globals aModule's body stores while it re-runs over its
	committed instance (module >> ___noteRebuildBound___:), and answer the set
	they go to.  ___untrackRebuildStoresOf___: ends it."

	| temps d set |
	temps := SessionTemps current.
	d := temps at: #'GrailRebuildBound' otherwise: nil.
	d isNil ifTrue: [
		d := IdentityKeyValueDictionary new.
		temps at: #'GrailRebuildBound' put: d].
	set := IdentitySet new.
	d at: aModule put: set.
	^ set

]

{ #category : 'Grail-Configuration' }
importlib class >> ___trailingDigitsOf___: aString [
	"The run of digits at the end of aString, or '' if it ends in a
	non-digit.  'Claude12' -> '12', 'DataCurator' -> ''."

	| i |
	aString isNil ifTrue: [^ ''].
	i := aString size.
	[i > 0 and: [(aString at: i) isDigit]] whileTrue: [i := i - 1].
	^ aString copyFrom: i + 1 to: aString size

]

{ #category : 'Grail-Transient Globals' }
importlib class >> ___transientNamesIn___: moduleAst [
	"The names a module's body declares session-only with a top-level
	``__transient__ = [...]'' (or a tuple) of string literals -- plus
	``__transient__'' itself, so the declaration is not a write either.  An
	empty collection when there is no such declaration, or it is not literal:
	the names have to be known when the class is built, since they decide
	where its globals live."

	| names |
	names := OrderedCollection new.
	moduleAst body body do: [:stmt |
		((stmt isKindOf: AssignAst)
			and: [stmt targets size = 1
			and: [(stmt targets first isKindOf: NameAst)
			and: [stmt targets first id asString = '__transient__'
			and: [(stmt value isKindOf: ListAst) or: [stmt value isKindOf: TupleAst]]]]]) ifTrue: [
				names := OrderedCollection with: #'__transient__'.
				stmt value elts do: [:e |
					((e isKindOf: ConstantAst)
						and: [(e value isKindOf: CharacterCollection)
						and: [e value notEmpty
						and: [e value allSatisfy: [:c | c isAlphaNumeric or: [c = $_]]]]])
							ifTrue: [names add: e value asString asSymbol]]]].
	^ names asArray

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___typesModule___ [
	"The _types module this session has loaded, or nil: Grail's classes for the
	callables and descriptors CPython writes in C (src/python/stdlib/_types.py).

	A program can hide it, sys.modules['_types'] = None, as test.support's
	import_fresh_module does to import types without it.  What type() answers
	must not change with that, so the module's class is asked then: it keeps its
	instance."

	| mod cls |
	mod := self @env1:lookupModule: '_types'.
	(mod isKindOf: module) ifTrue: [^ mod].
	mod == None ifFalse: [^ nil].
	cls := PythonModules at: #'_types' otherwise: nil.
	^ cls isNil ifTrue: [nil] ifFalse: [cls ___instance___]

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___uncommittedImportedModuleNames___ [
	"The dotted names of the modules THIS session built and has not yet
	committed -- sorted, as Strings, empty when there are none.

	A module's backing class is created by COMPILING it, in the running
	transaction (docs/Persistent_Modules_and_Classes.md par.8.1), so a cold
	import leaves the session needing a commit before the user has run a
	statement of their own.  That is the model working -- the module becoming
	part of the database -- but it makes gemdb's clean-entry check refuse with
	a message about changes the user did not make.  This is what lets the
	refusal name the writer instead (gemstone.uncommitted_imports).

	The test starts from the same identity question ___moduleEntryIsLive___:
	asks -- recorded in the provenance map (so Grail built it, rather than a
	native .gs module or a hand-assigned substitute) and still named by
	PythonModules -- and then splits on whether the class is committed:

	  * NOT committed: a cold FIRST build.  The class is new in this
	    transaction, so the module is uncommitted by construction.

	  * Committed: possibly a REBUILD.  A source edit to a deployed module
	    recompiles its methods in place, reusing the committed class's
	    identity (doc §5 D2), so ``isCommitted'' stays true and this used to
	    answer nothing -- leaving gemdb's refusal unable to name the writer in
	    exactly the case a developer hits most, their own edit loop.  The
	    rebuild is still a write, so report it.  What the rebuild actually
	    dirties is not the class object but its METHOD DICTIONARIES (measured:
	    a stale-hash rebuild writes the env-1 GsMethodDictionary of the class
	    AND of its metaclass, and leaves the class itself untouched), so that
	    is what ___classMethodDictsWritten___:in: asks about.

	Both halves are DERIVED from transaction state rather than bookkept, which
	is what makes them self-healing: a commit empties System _writtenObjects
	and turns every new class committed, so the answer goes empty on its own,
	and an abort does the same.  A session-local ``I rebuilt this'' set would
	have had to be invalidated by hand at every commit -- including the raw
	``System commitTransaction'' that bypasses gemstone.system.commit() -- and
	would over-report when it was missed."

	| names keys written |
	names := OrderedCollection new.
	keys := self ___moduleClassKeys___.
	(self @env1:modules) keysAndValuesDo: [:modKey :mod |
		| cls key |
		cls := mod class.
		key := keys at: cls otherwise: nil.
		"PythonModules must still name the class, and it is the clause that is
		easy to leave out.  An ABORT takes the registration with the
		transaction that made it (doc §5 D9), and the session's sys.modules
		entry outlives it until the next lookup validates it -- so without this
		clause the answer would go on naming a module the session no longer has
		anything to commit for."
		(key notNil and: [self ___grailFiledModuleClass___: cls under: key]) ifTrue: [
			cls isCommitted
				ifFalse: [names add: modKey asString]
				ifTrue: [
					"Built at most once per call, and only once some module has a
					committed class -- which is every deployed session.  This is not
					a hot path: it is read by gemdb's refusal and by a user asking
					``what wrote?''."
					written isNil ifTrue: [written := self ___writtenObjectSet___].
					(self ___classMethodDictsWritten___: cls in: written)
						ifTrue: [names add: modKey asString]]]].
	^ (names asSortedCollection: [:a :b | a <= b]) asArray

]

{ #category : 'Grail-MI Merge' }
importlib class >> ___unshadowInstVarsIn___: aSource for: aClass [
	"aSource -- a method compiled for another class -- rewritten so it compiles
	on aClass even where one of its method-level names is an instVar aClass
	inherits.  Answers aSource itself when nothing collides, which is nearly
	always.

	A method is compiled for ITS class's instVars.  The MI merge copies a
	secondary base's methods onto a class whose SMALLTALK chain can differ --
	``class MyElement(ET.Element, ValueError)'' is a ValueError, and every
	exception inherits AbstractException's ``tag''.  Element's
	``makeelement(self, tag, attrib)'' declares a method temp ``tag'', which
	there is GemStone error 1030, ``variable has already been declared''; the
	copy compiled to the codegen-gap stub, and constructing a MyElement raised
	NameError (test_xml_etree's test_element_factory_pure_python_subclass).

	The codegen's own answer, for a class body that knows its instVars, is the
	shape used here: a colliding argument is renamed, and the method's temps
	and statements move into a block, whose temps may shadow an instVar where
	the method's may not.  The block is evaluated and the method answers self
	after it, so a body with no final return still does.  The trailing
	``___GRAILPOS___'' map records Smalltalk source offsets, so every offset
	after the insertion shifts by what was inserted."

	| lines header rest ivs toks args hits newHeader i tempsLine tempNames
	  body bodyText mapStart map insertAt delta out renamed |
	ivs := (aClass allInstVarNames collect: [:n | n asString]) asSet.
	ivs isEmpty ifTrue: [^ aSource].
	i := aSource indexOf: Character lf.
	i = 0 ifTrue: [^ aSource].
	header := aSource copyFrom: 1 to: i - 1.
	rest := aSource copyFrom: i + 1 to: aSource size.
	"Keyword header: the arguments are the words after each ``kw:''."
	toks := header subStrings: ' '.
	args := OrderedCollection new.
	(toks notEmpty and: [(toks first) last = $:]) ifTrue: [
		2 to: toks size by: 2 do: [:k | args add: (toks at: k)]].
	(toks size = 2 and: [(toks first) last ~= $:]) ifTrue: [args add: toks last].
	"The method temps: the first ``| ... |'' line after the pragmas."
	lines := rest subStrings: (String with: Character lf).
	tempsLine := nil.
	lines do: [:ln | | t |
		tempsLine isNil ifTrue: [
			t := ln trimSeparators.
			(t notEmpty and: [t first = $|]) ifTrue: [tempsLine := ln]]].
	tempNames := tempsLine isNil
		ifTrue: [#()]
		ifFalse: [(tempsLine trimSeparators subStrings: ' ')
			reject: [:w | w = '|' or: [w isEmpty]]].
	hits := (args select: [:a | ivs includes: a]) ,
		(tempNames select: [:t | ivs includes: t]).
	hits isEmpty ifTrue: [^ aSource].
	"Only the simple generated shape is rewritten: temps first, then
	statements.  Anything else keeps the old behaviour (the compile fails and
	the stub stands)."
	tempsLine isNil ifTrue: [^ aSource].
	renamed := args select: [:a | ivs includes: a].
	newHeader := WriteStream on: String new.
	toks doWithIndex: [:w :k |
		k > 1 ifTrue: [newHeader nextPut: $ ].
		newHeader nextPutAll: ((renamed includes: w) ifTrue: ['___iv_' , w] ifFalse: [w])].
	newHeader := newHeader contents.
	"Split rest at the temps line; the map comment, if any, stays last."
	insertAt := rest indexOfSubCollection: tempsLine.
	mapStart := rest indexOfSubCollection: '"___GRAILPOS___'.
	body := mapStart = 0
		ifTrue: [rest copyFrom: insertAt to: rest size]
		ifFalse: [rest copyFrom: insertAt to: mapStart - 1].
	map := mapStart = 0 ifTrue: [''] ifFalse: [rest copyFrom: mapStart to: rest size].
	bodyText := WriteStream on: String new.
	bodyText nextPut: $[.
	"A renamed argument joins the block's temps and is copied in first."
	renamed isEmpty
		ifTrue: [bodyText nextPutAll: body]
		ifFalse: [ | bar |
			bar := body indexOf: $| startingAt: (body indexOf: $|) + 1.
			bodyText nextPutAll: (body copyFrom: 1 to: bar - 1).
			renamed do: [:a | bodyText nextPutAll: ' '; nextPutAll: a].
			bodyText nextPutAll: ' |'.
			renamed do: [:a |
				bodyText nextPutAll: ' '; nextPutAll: a; nextPutAll: ' := ___iv_';
					nextPutAll: a; nextPut: $.].
			bodyText nextPutAll: (body copyFrom: bar + 1 to: body size)].
	out := newHeader , (String with: Character lf) , (rest copyFrom: 1 to: insertAt - 1) ,
		bodyText contents.
	"Every insertion precedes the first statement, so each mapped offset -- all
	of them lie in the statements -- moves by the same amount: how much longer
	the rewritten text is than the original, up to the map."
	delta := out size - (header size + 1 + insertAt - 1 + body size).
	out := out , (String with: Character lf) , '] value.' , (String with: Character lf) ,
		'^ self' , (String with: Character lf).
	map isEmpty ifFalse: [
		out := out , (self ___shiftGrailPosMap___: map by: delta
			after: header size + 1 + insertAt)].
	^ out

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___untrackRebuildStoresOf___: aModule [
	"Stop noting aModule's stores (___trackRebuildStoresOf___:).  The session
	key goes with the last module, so a store with no rebuild running costs one
	failed lookup."

	| temps d |
	temps := SessionTemps current.
	d := temps at: #'GrailRebuildBound' otherwise: nil.
	d isNil ifTrue: [^ self].
	d removeKey: aModule ifAbsent: [].
	d isEmpty ifTrue: [temps removeKey: #'GrailRebuildBound' ifAbsent: []].
	^ self

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___valuesOf___: aWalker hidingMethodsOf: aClass [
	"The names aWalker, a secondary base of aClass or an ancestor of one, holds a
	VALUE for, where aClass inherits a method of the name that the MRO puts
	later.  The read finds the value; ``self.m()'' in a method is a plain send,
	and finds the method unless something nearer answers it (Object class >>
	___grailInstallAttrMethodShadows___:).

	    class V: m = lambda self: 'V'
	    class W(Mid):
	        def m(self): return 'W'
	        def run(self): return self.m()
	    class C(V, W): pass                     # C().run() is 'V'

	Not where the hidden method is a @property: its getter is performed to READ
	the name, so a read already compares the two.  Nor for a value aWalker has
	beside its own def, a decorator's result, which went with the def's copy.  And
	a class of the primary chain has had its own names seen to."

	| names holder overlay meta |
	(aClass inheritsFrom: aWalker) ifTrue: [^ #()].
	names := IdentitySet new.
	meta := aWalker class.
	(meta methodDictForEnv: 1) keysDo: [:sel |
		(sel numArgs = 0
			and: [(meta categoryOfSelector: sel environmentId: 1) = #'Grail-Class Attrs'])
				ifTrue: [names add: sel]].
	holder := [aWalker @env1:___dynInstVars___] on: AbstractException do: [:ex | ex return: nil].
	holder == nil ifFalse: [names addAll: holder dynamicInstanceVariables].
	overlay := SessionTemps current at: #'GrailClassAttrOverlay' otherwise: nil.
	overlay == nil ifFalse: [
		(overlay at: aWalker otherwise: nil) ifNotNil: [:inner | inner keysDo: [:each | names add: each]]].
	^ names select: [:each | | family getter |
		family := self ___pythonNameFamilyOf___: each.
		getter := aClass superclass whichClassIncludesSelector: each environmentId: 1.
		(family size > 1
			and: [(family anySatisfy: [:sel |
				(aClass superclass whichClassIncludesSelector: sel environmentId: 1) ~~ nil])
			and: [((self @env1:___ownHolderValue___: each of: aWalker) ~~ nil
				or: [(self @env1:___ownBodyAttr___: each of: aWalker) ~~ nil])
			and: [(getter == nil or: [(getter ___grailDeclaresProperty___: each) not])
			and: [(self @env1:___compilesPythonDef___: aWalker name: each) not
			and: [(self ___mroBinds___: each forClass: aClass precedes: aWalker) not]]]]])]

]

{ #category : 'Grail-Canonical Classes' }
importlib class >> ___vanishedAllowed___: aModuleName [
	"Whether the vanished-class refusal is lifted for this module -- set for the
	duration of the reload gemdb.schema.rename_class drives, and cleared in its
	ensure: block.  The class really has gone from the source; the operation
	that lifted this is the one moving its instances to the class that replaced
	it."

	| allowed |
	allowed := SessionTemps current at: #'GrailVanishedAllowed' otherwise: nil.
	allowed isNil ifTrue: [^ false].
	^ allowed includes: aModuleName asString

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___visibleMetaclassMro___: aMetaclass [
	"aMetaclass's MRO as PYTHON reports it, for a SMALLTALK metaclass: the
	receiver, the metaclasses above it that are Python metaclasses
	themselves, then type's MRO.  CPython's ``EnumType.__mro__'' is
	(EnumType, type, object).

	Grail writes EnumType as ``Enum class'', whose Smalltalk chain runs
	PythonInstance class, Object class, Class, Metaclass3, Module, Behavior --
	and all of it was reported, so ``EnumType.__bases__'' was (PythonInstance
	class,) and inspect.getmro(type(Color)) walked into classes whose __dict__
	and __getattr__ are not Python objects (#3179).  None of those is a base
	Python has: the Smalltalk metaclass chain mirrors the CLASS chain, which
	for Enum ends at PythonInstance and Object, while a Python metaclass ends
	at type.

	A metaclass above the receiver is kept only if it is one a class declares
	as its Python metaclass (Object class >> ___grailDeclaredMetaclass___), as
	``Enum class'' is.  ``IntEnum class'' runs through AbstractPyInt class,
	and none of that is a Python class either.

	REPORTING ONLY, as ___visibleMro___:of: is: ___mroOf___: and method lookup
	still walk the Smalltalk chain, and issubclass(EnumType, type) is answered
	from it (builtins >> ___isSubclassSingle___:of:)."

	| out c |
	out := OrderedCollection with: aMetaclass.
	c := aMetaclass superclass.
	[c notNil and: [c isMeta]] whileTrue: [
		(c thisClass @env1:___grailDeclaredMetaclassOrNil___) == c
			ifTrue: [out add: c].
		c := c superclass].
	(self ___visibleMroOf___: type) do: [:k |
		(out includesIdentical: k) ifFalse: [out add: k]].
	^ Array withAll: out
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___visibleMro___: anArray of: aClass [
	"anArray, aClass's MRO, as PYTHON reports it -- what ``cls.__mro__'' and
	``cls.mro()'' answer: ___mroOf___:'s answer, or type.mro's, minus the kernel
	classes a built-in type happens to be implemented on.

	The gap ___withoutImplementationRoots___:for: left open.  A built-in is a
	Smalltalk class with a Smalltalk ancestry, and every link of it was reported:

	  dict       Grail (dict, dict, AbstractDictionary, Collection, object)
	             CPython (dict, object)
	  Exception  Grail (Exception, BaseException, Exception, AbstractException, object)
	             CPython (Exception, BaseException, object)

	-- the doubled names are KeyValueDictionary and the kernel Exception, which
	answer a Python __name__ without being the class builtins binds to it.
	Measured over the builtins types and seventeen stdlib modules, 168 of the
	231 classes CPython also has differed, every exception among them, and a
	user subclass inherits the tail (test_genericclass
	test_mro_entry_with_builtins, which compares ``D.__mro__'' for
	``class D(A, dict)'').

	The rule: drop a kernel class that is an ANCESTOR of some type builtins
	exposes, and is not itself exposed.  That is the per-builtin ``where does
	the Python type end'' decision that method's comment deferred, made by
	asking builtins rather than by listing classes: dict ends at PyDict because
	builtins.dict is PyDict, and int ends at Integer.  ANY exposed type, not
	only one in this MRO: ``class X(int)'' is built on a class that answers
	``int'' without being builtins.int, so Number and Magnitude would survive a
	test that looked for Integer among X's own ancestors.  object is exposed, so
	it stays.  A Python-defined class is never dropped, and neither is a
	Smalltalk class that is not above an exposed type -- a stdlib class written
	in Smalltalk and bound in its own module is reported as it was.

	REPORTING ONLY.  ___mroOf___: is left complete because it is walked for
	behaviour: Super searches its method dictionaries past the current class,
	so ``super().keys()'' in a dict subclass has to reach KeyValueDictionary.
	isinstance, metaclass resolution and the enum mix-in scans read it too."

	| mro out skip |
	"A Smalltalk metaclass -- EnumType -- has an ancestry of its own to
	report, which no rule below would find."
	aClass isMeta ifTrue: [^ self ___visibleMetaclassMro___: aClass].
	mro := anArray.
	mro := mro reject: [:k | self ___isHiddenBase___: k of: aClass].
	"A class that STANDS IN for a builtin is reported AS that builtin.  A user
	``class Y(int)'' is built on AbstractPyInt, a sibling of Integer (which is
	builtins.int) that answers the name ``int'' without being it -- so
	``Y.__mro__'' read (Y, int, object) with an int that was not int, and
	Annotated's transparency test failed on that (test_typing
	test_annotated_mro).  A str subclass is built on Unicode32 and showed
	``str'' twice and MultiByteString.  The stand-in's own ancestors are its
	implementation: they give way to the builtin's visible MRO."
	out := OrderedCollection new.
	skip := IdentitySet new.
	mro do: [:k | | ex |
		ex := k == aClass ifTrue: [nil] ifFalse: [self ___exposedBuiltinFor___: k].
		ex isNil
			ifTrue: [
				((skip includesIdentical: k) or: [out includesIdentical: k])
					ifFalse: [out add: k]]
			ifFalse: [ | exMro c |
				(out includesIdentical: ex) ifFalse: [out add: ex].
				exMro := self ___visibleMroOf___: ex.
				c := k superclass.
				[c notNil] whileTrue: [
					(exMro includesIdentical: c) ifFalse: [skip add: c].
					c := c superclass]]].
	^ self ___withForeignMro___: (self ___withPythonOnlyBases___: out)
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___visibleMroOf___: aClass [
	"aClass's MRO as PYTHON reports it -- what ``cls.__mro__'' and ``cls.mro()''
	answer.  See ___visibleMro___:of:."

	^ self ___visibleMro___: (self ___mroOf___: aClass) of: aClass
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___waitForThreadsAtExit___ [
	"Wait for the program's threads that are not daemons, as CPython does when
	a program ends and before the atexit callbacks (Python/pylifecycle.c,
	wait_for_thread_shutdown): threading._shutdown(), if the program has
	imported threading.  That first runs what was given to
	threading._register_atexit(), which is how a ThreadPoolExecutor's queue is
	emptied (#3851).  An exception there is reported, and the end goes on.

	For scripts/grail.tpz, as ___runExitFunctions___ is."

	| threading |
	threading := self @env1:modules at: #'threading' otherwise: nil.
	(threading == nil or: [threading == None]) ifTrue: [^ self].
	[(threading @env1:___pyAttrLoad___: #'_shutdown') @env1:___pyCallValue___: #() kw: nil]
		on: Error, BaseException
		do: [:ex |
			((ex isKindOf: ExitClientError) or: [ex isKindOf: AlmostOutOfStackError])
				ifTrue: [ex pass].
			(sys @env1:instance)
				@env1:___callUnraisableHook___: ex
				object: nil
				errMsg: 'Exception ignored on threading shutdown'.
			ex return: nil]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___widenStrBase___: aClass [
	"Map ``Unicode7'' (what the Python name ``str'' resolves to) onto
	``Unicode32'' when it is about to become the SMALLTALK SUPERCLASS of
	a Python class.

	GemStone widens a Unicode string IN PLACE the moment a character
	outside the receiver's range is stored, and it migrates to the
	CANONICAL wider class -- never to a wide counterpart of the
	receiver's own class, because none exists.  A Unicode7-backed
	subclass therefore lost its identity as soon as it held non-ASCII:
	the object kept its oop but its class silently became Unicode16, so
	``Markup('café')'' answered a plain ``str'' while ``Markup('abc')''
	answered a ``Markup''.  Measured migration behaviour:

	    subclass of Unicode7   ascii ok | latin-1 -> Unicode16 | astral -> Unicode32
	    subclass of Unicode16  ascii ok | latin-1 ok           | astral -> Unicode32
	    subclass of Unicode32  ascii ok | latin-1 ok           | astral ok

	Unicode32 spans the entire code-point range, so no store can force a
	migration and the subclass survives any content.  Unicode16 would fix
	the common case and still lose the subclass on astral characters
	(emoji) -- a data-dependent silent failure of exactly the kind this
	is fixing, so it is not used.

	Only SUBCLASS construction is affected; the ``str'' binding itself is
	untouched, so plain strings keep GemStone's compact narrow
	representation.  ``isinstance(x, str)'' still answers true for these
	instances: ___isInstanceSingle___:of: widens the str check to
	CharacterCollection.

	Cost: 4 bytes per character for str-subclass instances, against 1 for
	pure-ASCII content before.  Correctness is worth it -- the failure it
	replaces was silent and depended on the data."

	^ aClass == Unicode7 ifTrue: [Unicode32] ifFalse: [aClass]

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___withEnclosingPackages___: dottedNames below: aPrefix [
	"dottedNames together with every package on the way to each that is still
	below aPrefix: ``top.ns.mod'' below ``top.'' brings ``top.ns''."

	| namesAndPackages |
	namesAndPackages := Set new.
	dottedNames do: [:dottedName | | enclosing |
		enclosing := nil.
		($. split: dottedName) do: [:part |
			enclosing := enclosing isNil ifTrue: [part] ifFalse: [enclosing , '.' , part].
			enclosing size > aPrefix size ifTrue: [namesAndPackages add: enclosing]]].
	^ namesAndPackages

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___withForeignMro___: aMro [
	"aMro, an MRO as Python reports it, with the C type a class in it is built on
	in its place: ShimForeignSubclass stands there, and the type brings its own
	MRO, so ``class F(numpy.float64)'' reads (F, float64, floating, inexact,
	number, generic, float, object).  Only the type itself was named, so no
	class F inherited through it was in F.__mro__.

	A class that comes later as well stays there, as C3 has it: object always,
	and float for ``class G(F, AFloatSubclass)''.

	Reporting only, as ___visibleMroOf___: is: super() and method lookup stop at
	ShimForeignSubclass and ask C from there."

	| at above builder rest foreign |
	at := aMro indexOf: ShimForeignSubclass.
	at <= 1 ifTrue: [^ aMro].
	above := aMro copyFrom: 1 to: at - 1.
	builder := above detect: [:each | each inheritsFrom: ShimForeignSubclass] ifNone: [^ aMro].
	foreign := ShimForeignSubclass ___foreignMroOf: builder.
	foreign isEmpty ifTrue: [^ aMro].
	rest := aMro copyFrom: at + 1 to: aMro size.
	^ above , ((Array withAll: foreign) reject: [:each | rest includesIdentical: each]) , rest
]

{ #category : 'Grail-Bases Assignment' }
importlib class >> ___withoutForeignMro___: aMro of: aClass [
	"___withForeignMro___: undone, for the MRO a metaclass's mro() answered:
	``type.mro(cls)'' names the C types, and ___mroOf___: keeps
	ShimForeignSubclass in their place, where super() looks for it.

	Only what aClass's own C type brings goes.  A C type from elsewhere stays,
	to be refused, and so does a built-in past the next class, which that one
	brings too."

	| foreign out |
	(aMro allSatisfy: [:each | each isKindOf: Behavior]) ifTrue: [^ aMro].
	foreign := ShimForeignSubclass ___foreignMroOf: aClass.
	out := OrderedCollection new.
	aMro do: [:each |
		((foreign includesIdentical: each) and: [each ~~ Object])
			ifTrue: [
				(each isKindOf: Behavior)
					ifTrue: [(out isEmpty not and: [out last == ShimForeignSubclass]) ifFalse: [out add: each]]
					ifFalse: [(out includesIdentical: ShimForeignSubclass) ifFalse: [out add: ShimForeignSubclass]]]
			ifFalse: [out add: each]].
	^ out
]

{ #category : 'Grail-Module Loading' }
importlib class >> ___withoutImplementationRoots___: aCollection for: aClass [
	"aCollection as an Array, minus the Grail-internal roots that stand in for a
	CPython base rather than being one.

	Today that is two classes.  ``PythonInstance'' is the general case, described
	at length below.  ``AbstractPropertyDescriptor'' is the narrower one: it
	carries the behaviour that the ``property'' builtin and ``enum.property''
	(DynamicClassAttribute) share, and it exists ONLY so those two are NOT
	related by inheritance, as they are not upstream.  CPython gives each of them
	``object'' as its base, so naming the shared implementation would report a
	base neither one has -- and would do it to ``property.__mro__'', which is a
	plain builtin whose MRO was previously right.

	Every Python-defined class is rooted at PythonInstance -- it carries the
	dynamic-instVar storage behind __dict__, the catchable-TypeError call
	fallbacks, and the doesNotUnderstand: bridge -- which is the role CPython
	gives to ``object''.  The kernel ``Object'' (Python's ``object'') sits
	directly above it, so a Python-visible MRO naming both reports a base class
	CPython does not have, in between two that it does:

	  class Plain: pass    Grail (Plain, PythonInstance, object)   CPython (Plain, object)
	  Color (an Enum)      Grail (Color, Enum, PythonInstance, object)
	                       CPython (Color, Enum, object)

	Dropping it therefore does not merely hide a name -- for a Python-defined
	class it makes __mro__ EQUAL CPython's, because object already follows.

	What that leak actually broke: pydoc could not document any class at all.
	TextDoc>>docclass asks every base in the MRO for ``__module__'' to render the
	``Method resolution order:'' block; PythonInstance has none, the AttributeError
	was swallowed by document()'s own ``except AttributeError: pass'', and every
	class fell through to docdata -- so ``help(Color)'' printed the one line
	``Color = <enum 'Color'>''.  inspect.getclasstree rooted its tree at
	PythonInstance for the same reason.  That is the shape of this bug generally:
	an internal class in a Python-visible chain is a silent wrong ANSWER, not an
	error, because the consumer is introspecting and has a fallback.

	Only these roots are hidden, and deliberately so.  The rest of what the
	Smalltalk chain contributes -- Number/Magnitude above int, CharacterCollection
	and friends above str, AbstractException above Exception -- is a DIFFERENT
	gap: those sit above classes Python also has, so hiding them means deciding
	per builtin where the Python type ends, not deleting a single universal root.

	aClass itself is kept even when it IS PythonInstance: asking a class for its
	own MRO must answer a chain that starts with it.

	Method lookup does not read this -- ___pyAttrLoad___ and friends walk
	``superClass'' directly -- so nothing about attribute resolution changes.
	issubclass reaches the chain through ``inheritsFrom:'' first and consults the
	MRO only as a widening fallback, so ``issubclass(C, PythonInstance)'' (which
	no Python code spells) still answers true."

	| result |
	result := OrderedCollection new.
	aCollection do: [:each |
		(((each == PythonInstance) or: [each == AbstractPropertyDescriptor])
			and: [each ~~ aClass])
				ifFalse: [result add: each]].
	^ Array withAll: result

]

{ #category : 'Grail-Module Loading' }
importlib class >> ___withPythonOnlyBases___: aMro [

	"aMro with the visible MRO of each class's Python-only base spliced in
	after it (Object >> ___pythonOnlyBase___): ``bool.__mro__'' is
	(bool, int, object), though Boolean's Smalltalk superclass is Object.
	Reporting only, as ___visibleMroOf___: is."

	| out |

	out := OrderedCollection new.
	aMro do: [:each | | base |
		(out includesIdentical: each) ifFalse: [out add: each].
		base := each ___pythonOnlyBase___.
		base ifNotNil: [
			(self ___visibleMroOf___: base) do: [:inherited |
				(out includesIdentical: inherited) ifFalse: [out add: inherited]]]].
	^ out asArray

]

{ #category : 'Grail-Class Compilation' }
importlib class >> ___writeMethodSource: aSource on: aStream [
	"Emit a Smalltalk method source onto aStream — a PrettyWriteStream
	whose ``increaseIndent'' / ``decreaseIndent'' we use to indent the
	body.  Format:

	  <selector>
	  (blank)
	  <indented body>

	Called by the codegen-trace capture in loadModuleFromPath: (opt-in
	via the ``GRAIL_CODEGEN_TRACE_DIR'' env var; see ``runPath:'' header)
	so each method written to that file reads like a hand-written
	Topaz method definition rather than a flat source dump.

	Emits the body LINE-BY-LINE (one ``nextPutAll:'' per line)
	instead of character-by-character.  A previous char-by-char
	version was O(n²) — each ``nextPut:'' triggered PrettyWriteStream
	bookkeeping that did per-char work — and hung the test suite on
	large generated methods (re._parser's __parse: clocks in at
	~53k chars)."

	| lines first |
	lines := aSource subStrings: Character lf.
	lines isEmpty ifTrue: [^ self].
	first := lines first.
	"Selector line, blank line, then indented body."
	aStream nextPutAll: first; lf; lf.
	aStream increaseIndent.
	2 to: lines size do: [:i |
		| line |
		line := lines at: i.
		"Empty lines stay empty (no spurious indent on blanks)."
		line isEmpty
			ifTrue: [aStream lf]
			ifFalse: [aStream nextPutAll: line; lf].
	].
	"Ensure the body ends on its own line — the caller emits ``%''
	right after this on what should be a fresh line."
	(aSource isEmpty
		or: [aSource last == Character lf])
		ifFalse: [aStream lf].
	aStream decreaseIndent.

]

{ #category : 'Grail-Module Registry' }
importlib class >> ___writtenObjectSet___ [
	"An IdentitySet of the objects this transaction has modified, for
	___uncommittedImportedModuleNames___'s rebuild test.

	``System _writtenObjects'' answers an Array and includes objects that are
	already COMMITTED -- which is the whole point here, since a rebuilt module
	reuses its committed class and only dirties what hangs off it.  Answers an
	empty set rather than nil on a clean transaction, so callers need no guard."

	| set |
	set := IdentitySet new.
	(System _writtenObjects) ifNotNil: [:each | each do: [:o | set add: o]].
	^ set

]

{ #category : 'Private' }
importlib class >> _stateMap [
  | map tmps key |
	map := (tmps := SessionTemps current) at: (key := #'GrailModuleHashState') otherwise: nil.
	map ifNil:[
		map := SymbolKeyValueDictionary new.
	  tmps at: key put: map .
  ].
  ^ map

]

{ #category : 'Grail-AST-Generation' }
importlib class >> astForPath: pathString [
	"Create a ModuleAst from a Python file path.

	importlib astForPath: '/path/to/file.py'.

	Read as the loader reads a module, so a star import of a module declaring
	its encoding parses it, and an error in it names its file.

	A path holding surrogate escapes (#3314) is read by the bytes it names,
	and the module is given its code form (___codeFilenameOf___:)."

	| module code |
	code := self ___codeFilenameOf___: pathString.
	module := self ___compilingFile___: code do: [
		ModuleAst parseSource: (self ___sourceStringForPath___: pathString)].
	module path: code.
	^ module

]

{ #category : 'Grail-AST-Generation' }
importlib class >> astForSource: aString [
	"Create a ModuleAst from Python source code.

	importlib astForSource: '1 == 1'.
	"
		^ModuleAst parseSource: aString

]

{ #category : 'Grail-Module Loading' }
importlib class >> expandStarImports: aModuleAst [
	"Rewrite every `from X import *` in aModuleAst into
	`from X import a, b, c, ...` where the names are X's top-level
	module variables.  Mutates the AliasAst list in-place and declares
	each name on the importing body so it surfaces in body.variables.

	EVERY star import at MODULE SCOPE, not only the ones written as
	top-level statements.  The search is
	___collectModuleScopeStarImportsInto___, which descends through the
	compound statements that introduce no Python scope (`try`, `if`,
	`with`, `for`, `while`, `match`) and stops at a function, lambda or
	class body.  Scanning only `body body` missed

	    try:
	        from .cyaml import *
	    except ImportError:
	        pass

	-- the first import of pyyaml and of pydantic -- which then kept its
	lone `*` alias all the way into codegen, where
	ImportFromAst >> printSmalltalkOn: emitted a per-name binding for it:
	a Smalltalk variable literally NAMED `*`, an uncatchable CompileError
	that takes the session with it.

	A nested statement needs no other special handling: the expanded
	names are declared on the MODULE body (Python module scope is flat,
	so a name bound inside a module-level `try` is a module global), and
	StatementAst >> ___importBindsAtModuleScope___ already routes such a
	binding into the module instance's dynamic-instVar storage.

	X is resolved against the importing module's package by reusing
	ImportFromAst's `resolvedModuleName`, which walks the parent chain
	to find the ModuleAst (set up immediately above this call site).
	If X's source file can't be located we drop the `*` alias and let the
	runtime merge step carry the import on its own."

	| body stars |
	body := aModuleAst body.
	stars := OrderedCollection new.
	body ___collectModuleScopeStarImportsInto___: stars.
	stars do: [:stmt |
		| absName path subAst expandedNames newAliases |
		"Mark the statement as a star import even before we know
		whether parse-time expansion succeeds — codegen emits a
		runtime merge step too, which picks up dynamic names that
		static analysis can't see (e.g. ``globals().update(...)``
		from a helper like re._constants._makecodes)."
		stmt wasStarImport: true.
		"A relative star import that climbs past the module's packages names
		no module to expand: the runtime merge alone runs, and its import
		raises CPython's ImportError (ImportFromAst >> ___resolvesAtRunTime___,
		#3508).  Expanded, it read the names of a TOP-LEVEL module named like
		the target."
		absName := stmt ___resolvesAtRunTime___
			ifTrue: [nil]
			ifFalse: [stmt resolvedModuleName].
		path := absName isNil
			ifTrue: [nil]
			ifFalse: [self @env1:___moduleNameToPath___: absName].
		path notNil ifTrue: [
			subAst := self astForPath: path.
			"Names exported by a star-import: the module's top-level
			``__all__ = [...]'' literal when present (CPython
			semantics — django.db.models.enums exports only three
			names while conditionally defining more), else every
			top-level variable that isn't underscore-prefixed."
			expandedNames := self ___starExportNamesFor___: subAst.
			(expandedNames isNil and: [self ___starModuleBindsAll___: subAst]) ifTrue: [
				"An __all__ THE LITERAL READ MISSED -- computed (``['a'] + []'',
				``tuple(...)'', ``a.__all__ + b.__all__''), or bound inside a
				block.  A guess would bind every public name the module has, and
				CPython binds only __all__'s (#3548), so nothing is expanded: the
				runtime merge binds __all__'s names, as it does for a module
				with no source."
				expandedNames := #()].
			expandedNames isNil ifTrue: [
				"GUESSED, so a name may never be bound at import time --
				one a function only declares ``global'' (#1416); codegen
				binds such a name only if the module has it."
				stmt starNamesGuessed: true.
				expandedNames := subAst body variables asArray
					select: [:n | (n size > 0) and: [(n at: 1) ~= $_]]].
			newAliases := expandedNames collect: [:n |
				AliasAst new
					name: n asSymbol;
					asName: nil;
					yourself ].
			stmt names: newAliases.
			expandedNames do: [:n | body declareVariable: n asSymbol].
		] ifFalse: [
			"Source not on the loader search path — drop the bogus
			`*` alias.  The runtime merge step is the only thing
			that runs for this case, and per-name codegen for `*`
			would emit invalid Smalltalk."
			stmt names: #().
			absName isNil ifFalse: [
				(self ___builtinNamesInNativeModule___: absName) do: [:n |
					body declareVariable: n]]
		]
	]

]

{ #category : 'Grail-For Tests' }
importlib class >> grailDir [
	"Return the absolute path to the Grail project directory.
	SESSION-LOCAL (SessionTemps): the path differs per host/checkout,
	and the old classInstVar write dirtied the committed importlib
	class on every session's setup (multi-user commit conflicts).
	The classInstVar declaration remains but is unused.

	RESOLVED LAZILY (___resolveGrailDir___) when no session has set it, so
	a session that never sends ``grailDir:'' can still import.  This used to
	answer nil, and ___moduleNameToPath___: bails on nil BEFORE touching the
	filesystem -- so every .py-backed module raised ``No module named X''
	while the Smalltalk-implemented ones (os, sys, ...) kept working, which
	reads as a missing stdlib module rather than an unconfigured session.
	``PythonTestCase suite run'' in a bare topaz login hit exactly that, on
	the `import shutil` in ShutilTestCase>>setUp -- one line after an
	`import os` that succeeded.

	The runner scripts (tests/scripts/*.gs, scripts/deployFrameworks.gs,
	...) used to set this explicitly and their write always won; they now
	ASK here instead, so the resolution below is the normal path and not
	just a fallback.  install.gs, and the RPC scripts that template the
	path into their script text, still assign one deliberately.
	Memoised, so the probing happens at most once per session."

	| temps d |
	temps := SessionTemps current.
	d := temps at: #GrailDir otherwise: nil.
	d ifNotNil: [^ d].
	d := self ___resolveGrailDir___.
	d ifNotNil: [temps at: #GrailDir put: d].
	^ d

]

{ #category : 'Grail-Configuration' }
importlib class >> grailDir: aString [
	"Set the absolute path to the Grail project directory (session-local)."
	SessionTemps current at: #GrailDir put: aString

]

{ #category : 'Grail-Configuration' }
importlib class >> grailTmpDir [
	"The scratch directory this checkout's fixtures may write to:
	``/tmp/Grail<N>'', created on demand.

	Fixture paths used to be absolute and shared -- /tmp/grail_glob_test,
	/tmp/grail_shutil_test, /tmp/grail_fileio_*.txt, /tmp/grail (the codegen
	capture).  Several checkouts run against one stone on this host as
	separate users (Claude0..Claude3), so concurrent runs collided in the
	filesystem even though their Smalltalk was fully isolated: ShutilTestCase
	and GlobTestCase both `rmtree' their fixture root in setUp, deleting
	another checkout's fixture mid-test, and ImportlibTestCase COUNTS files
	under the codegen-capture directory and asserts deltas.  Nothing about
	that shows up when a suite is run alone.

	The path is memoised, but existence is re-probed on every call: a
	fixture that rmtree's its way up to the root must not leave every later
	test writing into a directory that is no longer there."

	| temps dir |
	temps := SessionTemps current.
	dir := temps at: #GrailTmpDir otherwise: nil.
	dir == nil ifTrue: [
		dir := '/tmp/Grail' , self ___grailTmpIndex___.
		temps at: #GrailTmpDir put: dir].
	(GsFile existsOnServer: dir) == true
		ifFalse: [GsFile createServerDirectory: dir].
	^ dir

]

{ #category : 'Grail-Demo' }
importlib class >> hello [

	[
		| module function hello |
		module := importlib @env1:instance.
		function := module @env1:import_module.
		hello := function value: { 'python.hello' } value: nil.
		^hello
	] on: AbstractException do: [:ex |
		self pause "signal Halt to the GCI debugger"
	].

]

{ #category : 'Grail-Module Loading' }
importlib class >> irForPath: pathString [
	"Compile (but do not execute) a Python file and return the last IR
	tree produced by the Smalltalk compiler.  Useful for debugging
	the transpiler's downstream codegen.

	importlib irForPath: '/path/to/script.py'.
	"
	| module stream mySymbolList |
	module := self astForPath: pathString.
	module setParent: nil.  "link the tree so codegen temps (e.g. chained-compare rhsTemp) are allocated, as the real import path does"
	stream := PrettyWriteStream on: Unicode7 new.
	module printSmalltalkOn: stream.
	mySymbolList := SymbolList with: Python.
	stream contents
		_compileInContext: nil
		symbolList: mySymbolList
		oldLitVars: nil
		environmentId: 1
		flags: 0.
	^ System __sessionStateAt: 19

]

{ #category : 'Grail-Module Loading' }
importlib class >> loadDynamicModuleNamed: moduleName fromPath: pathString [
	"Load a .so C extension module via CPythonShim and register it.

	A LOAD FAILURE IS AN ImportError, NOT A DEAD SESSION.  Every way the shim
	can fail to load a .so -- an unresolvable CPython symbol, a wrong-
	architecture slice, a file that is not Mach-O, a missing PyInit_, an init
	that answers NULL -- arrives here as a GrailShimError.  That is a Smalltalk
	Error, a SIBLING of Grail's Python BaseException rather than a subclass, so
	no Python ``except'' can see it and, left alone, it unwinds past Python
	entirely and kills the process.  Measured: with a venv on sys.path,

	    try: import markupsafe._speedups
	    except ImportError: print('fell back')

	printed START and then nothing, exit status 1 -- and ``except BaseException''
	did no better.  markupsafe and jinja2 both ship a working pure-Python
	fallback behind exactly that guard, so installing a package into a venv
	broke an import that had worked before.

	The handler is GrailShimError and nothing wider, on purpose.  It is the C
	shim's own error class and the only thing that can reach here from
	loadDynamicModule:, so catching it cannot swallow a Grail bug raised
	elsewhere in the loader (a CompileError from a C method name that is not a
	legal selector, say, which stays uncatchable and is recorded in
	docs/Issues.md rather than papered over here).

	Re-signalling is safe at THIS frame and would not have been one frame in:
	GciRaiseException unwinds the C stack before it signals, so by the time the
	GrailShimError is delivered the user-action frame is gone and a terminating
	handler is legal.  See GrailShimError's class comment for the case where it
	is not."

	| moduleInstance |
	moduleInstance := [CPythonShim loadDynamicModule: moduleName fromPath: pathString]
		on: GrailShimError
		do: [:ex |
			"A failed load leaves nothing in sys.modules, as CPython's
			_load_unlocked removes the entry: a Cython module puts ITSELF
			there as its exec starts, and numpy.random's ``from .mtrand import
			*'' found that C module's proxy after mtrand failed."
			[(self @env1:modules) @env0:removeKey: moduleName asString ifAbsent: [nil]]
				on: Error do: [:e | e return: nil].
			ImportError @env0:___signalExtensionLoadFailed___: ex messageText
				name: moduleName
				path: pathString].
	self registerModule: moduleName with: moduleInstance.
	^ moduleInstance

]

{ #category : 'Grail-Module Loading' }
importlib class >> loadModuleFromPath: pathString name: moduleName [
	"Load a module from a file path and register it.  Returns the module
	instance -- see ___loadModuleFromPath___:name:, which does the work.

	With an app set (docs/App_Namespaces_Design.md §3.2), the file's location
	first chooses the namespace the module belongs to -- the shared base for
	Grail's own sources, the app for the rest -- and the whole load runs bound
	to it: its registries, its backing class's dictionary and the symbol list
	its code compiles against.  Imports the body makes choose again, each for
	itself.  With no app set there is one namespace and this adds nothing."

	| ns |
	(SessionTemps current at: #'GrailCurrentApp' otherwise: nil) isNil
		ifTrue: [^ self ___loadModuleFromPath___: pathString name: moduleName].
	ns := self ___grailNamespaceForLoadOf___: moduleName path: pathString.
	self ___grailRecordNamespace___: ns of: moduleName.
	^ self ___grailInNamespace___: ns
		do: [self ___loadModuleFromPath___: pathString name: moduleName]

]

{ #category : 'Grail-Class Enumeration' }
importlib class >> pythonClassCensus [
	"PUBLIC (issue #885).  The per-source breakdown behind ``pythonClasses'', so a
	consumer can print an honest coverage trailer instead of a bare count.

	Answers an IdentityKeyValueDictionary keyed by Symbol:

	  #total                    the size of ``pythonClasses''
	  #fromSubclassRegistry     distinct classes named by ___subclassRegistry___
	                            (both keys and values)
	  #fromMiRegistry           distinct classes named by ___miRegistry___
	  #fromCanonicalClasses     distinct classes in the committed registry
	  #canonicalRegistryPresent false after ./install.sh has dropped it, which is
	                            the difference between ``the image has no committed
	                            classes'' and ``the registry was reset''

	The three source counts OVERLAP and do not sum to #total: a class typically
	appears in more than one, and the closure can reach classes named by none of
	them directly.  Each counts only classes, as ``pythonClasses'' does: a C
	extension's type the registries name as a base is not one."

	| out reg mi seen classCount |
	classCount := [:set | (set select: [:c | c isKindOf: Behavior]) size].
	out := IdentityKeyValueDictionary new.
	reg := self ___subclassRegistry___.
	mi := self ___miRegistry___.
	seen := IdentitySet new.
	reg keysAndValuesDo: [:base :subs |
		seen add: base.
		subs do: [:s | seen add: s]].
	out at: #fromSubclassRegistry put: (classCount value: seen).
	seen := IdentitySet new.
	mi keysAndValuesDo: [:sub :entry |
		seen add: sub.
		self ___addMiEntry___: entry to: seen].
	out at: #fromMiRegistry put: (classCount value: seen).
	seen := IdentitySet new.
	self ___committedCanonicalClassesDo: [:each | seen add: each].
	out at: #fromCanonicalClasses put: seen size.
	out
		at: #canonicalRegistryPresent
		put: (self ___grailNamespace___ at: #'GrailCanonicalClasses' otherwise: nil) notNil.
	out at: #total put: self pythonClasses size.
	^ out

]

{ #category : 'Grail-Class Enumeration' }
importlib class >> pythonClasses [
	"PUBLIC (issue #885).  Answer an IdentitySet of every Python class this session
	can reach, by transitively closing Grail's own class bookkeeping.

	THREE SEEDS, closed to a fixpoint because a subclass is itself a key:

	  * ___subclassRegistry___   base -> direct subclasses, written at creation by
	    ___subclass___.  This is the one that makes the answer worth having:
	    registration happens at CREATION, so NESTED and function-local classes are
	    covered, which the canonical registry cannot do (it records only what a
	    module-scope class statement bound).
	  * ___miRegistry___         MI class -> {bases. mro}.  A multiple-inheritance
	    class is chained under its PRIMARY base only, so its secondary bases --
	    and any class reachable only as a secondary base -- come from here.
	  * GrailCanonicalClasses    committed module.qualname -> class, which survives
	    sessions and so covers a module warm-BOUND in this session without its body
	    re-running.

	WHAT IS NOT REACHABLE, so a caller can print an honest ``not searched'' line
	rather than an optimistic count:

	  * A class in a module that has never been imported in this session AND has no
	    committed canonical entry.  Nothing has compiled it; there is no object to
	    enumerate.  This is a property of the image, not of this method.
	  * A class an application deliberately committed without a canonical entry.
	    ___miRegistry___ is session-local by design, so such a class also loses its
	    MRO metadata in later sessions.
	  * After ./install.sh the canonical registries are dropped wholesale by
	    ___canonicalGenerationCheck___, so the third seed contributes nothing until
	    something is re-imported and committed.  The first two still describe this
	    session accurately.

	Deliberately UNFILTERED: everything the registries know is answered, including
	the Smalltalk-defined Python bases a user class was rooted at (``class
	MyInt(int)'' roots at AbstractPyInt).  Filtering to ``has a Python module''
	would shrink the answer, which is the opposite of what an honest coverage
	count needs.  Use ``pythonClassCensus'' for the per-source breakdown.

	The one thing left out is what is not a CLASS, because every consumer sends
	its members class messages.  A C extension's type is a ShimForeignObject, an
	instance: ``class S(wheel.Box)'' registers it as S's base, and it answered
	here until ``name'' failed on it.  It is still walked, so S is answered; it
	is just not counted, as ___committedCanonicalClassesDo: skips an instance a
	class decorator bound."

	| out seen todo reg mi |
	out := IdentitySet new.
	seen := IdentitySet new.
	todo := OrderedCollection new.
	reg := self ___subclassRegistry___.
	mi := self ___miRegistry___.
	reg keysAndValuesDo: [:base :subs |
		todo add: base.
		subs do: [:s | todo add: s]].
	mi keysAndValuesDo: [:sub :entry |
		todo add: sub.
		self ___addMiEntry___: entry to: todo].
	self ___committedCanonicalClassesDo: [:each | todo add: each].
	[todo isEmpty] whileFalse: [ | c |
		c := todo removeLast.
		(c notNil and: [(seen includes: c) not]) ifTrue: [
			seen add: c.
			(c isKindOf: Behavior) ifTrue: [out add: c].
			(reg at: c otherwise: nil) ifNotNil: [:subs | subs do: [:s | todo add: s]].
			(mi at: c otherwise: nil) ifNotNil: [:entry |
				self ___addMiEntry___: entry to: todo]]].
	^ out

]

{ #category : 'Grail-Class Enumeration' }
importlib class >> pythonDirectSubclassesOf: aClass [
	"PUBLIC (issue #885).  The direct subclasses of aClass that Python can see --
	what ``cls.__subclasses__()'' answers, in the same order.  Delegates to
	functools>>___pyDirectSubclassesInOrderOf___:, which already unions GemStone's
	own ``subclasses'' scan with both Grail registries, rather than restating that
	three-source rule here.

	The send shape matters and is easy to get wrong twice over:
	___pyDirectSubclassesInOrderOf___: is an INSTANCE method on the functools module
	(``method: functools'', not ``classmethod:''), so it needs the module
	instance rather than the class; and it is env 1, so it needs an explicit
	``@env1:'' from this env-0 front door -- the kernel has ``perform:env:'' but
	no one-argument ``perform:with:env:'' to reach it with.  Same shape as
	Class.gs>>__subclasses__, which is the other caller."

	^ functools ___instance___ @env1:___pyDirectSubclassesInOrderOf___: aClass

]

{ #category : 'Grail-Selector Mangling' }
importlib class >> pythonNameOfSelector: aSymbol [
	"PUBLIC (issue #884).  Answer the Python name ``aSymbol'' was generated from, or
	nil when it is not a selector Grail's call mangling could have produced.  This is
	the direction nothing in the tree implemented, and the one every display path
	needs: rendering #_copyfile:kw: back to the user as ``copyfile''.

	The two traps a naive decoder falls into, both real:

	  * The varargs form is exactly #_name:kw: -- TWO keywords, the second literally
	    ``kw''.  A fixed 2-argument selector reads #name:_: instead, so truncating at
	    the first colon is not enough to tell them apart.
	  * A Python name that ALREADY starts with an underscore gains another one, so
	    #__foo:kw: decodes to ``_foo'', not ``foo'' and not ``__foo''.  Stripping
	    every leading underscore manufactures attributes that do not exist.

	Grail's own internals are rejected rather than decoded: #___pyCallValue___:kw:
	is structurally a varargs selector, but ``__pyCallValue___'' is not a Python name
	anybody called.  The test is the ___name___ convention on the first keyword.
	That leaves one genuinely ambiguous case -- a Python name spelled ``__x'', whose
	varargs selector #___x:kw: opens with three underscores.  It decodes, because it
	does not also END in the marker.

	A UNARY selector decodes to itself, because that IS the encoding for an
	attribute load or a legacy block fetch.  Nothing in the symbol distinguishes
	#size-the-Python-name from #size-the-Smalltalk-selector; the caller supplies
	that context by only asking about env-1 methods on Python classes."

	| s parts head |
	aSymbol isNil ifTrue: [^ nil].
	s := aSymbol asString.
	s isEmpty ifTrue: [^ nil].
	(s indexOf: $:) == 0 ifTrue: [
		^ ((self ___isPythonIdentifier___: s)
			and: [(self ___isGrailInternalName___: s) not])
				ifTrue: [s] ifFalse: [nil]].
	s last == $: ifFalse: [^ nil].
	"Split the keyword parts WITHOUT the trailing colon: ``subStrings:'' on a
	string that ends in the separator yields a final empty part, which would
	otherwise fail the ``_'' test below and reject every fixed-arity selector.
	Requiring one part per colon keeps a malformed ``a::'' rejected rather than
	silently collapsed to ``a''."
	parts := (s copyFrom: 1 to: s size - 1) subStrings: ':'.
	parts size = (s occurrencesOf: $:) ifFalse: [^ nil].
	parts isEmpty ifTrue: [^ nil].
	head := parts at: 1.
	(self ___isGrailInternalName___: head) ifTrue: [^ nil].
	"Varargs: #_name:kw: -- exactly two keyword parts, the second ``kw'', and a
	one-underscore prefix to strip off the first."
	(parts size == 2 and: [(parts at: 2) = 'kw' and: [head size > 1 and: [head first == $_]]])
		ifTrue: [
			| name |
			name := head copyFrom: 2 to: head size.
			^ (self ___isPythonIdentifier___: name) ifTrue: [name] ifFalse: [nil]].
	"Fixed arity: #name: followed by (N-1) #_: keywords."
	2 to: parts size do: [:i | (parts at: i) = '_' ifFalse: [^ nil]].
	^ (self ___isPythonIdentifier___: head) ifTrue: [head] ifFalse: [nil]

]

{ #category : 'Grail-Selector Mangling' }
importlib class >> pythonSelectorMaxSearchedArity [
	"PUBLIC.  The highest fixed arity ``pythonSelectorsForName:arity:'' enumerates
	when asked for every plausible shape (a nil arity).

	The encoding's only upper bound is GemStone's 1,024-character Symbol, near 512
	arguments (BoundMethod>>_selectorForArgCount: answers nil past it, #1540) -- so
	a search over candidate selectors has to choose a horizon.  16 matches the range that method documents as worth precomputing
	(``4..16 are built lazily here; higher arities are rare enough'').  A caller that
	wants to report what it searched should read this rather than hard-coding 16."

	^ 16

]

{ #category : 'Grail-Selector Mangling' }
importlib class >> pythonSelectorsForName: aString arity: anIntegerOrNil [
	"PUBLIC (issue #884).  Answer an Array of the env-1 Smalltalk selectors a Python
	call to ``aString'' could have compiled to, most specific first.

	With an INTEGER arity, the candidates for exactly that many positional
	arguments.  With NIL, every plausible arity up to
	``pythonSelectorMaxSearchedArity'' plus the varargs form.

	The two shapes, both delegated to CallAst so this is a front door and not a
	second copy of the rule:

	  fixed arity N>=1   #name:  followed by (N-1) #_:   (``f(a,b)'' -> #f:_:)
	  varargs            #_name:kw:                      (one-underscore prefix)

	ARITY 0 HAS NO FIXED-ARITY SHAPE.  The unary #name selector is reserved for the
	legacy block getter and cannot be repurposed without confusing it with a
	``f = name'' block-fetch read (CallAst>>bareCallFastPathSelector says so), so a
	0-arg call reaches the varargs form or the legacy form.  Asking for arity 0
	therefore answers the varargs candidate alone.

	The varargs candidate is included for every arity, not just 0: which shape a
	given call compiled to depends on the CALLEE (defaults, *args, **kwargs), which
	a name and an arity cannot decide.

	NOT covered, because they are not keyed on the called name: the class-call
	constructor shapes (#__new__:..., #_new:kw:, #___new__:kw:) and the generic
	runtime entry #___pyCallValue___:kw:.  A caller searching for call sites wants
	those too; ask for them by name."

	| out |
	aString isNil ifTrue: [^ #()].
	out := OrderedCollection new.
	anIntegerOrNil isNil
		ifTrue: [
			out add: (CallAst varargsSelectorForName: aString).
			1 to: self pythonSelectorMaxSearchedArity do: [:n |
				(CallAst fastPathSelectorForName: aString arity: n)
					ifNotNil: [:sel | out add: sel]]]
		ifFalse: [
			anIntegerOrNil < 0 ifTrue: [^ #()].
			"Past the Symbol limit there is no fixed-arity selector (#1540)."
			anIntegerOrNil >= 1 ifTrue: [
				(CallAst fastPathSelectorForName: aString arity: anIntegerOrNil)
					ifNotNil: [:sel | out add: sel]].
			out add: (CallAst varargsSelectorForName: aString)].
	^ out asArray

]

{ #category : 'Grail-Module Registry' }
importlib class >> registerModule: aName with: aModule [
	"Register a module whose body has run, or that has none, and bind it on
	its parent package (registerModule:with:bindOnParent:)."

	self registerModule: aName with: aModule bindOnParent: true

]

{ #category : 'Grail-Module Registry' }
importlib class >> registerModule: aName with: aModule bindOnParent: bindNow [
	"Register a module in sys.modules and synchronise parent/child
	attribute bindings.  CPython's import machinery sets ``pkg.sub``
	on ``pkg`` implicitly as it imports; we centralise it here so
	every entry point that registers a module (loadModuleFromPath:,
	loadDynamicModuleNamed:, the recursive parent-loader inside
	___import__:, test setUps) gets the binding for free, regardless
	of whether parent or child is registered first.

	Two cases:
	  - This module's name is dotted (``pkg.sub''): if its parent
	    package is already in sys.modules, bind self on the parent --
	    if bindNow.  A loader about to run the module's body passes false
	    and binds it afterwards (___bindOnCurrentParent___:named:), as
	    CPython's _find_and_load_unlocked does: until then the parent has
	    no such attribute, and a failed body leaves none (#3507, #1651).
	    With no parent it is an orphan: record it (___orphanedSubmodules___).
	  - This module may be the parent of orphans registered while it
	    was absent: bind each that sys.modules still holds
	    (___bindOrphansOf___:on:).  Only those.  A submodule that an
	    earlier module of this name left behind in sys.modules -- a test
	    that deletes sys.modules['spam'] and keeps 'spam.ham' -- belongs
	    to that module, and CPython never binds it onto a later one."

	| parts parentName parent mods cls key |
	mods := self @env1:modules.
	"By NAME: sys.modules keys are genuine ``str'' (PySysModules.gs), which is
	what lets Python code that reads them back call str methods on them."
	mods at: aName put: aModule.
	"``__builtins__'' -- CPython's import machinery writes it into every
	module's namespace, and this is the one place every Grail entry point that
	makes a module passes through, so stamping here is what makes the name
	present on all of them rather than on the subset a particular loader
	happens to cover.  See ___stampBuiltinsOn___: for the ordering guard and
	why the value is the builtins module's DICT."
	self ___stampBuiltinsOn___: aModule.
	"``__spec__'' for a module that arrived without one -- see
	___stampBuiltinSpecOn___:."
	self ___stampBuiltinSpecOn___: aModule.
	"The importlib module's namespace carries the ModuleSpec CLASS, because its
	.py facade no longer defines one -- see ___moduleSpecClass___ and the note in
	importlib/__init__.py.  Stamped BEFORE the body runs, which registration
	already guarantees -- the comment further down this method says so in as
	many words -- so the bare names resolve while that body is executing.
	_NamespacePath too, for invalidate_caches and _bootstrap_external (#2992),
	and the import's loader class, which importlib.machinery names
	SourceFileLoader (#3041): the import gives every source module one before
	any .py has run, so, as with ModuleSpec, the facade takes this class rather
	than defining a second one.
	Each name is stored only when the module does not already hold that
	value.  A session that binds the deployed importlib registers its
	COMMITTED instance, and re-storing the same four values wrote it and its
	four associations: a bare ``import importlib'' left the session needing a
	commit (#3586), as ___bind:onParent:as: once did for a dotted import."
	(aName = 'importlib') ifTrue: [
		[| spec |
		spec := self ___moduleSpecClass___.
		{#'_ModuleSpec' -> spec. #'ModuleSpec' -> spec.
		 #'_NamespacePath' -> _NamespacePath.
		 #'_SourceFileLoader' -> PySourceFileLoader} do: [:each |
			(aModule @env0:at: each key otherwise: nil) == each value
				ifFalse: [aModule @env0:at: each key put: each value]]]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	"``__doc__'' -- the module's own docstring, copied from the class-side
	``___pyModuleDoc___'' the compiler stamped at build time.  Here, beside the
	__builtins__ stamp and for the same reason: this is the one point EVERY path
	reaches, including the warm bind that reuses a committed class and never
	parses a line."
	self ___stampDocstringOn___: aModule.
	"Provenance for the liveness check every registry read makes
	(___moduleEntryIsLive___:).  Record the class only when PythonModules
	names it AT REGISTRATION -- that is what makes the later identity compare
	meaningful, and it is true exactly of the classes Grail builds for
	file-backed modules.  A builtin, a backend C-extension stand-in or a
	hand-assigned substitute fails this test here and is never checked again."
	cls := aModule class.
	key := cls name asSymbol.
	(self ___grailFiledModuleClass___: cls under: key)
		ifTrue: [self ___moduleClassKeys___ at: cls put: key].
	parts := $. split: aName.
	parts size > 1 ifTrue: [
		parentName := '.' join: (parts copyFrom: 1 to: parts size - 1).
		parent := self @env1:lookupModule: parentName.
		parent notNil
			ifTrue: [bindNow ifTrue: [self ___bind: aModule onParent: parent as: parts last]]
			ifFalse: [self ___orphanedSubmodules___ at: aName asString put: aModule]
	].
	self ___bindOrphansOf___: aName on: aModule.

]

{ #category : 'Grail-Module Registry' }
importlib class >> removeModule: aName [
	"Unload ``aName`` and every submodule ``aName.*`` from sys.modules,
	clearing each one's session-local caches (SessionTemps) on the way out.

	Use this instead of a raw ``modules removeKey:'' when a caller wants a
	module gone so the next import rebuilds it from source.  CPython relies
	on process death to discard a module's transient state; a long-lived Gem
	has no such reset, so two things must be swept here that a bare
	removeKey: leaves behind and which otherwise break a later re-import:

	  * Submodules.  Removing ``re'' but leaving ``re._parser'',
	    ``re._compiler'', ``re._constants'', ... cached yields an
	    inconsistent package — the stale children still point at the old
	    parent/_constants.  A clean unload removes the whole subtree.

	  * Session caches.  A module-level cache backed by ``SessionDict''
	    (see gemstone>>sessionDict:) lives in SessionTemps keyed by the
	    cache name, NOT on the module instance.  It therefore survives a
	    removeKey: and a fresh import would re-bind ``_cache'' to the SAME
	    stale dict (e.g. re's pattern cache holding dead SrePattern
	    wrappers).  Clearing them here makes the rebuilt module truly fresh.

	  * This session's hash-state verdict (___forgetHashStateFor___:, whose
	    own comment already called itself ``the companion of removeModule:'').
	    The verdict is what the par.10.5 / doc D6 guard reads as ``this
	    session already loaded it'', so leaving it behind while taking the
	    sys.modules entry away builds exactly the state the guard fires on --
	    and the next import of a DEPLOYED module raises ``removed from
	    sys.modules in this session'' at a caller who removed nothing by
	    hand.  Three call sites unload through here and only ONE of them
	    remembered to call the companion, which is issue #824: the sanctioned
	    unload armed the guard that its own companion exists to prevent.
	    D6 names this case explicitly -- ``an entry the machinery itself
	    unloads is not this pattern: the session's hash-state verdict is
	    dropped with it'' -- so the doc described the intended behaviour and
	    the code implemented it in one place out of three.

	A bare ``modules removeKey:'' deliberately still arms the guard.  That is
	a Python ``del sys.modules[m]'', the documented divergence D6 exists to
	report; this selector is Grail's own unload, and the two now mean
	different things on purpose.

	Returns the number of registry entries removed."

	| mods prefix toRemove |
	mods := self @env1:modules.
	prefix := aName , '.'.
	toRemove := OrderedCollection new.
	mods keysDo: [:key |
		| k |
		k := key asString.
		((k = aName)
			or: [(k size > prefix size)
				and: [(k copyFrom: 1 to: prefix size) = prefix]])
			ifTrue: [toRemove add: key]].
	toRemove do: [:key |
		mods removeKey: key ifAbsent: [].
		self ___clearSessionCachesFor___: key asString].
	self ___forgetHashStateFor___: aName.
	"Something wants a rebuild from source: files may have changed since the
	per-session staleness verdicts and source hashes were taken."
	SessionTemps current removeKey: #'GrailModuleCurrency' ifAbsent: [].
	SessionTemps current removeKey: #'GrailSourceHashNow' ifAbsent: [].
	^ toRemove size

]

{ #category : 'Grail-Session' }
importlib class >> resetSessionForReinstall [
	"Post-install refresh for a LONG-LIVED session (e.g. an MCP / topaz
	session that stays logged in across an ``install.sh'' run).

	install.sh commits recompiled code and bumps ``GrailRuntimeGeneration'',
	but a session that already ran its one-shot ___canonicalGenerationCheck___
	(memoised in SessionTemps as #GrailCanonicalGenChecked) never notices, and
	already-imported module instances stay cached in sys.modules (also
	SessionTemps).  A bare ``abort'' refreshes the DB VIEW -- so recompiled
	Smalltalk methods (AST codegen, Object, ...) are picked up -- but touches
	NEITHER cache, so canonical/built-in Python MODULE instances (operator,
	math, a vendored .py, ...) keep serving their old committed code.  A fresh
	login would rebuild everything; this reproduces that WITHOUT reconnecting.

	Run it from the MCP after each install.sh:
	  importlib resetSessionForReinstall

	Steps: abort (refresh view) -> un-memoise + re-run the generation guard
	(drops the stale canonical registries so imports rebuild cold) -> evict
	every non-bootstrap module from sys.modules, clearing each one's hash-state
	verdict and SessionDict caches, so the next import re-reads it from disk.

	Returns the number of modules evicted."

	| st mods keep hashState toEvict |
	System @env0:abortTransaction.
	"Rebuild the session's transient method dictionaries from the (now
	refreshed) committed GsPackage, so recompiled env-1 kernel extensions
	installed as session methods are picked up without a fresh login.  Guarded:
	only when a session-method policy is enabled for this user."
	(GsPackagePolicy @env0:currentOrNil) @env0:ifNotNil: [:pol |
		pol @env0:enabled @env0:ifTrue: [pol @env0:refreshSessionMethodDictionary]].
	st := SessionTemps @env0:current.
	"1. Un-memoise + re-run the generation guard.  With the deploy generation
	now behind the freshly-installed runtime generation, it drops the stale
	canonical registries; imports then rebuild cold from disk."
	st @env0:removeKey: #'GrailCanonicalGenChecked' ifAbsent: [].
	self ___canonicalGenerationCheck___.
	"2. Evict cached module instances so the next import rebuilds from source.
	Keep the bootstrap modules the import machinery itself rides on -- their
	Smalltalk methods already refreshed via the abort above -- and
	``__main__'', which CPython never drops and runpy reads (#2958)."
	keep := Set @env0:withAll: #('sys' 'builtins' 'importlib' '_imp' '_thread' 'gc' '__main__').
	mods := self @env1:modules.
	hashState := st @env0:at: #'GrailModuleHashState' otherwise: nil.
	toEvict := OrderedCollection @env0:new.
	mods @env0:keysDo: [:k |
		(keep @env0:includes: k @env0:asString) @env0:ifFalse: [toEvict @env0:add: k]].
	toEvict @env0:do: [:k |
		self removeModule: k @env0:asString.
		hashState @env0:ifNotNil: [:hs |
			hs @env0:removeKey: k ifAbsent: [].
			hs @env0:removeKey: k @env0:asString ifAbsent: []]].
	"3. Drop the provenance map (D9) with them.  Nothing left in sys.modules
	is in it -- the modules kept above are natives, which are never recorded
	-- so this changes no lookup, it just stops a session that reinstalls
	repeatedly from holding every generation of evicted module class alive."
	st @env0:removeKey: #'GrailModuleClassKeys' ifAbsent: [].
	"4. And the staleness verdicts: a reinstall usually follows an edit."
	st @env0:removeKey: #'GrailModuleCurrency' ifAbsent: [].
	st @env0:removeKey: #'GrailSourceHashNow' ifAbsent: [].
	"5. And the self-send dispatcher records: the session-method refresh above
	rebuilt the transient method dictionaries from the committed packages, so
	the dispatchers are gone, and a record saying they are installed would
	make every later patch of those names invisible to self-sends."
	st @env0:removeKey: #'GrailSelfSendDispatchers' ifAbsent: [].
	st @env0:removeKey: #'GrailFastOverrideHolders' ifAbsent: [].
	st @env0:removeKey: #'GrailPinHolder' ifAbsent: [].
	st @env0:removeKey: #'GrailRecordedDispatchersInstalled' ifAbsent: [].
	"6. And the IR builders: they were built by the old codegen."
	self ___irBuilderCacheReset___.
	^ toEvict @env0:size

]

{ #category : 'Grail-Module Loading' }
importlib class >> runCommand: aString [
	"Run aString as ``__main__'', as ``python3 -c'' does: its code is in the
	file <string>, and it imports from the current directory.  Common leading
	white space is dropped, as CPython has done since 3.14."

	(sys @env1:___hasInterpreterOption___: 'IP')
		ifFalse: [self @env1:___installSysPath0___: ''].
	self ___grailAppFromEnvironment___.
	SessionTemps current at: #'GrailCommandSource' put: (self ___dedented___: aString).
	^ self ___runTopFile___: '<string>'

]

{ #category : 'Grail-Module Loading' }
importlib class >> runModule: aName [
	"Resolve a dotted module name to a file and execute it as __main__
	(like running ``python3 -m aName'').  Reuses ___moduleNameToPath___:
	for resolution and loadModuleFromPath:name: for execution, so class
	defs / top-level defs / body share the one codegen path that runPath:
	and the import machinery already use.  Signals a Python
	ModuleNotFoundError when the name does not resolve to a file on the
	loader search path.

	NOTE: for a stock CPython test module this runs the whole module
	body, including any trailing ``if __name__ == '__main__':
	unittest.main()'' tail — which raises TypeError because Grail's
	unittest.main() requires an explicit ``module='' argument (it has no
	__main__ introspection).  That is faithful ``-m'' behavior.  The
	regression-test SCORING path (scripts/run_one_cpython_module.gs)
	deliberately imports the module under its real dotted name instead,
	so the ``__main__'' tail does not fire and unittest discovery runs.

	``___moduleNameToPath___:'' is an env-1 classmethod, so it is reached
	via @env1: from this env-0 method (see the star-import expander for
	the same idiom); ``___signal___:'' on the exception class is likewise
	env-1.

	importlib runModule: 'test.test_math'.
	"
	| path |
	"CPython's ``-m'' puts the WORKING DIRECTORY on sys.path[0] before it
	resolves the name -- that entry is what lets ``-m'' run a module living only
	in the directory you are standing in.  It has to happen BEFORE
	___moduleNameToPath___:, because that resolution is what the cwd entry
	exists to be visible to.  Guarded and never fatal -- see
	___installCwdDir___."
	^ self runModule: aName arguments: nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> runModule: aName arguments: anArrayOrNil [
	"Run the module aName as ``__main__'', with ``sys.argv'' set to the module's
	RESOLVED FILE PATH followed by anArrayOrNil's elements (issue #850).

	The resolved path and not the dotted name, because that is what CPython does:
	``python3 -m pkg.mod'' answers '/.../pkg/mod.py' in argv[0].  scripts/grail.tpz
	already patches argv[0] that way after the fact, via ___setArgv0___:; here the
	path is in hand before the module runs, so it is simply set correctly.

	``arguments: nil'' leaves sys.argv alone -- see runPath:arguments:.  The argv
	is installed only AFTER the name resolves, so a bad name raises
	ModuleNotFoundError without having disturbed sys.argv."

	| path |
	"CPython's ``-m'' puts the WORKING DIRECTORY on sys.path[0] before it
	resolves the name -- see runModule:."
	self @env1:___installCwdDir___.
	path := self @env1:___moduleNameToPath___: aName.
	path isNil ifTrue: [
		ModuleNotFoundError @env1:___signal___: 'No module named ''', aName, ''''].
	anArrayOrNil == nil ifFalse: [
		sys @env1:___setArgv___:
			(Array @env0:with: path @env0:asString) , anArrayOrNil].
	self ___grailAppFromEnvironment___.
	^ self ___runTopFile___: path

]

{ #category : 'Grail-Module Loading' }
importlib class >> runPath: pathString [
	"Execute a Python file as __main__ (like running 'python3 file.py').

	Routes through loadModuleFromPath: so class definitions, top-level
	`def`s, and module body share one codegen path.

	OPT-IN codegen tracing: when the ``GRAIL_CODEGEN_TRACE_DIR'' env
	var is set, loadModuleFromPath: captures every method source it
	compiles to ``<dir>/<module>.tpz'' (Topaz-style framing with
	``category:'' / ``method:'' / ``%'') and the body initialize IR
	tree to ``<dir>/<module>.ir''.  ``runPath:'' itself sees a file
	at ``<dir>/__main__.tpz''; transitively imported modules show up
	beside it (itertools.tpz, urllib.parse.tpz, ...).  When the env
	var is unset (default), no debug capture happens — saves
	O(generated-source-size) per module load.

	Example:
	    GRAIL_CODEGEN_TRACE_DIR=/tmp/Grail0/codegen topaz -l < session.tpz

	(Give each checkout its own directory -- several checkouts share one
	stone on the dev host, and the capture is written by file name, so a
	shared trace directory means they overwrite each other's dumps.
	ImportlibTestCase uses ``importlib grailTmpDir , '/codegen''' for
	exactly that reason.)

	importlib runPath: '/path/to/script.py'.
	"
	"CPython's sys.path[0] is the running script's DIRECTORY, which is how
	``python3 dir/app.py'' can ``import helper'' from dir/ with no sys.path
	fiddling.  Grail had no equivalent, so a multi-file script only worked if it
	appended its own directory by hand.  Fully guarded and never fatal -- see
	___installScriptDir___:."
	"sys.path[0] and the load itself both happen in runPath:arguments:, so this
	is a pure delegation -- installing the script dir HERE too would put the
	directory on sys.path twice."
	^ self runPath: pathString arguments: nil

]

{ #category : 'Grail-Module Loading' }
importlib class >> runPath: pathString arguments: anArrayOrNil [
	"Run pathString as ``__main__'', with ``sys.argv'' set to the script followed
	by anArrayOrNil's elements -- CPython's contract, where argv[0] is the script
	being run and argv[1:] are its arguments (issue #850).

	WITHOUT this, a program had no way to be TOLD its arguments: sys.argv was
	whatever the host topaz process was invoked with, so ``sys.argv[1]'' was a
	topaz switch, ``len(sys.argv)'' counted the driver's configuration, and
	argparse failed on flags the script never defined.  An embedder can now pass
	exactly the tail it means to.

	``arguments: nil'' means LEAVE sys.argv ALONE, and is what plain ``runPath:''
	sends.  That keeps every existing caller -- the SUnit harnesses, install.gs,
	./grail (which sets argv from the command line for itself) -- behaving exactly
	as before, so this is an addition rather than a change.  An EMPTY array is not
	the same thing: it means ``argv is just the script'', which is what a program
	run with no arguments should see.

	argv[0] is the path AS GIVEN, not absolutized -- CPython answers 'pkg/mod.py'
	for ``python3 pkg/mod.py'', and ___argvFromCommandLine___: already matches
	that for the launcher path.

	The path is noted while the script runs, because CPython reads the script
	from its file and a module as a string, and words the refusal of a null
	byte differently (___sourceStringForPath___:)."

	anArrayOrNil == nil ifFalse: [
		sys @env1:___setArgv___:
			(Array @env0:with: pathString @env0:asString) , anArrayOrNil].
	self @env1:___installScriptDir___: pathString.
	self ___grailAppFromEnvironment___.
	SessionTemps current at: #'GrailScriptPath' put: pathString.
	^ [self ___runTopFile___: pathString]
		ensure: [SessionTemps current removeKey: #'GrailScriptPath' ifAbsent: []]

]

{ #category : 'Grail-Module Loading' }
importlib class >> smalltalkForPath: pathString [
	"Generate Smalltalk code from a Python file.
	Useful for debugging the transpiler.

	importlib smalltalkForPath: '/path/to/script.py'.
	"
	| module stream |
	module := self astForPath: pathString.
	module setParent: nil.  "link the tree so codegen temps (e.g. chained-compare rhsTemp) are allocated, as the real import path does"
	stream := PrettyWriteStream on: Unicode7 new.
	module printSmalltalkOn: stream.
	^ stream contents

]

{ #category : 'Grail-Module Loading' }
importlib class >> smalltalkForSource: aString [
	"Generate Smalltalk code from Python source code.
	Useful for debugging the transpiler.

	importlib smalltalkForSource: '1 + 2'.
	"
	| module stream |
	module := self astForSource: aString.
	module setParent: nil.  "link the tree so codegen temps (e.g. chained-compare rhsTemp) are allocated, as the real import path does"
	stream := PrettyWriteStream on: Unicode7 new.
	module printSmalltalkOn: stream.
	^ stream contents

]

{ #category : 'Private' }
importlib >> _stateMap [
  ^ self class _stateMap

]
